import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../state/session.dart';
import '../widgets/common.dart';
import '../widgets/story_avatar.dart';
import '../core/media/media_url_resolver.dart';
import '../core/media/video_controller_pool.dart';
import '../core/media/video_playback_manager.dart';

class ReelsScreen extends StatefulWidget {
  const ReelsScreen({
    super.key,
    this.onOpenProfile,
    this.onCreate,
    this.isTabActive = true,
  });

  final void Function(String userId)? onOpenProfile;
  final VoidCallback? onCreate;
  final bool isTabActive;

  @override
  State<ReelsScreen> createState() => _ReelsScreenState();
}

class _ReelsScreenState extends State<ReelsScreen> {
  final PageController _controller = PageController();
  final FocusNode _focusNode = FocusNode();
  List<Post> _all = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _feedPage = 0;
  String? _error;
  int _current = 0;
  int _tab = 0; // 0 = For you, 1 = Following
  final VideoPlaybackManager _playback =
      VideoPlaybackManager(pool: VideoControllerPool(maxSize: 4));

  List<Post> get _reels {
    if (_tab == 0) return _all;
    final following = context.read<Session>().following;
    return _all.where((reel) => following.contains(reel.author.id)).toList();
  }

  @override
  void initState() {
    super.initState();
    _playback.attachLifecycle();
    _playback.setTabActive(widget.isTabActive);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(covariant ReelsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isTabActive != widget.isTabActive) {
      _playback.setTabActive(widget.isTabActive);
    }
  }

