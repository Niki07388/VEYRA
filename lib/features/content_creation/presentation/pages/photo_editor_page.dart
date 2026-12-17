import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/annotation.dart';
import '../../models/edit_config.dart';
import '../../services/export_service.dart';

class PhotoEditorPage extends StatefulWidget {
  const PhotoEditorPage({super.key, required this.file});

  final File file;

  @override
  State<PhotoEditorPage> createState() => _PhotoEditorPageState();
}

class _PhotoEditorPageState extends State<PhotoEditorPage> {
  final _boundaryKey = GlobalKey();
  EditConfig _config = EditConfig();
  final List<Annotation> _annotations = [];
  bool _exporting = false;
  int _selectedFilter = 0;

  final _filters = const ['original', 'warm', 'cool', 'bw', 'vintage', 'cinematic'];

  ColorFilter _filter() {
    final b = _config.brightness;
    final c = 1 + _config.contrast;
    final s = 1 + _config.saturation;
    return ColorFilter.matrix(<double>[
      s * c, 0, 0, 0, b * 255,
      0, s * c, 0, 0, b * 255,
      0, 0, s * c, 0, b * 255,
      0, 0, 0, 1, 0,
    ]);
  }

  Future<void> _addText() async {
    final controller = TextEditingController(text: 'Text');
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add text'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Add')),
        ],
      ),
    );
    if (text == null || text.isEmpty) return;
    setState(() {
      _annotations.add(Annotation(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        type: AnnotationType.text,
        text: text,
        position: const PointN(0.5, 0.5),
      ));
    });
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    final bytes = await ExportService.capture(_boundaryKey, pixelRatio: 3);
    if (bytes == null) {
      setState(() => _exporting = false);
      return;
    }
    final file = await ExportService.saveBytes(bytes, 'edited_${DateTime.now().millisecondsSinceEpoch}.png');
    if (!mounted) return;
    Navigator.pop(context, file);
  }

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit photo'),
        actions: [
          TextButton(
            onPressed: _exporting ? null : _export,
            child: _exporting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Done'),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: RepaintBoundary(
                key: _boundaryKey,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.rotate(
                      angle: _config.rotation * 3.14159 / 180,
                      child: ColorFiltered(
                        colorFilter: _filter(),
                        child: Image.file(widget.file, fit: BoxFit.contain),
                      ),
                    ),
                    for (final a in _annotations)
                      Positioned(
                        left: MediaQuery.of(context).size.width * a.position.x - 40,
                        top: MediaQuery.of(context).size.height * 0.3 * a.position.y,
                        child: GestureDetector(
                          onPanUpdate: (d) {
                            setState(() {
                              a.position = PointN(
                                (a.position.x + d.delta.dx / MediaQuery.of(context).size.width).clamp(0.0, 1.0),
                                (a.position.y + d.delta.dy / (MediaQuery.of(context).size.height * 0.3)).clamp(0.0, 1.0),
                              );
                            });
                          },
                          child: Text(
                            a.text ?? '',
                            style: TextStyle(color: a.color, fontSize: a.fontSize, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            height: 50,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              itemBuilder: (ctx, i) {
                final name = _filters[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  child: ChoiceChip(
                    label: Text(name),
                    selected: _config.filter == name,
                    onSelected: (_) => setState(() => _config.filter = name),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                _slider('Brightness', _config.brightness, -1, 1, (v) => setState(() => _config.brightness = v)),
                _slider('Contrast', _config.contrast, -1, 1, (v) => setState(() => _config.contrast = v)),
                _slider('Saturation', _config.saturation, -1, 1, (v) => setState(() => _config.saturation = v)),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(icon: const Icon(Icons.rotate_right), onPressed: () => setState(() => _config.rotation += 90)),
              IconButton(icon: const Icon(Icons.flip), onPressed: () => setState(() => _config.flipH = !_config.flipH)),
              IconButton(icon: const Icon(Icons.text_fields), onPressed: _addText),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _slider(String label, double value, double min, double max, ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(width: 90, child: Text(label, style: const TextStyle(fontSize: 12))),
        Expanded(child: Slider(value: value, min: min, max: max, onChanged: onChanged)),
      ],
    );
  }
}
