import 'package:flutter/material.dart';

import 'tokens.dart';

/// The one icon set for Loop. Every glyph is drawn on a 24px grid with 2px
/// rounded strokes. Inactive is outline, active is filled.
enum LoopGlyph {
  home,
  explore,
  create,
  chat,
  notifications,
  profile,
  like,
  comment,
  share,
  save,
  moments,
  reels,
  more,
}

class LoopIcon extends StatelessWidget {
  const LoopIcon(
    this.glyph, {
    super.key,
    this.active = false,
    this.size = loopIconSize,
    this.color,
    this.semanticLabel,
  });

  final LoopGlyph glyph;
  final bool active;
  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final resolved = color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface;
    return Semantics(
      label: semanticLabel,
      image: semanticLabel != null,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _LoopIconPainter(
            glyph: glyph,
            active: active,
            color: resolved,
          ),
        ),
      ),
    );
  }
}

class _LoopIconPainter extends CustomPainter {
  _LoopIconPainter({
    required this.glyph,
    required this.active,
    required this.color,
  });

  final LoopGlyph glyph;
  final bool active;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24;
    canvas.save();
    canvas.scale(scale);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final clear = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..blendMode = BlendMode.clear;

    switch (glyph) {
      case LoopGlyph.home:
        _campfire(canvas, stroke, fill);
        break;
      case LoopGlyph.explore:
        _compass(canvas, stroke, fill);
        break;
      case LoopGlyph.create:
        _spark(canvas, stroke, fill);
        break;
      case LoopGlyph.chat:
        _chat(canvas, stroke, fill, clear);
        break;
      case LoopGlyph.notifications:
        _ripple(canvas, stroke, fill);
        break;
      case LoopGlyph.profile:
        _hexAvatar(canvas, stroke, fill);
        break;
      case LoopGlyph.like:
        _flame(canvas, stroke, fill);
        break;
      case LoopGlyph.comment:
        _quote(canvas, stroke, fill, clear);
        break;
      case LoopGlyph.share:
        _kite(canvas, stroke, fill);
        break;
      case LoopGlyph.save:
        _pocket(canvas, stroke, fill);
        break;
      case LoopGlyph.moments:
        _cards(canvas, stroke, fill);
        break;
      case LoopGlyph.reels:
        _reel(canvas, stroke, fill);
        break;
      case LoopGlyph.more:
        for (final y in const [5.6, 12.0, 18.4]) {
          canvas.drawCircle(Offset(12, y), 1.9, fill);
        }
        break;
    }
    canvas.restore();
  }

  // Campfire: crossed logs under a small flame.
  void _campfire(Canvas canvas, Paint stroke, Paint fill) {
    final logs = Path()
      ..moveTo(5.5, 18.8)
      ..lineTo(10.2, 15.6)
      ..moveTo(18.5, 18.8)
      ..lineTo(13.8, 15.6);
    canvas.drawPath(logs, stroke);

    final flame = Path()
      ..moveTo(12, 3.2)
      ..cubicTo(14.2, 6.6, 17.4, 8.6, 17.4, 12.1)
      ..cubicTo(17.4, 15.4, 15.0, 16.8, 12, 16.8)
      ..cubicTo(9.0, 16.8, 6.6, 15.4, 6.6, 12.1)
      ..cubicTo(6.6, 9.4, 8.4, 7.6, 10.0, 5.8)
      ..cubicTo(10.0, 8.4, 10.6, 9.6, 11.4, 10.2)
      ..cubicTo(11.6, 7.4, 11.8, 5.2, 12, 3.2)
      ..close();
    if (active) {
      canvas.drawPath(flame, fill);
    } else {
      canvas.drawPath(flame, stroke);
    }
  }

  // Compass: ring plus a four-sided needle.
  void _compass(Canvas canvas, Paint stroke, Paint fill) {
    final ring = Rect.fromCircle(center: const Offset(12, 12), radius: 9);
    canvas.drawCircle(const Offset(12, 12), 9, stroke);
    final needle = Path()
      ..moveTo(12, 6.4)
      ..lineTo(15.2, 12)
      ..lineTo(12, 17.6)
      ..lineTo(8.8, 12)
      ..close();
    if (active) {
      canvas.drawPath(needle, fill);
    } else {
      canvas.drawPath(needle, stroke);
    }
    canvas.drawCircle(const Offset(12, 12), 1.2, fill);
    canvas.drawArc(ring, 0, 6.28, false, Paint()..color = Colors.transparent);
  }

  // Create: a four-point spark.
  void _spark(Canvas canvas, Paint stroke, Paint fill) {
    final spark = Path()
      ..moveTo(12, 2.4)
      ..cubicTo(12.9, 7.9, 16.1, 11.1, 21.6, 12)
      ..cubicTo(16.1, 12.9, 12.9, 16.1, 12, 21.6)
      ..cubicTo(11.1, 16.1, 7.9, 12.9, 2.4, 12)
      ..cubicTo(7.9, 11.1, 11.1, 7.9, 12, 2.4)
      ..close();
    if (active) {
      canvas.drawPath(spark, fill);
    } else {
      canvas.drawPath(spark, stroke);
    }
  }

  // Chat: two overlapping speech bubbles.
  void _chat(Canvas canvas, Paint stroke, Paint fill, Paint clear) {
    final back = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3.2, 4.2, 12.4, 10.4),
      const Radius.circular(4.6),
    );
    final front = RRect.fromRectAndRadius(
      const Rect.fromLTWH(9.2, 9.4, 11.6, 10.4),
      const Radius.circular(4.6),
    );
    final frontPath = Path()..addRRect(front);
    if (active) {
      canvas.saveLayer(const Rect.fromLTWH(0, 0, 24, 24), Paint());
      canvas.drawRRect(back, fill);
      canvas.drawPath(frontPath, clear);
      canvas.drawRRect(front, fill);
      canvas.restore();
    } else {
      canvas.drawRRect(back, stroke);
      canvas.drawRRect(front, stroke);
    }
  }

  // Notifications: a wave ripple.
  void _ripple(Canvas canvas, Paint stroke, Paint fill) {
    canvas.drawCircle(const Offset(6.4, 12), 1.7, fill);
    for (final radius in const [4.6, 8.2, 11.8]) {
      final rect = Rect.fromCircle(center: const Offset(6.4, 12), radius: radius);
      canvas.drawArc(rect, -0.82, 1.64, false, stroke);
    }
  }

  // Profile: a rounded hexagon frame with a head and shoulders.
  void _hexAvatar(Canvas canvas, Paint stroke, Paint fill) {
    final hex = Path()
      ..moveTo(8.1, 3.4)
      ..lineTo(15.9, 3.4)
      ..quadraticBezierTo(18.4, 4.4, 19.4, 6.4)
      ..lineTo(21.0, 10.4)
      ..quadraticBezierTo(21.8, 12.0, 21.0, 13.6)
      ..lineTo(19.4, 17.6)
      ..quadraticBezierTo(18.4, 19.6, 15.9, 20.6)
      ..lineTo(8.1, 20.6)
      ..quadraticBezierTo(5.6, 19.6, 4.6, 17.6)
      ..lineTo(3.0, 13.6)
      ..quadraticBezierTo(2.2, 12.0, 3.0, 10.4)
      ..lineTo(4.6, 6.4)
      ..quadraticBezierTo(5.6, 4.4, 8.1, 3.4)
      ..close();
    if (active) {
      canvas.drawPath(hex, fill);
      canvas.drawCircle(const Offset(12, 9.8), 2.4, Paint()..color = Colors.white);
      final body = Path()
        ..moveTo(7.8, 17.6)
        ..cubicTo(8.4, 14.6, 10.0, 13.4, 12, 13.4)
        ..cubicTo(14.0, 13.4, 15.6, 14.6, 16.2, 17.6);
      canvas.drawPath(
        body,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    } else {
      canvas.drawPath(hex, stroke);
      canvas.drawCircle(const Offset(12, 10), 2.3, stroke);
      final body = Path()
        ..moveTo(8.3, 17.3)
        ..cubicTo(8.9, 14.9, 10.2, 13.9, 12, 13.9)
        ..cubicTo(13.8, 13.9, 15.1, 14.9, 15.7, 17.3);
      canvas.drawPath(body, stroke);
    }
  }

  // Like: a flame.
  void _flame(Canvas canvas, Paint stroke, Paint fill) {
    final flame = Path()
      ..moveTo(12, 2.8)
      ..cubicTo(13.4, 6.8, 19.2, 8.4, 19.2, 13.6)
      ..cubicTo(19.2, 17.6, 16.0, 21.0, 12, 21.0)
      ..cubicTo(8.0, 21.0, 4.8, 17.6, 4.8, 13.6)
      ..cubicTo(4.8, 10.2, 7.4, 8.6, 8.4, 6.0)
      ..cubicTo(9.0, 9.0, 9.8, 10.2, 10.8, 10.8)
      ..cubicTo(11.0, 7.4, 11.4, 4.8, 12, 2.8)
      ..close();
    if (active) {
      canvas.drawPath(flame, fill);
    } else {
      canvas.drawPath(flame, stroke);
    }
  }

  // Comment: quote bubble with a tail.
  void _quote(Canvas canvas, Paint stroke, Paint fill, Paint clear) {
    final bubble = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(2.8, 4.2, 18.4, 13.2),
          const Radius.circular(5.2),
        ),
      )
      ..moveTo(9.2, 17.4)
      ..lineTo(7.4, 21.2)
      ..lineTo(13.2, 17.4);
    if (active) {
      canvas.saveLayer(const Rect.fromLTWH(0, 0, 24, 24), Paint());
      canvas.drawPath(bubble, fill);
      canvas.restore();
      final marks = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(9.4, 9.6), const Offset(9.4, 12.2), marks);
      canvas.drawLine(const Offset(14.6, 9.6), const Offset(14.6, 12.2), marks);
    } else {
      canvas.drawPath(bubble, stroke);
      canvas.drawLine(const Offset(9.4, 9.8), const Offset(9.4, 12.4), stroke);
      canvas.drawLine(const Offset(14.6, 9.8), const Offset(14.6, 12.4), stroke);
    }
  }

  // Share: a paper kite with a tail.
  void _kite(Canvas canvas, Paint stroke, Paint fill) {
    final kite = Path()
      ..moveTo(12, 2.8)
      ..lineTo(19.6, 11.2)
      ..lineTo(12, 19.6)
      ..lineTo(4.4, 11.2)
      ..close();
    if (active) {
      canvas.drawPath(kite, fill);
      final cut = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(12, 2.8), const Offset(12, 19.6), cut);
    } else {
      canvas.drawPath(kite, stroke);
      canvas.drawLine(const Offset(12, 3.4), const Offset(12, 19.0), stroke);
    }
    // A long, waving tail. This is what makes the shape a kite, not a compass.
    final tail = Path()
      ..moveTo(12.4, 18.6)
      ..cubicTo(15.6, 19.6, 15.2, 21.6, 12.8, 22.2)
      ..cubicTo(11.2, 22.6, 10.6, 23.4, 11.2, 24.4);
    canvas.drawPath(tail, stroke);
  }

  // Save: a pocket pouch.
  void _pocket(Canvas canvas, Paint stroke, Paint fill) {
    final pouch = Path()
      ..moveTo(5.4, 5.2)
      ..lineTo(18.6, 5.2)
      ..lineTo(18.6, 14.2)
      ..cubicTo(18.6, 17.8, 15.6, 20.6, 12, 20.6)
      ..cubicTo(8.4, 20.6, 5.4, 17.8, 5.4, 14.2)
      ..close();
    if (active) {
      canvas.drawPath(pouch, fill);
      canvas.drawLine(
        const Offset(5.4, 10.4),
        const Offset(18.6, 10.4),
        Paint()
          ..color = Colors.white
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
    } else {
      canvas.drawPath(pouch, stroke);
      canvas.drawLine(const Offset(5.4, 10.4), const Offset(18.6, 10.4), stroke);
      canvas.drawLine(const Offset(12, 10.4), const Offset(12, 14.0), stroke);
    }
  }

  // Moments: a fan of three cards.
  void _cards(Canvas canvas, Paint stroke, Paint fill) {
    void card(double angle, double dx, double dy) {
      canvas.save();
      canvas.translate(12 + dx, 12.4 + dy);
      canvas.rotate(angle);
      final rect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-5.4, -8.4, 10.8, 16.8),
        const Radius.circular(3),
      );
      if (active) {
        canvas.drawRRect(rect, fill);
      } else {
        canvas.drawRRect(rect, stroke);
      }
      canvas.restore();
    }

    card(-0.38, -4.6, 0.6);
    card(0.38, 4.6, 0.6);
    card(0, 0, -0.6);
  }

  // Short video: a play triangle inside an open loop.
  void _reel(Canvas canvas, Paint stroke, Paint fill) {
    final rect = Rect.fromCircle(center: const Offset(12, 12), radius: 9);
    canvas.drawArc(rect, 0.55, 5.05, false, stroke);
    final play = Path()
      ..moveTo(10.2, 8.5)
      ..lineTo(16.4, 12)
      ..lineTo(10.2, 15.5)
      ..close();
    canvas.drawPath(play, active ? fill : stroke);
  }

  @override
  bool shouldRepaint(covariant _LoopIconPainter old) =>
      old.glyph != glyph || old.active != active || old.color != color;
}
