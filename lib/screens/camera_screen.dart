import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'create_post_sheet.dart';

const _bg = Color(0xFF0D1022);
const _coral = Color(0xFFFF6B5E);
const _panel = Color(0x1FFFFFFF);

/// Full screen camera in the "New moment" style. Opens when you swipe left on
/// the home feed. The photo or video goes straight to the create flow.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, this.initialMode = 'photo'});

  final String initialMode;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  final _picker = ImagePicker();
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _camIndex = 0;
  String _mode = 'photo';
  bool _recording = false;
  int _seconds = 0;
  Timer? _timer;
  FlashMode _flash = FlashMode.off;
  bool _starting = false;
  bool _busy = false;
  String? _cameraError;
  Uint8List? _lastShot;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _initCamera();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initCamera() async {
    if (mounted) {
      setState(() {
        _cameraError = null;
        _starting = true;
      });
    }
    try {
      if (_cameras.isEmpty) _cameras = await availableCameras();
      if (_cameras.isEmpty) throw StateError('No camera');
      if (_camIndex >= _cameras.length) _camIndex = 0;
      final old = _controller;
      _controller = null;
      try {
        await old?.dispose();
      } catch (_) {}
      final controller = CameraController(
        _cameras[_camIndex],
        ResolutionPreset.high,
        enableAudio: true,
      );
      await controller.initialize();
      try {
        await controller.setFlashMode(_flash);
      } catch (_) {}
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _starting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _controller = null;
        _starting = false;
        _cameraError =
            'Camera is not available. Use the gallery button to pick a photo or video.';
      });
    }
  }

  Future<void> _switchCamera() async {
    if (_recording || _busy || _starting || _cameras.length < 2) return;
    _camIndex = (_camIndex + 1) % _cameras.length;
    await _initCamera();
  }

  Future<void> _cycleFlash() async {
    final next = switch (_flash) {
      FlashMode.off => FlashMode.auto,
      FlashMode.auto => FlashMode.torch,
      _ => FlashMode.off,
    };
    setState(() => _flash = next);
    final c = _controller;
    if (c != null) {
      try {
        await c.setFlashMode(_flash);
      } catch (_) {}
    }
  }

  void _setMode(String mode) {
    if (_recording || _busy) return;
    setState(() => _mode = mode);
  }

  String _clock() {
    final m = _seconds ~/ 60;
    final s = (_seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _onShutterTap() async {
    if (_busy || _starting) return;
    if (_controller == null) {
      await _openGallery();
      return;
    }
    if (_mode == 'photo') {
      await _takePhoto();
    } else if (_recording) {
      await _stopRecording();
    } else {
      await _startRecording();
    }
  }

  Future<void> _onHoldStart() async {
    if (_mode == 'photo' || _recording || _busy || _starting) return;
    if (_controller == null) return;
    await _startRecording();
  }

  Future<void> _onHoldEnd() async {
    if (_mode != 'photo' && _recording) await _stopRecording();
  }

  Future<void> _takePhoto() async {
    final c = _controller;
    if (c == null || _busy || _starting || _recording) return;
    setState(() => _busy = true);
    try {
      final file = await c.takePicture();
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _lastShot = bytes;
      });
      await _openCompose(file);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _cameraError = 'Could not take the photo. Try again.';
      });
    }
  }

  Future<void> _startRecording() async {
    final c = _controller;
    if (c == null || _recording || _starting || _busy) return;
    setState(() {
      _busy = true;
      _seconds = 0;
    });
    try {
      await c.startVideoRecording();
      if (!mounted) return;
      setState(() {
        _recording = true;
        _busy = false;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() => _seconds++);
        if (_mode == 'moment' && _seconds >= 15) _stopRecording();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _cameraError = 'Could not start recording. Try again.';
      });
    }
  }

  Future<void> _stopRecording() async {
    final c = _controller;
    if (c == null || !_recording) return;
    _timer?.cancel();
    setState(() {
      _recording = false;
      _busy = true;
    });
    try {
      final file = await c.stopVideoRecording();
      if (!mounted) return;
      setState(() => _busy = false);
      await _openCompose(file);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _cameraError = 'Could not save the recording. Try again.';
      });
    }
  }

  Future<void> _openGallery() async {
    if (_busy || _recording) return;
    XFile? picked;
    try {
      picked = await _picker.pickMedia();
    } catch (_) {
      if (mounted) {
        setState(() => _cameraError = 'Could not open your photos. Try again.');
      }
      return;
    }
    if (picked != null) await _openCompose(picked);
  }

  Future<void> _openCompose(XFile? file) async {
    if (!mounted) return;
    final c = _controller;
    if (c != null) {
      try {
        await c.pausePreview();
      } catch (_) {}
    }
          final made = await showCreatePostSheet(
        context,
        initialMedia: file,
        asMoment: _mode == 'moment',
      );
    if (!mounted) return;
    if (made) {
      Navigator.of(context).pop(true);
      return;
    }
    try {
      await c?.resumePreview();
    } catch (_) {}
  }

  Widget _viewfinder(CameraController? c) {
    if (c == null || !c.value.isInitialized) {
      return Stack(
        fit: StackFit.expand,
        children: [
          const _Placeholder(),
          if (_starting)
            const Center(
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white70),
              ),
            ),
        ],
      );
    }
    final size = c.value.previewSize;
    if (size == null) return const _Placeholder();
    return ColoredBox(
      color: Colors.black,
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: size.height,
            height: size.width,
            child: CameraPreview(c),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final top = MediaQuery.of(context).padding.top;
    final bottom = MediaQuery.of(context).padding.bottom;
    final flashIcon = switch (_flash) {
      FlashMode.auto => Icons.flash_auto,
      FlashMode.torch => Icons.flash_on,
      _ => Icons.flash_off,
    };
    final flashLabel = switch (_flash) {
      FlashMode.auto => 'Flash: auto',
      FlashMode.torch => 'Flash: on',
      _ => 'Flash: off',
    };
    final isPhoto = _mode == 'photo';
    final hint = isPhoto
        ? 'Take a photo, then edit, caption and choose who sees it.'
        : 'Record, then edit, caption and choose who sees it.';

    return Scaffold(
      backgroundColor: _bg,
      body: Padding(
        padding: EdgeInsets.only(top: top),
        child: Column(
          children: [
            SizedBox(
              height: 60,
              child: Row(
                children: [
                  const SizedBox(width: 14),
                  _RoundButton(
                    icon: Icons.close,
                    label: 'Close camera',
                    onTap: () => Navigator.of(context).pop(false),
                  ),
                  Expanded(
                    child: Text(
                      _mode == 'moment' ? 'New moment' : 'New post',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _RoundButton(icon: flashIcon, label: flashLabel, onTap: _cycleFlash),
                  const SizedBox(width: 14),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _viewfinder(c),
                      Positioned(
                        left: 12,
                        top: 12,
                        child: _Pill(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _recording ? _coral : Colors.white70,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _recording
                                    ? 'REC  ${_clock()}'
                                    : (_mode == 'photo'
                                        ? 'PHOTO'
                                        : (_mode == 'video' ? 'VIDEO' : 'MOMENT')),
                                style: TextStyle(
                                  color: _recording ? _coral : Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!isPhoto && !_recording)
                        const Positioned(
                          left: 12,
                          bottom: 12,
                          right: 12,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: _Pill(
                              child: Text(
                                'Hold for hands-free · 3 steps to post',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (_cameraError != null)
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 56,
                          child: _Pill(
                            child: Text(
                              _cameraError!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white, fontSize: 12),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ModeTab(
                  label: 'Photo',
                  selected: _mode == 'photo',
                  onTap: () => _setMode('photo'),
                ),
                _ModeTab(
                  label: 'Video',
                  selected: _mode == 'video',
                  onTap: () => _setMode('video'),
                ),
                _ModeTab(
                  label: 'Moment',
                  selected: _mode == 'moment',
                  onTap: () => _setMode('moment'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Open gallery',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _openGallery,
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: const Color(0xFF3A2433),
                          image: _lastShot == null
                              ? null
                              : DecorationImage(image: MemoryImage(_lastShot!), fit: BoxFit.cover),
                        ),
                        child: _lastShot == null
                            ? const Icon(Icons.photo_library_outlined, color: Colors.white70)
                            : null,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        button: true,
                        label: _recording ? 'Stop recording' : 'Take photo or record video',
                        child: GestureDetector(
                          onTap: _onShutterTap,
                          onLongPressStart: (_) => _onHoldStart(),
                          onLongPressEnd: (_) => _onHoldEnd(),
                          onLongPressCancel: _onHoldEnd,
                          child: Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              color: _recording ? Colors.white : _coral,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white24, width: 4),
                            ),
                            child: _recording
                                ? Center(
                                    child: Container(
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        color: _coral,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _recording
                            ? 'TAP TO STOP'
                            : (_busy ? 'PLEASE WAIT' : 'TAP'),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  _RoundButton(
                    icon: Icons.flip_camera_ios_outlined,
                    label: 'Switch camera',
                    onTap: _cameras.length > 1 ? _switchCamera : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, bottom + 12),
              child: Text(
                hint,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(color: _panel, shape: BoxShape.circle),
          child: Icon(icon, color: Colors.white, size: 21),
        ),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 5),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? _coral : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? const Color(0xFF1B0F12) : Colors.white70,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0x66000000),
        borderRadius: BorderRadius.circular(20),
      ),
      child: child,
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A2634), Color(0xFF6E3A3B), Color(0xFF8A4A45)],
        ),
      ),
      child: Center(child: Icon(Icons.camera_alt_outlined, color: Colors.white24, size: 64)),
    );
  }
}
