import 'package:flutter/material.dart';

import '../../api/models.dart';
import 'media_url_resolver.dart';

/// Bounded image and video-thumbnail prefetching helper for feeds.
class MediaPrefetchManager {
  MediaPrefetchManager({this.window = 3});

  final int window;
  final Set<String> _prefetched = {};

  /// Precaches upcoming image URLs and video poster thumbnails ahead of [currentIndex].
  void prefetchFeedWindow(
    BuildContext context,
    List<Post> posts,
    int currentIndex,
  ) {
    const resolver = CloudinaryMediaResolver();
    final start = currentIndex.clamp(0, posts.length);
    final end = (currentIndex + window + 1).clamp(0, posts.length);

    for (var i = start; i < end; i++) {
      final post = posts[i];
      if (post.mediaUri.isEmpty || post.mediaUri.startsWith('assets/')) continue;

      final targetUrl = post.isVideo
          ? resolver.resolveThumbnailUrl(post.mediaUri)
          : resolver.resolveDisplayUrl(post.mediaUri);

      if (targetUrl == null ||
          targetUrl.startsWith('assets/') ||
          _prefetched.contains(targetUrl)) {
        continue;
      }

      _prefetched.add(targetUrl);
      if (_prefetched.length > 120) {
        _prefetched.remove(_prefetched.first);
      }

      try {
        precacheImage(NetworkImage(targetUrl), context);
      } catch (_) {}
    }
  }
}
