import 'package:flutter/material.dart';
import 'dart:ui';

/// Normalized coordinates (0..1) so tags survive resize.
class PointN {
  const PointN(this.x, this.y);
  final double x;
  final double y;
}

enum AnnotationType { text, sticker, drawing }

class Annotation {
  Annotation({
    required this.id,
    required this.type,
    this.text,
    this.sticker,
    this.color = Colors.white,
    this.fontSize = 24,
    this.rotation = 0,
    this.scale = 1,
    this.position = const PointN(0.5, 0.5),
    this.points = const [],
    this.strokeWidth = 4,
  });

  final String id;
  final AnnotationType type;
  String? text;
  String? sticker;
  Color color;
  double fontSize;
  double rotation;
  double scale;
  PointN position;
  List<PointN> points;
  double strokeWidth;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'text': text,
        'sticker': sticker,
        'color': color.toARGB32(),
        'fontSize': fontSize,
        'rotation': rotation,
        'scale': scale,
        'position': {'x': position.x, 'y': position.y},
        'points': points.map((p) => {'x': p.x, 'y': p.y}).toList(),
        'strokeWidth': strokeWidth,
      };

  factory Annotation.fromJson(Map<String, dynamic> json) {
    final pos = json['position'] as Map? ?? const {};
    final pts = (json['points'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => PointN((m['x'] as num).toDouble(), (m['y'] as num).toDouble()))
        .toList();
    return Annotation(
      id: json['id'] as String,
      type: AnnotationType.values.firstWhere((e) => e.name == json['type'], orElse: () => AnnotationType.text),
      text: json['text'] as String?,
      sticker: json['sticker'] as String?,
      color: Color(json['color'] as int? ?? 0xFFFFFFFF),
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 24,
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
      scale: (json['scale'] as num?)?.toDouble() ?? 1,
      position: PointN((pos['x'] as num?)?.toDouble() ?? 0.5, (pos['y'] as num?)?.toDouble() ?? 0.5),
      points: pts,
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 4,
    );
  }
}
