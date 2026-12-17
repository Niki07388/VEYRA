import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../state/session.dart';
import '../core/media/media_url_resolver.dart';
import '../core/media/video_playback_manager.dart';
import '../features/feed/presentation/widgets/double_tap_like_overlay.dart';
import '../features/feed/presentation/widgets/animated_like_button.dart';
import 'common.dart';
import 'story_avatar.dart';

class PostCard extends StatefulWidget {
  const PostCard({
    super.key,
    required this.post,
    this.onOpenProfile,
    this.compact = false,
    this.videoManager,
  });

  final Post post;
  final void Function(String userId)? onOpenProfile;
  final bool compact;
  final VideoPlaybackManager? videoManager;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  int _comments = 0;
  bool _saved = false;
  int _doubleTapTrigger = 0;
  bool _likePending = false;
  VideoPlaybackManager? _ownedVideoManager;

  VideoPlaybackManager get _effectiveVideoManager =>
      widget.videoManager ?? (_ownedVideoManager ??= VideoPlaybackManager());

  @override
  void initState() {
    super.initState();
    _comments = widget.post.commentsCount;
    const resolver = CloudinaryMediaResolver();
    final p = widget.post;
    debugPrint(
      '[MEDIA][POST] POST_ID=${p.postId} MEDIA_TYPE=${p.isVideo ? 'video' : 'image'} '
      'IMAGE_URL_PRESENT=${!p.isVideo && resolver.isValid(p.mediaUri)} '
      'VIDEO_URL_PRESENT=${p.isVideo && resolver.isValid(p.mediaUri)} '
      'THUMBNAIL_URL_PRESENT=${resolver.resolveThumbnailUrl(p.mediaUri) != null} '
      'URL=${resolver.redactForLog(p.mediaUri)}',
    );
  }

  @override
  void dispose() {
    _ownedVideoManager?.disposeAll();
    super.dispose();
  }

  Future<void> _onLikeTap() async {
    if (_likePending) return;
    final session = context.read<Session>();
    if (session.userId.isEmpty) return;
    _likePending = true;
    try {
      await session.toggleLike(widget.post);
    } finally {
      if (mounted) _likePending = false;
    }
  }

