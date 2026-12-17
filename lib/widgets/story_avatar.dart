import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../api/models.dart';
import '../core/media/media_url_resolver.dart';
import '../design/tokens.dart';
import '../state/session.dart';
import 'common.dart';

/// Reusable profile avatar with a dynamic Instagram-style Story indicator.
///
/// - Unseen active story: vibrant gradient ring + small gap
/// - Viewed active story: muted grey ring + small gap
/// - No active / expired story: plain circular avatar (no ring)
/// - Fixed [size] x [size] footprint so Story state changes never shift layout.
class StoryAvatar extends StatelessWidget {
  const StoryAvatar({
    super.key,
    required this.imageUrl,
    this.userId = '',
    this.initials = '?',
    this.size = 40,
    this.hasActiveStory,
    this.hasUnseenStory,
    this.onTap,
    this.onFallbackTap,
  });

  final String imageUrl;
  final String userId;
  final String initials;
  final double size;
  final bool? hasActiveStory;
  final bool? hasUnseenStory;
  final VoidCallback? onTap;
  final VoidCallback? onFallbackTap;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final session = context.watch<Session>();

    final active = hasActiveStory ??
        (userId.isNotEmpty && session.hasActiveStory(userId));
    final unseen = active &&
        (hasUnseenStory ??
            (userId.isNotEmpty ? session.hasUnseenStory(userId) : true));

    final ringWidth = size >= 72 ? 3.0 : 2.2;
    final gapWidth = size >= 72 ? 2.5 : 1.8;
    final innerSize = active
        ? (size - 2 * (ringWidth + gapWidth)).clamp(16.0, size)
        : size;

    final resolvedUrl =
        const CloudinaryMediaResolver().resolveDisplayUrl(imageUrl, maxWidth: 400) ??
            imageUrl;

    Widget avatar = LoopAvatar(
      url: resolvedUrl,
      size: innerSize,
      initials: initials,
      ring: false,
    );

    if (active) {
      avatar = Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(ringWidth),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: unseen
              ? LinearGradient(
                  colors: [
                    p.coral,
                    const Color(0xFFFF9A62),
                    const Color(0xFFE04882),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: unseen ? null : p.textMuted.withValues(alpha: 0.45),
        ),
        child: Container(
          padding: EdgeInsets.all(gapWidth),
          decoration: BoxDecoration(color: p.bg, shape: BoxShape.circle),
          child: avatar,
        ),
      );
    } else {
      avatar = SizedBox(width: size, height: size, child: avatar);
    }

    VoidCallback? effectiveTap;
    if (active) {
      effectiveTap = onTap ??
          (userId.isNotEmpty
              ? () {
                  final stories = session.activeStoriesFor(userId);
                  if (stories.isNotEmpty) {
                    showStoryViewer(context, stories);
                  }
                }
              : null);
    } else {
      effectiveTap = onFallbackTap;
    }

    if (effectiveTap == null) return avatar;
    return GestureDetector(
      onTap: effectiveTap,
      behavior: HitTestBehavior.opaque,
      child: avatar,
    );
  }
}

Future<void> showStoryViewer(BuildContext context, List<Story> stories) async {
  if (stories.isEmpty) return;
  final session = context.read<Session>();
  for (final s in stories) {
    session.markStoryViewed(s.id);
  }
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black,
    builder: (_) => StoryViewerDialog(stories: stories),
  );
}

class StoryViewerDialog extends StatefulWidget {
  const StoryViewerDialog({super.key, required this.stories});

  final List<Story> stories;

  @override
  State<StoryViewerDialog> createState() => _StoryViewerDialogState();
}

class _StoryViewerDialogState extends State<StoryViewerDialog> {
  int _index = 0;
  VideoPlayerController? _video;
  bool _videoReady = false;
  bool _videoFailed = false;

  Story get _story => widget.stories[_index];

  @override
  void initState() {
    super.initState();
    _initCurrentMedia();
  }

  Future<void> _initCurrentMedia() async {
    await _video?.dispose();
    _video = null;
    _videoReady = false;
    _videoFailed = false;

    final resolver = const CloudinaryMediaResolver();
    final url = resolver.resolveDisplayUrl(_story.mediaUri);
    if (url != null && resolver.isVideo(url)) {
      final controller = VideoPlayerController.networkUrl(Uri.parse(url));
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
          await controller.dispose();
        }
      } catch (_) {
        await controller.dispose();
        if (mounted) setState(() => _videoFailed = true);
      }
    } else if (mounted) {
      setState(() {});
    }
  }

  void _next() {
    if (_index + 1 < widget.stories.length) {
      setState(() => _index++);
      _initCurrentMedia();
    } else {
      Navigator.pop(context);
    }
  }

  void _prev() {
    if (_index > 0) {
      setState(() => _index--);
      _initCurrentMedia();
    }
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const resolver = CloudinaryMediaResolver();
    final url = resolver.resolveDisplayUrl(_story.mediaUri);
    final thumbUrl = resolver.resolveThumbnailUrl(_story.mediaUri);
    final isVideo = url != null && resolver.isVideo(url);

    Widget media;
    if (url == null) {
      media = const Center(child: Icon(Icons.image, color: Colors.white54, size: 40));
    } else if (isVideo) {
      if (_videoFailed) {
        media = Stack(
          fit: StackFit.expand,
          children: [
            if (thumbUrl != null)
              Image.network(
                thumbUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            Container(
              color: Colors.black54,
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.videocam_off, color: Colors.white70, size: 40),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _initCurrentMedia,
                    icon: const Icon(Icons.refresh, color: Colors.white),
                    label: const Text('Retry', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ),
          ],
        );
      } else if (_videoReady && _video != null) {
        media = Center(
          child: AspectRatio(
            aspectRatio: _video!.value.aspectRatio == 0 ? 9 / 16 : _video!.value.aspectRatio,
            child: VideoPlayer(_video!),
          ),
        );
      } else {
        media = Stack(
          fit: StackFit.expand,
          children: [
            if (thumbUrl != null)
              Image.network(
                thumbUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            const Center(child: CircularProgressIndicator(color: Colors.white70)),
          ],
        );
      }
    } else if (url.startsWith('assets/')) {
      media = Image.asset(url, fit: BoxFit.contain);
    } else {
      media = Image.network(
        url,
        fit: BoxFit.contain,
        loadingBuilder: (_, child, progress) {
          if (progress == null) return child;
          return const Center(child: CircularProgressIndicator(color: Colors.white70));
        },
        errorBuilder: (_, __, ___) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.broken_image, color: Colors.white54, size: 40),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => setState(() {}),
                icon: const Icon(Icons.refresh, color: Colors.white),
                label: const Text('Retry', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      );
    }

    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: GestureDetector(
        onTapUp: (details) {
          final w = MediaQuery.of(context).size.width;
          if (details.localPosition.dx < w * 0.3) {
            _prev();
          } else {
            _next();
          }
        },
        child: Stack(
          children: [
            Positioned.fill(child: media),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(LoopSpace.md),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.stories.length > 1)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            for (var i = 0; i < widget.stories.length; i++)
                              Expanded(
                                child: Container(
                                  height: 2.5,
                                  margin: const EdgeInsets.symmetric(horizontal: 2),
                                  decoration: BoxDecoration(
                                    color: i <= _index ? Colors.white : Colors.white30,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        LoopAvatar(
                          url: _story.avatar,
                          size: 34,
                          ring: false,
                          initials: _story.username,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _story.username,
                          style: LoopType.label.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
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
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
