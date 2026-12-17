import 'package:video_player/video_player.dart';

/// A bounded pool of [VideoPlayerController] instances.
class VideoControllerPool {
  VideoControllerPool({this.maxSize = 3});

  final int maxSize;
  final Map<String, VideoPlayerController> _controllers = {};
  final Map<String, int> _generation = {};

  int generationOf(String key) => _generation[key] ?? 0;

  VideoPlayerController? get(String key) => _controllers[key];

  bool contains(String key) => _controllers.containsKey(key);

  Iterable<String> get keys => _controllers.keys.toList(growable: false);

  /// Returns an existing or newly created controller for [key].
  /// Evicts the least recently used controller when the pool is full.
  Future<VideoPlayerController> acquire(String key, String url) async {
    final existing = _controllers[key];
    if (existing != null) {
      _touch(key);
      return existing;
    }

    // Evict if needed.
    if (_controllers.length >= maxSize) {
      final evictKey = _controllers.keys.first;
      final evicted = _controllers.remove(evictKey);
      _generation.remove(evictKey);
      await evicted?.dispose();
    }

    final controller = VideoPlayerController.networkUrl(Uri.parse(url));
    _controllers[key] = controller;
    _generation[key] = (_generation[key] ?? 0) + 1;
    _touch(key);
    return controller;
  }

  void _touch(String key) {
    // Move to end (most recently used).
    final controller = _controllers.remove(key);
    if (controller != null) _controllers[key] = controller;
  }

  Future<void> release(String key) async {
    final controller = _controllers.remove(key);
    _generation.remove(key);
    await controller?.dispose();
  }

  Future<void> disposeAll() async {
    for (final c in _controllers.values) {
      await c.dispose();
    }
    _controllers.clear();
    _generation.clear();
  }
}