  @override
  void dispose() {
    _playback.disposeAll();
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final session = context.read<Session>();
    setState(() {
      _loading = true;
      _error = null;
      _feedPage = 0;
      _hasMore = true;
    });
    try {
      var videos = <Post>[];
      try {
        final data = await session.api.get('/posts/videos');
        videos = Post.list(data)
            .where((post) => post.isVideo && post.mediaUri.isNotEmpty)
            .toList();
      } catch (_) {
        videos = <Post>[];
      }
      if (videos.isEmpty) {
        final data = await session.api.post('/feed', {
          'userId': session.userId,
          'page': 0,
          'size': 20,
        });
        videos = Post.list(data)
            .where((post) => post.isVideo && post.mediaUri.isNotEmpty)
            .toList();
        _hasMore = data is Map ? data['hasMore'] == true : false;
      }
      if (!mounted) return;
      setState(() {
        _all = videos;
        _loading = false;
        _current = 0;
      });
      if (_controller.hasClients) _controller.jumpToPage(0);
      _syncPlaybackWindow(0);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    final session = context.read<Session>();
    if (session.userId.isEmpty) return;
    _loadingMore = true;
    try {
      final nextPage = _feedPage + 1;
      final data = await session.api.post('/feed', {
        'userId': session.userId,
        'page': nextPage,
        'size': 20,
      });
      final incoming = Post.list(data)
          .where((post) => post.isVideo && post.mediaUri.isNotEmpty)
          .toList();
      final more = data is Map ? data['hasMore'] == true : false;
      if (!mounted) return;
      setState(() {
        _feedPage = nextPage;
        _hasMore = more;
        for (final p in incoming) {
          if (_all.every((old) => old.postId != p.postId)) {
            _all.add(p);
          }
        }
      });
    } catch (_) {
      // Non-fatal background pagination failure
    } finally {
      _loadingMore = false;
    }
  }

  void _syncPlaybackWindow(int index) {
    final reels = _reels;
    if (reels.isEmpty || index < 0 || index >= reels.length) return;
    const resolver = CloudinaryMediaResolver();
    final items = reels
        .map((r) => (
              key: r.postId,
              url: resolver.resolveDisplayUrl(r.mediaUri) ?? '',
            ))
        .toList(growable: false);

    _playback.updateWindow(
      activeIndex: index,
      items: items,
      muted: true,
      loop: true,
    );

    // Prefetch upcoming Cloudinary poster thumbnails.
    for (var i = index + 1; i <= index + 2 && i < reels.length; i++) {
      final thumb = resolver.resolveThumbnailUrl(reels[i].mediaUri);
      if (thumb != null && !thumb.startsWith('assets/')) {
        try {
          precacheImage(NetworkImage(thumb), context);
        } catch (_) {}
      }
    }

    if (index >= reels.length - 3) {
      _loadMore();
    }
  }

  void _goTo(int index) {
    if (!_controller.hasClients || index < 0 || index >= _reels.length) return;
    _controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (!_focusNode.hasFocus) _focusNode.requestFocus();
    final dy = event.scrollDelta.dy;
    if (dy.abs() < 8) return;
    _goTo(_current + (dy > 0 ? 1 : -1));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _goTo(_current + 1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _goTo(_current - 1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _selectTab(int tab) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      _current = 0;
    });
    if (_controller.hasClients) _controller.jumpToPage(0);
    _syncPlaybackWindow(0);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    if (_loading) return const LoadingList();
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    final reels = _reels;

    return ColoredBox(
      color: p.navy,
      child: Stack(
        children: [
          if (reels.isEmpty)
            _EmptyReels(following: _tab == 1, onCreate: widget.onCreate)
          else
            Focus(
              focusNode: _focusNode,
              autofocus: true,
              onKeyEvent: _onKey,
              child: Listener(
                onPointerSignal: _onPointerSignal,
                onPointerDown: (_) {
                  if (!_focusNode.hasFocus) _focusNode.requestFocus();
                },
                onPointerHover: (_) {
                  if (!_focusNode.hasFocus) _focusNode.requestFocus();
                },
                child: PageView.builder(
              controller: _controller,
              scrollDirection: Axis.vertical,
              physics: const PageScrollPhysics(parent: ClampingScrollPhysics()),
              allowImplicitScrolling: true,
              itemCount: reels.length,
              onPageChanged: (index) {
                setState(() => _current = index);
                _syncPlaybackWindow(index);
              },
              itemBuilder: (context, index) {
                final reel = reels[index];
                return _ReelPage(
                  key: ValueKey(reel.postId),
                  reel: reel,
                  active: index == _current,
                  playback: _playback,
                  onOpenProfile: widget.onOpenProfile,
                );
              },
                ),
              ),
            ),
          if (reels.isNotEmpty) _topBar(context),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Row(
          children: [
            SizedBox(
              width: loopTapTarget,
              height: loopTapTarget,
              child: canPop
                  ? IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.chevron_left,
                          color: Colors.white, size: 26),
                    )
                  : const SizedBox.shrink(),
            ),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _TabLabel(
                    label: 'Following',
                    active: _tab == 1,
                    onTap: () => _selectTab(1),
                  ),
                  const SizedBox(width: 22),
                  _TabLabel(
                    label: 'For you',
                    active: _tab == 0,
                    onTap: () => _selectTab(0),
                  ),
                ],
              ),
            ),
            const SizedBox(width: loopTapTarget),
          ],
        ),
      ),
    );
  }
}

