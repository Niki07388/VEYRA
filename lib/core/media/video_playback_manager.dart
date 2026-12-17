import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

import 'video_controller_pool.dart';

enum VideoPlaybackState {
  inactive,
  visible,
  initializing,
  ready,
  playing,
  paused,
  buffering,
  completed,
  error,
  disposed,
}

/// Manages video playback, preloading, and bounded controller retention
/// for both Feed and Instagram-style vertical Reels.
class VideoPlaybackManager extends ChangeNotifier with WidgetsBindingObserver {
  VideoPlaybackManager({VideoControllerPool? pool})
      : _pool = pool ?? VideoControllerPool(maxSize: 4);

  final VideoControllerPool _pool;
  String? _activeKey;
  final Map<String, VideoPlaybackState> _states = {};
  final Map<String, String> _errors = {};
  final Set<String> _initializingKeys = {};
  bool _appActive = true;
  bool _tabActive = true;

  VideoControllerPool get pool => _pool;

  String? get activeKey => _activeKey;

  VideoPlaybackState stateOf(String key) =>
      _states[key] ?? VideoPlaybackState.inactive;

  String? errorOf(String key) => _errors[key];

  VideoPlayerController? controllerOf(String key) => _pool.get(key);

  void attachLifecycle() {
    WidgetsBinding.instance.addObserver(this);
  }

  void detachLifecycle() {
    WidgetsBinding.instance.removeObserver(this);
  }

  void setTabActive(bool active) {
    if (_tabActive == active) return;
    _tabActive = active;
    if (!active) {
      pauseAll();
    } else if (_appActive && _activeKey != null) {
      play(_activeKey!);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _appActive = false;
      pauseAll();
    } else if (state == AppLifecycleState.resumed) {
      _appActive = true;
      final active = _activeKey;
      if (_tabActive && active != null && stateOf(active) == VideoPlaybackState.paused) {
        play(active);
      }
    }
  }

  /// Synchronizes the Reels preloading window around [activeIndex]:
  /// - [activeIndex]: activated & played immediately (auto-plays as soon as ready)
  /// - [activeIndex + 1]: preloaded in background without playing
  /// - [activeIndex - 1]: retained warm in pool
  /// - Outside [activeIndex - 1, activeIndex + 2]: disposed from pool
  Future<void> updateWindow({
    required int activeIndex,
    required List<({String key, String url})> items,
    bool muted = true,
    bool loop = true,
  }) async {
    if (items.isEmpty || activeIndex < 0 || activeIndex >= items.length) return;

    final keepKeys = <String>{};
    for (var i = activeIndex - 1; i <= activeIndex + 2; i++) {
      if (i >= 0 && i < items.length) {
        keepKeys.add(items[i].key);
      }
    }

    // Dispose controllers outside the retention window.
    for (final existingKey in _pool.keys.toList()) {
      if (!keepKeys.contains(existingKey)) {
        await disposeKey(existingKey);
      }
    }

    final current = items[activeIndex];
    // Activate current reel immediately.
    unawaited(setActive(current.key, current.url, muted: muted, loop: loop));

    // Preload N+1 (and N+2 if valid) in background.
    for (var nextIdx = activeIndex + 1; nextIdx <= activeIndex + 2; nextIdx++) {
      if (nextIdx < items.length) {
        final next = items[nextIdx];
        if (next.url.isNotEmpty) {
          unawaited(preload(next.key, next.url, muted: muted, loop: loop));
        }
      }
    }
  }

  /// Preloads a video controller in the background without starting playback.
  Future<void> preload(
    String key,
    String url, {
    bool muted = true,
    bool loop = true,
  }) async {
    if (url.trim().isEmpty) return;
    final existing = _pool.get(key);
    if (existing != null && existing.value.isInitialized) {
      if (_states[key] == VideoPlaybackState.inactive) {
        _states[key] = VideoPlaybackState.ready;
      }
      return;
    }
    if (_initializingKeys.contains(key)) return;

    _initializingKeys.add(key);
    if (_states[key] != VideoPlaybackState.playing) {
      _states[key] = VideoPlaybackState.initializing;
    }
    debugPrint('[MEDIA][REEL] key=$key status=preloading');

    try {
      final controller = await _pool.acquire(key, url);
      if (!_pool.contains(key)) return;

      if (!controller.value.isInitialized) {
        await controller.initialize();
      }
      await controller.setLooping(loop);
      await controller.setVolume(muted ? 0 : 1);

      if (!_pool.contains(key)) return;

      if (_activeKey == key && _appActive && _tabActive) {
        await controller.play();
        _states[key] = VideoPlaybackState.playing;
      } else {
        _states[key] = VideoPlaybackState.ready;
      }
      debugPrint('[MEDIA][REEL] key=$key status=preloaded');
      notifyListeners();
    } catch (e) {
      debugPrint('[MEDIA][REEL] key=$key preload_error=$e');
      _errors[key] = '$e';
      _states[key] = VideoPlaybackState.error;
      await _pool.release(key);
      notifyListeners();
    } finally {
      _initializingKeys.remove(key);
    }
  }