  void _onDoubleTapLike() {
    final session = context.read<Session>();
    if (!session.isLiked(widget.post.postId)) {
      _onLikeTap();
    }
    setState(() => _doubleTapTrigger++);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final session = context.watch<Session>();
    final post = widget.post;
    final liked = session.isLiked(post.postId);
    final author = post.author;
    final showMedia = post.mediaUri.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: LoopSpace.md),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(LoopRadius.lg),
        border: Border.all(color: p.border),
        boxShadow: loopShadow(p),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 6, 10),
            child: Row(
              children: [
                StoryAvatar(
                  userId: author.id,
                  imageUrl: author.avatar,
                  size: 40,
                  initials: author.username,
                  onFallbackTap: () => widget.onOpenProfile?.call(author.id),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => widget.onOpenProfile?.call(author.id),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                author.fullName,
                                overflow: TextOverflow.ellipsis,
                                style: LoopType.label.copyWith(
                                  color: p.text,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (post.communityName != null) ...[
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'in ${post.communityName}',
                                  overflow: TextOverflow.ellipsis,
                                  style: LoopType.caption.copyWith(color: p.coral),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          '@${author.username} · ${prettyDate(post.createdAt)}',
                          style: LoopType.caption.copyWith(color: p.textMuted),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: loopTapTarget,
                  height: loopTapTarget,
                  child: IconButton(
                    tooltip: 'More options',
                    onPressed: () {},
                    icon: LoopIcon(LoopGlyph.more, size: 20, color: p.textMuted),
                  ),
                ),
              ],
            ),
          ),
          if (showMedia)
            Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(LoopRadius.md),
                    child: GestureDetector(
                      onDoubleTap: _onDoubleTapLike,
                      child: post.isVideo
                          ? _FeedVideoPlayer(
                              post: post,
                              manager: _effectiveVideoManager,
                            )
                          : _FeedImage(post: post),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: DoubleTapLikeOverlay(trigger: _doubleTapTrigger),
                ),
              ],
            ),
          if (post.caption.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
              child: RichText(
                maxLines: widget.compact ? 4 : 8,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  style: LoopType.bodyText.copyWith(color: p.text),
                  children: [
                    TextSpan(
                      text: '${author.username} ',
                      style: LoopType.bodyText.copyWith(
                        color: p.text,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    TextSpan(text: post.caption),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Row(
              children: [
                InkWell(
                  onTap: _onLikeTap,
                  borderRadius: BorderRadius.circular(LoopRadius.pill),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedLikeButton(liked: liked, onTap: _onLikeTap),
                        const SizedBox(width: 6),
                        Text(
                          '${post.likesCount < 0 ? 0 : post.likesCount}',
                          style: LoopType.caption.copyWith(
                            color: liked ? p.coral : p.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                _Action(
                  glyph: LoopGlyph.comment,
                  label: '$_comments',
                  onTap: () => _openComments(context),
                ),
                _Action(
                  glyph: LoopGlyph.share,
                  label: 'Share',
                  onTap: () => _share(context),
                ),
                const Spacer(),
                _Action(
                  glyph: LoopGlyph.save,
                  active: _saved,
                  color: _saved ? p.coral : p.textMuted,
                  label: '',
                  onTap: () {
                    setState(() => _saved = !_saved);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          _saved ? 'Saved to your pocket.' : 'Removed from your pocket.',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _share(BuildContext context) async {
    final p = context.loopColors;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(LoopRadius.lg)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(LoopSpace.md, LoopSpace.sm, LoopSpace.md, LoopSpace.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: LoopSpace.md),
                decoration: BoxDecoration(
                  color: sheetContext.loopColors.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Text('Share this moment', style: LoopType.h3.copyWith(color: p.text)),
              const SizedBox(height: LoopSpace.sm),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.link, color: p.coral),
                title: Text('Copy link', style: TextStyle(color: p.text)),
                onTap: () => Navigator.pop(sheetContext),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.chat_bubble_outline, color: p.coral),
                title: Text('Send in a message', style: TextStyle(color: p.text)),
                onTap: () => Navigator.pop(sheetContext),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openComments(BuildContext context) async {
    final session = context.read<Session>();
    final post = widget.post;
    List<Map<String, dynamic>> comments = [];
    var loading = true;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.loopColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(LoopRadius.lg)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final p = context.loopColors;
          if (loading) {
            session.api.get('/posts/${post.postId}/comments', {'page': 0}).then((data) {
              final list = (data is Map && data['comments'] is List)
                  ? (data['comments'] as List)
                      .whereType<Map>()
                      .map((item) => Map<String, dynamic>.from(item))
                      .toList()
                  : <Map<String, dynamic>>[];
              if (sheetContext.mounted) {
                setSheetState(() {
                  comments = list;
                  loading = false;
                });
              }
            }).catchError((_) {
              if (sheetContext.mounted) setSheetState(() => loading = false);
            });
          }

          final controller = TextEditingController();
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: SizedBox(
              height: MediaQuery.of(context).size.height * 0.72,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(LoopSpace.md, LoopSpace.sm, LoopSpace.md, LoopSpace.sm),
                    child: Row(
                      children: [
                        Text('Comments', style: LoopType.h3.copyWith(color: p.text)),
                        const Spacer(),
                        Text(
                          '$_comments',
                          style: LoopType.caption.copyWith(color: p.textMuted),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: p.border),
                  Expanded(
                    child: loading
                        ? Center(child: CircularProgressIndicator(color: p.coral))
                        : comments.isEmpty
                            ? const EmptyState(
                                title: 'No comments yet',
                                body: 'Start the conversation.',
                                icon: Icons.mode_comment_outlined,
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.all(LoopSpace.sm),
                                itemCount: comments.length,
                                itemBuilder: (_, index) {
                                  final item = comments[index];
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
                                              horizontal: 12,
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              color: p.surfaceAlt,
                                              borderRadius: BorderRadius.circular(LoopRadius.sm),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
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
                                                  style: LoopType.bodyText.copyWith(color: p.text),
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
                            controller: controller,
                            style: LoopType.bodyText.copyWith(color: p.text),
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
                            onPressed: () async {
                              final text = controller.text.trim();
                              if (text.isEmpty || session.userId.isEmpty) return;
                              controller.clear();
                              final temp = <String, dynamic>{
                                'commentText': text,
                                'userResponse': {
                                  'username': session.me?.username ?? session.userId,
                                  'profilePicture': session.me?.avatar ?? '',
                                },
                              };
                              setSheetState(() {
                                comments.add(temp);
                                _comments += 1;
                              });
                              try {
                                await session.api.post(
                                  '/posts/${post.postId}/comments',
                                  {'userId': session.userId, 'commentText': text},
                                );
                              } catch (_) {}
                            },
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
        },
      ),
    );
  }
}

class _FeedImage extends StatefulWidget {
  const _FeedImage({required this.post});

  final Post post;

  @override
  State<_FeedImage> createState() => _FeedImageState();
}

class _FeedImageState extends State<_FeedImage> {
  static const _resolver = CloudinaryMediaResolver();
  int _retryAttempt = 0;
  double _aspectRatio = 4 / 5;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void initState() {
    super.initState();
    _resolveNaturalRatio();
  }

  @override
  void didUpdateWidget(covariant _FeedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post.mediaUri != widget.post.mediaUri) {
      _aspectRatio = 4 / 5;
      _resolveNaturalRatio();
    }
  }

  @override
  void dispose() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    super.dispose();
  }

  void _resolveNaturalRatio() {
    final url = _resolver.resolveDisplayUrl(widget.post.mediaUri);
    if (url == null || url.startsWith('assets/')) return;
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    final provider = NetworkImage(url);
    final stream = provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) {
        final w = info.image.width.toDouble();
        final h = info.image.height.toDouble();
        if (w > 0 && h > 0 && mounted) {
          final ratio = (w / h).clamp(0.65, 1.91);
          debugPrint(
            '[MEDIA][IMAGE] POST_ID=${widget.post.postId} IMAGE_DECODE_STATUS=ok size=${w.toInt()}x${h.toInt()}',
          );
          if ((ratio - _aspectRatio).abs() > 0.02) {
            setState(() => _aspectRatio = ratio);
          }
        }
      },
      onError: (error, _) {
        debugPrint(
          '[MEDIA][IMAGE] POST_ID=${widget.post.postId} IMAGE_DECODE_STATUS=error error=$error',
        );
      },
    );
    stream.addListener(listener);
    _stream = stream;
    _listener = listener;
  }

  void _retry(String url) {
    PaintingBinding.instance.imageCache.evict(NetworkImage(url));
    setState(() => _retryAttempt++);
    _resolveNaturalRatio();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final url = _resolver.resolveDisplayUrl(widget.post.mediaUri);

    if (url == null) {
      return AspectRatio(
        aspectRatio: _aspectRatio,
        child: Container(
          color: p.surfaceAlt,
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.broken_image_outlined, color: p.textMuted, size: 32),
              const SizedBox(height: 6),
              Text(
                'Invalid media URL',
                style: LoopType.caption.copyWith(color: p.textMuted),
              ),
            ],
          ),
        ),
      );
    }

    if (url.startsWith('assets/')) {
      return AspectRatio(
        aspectRatio: _aspectRatio,
        child: Image.asset(url, fit: BoxFit.cover),
      );
    }

    return AspectRatio(
      aspectRatio: _aspectRatio,
      child: Image.network(
        url,
        key: ValueKey('${widget.post.postId}-img-$_retryAttempt'),
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          final total = progress.expectedTotalBytes;
          final ratio = total != null && total > 0
              ? progress.cumulativeBytesLoaded / total
              : null;
          return Container(
            color: p.surfaceAlt,
            alignment: Alignment.center,
            child: SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                value: ratio,
                strokeWidth: 2.5,
                color: p.coral,
              ),
            ),
          );
        },
        errorBuilder: (context, error, _) {
          debugPrint(
            '[MEDIA][IMAGE] POST_ID=${widget.post.postId} IMAGE_LOAD_ERROR=$error url=${_resolver.redactForLog(url)}',
          );
          return Container(
            color: p.surfaceAlt,
            alignment: Alignment.center,
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.broken_image_outlined, color: p.textMuted, size: 32),
                const SizedBox(height: 8),
                Text(
                  'Could not load image',
                  style: LoopType.caption.copyWith(color: p.textMuted),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => _retry(url),
                  icon: Icon(Icons.refresh, size: 16, color: p.coral),
                  label: Text('Retry', style: TextStyle(color: p.coral)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FeedVideoPlayer extends StatefulWidget {
  const _FeedVideoPlayer({
    required this.post,
    required this.manager,
  });

  final Post post;
  final VideoPlaybackManager manager;

  @override
  State<_FeedVideoPlayer> createState() => _FeedVideoPlayerState();
}

class _FeedVideoPlayerState extends State<_FeedVideoPlayer> {
  static const _resolver = CloudinaryMediaResolver();
  bool _muted = true;
  bool _userPaused = false;

  String get _key => 'feed-${widget.post.postId}';

  @override
  void initState() {
    super.initState();
    widget.manager.addListener(_onManagerChanged);
  }

  @override
  void didUpdateWidget(covariant _FeedVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.manager != widget.manager) {
      oldWidget.manager.removeListener(_onManagerChanged);
      widget.manager.addListener(_onManagerChanged);
    }
  }

  @override
  void dispose() {
    widget.manager.removeListener(_onManagerChanged);
    super.dispose();
  }

  void _onManagerChanged() {
    if (mounted) setState(() {});
  }

  void _togglePlay(String videoUrl) {
    final controller = widget.manager.controllerOf(_key);
    final currentlyPlaying = controller != null && controller.value.isInitialized && controller.value.isPlaying;
    setState(() => _userPaused = currentlyPlaying);
    widget.manager.togglePlayPause(_key, videoUrl, muted: _muted, loop: true);
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    widget.manager.setMuted(_key, _muted);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final videoUrl = _resolver.resolveDisplayUrl(widget.post.mediaUri);
    final thumbUrl = _resolver.resolveThumbnailUrl(widget.post.mediaUri);

    if (videoUrl == null) {
      return AspectRatio(
        aspectRatio: 4 / 5,
        child: Container(
          color: p.surfaceAlt,
          alignment: Alignment.center,
          child: Icon(Icons.videocam_off_outlined, color: p.textMuted, size: 34),
        ),
      );
    }

    final state = widget.manager.stateOf(_key);
    final controller = widget.manager.controllerOf(_key);
    final initialized = controller != null && controller.value.isInitialized;
    final isPlaying = initialized && controller.value.isPlaying;
    final isBuffering = state == VideoPlaybackState.initializing ||
        (initialized && controller.value.isBuffering);
    final isError = state == VideoPlaybackState.error;

    final ratio = initialized && controller.value.aspectRatio > 0
        ? controller.value.aspectRatio.clamp(0.65, 1.91)
        : 4 / 5;

    return GestureDetector(
      onTap: () => _togglePlay(videoUrl),
      child: AspectRatio(
        aspectRatio: ratio,
        child: Container(
          color: p.navy,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (thumbUrl != null && !initialized)
                Image.network(
                  thumbUrl,
                  fit: BoxFit.cover,
                  loadingBuilder: (_, child, progress) => progress == null
                      ? child
                      : Container(
                          color: p.surfaceAlt,
                          alignment: Alignment.center,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: p.coral),
                        ),
                  errorBuilder: (_, __, ___) => Container(color: p.navy),
                ),
              if (initialized)
                FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(
                    width: controller.value.size.width,
                    height: controller.value.size.height,
                    child: VideoPlayer(controller),
                  ),
                ),
              if (isBuffering && !isError)
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      shape: BoxShape.circle,
                    ),
                    child: const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              if (_userPaused && !isPlaying && !isBuffering && !isError)
                Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      size: 34,
                      color: Colors.white,
                    ),
                  ),
                ),
              if (isError)
                Container(
                  color: Colors.black.withValues(alpha: 0.65),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, color: Colors.white70, size: 32),
                      const SizedBox(height: 8),
                      Text(
                        'Video failed to load',
                        style: LoopType.caption.copyWith(color: Colors.white70),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () => widget.manager.setActive(
                          _key,
                          videoUrl,
                          muted: _muted,
                          loop: true,
                        ),
                        icon: const Icon(Icons.refresh, size: 16, color: Colors.white),
                        label: const Text('Retry', style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                ),
              if (initialized)
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: GestureDetector(
                    onTap: _toggleMute,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Action extends StatefulWidget {
  const _Action({
    required this.glyph,
    required this.label,
    required this.onTap,
    this.color,
    this.active = false,
  });

  final LoopGlyph glyph;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  final bool active;

  @override
  State<_Action> createState() => _ActionState();
}

class _ActionState extends State<_Action> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final color = widget.color ?? p.textMuted;
    return InkWell(
      borderRadius: BorderRadius.circular(LoopRadius.pill),
      onTap: widget.onTap,
      onHighlightChanged: (value) => setState(() => _pressed = value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: loopTapTarget, minWidth: loopTapTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                duration: context.loopMotion,
                scale: _pressed ? 0.86 : 1,
                child: LoopIcon(
                  widget.glyph,
                  size: 21,
                  active: widget.active,
                  color: color,
                ),
              ),
              if (widget.label.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(
                  widget.label,
                  style: LoopType.caption.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