class _TabLabel extends StatelessWidget {
  const _TabLabel({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: LoopType.label.copyWith(
                color: active ? Colors.white : Colors.white60,
                fontSize: 14.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
            const SizedBox(height: 5),
            AnimatedContainer(
              duration: context.loopMotion,
              height: 2.5,
              width: active ? 18 : 0,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyReels extends StatelessWidget {
  const _EmptyReels({this.following = false, this.onCreate});

  final bool following;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(LoopSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: p.coral.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.play_circle_outline,
                  size: 30, color: Colors.white),
            ),
            const SizedBox(height: LoopSpace.md),
            Text(
              following ? 'No reels from your circle' : 'No reels yet',
              textAlign: TextAlign.center,
              style: LoopType.h3.copyWith(color: Colors.white),
            ),
            const SizedBox(height: LoopSpace.xs),
            Text(
              following
                  ? 'Follow people to see their short videos here.'
                  : 'Post a reel with a video link. It will play here.',
              textAlign: TextAlign.center,
              style: LoopType.bodyText.copyWith(color: Colors.white70),
            ),
            if (onCreate != null) ...[
              const SizedBox(height: LoopSpace.lg),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: onCreate,
                  icon: const Icon(Icons.add),
                  label: const Text('Post a reel'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReelPage extends StatefulWidget {
  const _ReelPage({
    super.key,
    required this.reel,
    required this.active,
    required this.playback,
    this.onOpenProfile,
  });

  final Post reel;
  final bool active;
  final VideoPlaybackManager playback;
  final void Function(String userId)? onOpenProfile;

  @override
  State<_ReelPage> createState() => _ReelPageState();
}

class _ReelPageState extends State<_ReelPage> {
  bool _saved = false;
  bool _paused = false;
  bool _muted = true;
  bool _heart = false;
  late int _comments;
  Timer? _heartTimer;

  VideoPlayerController? get _video => widget.playback.controllerOf(widget.reel.postId);

  @override
  void initState() {
    super.initState();
    _comments = widget.reel.commentsCount;
    widget.playback.addListener(_onPlaybackChanged);
  }

  void _onPlaybackChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant _ReelPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active && oldWidget.active) {
      _paused = false;
    }
    if (oldWidget.playback != widget.playback) {
      oldWidget.playback.removeListener(_onPlaybackChanged);
      widget.playback.addListener(_onPlaybackChanged);
    }
  }

  @override
  void dispose() {
    _heartTimer?.cancel();
    widget.playback.removeListener(_onPlaybackChanged);
    super.dispose();
  }

  Future<void> _start() async {
    await widget.playback.setActive(widget.reel.postId, widget.reel.mediaUri, muted: _muted, loop: true);
  }

  void _togglePlay() {
    final video = _video;
    if (video == null) {
      _start();
      return;
    }
    if (video.value.isPlaying) {
      video.pause();
      setState(() => _paused = true);
    } else {
      video.play();
      setState(() => _paused = false);
    }
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    widget.playback.setMuted(widget.reel.postId, _muted);
  }

  void _doubleTap() {
    final session = context.read<Session>();
    if (!session.isLiked(widget.reel.postId)) {
      session.toggleLike(widget.reel);
    }
    _heartTimer?.cancel();
    setState(() => _heart = true);
    _heartTimer = Timer(const Duration(milliseconds: 850), () {
      if (mounted) setState(() => _heart = false);
    });
  }

  Future<void> _openComments() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.loopColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(LoopRadius.lg)),
      ),
      builder: (_) => _CommentsSheet(
        post: widget.reel,
        initialCount: _comments,
        onAdded: () => setState(() => _comments += 1),
      ),
    );
  }

  void _share() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.loopColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(LoopRadius.lg)),
      ),
      builder: (sheetContext) {
        final p = sheetContext.loopColors;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: p.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: Icon(Icons.link, color: p.text),
                title: Text('Copy link', style: TextStyle(color: p.text)),
                onTap: () async {
                  await Clipboard.setData(
                    ClipboardData(text: widget.reel.mediaUri),
                  );
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Link copied.')),
                    );
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.person_outline, color: p.text),
                title: Text('Go to profile', style: TextStyle(color: p.text)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  widget.onOpenProfile?.call(widget.reel.author.id);
                },
              ),
              const SizedBox(height: LoopSpace.xs),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final session = context.watch<Session>();
    final reel = widget.reel;
    final liked = session.isLiked(reel.postId);
    final following = session.isFollowing(reel.author.id);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _togglePlay,
      onDoubleTap: _doubleTap,
      onLongPressStart: (_) {
        if (_video != null && _video!.value.isPlaying) {
          _video!.pause();
          setState(() => _paused = true);
        }
      },
      onLongPressEnd: (_) {
        if (_video != null && _paused) {
          _video!.play();
          setState(() => _paused = false);
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          _background(context),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66000000), Color(0x00000000), Color(0xCC000000)],
                stops: [0, 0.35, 1],
              ),
            ),
          ),
          if (_paused && _video != null)
            const Center(
              child: IgnorePointer(
                child: Icon(Icons.play_arrow_rounded,
                    size: 84, color: Colors.white70),
              ),
            ),
          if (_heart)
            Center(
              child: IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.55, end: 1),
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  builder: (_, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: const Icon(Icons.favorite, size: 96, color: Colors.white),
                ),
              ),
            ),
          Positioned(
            top: 0,
            right: 12,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 52),
                child: _RoundButton(
                  tooltip: _muted ? 'Unmute' : 'Mute',
                  icon: _muted ? Icons.volume_off : Icons.volume_up,
                  onTap: _toggleMute,
                ),
              ),
            ),
          ),
          Positioned(
            left: LoopSpace.md,
            right: 84,
            bottom: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '@${reel.author.username}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LoopType.label.copyWith(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      prettyDate(reel.createdAt),
                      style: LoopType.caption.copyWith(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                if (reel.caption.isNotEmpty) ...[
                  const SizedBox(height: LoopSpace.xs),
                  Text(
                    reel.caption,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: LoopType.bodyText.copyWith(
                      color: Colors.white,
                      fontSize: 14.5,
                    ),
                  ),
                ],
                const SizedBox(height: LoopSpace.sm),
                Row(
                  children: [
                    const Icon(Icons.music_note, size: 14, color: Colors.white),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Original audio · ${reel.author.username}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LoopType.caption.copyWith(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            right: 8,
            bottom: 22,
            child: Column(
              children: [
                GestureDetector(
                  onTap: () => widget.onOpenProfile?.call(reel.author.id),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      StoryAvatar(
                        userId: reel.author.id,
                        imageUrl: reel.author.avatar,
                        size: 48,
                        initials: reel.author.username,
                        onFallbackTap: () => widget.onOpenProfile?.call(reel.author.id),
                      ),
                      if (!following)
                        Positioned(
                          right: -4,
                          bottom: -6,
                          child: GestureDetector(
                            onTap: () => session.toggleFollow(reel.author.id),
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: p.coral,
                                shape: BoxShape.circle,
                                border: Border.all(color: p.navy, width: 2),
                              ),
                              alignment: Alignment.center,
                              child: Icon(Icons.add, size: 13, color: p.onCoral),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: LoopSpace.md),
                _ReelAction(
                  glyph: LoopGlyph.like,
                  active: liked,
                  color: liked ? p.coral : Colors.white,
                  label: '${reel.likesCount < 0 ? 0 : reel.likesCount}',
                  onTap: () => session.toggleLike(reel),
                ),
                _ReelAction(
                  glyph: LoopGlyph.comment,
                  label: '$_comments',
                  onTap: _openComments,
                ),
                _ReelAction(
                  glyph: LoopGlyph.save,
                  active: _saved,
                  color: _saved ? p.coral : Colors.white,
                  label: 'Save',
                  onTap: () => setState(() => _saved = !_saved),
                ),
                _ReelAction(
                  glyph: LoopGlyph.share,
                  label: 'Share',
                  onTap: _share,
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _progressBar(context),
          ),
        ],
      ),
    );
  }

  Widget _progressBar(BuildContext context) {
    final video = _video;
    if (video == null) {
      return Container(height: 3, color: Colors.white.withValues(alpha: 0.25));
    }
    return AnimatedBuilder(
      animation: video,
      builder: (context, _) {
        final value = video.value;
        final total = value.duration.inMilliseconds;
        final done = value.position.inMilliseconds;
        final fraction = total <= 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
        return SizedBox(
          height: 3,
          child: LinearProgressIndicator(
            value: fraction,
            backgroundColor: Colors.white.withValues(alpha: 0.3),
            valueColor: const AlwaysStoppedAnimation(Colors.white),
          ),
        );
      },
    );
  }

  Widget _background(BuildContext context) {
    final reel = widget.reel;
    const resolver = CloudinaryMediaResolver();
    final state = widget.playback.stateOf(reel.postId);
    final video = _video;
    final initialized = video != null && video.value.isInitialized;
    final thumbUrl = resolver.resolveThumbnailUrl(reel.mediaUri);

    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF14172B)),
        if (thumbUrl != null && !initialized)
          Image.network(
            thumbUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF14172B)),
          ),
        if (initialized)
          FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: video.value.size.width,
              height: video.value.size.height,
              child: VideoPlayer(video),
            ),
          )
        else if (reel.mediaUri.startsWith('assets/'))
          Image.asset(reel.mediaUri, fit: BoxFit.cover)
        else if (!reel.isVideo)
          Image.network(
            reel.mediaUri,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF14172B)),
          ),
        if (widget.active &&
            (state == VideoPlaybackState.initializing ||
                (initialized && video.value.isBuffering)))
          const Center(
            child: SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
            ),
          ),
        if (state == VideoPlaybackState.error)
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 42, color: Colors.white70),
                const SizedBox(height: 8),
                const Text('Unable to play reel', style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _start,
                  icon: const Icon(Icons.refresh, color: Colors.white),
                  label: const Text('Retry', style: TextStyle(color: Colors.white)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: loopTapTarget,
          height: loopTapTarget,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.28),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 21, color: Colors.white),
        ),
      ),
    );
  }
}

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({
    required this.post,
    required this.initialCount,
    required this.onAdded,
  });

  final Post post;
  final int initialCount;
  final VoidCallback onAdded;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _controller = TextEditingController();
  List<Map<String, dynamic>> _comments = [];
  bool _loading = true;
  late int _count = widget.initialCount;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final session = context.read<Session>();
    try {
      final data = await session.api
          .get('/posts/${widget.post.postId}/comments', {'page': 0});
      final list = (data is Map && data['comments'] is List)
          ? (data['comments'] as List)
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
          : <Map<String, dynamic>>[];
      if (mounted) {
        setState(() {
          _comments = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final session = context.read<Session>();
    final text = _controller.text.trim();
    if (text.isEmpty || session.userId.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _comments.add({
        'commentText': text,
        'userResponse': {
          'username': session.me?.username ?? session.userId,
          'profilePicture': session.me?.avatar ?? '',
        },
      });
      _count += 1;
    });
    _controller.clear();
    widget.onAdded();
    try {
      await session.api.post(
        '/posts/${widget.post.postId}/comments',
        {'userId': session.userId, 'commentText': text},
      );
    } catch (_) {
      // The comment stays on screen; the next load shows the server list.
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  LoopSpace.md, LoopSpace.sm, LoopSpace.md, LoopSpace.sm),
              child: Row(
                children: [
                  Text('Comments', style: LoopType.h3.copyWith(color: p.text)),
                  const Spacer(),
                  Text('$_count',
                      style: LoopType.caption.copyWith(color: p.textMuted)),
                ],
              ),
            ),
            Divider(height: 1, color: p.border),
            Expanded(
              child: _loading
                  ? Center(child: CircularProgressIndicator(color: p.coral))
                  : _comments.isEmpty
                      ? const EmptyState(
                          title: 'No comments yet',
                          body: 'Start the conversation.',
                          icon: Icons.mode_comment_outlined,
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(LoopSpace.sm),
                          itemCount: _comments.length,
                          itemBuilder: (_, index) {
                            final item = _comments[index];
                            final user = item['userResponse'] is Map
                                ? item['userResponse'] as Map
                                : const {};
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  StoryAvatar(
                                    userId: s(user['userId']),
                                    imageUrl: s(user['profilePicture']),
                                    size: 34,
                                    initials: s(user['username']),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: p.surfaceAlt,
                                        borderRadius:
                                            BorderRadius.circular(LoopRadius.sm),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            s(user['username'] ?? item['user']),
                                            style: LoopType.caption.copyWith(
                                              color: p.text,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            s(item['commentText'] ?? item['text']),
                                            style: LoopType.bodyText
                                                .copyWith(color: p.text),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
            Divider(height: 1, color: p.border),
            Padding(
              padding: const EdgeInsets.all(LoopSpace.sm),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      style: LoopType.bodyText.copyWith(color: p.text),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Add a comment…',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: LoopSpace.xs),
                  SizedBox(
                    width: loopTapTarget,
                    height: loopTapTarget,
                    child: IconButton(
                      tooltip: 'Send comment',
                      onPressed: _sending ? null : _send,
                      icon: Icon(Icons.send, color: p.coral, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReelAction extends StatelessWidget {
  const _ReelAction({
    required this.glyph,
    required this.label,
    required this.onTap,
    this.color = Colors.white,
    this.active = false,
  });

  final LoopGlyph glyph;
  final String label;
  final VoidCallback onTap;
  final Color color;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: LoopSpace.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(LoopRadius.pill),
        child: SizedBox(
          width: 64,
          child: Column(
            children: [
              AnimatedScale(
                duration: context.loopMotion,
                scale: active ? 1.12 : 1,
                child: LoopIcon(glyph, size: 27, active: active, color: color),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LoopType.caption.copyWith(
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
