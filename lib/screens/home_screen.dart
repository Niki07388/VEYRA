import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../api/models.dart';
import '../core/media/media_prefetch_manager.dart';
import '../core/media/media_url_resolver.dart';
import '../core/media/video_playback_manager.dart';
import '../design/brand.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../state/session.dart';
import '../widgets/common.dart';
import '../widgets/post_card.dart';
import '../widgets/story_avatar.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.onOpenProfile,
    this.onOpenCamera,
    this.isTabActive = true,
  });

  final void Function(String userId)? onOpenProfile;
  final void Function(String mode)? onOpenCamera;
  final bool isTabActive;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scroll = ScrollController();
  final VideoPlaybackManager _playback = VideoPlaybackManager();
  final MediaPrefetchManager _prefetch = MediaPrefetchManager(window: 3);
  final List<Post> _posts = [];
  final Map<String, GlobalKey> _videoCardKeys = {};
  Timer? _autoplayDebounce;
  String? _autoActivePostId;
  List<Story> _stories = [];
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _page = 0;
  bool _hasMore = true;
  String _tab = 'friends';

  @override
  void initState() {
    super.initState();
    _playback.attachLifecycle();
    _playback.setTabActive(widget.isTabActive);
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      _loadStories();
    });
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isTabActive != widget.isTabActive) {
      _playback.setTabActive(widget.isTabActive);
      if (widget.isTabActive) {
        _scheduleAutoplayCheck();
      }
    }
  }

  @override
  void dispose() {
    _autoplayDebounce?.cancel();
    _playback.disposeAll();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    final session = context.read<Session>();
    if (session.userId.isEmpty) return;
    if (refresh) {
      setState(() {
        _page = 0;
        _hasMore = true;
        _error = null;
      });
    }
    try {
      final data = await session.api.post('/feed', {
        'userId': session.userId,
        'page': _page,
        'size': 20,
      });
      final incoming = Post.list(data);
      setState(() {
        if (_page == 0) _posts.clear();
        _posts.addAll(incoming.where(
          (post) => _posts.every((old) => old.postId != post.postId),
        ));
        _hasMore = data is Map ? data['hasMore'] == true : false;
        _loading = false;
        _error = null;
      });
      if (mounted && _posts.isNotEmpty) {
        _prefetch.prefetchFeedWindow(context, _posts, 0);
        // Preload the first 2 video posts immediately so they are ready on scroll.
        const resolver = CloudinaryMediaResolver();
        var preloadedVideos = 0;
        for (final p in _posts) {
          if (!p.isVideo) continue;
          final url = resolver.resolveDisplayUrl(p.mediaUri);
          if (url != null) {
            _playback.preload('feed-${p.postId}', url, muted: true, loop: true);
            preloadedVideos++;
            if (preloadedVideos >= 2) break;
          }
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _updateVisibleVideoAutoplay();
        });
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) _updateVisibleVideoAutoplay();
        });
      }
    } catch (error) {
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  Future<void> _loadStories() async {
    final session = context.read<Session>();
    if (session.userId.isEmpty) return;
    try {
      final data = await session.api.get('/stories', {'userId': session.userId});
      final items = data is Map ? data['stories'] : data;
      var loaded = (items is List ? items : const [])
          .whereType<Map>()
          .map((item) => Story.fromJson(Map<String, dynamic>.from(item)))
          .where((s) => !s.isExpired)
          .toList();

      if (loaded.isEmpty) {
        final ownData = await session.api.get('/stories/user/${session.userId}');
        final ownItems = ownData is Map ? ownData['stories'] : ownData;
        loaded = (ownItems is List ? ownItems : const [])
            .whereType<Map>()
            .map((item) => Story.fromJson(Map<String, dynamic>.from(item)))
            .where((s) => !s.isExpired)
            .toList();
      }

      session.setStoriesFromFeed(loaded);
      const resolver = CloudinaryMediaResolver();
      for (final s in loaded.take(8)) {
        final thumb = resolver.resolveThumbnailUrl(s.mediaUri);
        if (thumb != null && !thumb.startsWith('assets/')) {
          try {
            precacheImage(NetworkImage(thumb), context);
          } catch (_) {}
        }
        final avatarUrl = resolver.resolveDisplayUrl(s.avatar, maxWidth: 400);
        if (avatarUrl != null && !avatarUrl.startsWith('assets/')) {
          try {
            precacheImage(NetworkImage(avatarUrl), context);
          } catch (_) {}
        }
      }
      if (mounted) {
        setState(() {
          _stories = loaded;
        });
      }
    } catch (_) {}
  }

  void _onScroll() {
    if (_posts.isNotEmpty && _scroll.hasClients) {
      final estIndex = (_scroll.position.pixels / 460).floor().clamp(0, _posts.length - 1);
      _prefetch.prefetchFeedWindow(context, _posts, estIndex + 1);
      _scheduleAutoplayCheck();
    }
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400 &&
        !_loadingMore &&
        _hasMore) {
      setState(() {
        _loadingMore = true;
        _page += 1;
      });
      _load().whenComplete(() {
        if (mounted) setState(() => _loadingMore = false);
      });
    }
  }

  void _scheduleAutoplayCheck() {
    _autoplayDebounce?.cancel();
    _autoplayDebounce = Timer(const Duration(milliseconds: 120), () {
      if (mounted) _updateVisibleVideoAutoplay();
    });
  }

  void _updateVisibleVideoAutoplay() {
    if (!widget.isTabActive || !mounted) return;
    final posts = _visiblePosts;
    if (posts.isEmpty) return;

    final viewportHeight = MediaQuery.of(context).size.height;
    final viewportCenter = viewportHeight * 0.5;
    Post? bestPost;
    int bestIndex = -1;
    double bestDistance = double.infinity;

    for (var i = 0; i < posts.length; i++) {
      final post = posts[i];
      if (!post.isVideo) continue;
      final key = _videoCardKeys[post.postId];
      final ctx = key?.currentContext;
      if (ctx == null) continue;
      final render = ctx.findRenderObject();
      if (render is! RenderBox || !render.hasSize) continue;

      final top = render.localToGlobal(Offset.zero).dy;
      final bottom = top + render.size.height;
      final visibleHeight = (bottom.clamp(0.0, viewportHeight) - top.clamp(0.0, viewportHeight));
      if (visibleHeight < render.size.height * 0.35) continue;

      final cardCenter = (top + bottom) * 0.5;
      final dist = (cardCenter - viewportCenter).abs();
      if (dist < bestDistance) {
        bestDistance = dist;
        bestPost = post;
        bestIndex = i;
      }
    }

    const resolver = CloudinaryMediaResolver();
    if (bestPost == null) {
      if (_autoActivePostId != null) {
        _autoActivePostId = null;
        _playback.pauseAll();
      }
      return;
    }

    final activeUrl = resolver.resolveDisplayUrl(bestPost.mediaUri);
    if (activeUrl != null && _autoActivePostId != bestPost.postId) {
      _autoActivePostId = bestPost.postId;
      _playback.setActive('feed-${bestPost.postId}', activeUrl, muted: true, loop: true);
    }

    // Preload next video in feed so scrolling down starts playing immediately.
    for (var j = bestIndex + 1; j < posts.length; j++) {
      if (posts[j].isVideo) {
        final nextUrl = resolver.resolveDisplayUrl(posts[j].mediaUri);
        if (nextUrl != null) {
          _playback.preload('feed-${posts[j].postId}', nextUrl, muted: true, loop: true);
        }
        break;
      }
    }
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 5) return 'Still up';
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    if (hour < 22) return 'Good evening';
    return 'Late night';
  }

  List<Post> get _visiblePosts {
    switch (_tab) {
      case 'circles':
        return _posts.where((post) => post.communityName != null).toList();
      case 'discover':
        return [..._posts]..shuffle();
      default:
        return _posts;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final session = context.watch<Session>();
    final firstName = (session.me?.name ?? '').split(' ').first;
    final width = MediaQuery.of(context).size.width;
    final side = width > 720 ? (width - 640) / 2 : LoopSpace.md;

    if (_loading) return const LoadingList();
    if (_error != null && _posts.isEmpty) {
      return ErrorState(message: _error!, onRetry: () => _load(refresh: true));
    }

    final posts = _visiblePosts;

    return RefreshIndicator(
      color: p.coral,
      backgroundColor: p.surface,
      onRefresh: () async {
        await _load(refresh: true);
        await _loadStories();
        await session.refreshNotifications();
      },
      child: ListView(
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(
          side,
          LoopSpace.xs,
          side,
          LoopSpace.xxl + MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          _Greeting(
            greeting: _greeting,
            firstName: firstName,
            onOpenProfile: () => widget.onOpenProfile?.call(session.userId),
          ),
          if (_stories.isNotEmpty || session.signedIn)
            Padding(
              padding: const EdgeInsets.only(top: LoopSpace.md),
              child: _MomentsStrip(
                stories: _stories,
                me: session.me,
                onCreate: () => widget.onOpenCamera?.call('moment'),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: LoopSpace.lg, bottom: LoopSpace.md),
            child: _Tabs(
              value: _tab,
              onChanged: (value) => setState(() => _tab = value),
            ),
          ),
          if (posts.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: LoopSpace.xl),
              child: EmptyState(
                title: 'Nothing here yet',
                body: 'Follow people or join a circle to fill your feed.',
                icon: Icons.dynamic_feed_outlined,
                action: LoopPrimaryButton(
                  label: 'Find people',
                  icon: Icons.arrow_forward,
                  onTap: () => setState(() => _tab = 'discover'),
                ),
              ),
            ),
          for (final post in posts)
            PostCard(
              key: post.isVideo
                  ? (_videoCardKeys[post.postId] ??= GlobalKey())
                  : ValueKey(post.postId),
              post: post,
              onOpenProfile: widget.onOpenProfile,
              videoManager: _playback,
            ),
          if (_loadingMore)
            Padding(
              padding: const EdgeInsets.all(LoopSpace.md),
              child: Center(child: CircularProgressIndicator(color: p.coral)),
            ),
        ],
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({
    required this.greeting,
    required this.firstName,
    required this.onOpenProfile,
  });

  final String greeting;
  final String firstName;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$greeting${firstName.isEmpty ? '' : ', $firstName'}.',
                style: LoopType.h1.copyWith(color: p.text),
              ),
              const SizedBox(height: 4),
              Text(
                'Here is what your people shared today.',
                style: LoopType.caption.copyWith(color: p.textMuted, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(width: LoopSpace.xs),
        GestureDetector(
          onTap: onOpenProfile,
          child: const LoopMark(size: 32),
        ),
      ],
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  static const _items = [
    ['friends', 'Friends'],
    ['discover', 'Discover'],
    ['circles', 'Circles'],
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(LoopRadius.pill),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          for (final item in _items)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(item[0]),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: context.loopMotion,
                  curve: Curves.easeOut,
                  decoration: BoxDecoration(
                    color: value == item[0] ? p.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(LoopRadius.pill),
                    boxShadow: value == item[0] ? loopShadow(p) : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    item[1],
                    style: LoopType.label.copyWith(
                      color: value == item[0] ? p.text : p.textMuted,
                      fontWeight: value == item[0] ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MomentsStrip extends StatelessWidget {
  const _MomentsStrip({
    required this.stories,
    required this.me,
    required this.onCreate,
  });

  final List<Story> stories;
  final Profile? me;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final session = context.watch<Session>();

    // Group active stories by userId (one tray item per user, unseen first).
    final seenUsers = <String>{};
    final groupedStories = <Story>[];
    for (final s in stories) {
      if (s.userId.isEmpty || s.isExpired || seenUsers.contains(s.userId)) continue;
      seenUsers.add(s.userId);
      groupedStories.add(s);
    }
    groupedStories.sort((a, b) {
      final aUnseen = session.hasUnseenStory(a.userId) ? 0 : 1;
      final bUnseen = session.hasUnseenStory(b.userId) ? 0 : 1;
      return aUnseen.compareTo(bUnseen);
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Row(
              children: [
                LoopIcon(LoopGlyph.moments, size: 18, color: p.coral),
                const SizedBox(width: 6),
                Text(
                  'MOMENTS',
                  style: LoopType.caption.copyWith(
                    color: p.textMuted,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              'Last 24 hours',
              style: LoopType.caption.copyWith(color: p.textMuted),
            ),
          ],
        ),
        const SizedBox(height: LoopSpace.sm),
        SizedBox(
          height: 148,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: groupedStories.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: LoopSpace.sm),
            itemBuilder: (context, index) {
              if (index == 0) {
                return _MomentTile(
                  userId: me?.userId ?? '',
                  label: 'Your moment',
                  avatar: me?.avatar ?? '',
                  initials: me?.username ?? 'you',
                  add: true,
                  onTap: onCreate,
                );
              }
              final story = groupedStories[index - 1];
              return _MomentTile(
                userId: story.userId,
                label: story.username,
                avatar: story.avatar,
                initials: story.username,
                image: story.mediaUri,
                onTap: () {
                  final userStories = session.activeStoriesFor(story.userId);
                  showStoryViewer(
                    context,
                    userStories.isNotEmpty ? userStories : [story],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MomentTile extends StatelessWidget {
  const _MomentTile({
    required this.userId,
    required this.label,
    required this.avatar,
    required this.initials,
    required this.onTap,
    this.image = '',
    this.add = false,
  });

  final String userId;
  final String label;
  final String avatar;
  final String initials;
  final String image;
  final bool add;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    const resolver = CloudinaryMediaResolver();
    final previewThumb = image.isNotEmpty
        ? (resolver.resolveThumbnailUrl(image) ?? resolver.resolveDisplayUrl(image))
        : null;

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 100,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: 100,
                decoration: BoxDecoration(
                  color: previewThumb == null ? p.coralSoft : p.surfaceAlt,
                  borderRadius: BorderRadius.circular(LoopRadius.md),
                  border: Border.all(color: p.border),
                  boxShadow: loopShadow(p),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (previewThumb != null)
                      previewThumb.startsWith('assets/')
                          ? Image.asset(previewThumb, fit: BoxFit.cover)
                          : Image.network(
                              previewThumb,
                              fit: BoxFit.cover,
                              loadingBuilder: (_, child, progress) {
                                if (progress == null) return child;
                                return Center(
                                  child: SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: p.coral,
                                    ),
                                  ),
                                );
                              },
                              errorBuilder: (_, __, ___) => Center(
                                child: StoryAvatar(
                                  userId: userId,
                                  imageUrl: avatar,
                                  size: 46,
                                  initials: initials,
                                  onFallbackTap: onTap,
                                ),
                              ),
                            )
                    else
                      Center(
                        child: StoryAvatar(
                          userId: userId,
                          imageUrl: avatar,
                          size: 46,
                          initials: initials,
                          onFallbackTap: onTap,
                        ),
                      ),
                    if (previewThumb != null)
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0x99000000)],
                          ),
                        ),
                      ),
                    if (previewThumb != null && !add)
                      Positioned(
                        left: 8,
                        top: 8,
                        child: StoryAvatar(
                          userId: userId,
                          imageUrl: avatar,
                          size: 32,
                          initials: initials,
                          onTap: onTap,
                        ),
                      ),
                    if (add)
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: p.coral,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.surface, width: 2),
                          ),
                          alignment: Alignment.center,
                          child: Icon(Icons.add, size: 16, color: p.onCoral),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LoopType.caption.copyWith(
                color: p.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MomentViewer extends StatefulWidget {
  const _MomentViewer({required this.story});

  final Story story;

  @override
  State<_MomentViewer> createState() => _MomentViewerState();
}

class _MomentViewerState extends State<_MomentViewer> {
  VideoPlayerController? _video;
  bool _videoReady = false;
  bool _videoFailed = false;

  bool get _isVideo {
    final u = widget.story.mediaUri.toLowerCase();
    if (u.contains('/video/')) return true;
    return u.endsWith('.mp4') ||
        u.endsWith('.mov') ||
        u.endsWith('.webm') ||
        u.endsWith('.m4v');
  }

  @override
  void initState() {
    super.initState();
    if (_isVideo && widget.story.mediaUri.isNotEmpty) _startVideo();
  }

  Future<void> _startVideo() async {
    final controller = VideoPlayerController.networkUrl(Uri.parse(widget.story.mediaUri));
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.play();
      if (mounted) {
        setState(() {
          _video = controller;
          _videoReady = true;
        });
      } else {
        controller.dispose();
      }
    } catch (_) {
      controller.dispose();
      if (mounted) setState(() => _videoFailed = true);
    }
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget media;
    if (widget.story.mediaUri.isEmpty) {
      media = const Center(child: Icon(Icons.image, color: Colors.white54, size: 40));
    } else if (_isVideo) {
      if (_videoFailed) {
        media = const Center(child: Icon(Icons.videocam_off, color: Colors.white54, size: 40));
      } else if (_videoReady && _video != null) {
        media = Center(
          child: AspectRatio(
            aspectRatio: _video!.value.aspectRatio == 0 ? 9 / 16 : _video!.value.aspectRatio,
            child: VideoPlayer(_video!),
          ),
        );
      } else {
        media = const Center(child: CircularProgressIndicator(color: Colors.white70));
      }
    } else if (widget.story.mediaUri.startsWith('assets/')) {
      media = Image.asset(widget.story.mediaUri, fit: BoxFit.contain);
    } else {
      media = Image.network(
        widget.story.mediaUri,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image, color: Colors.white54, size: 40)),
      );
    }

    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(child: media),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(LoopSpace.md),
              child: Row(
                children: [
                  LoopAvatar(url: widget.story.avatar, size: 34, ring: true, initials: widget.story.username),
                  const SizedBox(width: 8),
                  Text(
                    widget.story.username,
                    style: LoopType.label.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: loopTapTarget,
                    height: loopTapTarget,
                    child: IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