  /// Activate a video. Other active videos are paused.
  Future<void> setActive(
    String key,
    String url, {
    bool muted = true,
    bool loop = true,
  }) async {
    final previous = _activeKey;
    if (previous != null && previous != key) {
      await pause(previous);
    }
    _activeKey = key;
    _errors.remove(key);

    final existing = _pool.get(key);
    if (existing != null && existing.value.isInitialized) {
      await existing.setLooping(loop);
      await existing.setVolume(muted ? 0 : 1);
      if (_appActive && _tabActive) {
        await existing.play();
        _states[key] = VideoPlaybackState.playing;
      } else {
        _states[key] = VideoPlaybackState.paused;
      }
      debugPrint('[MEDIA][VIDEO] key=$key status=instant_play');
      notifyListeners();
      return;
    }

    _states[key] = VideoPlaybackState.initializing;
    notifyListeners();

    if (_initializingKeys.contains(key)) {
      // Preload is already in flight; when it finishes, `_activeKey == key` will auto-play.
      return;
    }

    _initializingKeys.add(key);
    debugPrint('[MEDIA][VIDEO] key=$key status=initializing');

    try {
      final controller = await _pool.acquire(key, url);
      if (_activeKey != key) {
        _states[key] = VideoPlaybackState.ready;
        notifyListeners();
        return;
      }
      if (!_pool.contains(key)) return;

      final sw = Stopwatch()..start();
      if (!controller.value.isInitialized) {
        await controller.initialize();
      }
      sw.stop();
      await controller.setLooping(loop);
      await controller.setVolume(muted ? 0 : 1);

      if (_activeKey != key) {
        _states[key] = VideoPlaybackState.ready;
        notifyListeners();
        return;
      }
      _states[key] = VideoPlaybackState.ready;
      debugPrint(
        '[MEDIA][VIDEO] key=$key status=initialized init_ms=${sw.elapsedMilliseconds} size=${controller.value.size.width.toInt()}x${controller.value.size.height.toInt()}',
      );
      if (_appActive && _tabActive) {
        await controller.play();
        _states[key] = VideoPlaybackState.playing;
        debugPrint('[MEDIA][VIDEO] key=$key status=playing total_ms=${sw.elapsedMilliseconds}');
      } else {
        _states[key] = VideoPlaybackState.paused;
      }
      notifyListeners();
    } catch (e) {
      debugPrint('[MEDIA][VIDEO] key=$key status=error error=$e');
      _errors[key] = '$e';
      _states[key] = VideoPlaybackState.error;
      await _pool.release(key);
      notifyListeners();
    } finally {
      _initializingKeys.remove(key);
    }
  }

  Future<void> togglePlayPause(
    String key,
    String url, {
    bool muted = true,
    bool loop = true,
  }) async {
    final current = stateOf(key);
    final controller = _pool.get(key);
    if (controller == null ||
        !controller.value.isInitialized ||
        current == VideoPlaybackState.error) {
      await setActive(key, url, muted: muted, loop: loop);
      return;
    }
    if (controller.value.isPlaying) {
      await pause(key);
    } else {
      final previous = _activeKey;
      if (previous != null && previous != key) {
        await pause(previous);
      }
      _activeKey = key;
      await play(key);
    }
  }

  Future<void> play(String key) async {
    final c = _pool.get(key);
    if (c == null || !c.value.isInitialized) return;
    try {
      await c.play();
      _states[key] = VideoPlaybackState.playing;
      notifyListeners();
    } catch (e) {
      debugPrint('[MEDIA][VIDEO] key=$key play_error=$e');
    }
  }

  Future<void> pause(String key) async {
    final c = _pool.get(key);
    if (c == null) return;
    try {
      if (c.value.isInitialized && c.value.isPlaying) {
        await c.pause();
      }
      if (_states[key] != VideoPlaybackState.error &&
          _states[key] != VideoPlaybackState.initializing) {
        _states[key] = VideoPlaybackState.paused;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> pauseAll() async {
    for (final key in _pool.keys) {
      await pause(key);
    }
  }

  Future<void> setMuted(String key, bool muted) async {
    final c = _pool.get(key);
    if (c == null) return;
    try {
      await c.setVolume(muted ? 0 : 1);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> deactivate(String key) async {
    await pause(key);
    if (_states[key] != VideoPlaybackState.ready &&
        _states[key] != VideoPlaybackState.initializing) {
      _states[key] = VideoPlaybackState.inactive;
    }
    if (_activeKey == key) _activeKey = null;
    notifyListeners();
  }

  Future<void> disposeKey(String key) async {
    debugPrint('[MEDIA][VIDEO] key=$key status=disposed');
    await _pool.release(key);
    _states.remove(key);
    _errors.remove(key);
    _initializingKeys.remove(key);
    if (_activeKey == key) _activeKey = null;
  }

  Future<void> disposeAll() async {
    detachLifecycle();
    await _pool.disposeAll();
    _states.clear();
    _errors.clear();
    _initializingKeys.clear();
    _activeKey = null;
  }
}
