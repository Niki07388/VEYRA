import 'package:flutter/material.dart';

/// Configures Flutter's built-in image cache.
///
/// Disk caching is handled by the framework's image cache where supported.
class MediaCacheManager {
  static void configure({
    int maxBytes = 100 * 1024 * 1024, // 100 MB
  }) {
    final cache = PaintingBinding.instance.imageCache;
    cache.maximumSizeBytes = maxBytes;
    cache.maximumSize = 2000;
  }

  static void clear() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }
}
