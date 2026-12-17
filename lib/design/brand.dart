import 'package:flutter/material.dart';

import 'tokens.dart';

/// The Loop mark: two interlocking rings (coral + emerald) with a warm yellow
/// accent dot at the top right.
class LoopMark extends StatelessWidget {
  const LoopMark({super.key, this.size = 40, this.color, this.semanticLabel});

  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      image: semanticLabel != null,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _LoopMarkPainter(color)),
      ),
    );
  }
}

class _LoopMarkPainter extends CustomPainter {
  _LoopMarkPainter(this.monoColor);

  final Color? monoColor;

  static const Color _coral = Color(0xFFFF6B5E);
  static const Color _teal = Color(0xFF2D9D78);
  static const Color _amber = Color(0xFFFFC542);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100;
    canvas.save();
    canvas.scale(s);

    const stroke = 11.0;
    const radius = 23.0;

    final coralPaint = Paint()
      ..color = monoColor ?? _coral
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..isAntiAlias = true;

    final tealPaint = Paint()
      ..color = monoColor ?? _teal
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..isAntiAlias = true;

    final dotPaint = Paint()
      ..color = monoColor ?? _amber
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Top-left coral ring
    canvas.drawCircle(const Offset(36, 40), radius, coralPaint);

    // Bottom-right interlocking teal ring
    canvas.drawCircle(const Offset(60, 62), radius, tealPaint);

    // Top-right warm yellow dot
    canvas.drawCircle(const Offset(78, 22), 7.2, dotPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LoopMarkPainter old) => old.monoColor != monoColor;
}

class LoopWordmark extends StatelessWidget {
  const LoopWordmark({
    super.key,
    this.size = 26,
    this.showMark = true,
    this.color,
  });

  final double size;
  final bool showMark;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? context.loopColors.text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showMark) ...[
          LoopMark(size: size * 1.15),
          SizedBox(width: size * 0.26),
        ],
        Text(
          'loop',
          style: TextStyle(
            fontFamily: LoopType.display,
            fontSize: size,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.02 * size,
            color: ink,
            height: 1,
          ),
        ),
      ],
    );
  }
}
