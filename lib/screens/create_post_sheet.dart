import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import '../features/content_creation/presentation/pages/photo_editor_page.dart';
import '../features/content_creation/services/publish_service.dart';
import 'package:provider/provider.dart';

import '../design/tokens.dart';
import '../state/session.dart';

/// Same upload as the website: the picked file goes to Cloudinary with the
/// `instagram_uploads` preset, then the returned link is saved on the post.
const _cloudName = 'n9ewqxip';
const _uploadPreset = 'instagram_uploads';
const _audiences = ['Friends', 'Close friends', 'Only me'];

Future<bool> showCreatePostSheet(BuildContext context, {String? communityId, XFile? initialMedia, bool asMoment = false}) async {
  final made = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _CreatePostFlow(communityId: communityId, initialMedia: initialMedia, asMoment: asMoment),
    ),
  );
  return made ?? false;
}

class _CreatePostFlow extends StatefulWidget {
  const _CreatePostFlow({this.communityId, this.initialMedia, this.asMoment = false});

  final String? communityId;
  final XFile? initialMedia;
  final bool asMoment;

  @override
  State<_CreatePostFlow> createState() => _CreatePostFlowState();
}

class _CreatePostFlowState extends State<_CreatePostFlow> {
  final _picker = ImagePicker();
  final _link = TextEditingController();
  final _caption = TextEditingController();

  Uint8List? _bytes;
  File? _pendingFile;
  bool _isVideo = false;
  bool _showLink = false;
  bool _uploading = false;
  bool _busy = false;
  String? _mediaUrl;
  String? _error;
  int _step = 0;
  String _audience = 'Friends';

  bool get _asMoment => widget.asMoment;

  @override
  void initState() {
    super.initState();
    final media = widget.initialMedia;
    if (media != null) _usePicked(media);
  }

  @override
  void dispose() {
    _link.dispose();
    _caption.dispose();
    super.dispose();
  }

  bool get _mediaReady => (_mediaUrl ?? '').isNotEmpty || _bytes != null;

  Future<void> _pick() async {
    setState(() => _error = null);
    final XFile? picked;
    try {
      picked = await _picker.pickMedia();
    } catch (_) {
      setState(() => _error = 'Could not open your photos. Try again.');
      return;
    }
    if (picked == null) return;
    await _usePicked(picked);
  }

  Future<void> _usePicked(XFile picked) async {
    final path = picked.path.toLowerCase();
    final name = picked.name.isEmpty ? 'upload' : picked.name;
    final video = (picked.mimeType ?? '').startsWith('video/') ||
        path.endsWith('.mp4') ||
        path.endsWith('.mov') ||
        path.endsWith('.webm');
    File file = File(picked.path);
    // Edit images locally before any upload.
    if (!video && !kIsWeb) {
      if (!mounted) return;
      final edited = await Navigator.of(context).push<File>(
        MaterialPageRoute(builder: (_) => PhotoEditorPage(file: file)),
      );
      if (edited != null) file = edited;
    }
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _pendingFile = file;
      _bytes = bytes;
      _isVideo = video;
      _mediaUrl = null;
      _showLink = false;
      _error = null;
    });
  }



  static bool _videoName(String name) {
    final lower = name.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.webm') ||
        lower.endsWith('.m4v');
  }

  Future<void> _upload(Uint8List bytes, String name) async {
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/auto/upload'),
      );
      request.fields['upload_preset'] = _uploadPreset;
      request.files.add(http.MultipartFile.fromBytes('file', bytes, filename: name));
      final streamed = await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode >= 400) {
        throw Exception('Upload failed (${response.statusCode}).');
      }
      final data = jsonDecode(response.body);
      final url = (data is Map ? (data['secure_url'] ?? data['url']) : null);
      if (url is! String || url.isEmpty) {
        throw Exception('The upload returned no link.');
      }
      if (!mounted) return;
      setState(() {
        _mediaUrl = url;
        _uploading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _error = 'Upload failed. Check your internet and try again.';
      });
    }
  }

  void _useLink() {
    final url = _link.text.trim();
    final uri = Uri.tryParse(url);
    final valid = uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    if (!valid) {
      setState(() => _error = 'Paste a link that starts with http:// or https://');
      return;
    }
    setState(() {
      _bytes = null;
      _mediaUrl = url;
      _isVideo = _videoName(url);
      _error = null;
    });
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (_uploading) {
      setState(() => _error = 'Wait for the upload to finish.');
      return;
    }
    if (!_mediaReady) {
      setState(() => _error = 'Choose a photo or video first.');
      return;
    }
    setState(() {
      _step = 1;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final session = context.read<Session>();
    if (session.userId.isEmpty) return;
    if (!_mediaReady) {
      setState(() => _error = 'Choose a photo or video first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Upload final media only at publish time.
      if ((_mediaUrl ?? '').isEmpty && _pendingFile != null) {
        final uploaded = await PublishService.uploadFile(_pendingFile!);
        _mediaUrl = uploaded;
      }
      if ((_mediaUrl ?? '').isEmpty) {
        setState(() => _error = 'Choose a photo or video first.');
        setState(() => _busy = false);
        return;
      }
      if (_asMoment) {
        await session.api.post('/stories', {
          'userId': session.userId,
          'mediaUri': _mediaUrl,
        });
      } else {
        await session.api.post('/posts', {
          'userId': session.userId,
          'caption': _caption.text.trim(),
          'mediaUri': _mediaUrl,
          if (widget.communityId != null) 'communityId': widget.communityId,
        });
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$error';
        });
      }
    }
  }

  Future<void> _chooseAudience() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final p = sheetContext.loopColors;
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: LoopSpace.md),
                Text('Who can see this?', style: LoopType.h3.copyWith(color: p.text)),
                const SizedBox(height: LoopSpace.xxs),
                Text('Choose one.', style: LoopType.caption.copyWith(color: p.textMuted)),
                const SizedBox(height: LoopSpace.sm),
                for (final option in _audiences)
                  _AudienceTile(
                    label: option,
                    selected: _audience == option,
                    onTap: () => Navigator.pop(sheetContext, option),
                  ),
                const SizedBox(height: LoopSpace.sm),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: _busy ? null : () => Navigator.pop(sheetContext, 'post'),
                    child: Text(_busy ? 'Posting…' : 'Post to Loop'),
                  ),
                ),
                const SizedBox(height: LoopSpace.xs),
                TextButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || result == null) return;
    if (result == 'post') {
      await _submit();
    } else {
      setState(() => _audience = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              title: _asMoment ? 'New moment' : (_step == 0 ? 'New post · 1 of 3' : 'New post · 2 of 3'),
              onClose: () => Navigator.of(context).pop(false),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: _step == 0 ? _pickStep(p) : _captionStep(p),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(_error!, style: LoopType.caption.copyWith(color: p.danger)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: (_busy || _uploading || !_mediaReady)
                      ? null
                      : (_step == 0
                          ? (_asMoment ? _submit : _next)
                          : (_asMoment ? _submit : _chooseAudience)),
                  child: Text(_step == 0
                      ? (_asMoment ? 'Share to your story' : 'Next')
                      : (_asMoment ? 'Share to your story' : 'Next: choose audience')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pickStep(LoopPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_asMoment ? 'New moment' : 'New post', style: LoopType.h2.copyWith(color: p.text)),
        const SizedBox(height: LoopSpace.xxs),
        Text(
          'Choose a photo or video from your gallery. It uploads, then you write a caption.',
          style: LoopType.bodyText.copyWith(color: p.textMuted),
        ),
        const SizedBox(height: LoopSpace.md),
        _Preview(
          bytes: _bytes,
          url: _mediaUrl,
          isVideo: _isVideo,
          uploading: _uploading,
          onTap: _pick,
        ),
        const SizedBox(height: LoopSpace.md),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton.icon(
            onPressed: _uploading ? null : _pick,
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(_mediaReady ? 'Choose another' : 'Choose from gallery'),
          ),
        ),
        const SizedBox(height: LoopSpace.sm),
        if (!_showLink)
          TextButton(
            onPressed: () => setState(() => _showLink = true),
            child: const Text('Or paste a link instead'),
          )
        else ...[
          TextField(
            controller: _link,
            keyboardType: TextInputType.url,
            autocorrect: false,
            style: LoopType.bodyText.copyWith(color: p.text),
            onChanged: (_) => setState(() => _error = null),
            decoration: const InputDecoration(
              hintText: 'https://…/photo.jpg or …/clip.mp4',
            ),
          ),
          const SizedBox(height: LoopSpace.xs),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: _useLink, child: const Text('Use this link')),
          ),
        ],
      ],
    );
  }

  Widget _captionStep(LoopPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 220,
          child: _Preview(
            bytes: _bytes,
            url: _mediaUrl,
            isVideo: _isVideo,
            uploading: false,
            onTap: null,
          ),
        ),
        const SizedBox(height: LoopSpace.md),
        Text(
          'CAPTION',
          style: LoopType.caption.copyWith(
            color: p.textMuted,
            letterSpacing: 1,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: LoopSpace.xs),
        TextField(
          controller: _caption,
          minLines: 3,
          maxLines: 5,
          maxLength: 2200,
          style: LoopType.bodyText.copyWith(color: p.text),
          decoration: const InputDecoration(hintText: 'Write a caption…'),
        ),
        const SizedBox(height: LoopSpace.xs),
        InkWell(
          onTap: _busy ? null : _chooseAudience,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              border: Border.all(color: p.border),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(Icons.people_outline, size: 20, color: p.textMuted),
                const SizedBox(width: LoopSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'WHO CAN SEE THIS',
                        style: LoopType.caption.copyWith(
                          color: p.textMuted,
                          letterSpacing: 0.6,
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        _audience,
                        style: LoopType.label.copyWith(
                          color: p.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, size: 18, color: p.textMuted),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.onClose});

  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          SizedBox(
            width: loopTapTarget,
            height: loopTapTarget,
            child: IconButton(
              tooltip: 'Close',
              onPressed: onClose,
              icon: Icon(Icons.close, color: p.text),
            ),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: LoopType.label.copyWith(color: p.text, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: loopTapTarget),
        ],
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.bytes,
    required this.url,
    required this.isVideo,
    required this.uploading,
    required this.onTap,
  });

  final Uint8List? bytes;
  final String? url;
  final bool isVideo;
  final bool uploading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    Widget content;
    if (uploading) {
      content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: LoopSpace.sm),
          Text('Uploading…', style: LoopType.label.copyWith(color: p.textMuted)),
        ],
      );
    } else if (isVideo && (bytes != null || url != null)) {
      content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.play_circle_outline, size: 52, color: p.text),
          const SizedBox(height: LoopSpace.xs),
          Text('Video is ready', style: LoopType.label.copyWith(color: p.textMuted)),
        ],
      );
    } else if (bytes != null) {
      content = Image.memory(bytes!, fit: BoxFit.cover);
    } else if ((url ?? '').isNotEmpty) {
      content = Image.network(
        url!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Center(
          child: Text(
            'This link did not load.',
            style: LoopType.caption.copyWith(color: p.textMuted),
          ),
        ),
      );
    } else {
      content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_photo_alternate_outlined, size: 40, color: p.textMuted),
          const SizedBox(height: LoopSpace.xs),
          Text(
            'Tap to choose a photo or video',
            style: LoopType.label.copyWith(color: p.textMuted),
          ),
        ],
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: GestureDetector(
        onTap: uploading ? null : onTap,
        child: Container(
          height: 280,
          width: double.infinity,
          color: p.surfaceAlt,
          child: content,
        ),
      ),
    );
  }
}

class _AudienceTile extends StatelessWidget {
  const _AudienceTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? p.coralSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: selected ? p.coral : Colors.transparent,
                shape: BoxShape.circle,
                border: selected ? null : Border.all(color: p.border, width: 1.5),
              ),
              alignment: Alignment.center,
              child: selected ? Icon(Icons.check, size: 14, color: p.onCoral) : null,
            ),
            const SizedBox(width: LoopSpace.sm),
            Text(
              label,
              style: LoopType.label.copyWith(
                color: p.text,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
