import 'package:flutter/material.dart';

/// Loop colour sets. Coral is the accent, navy and off-white are the base.
/// Text on coral is navy: that pair passes WCAG AA.
class LoopPalette {
  const LoopPalette({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.text,
    required this.textMuted,
    required this.coral,
    required this.coralSoft,
    required this.onCoral,
    required this.navy,
    required this.offWhite,
    required this.success,
    required this.danger,
    required this.shadow,
  });

  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color text;
  final Color textMuted;
  final Color coral;
  final Color coralSoft;
  final Color onCoral;
  final Color navy;
  final Color offWhite;
  final Color success;
  final Color danger;
  final Color shadow;

  static const light = LoopPalette(
    bg: Color(0xFFFAF8F5),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF3EEE8),
    border: Color(0xFFE6DFD6),
    text: Color(0xFF14172B),
    textMuted: Color(0xFF5D6175),
    coral: Color(0xFFFF6B5E),
    coralSoft: Color(0xFFFFE8E4),
    onCoral: Color(0xFF14172B),
    navy: Color(0xFF14172B),
    offWhite: Color(0xFFFAF8F5),
    success: Color(0xFF2E7D5B),
    danger: Color(0xFFB3261E),
    shadow: Color(0x1A14172B),
  );

  static const dark = LoopPalette(
    bg: Color(0xFF14172B),
    surface: Color(0xFF1C2036),
    surfaceAlt: Color(0xFF252B45),
    border: Color(0xFF323852),
    text: Color(0xFFFAF8F5),
    textMuted: Color(0xFFAAB0C4),
    coral: Color(0xFFFF6B5E),
    coralSoft: Color(0xFF3A2530),
    onCoral: Color(0xFF14172B),
    navy: Color(0xFF14172B),
    offWhite: Color(0xFFFAF8F5),
    success: Color(0xFF6ED3A5),
    danger: Color(0xFFFFB4AB),
    shadow: Color(0x4D000000),
  );
}

/// 4px spacing scale. Use these values, never a loose number.
class LoopSpace {
  const LoopSpace._();
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

class LoopRadius {
  const LoopRadius._();
  static const double sm = 12;
  static const double md = 20;
  static const double lg = 28;
  static const double pill = 999;
}

class LoopDuration {
  const LoopDuration._();
  static const fast = Duration(milliseconds: 120);
  static const base = Duration(milliseconds: 200);
  static const slow = Duration(milliseconds: 320);
}

/// WCAG AA: 44 by 44 is the smallest tap target.
const double loopTapTarget = 44;
const double loopIconSize = 24;
const double loopIconStroke = 2;

List<BoxShadow> loopShadow(LoopPalette palette, {bool lifted = false}) => [
      BoxShadow(
        color: palette.shadow,
        blurRadius: lifted ? 28 : 16,
        offset: Offset(0, lifted ? 10 : 6),
        spreadRadius: 0,
      ),
    ];

class LoopTokens extends ThemeExtension<LoopTokens> {
  const LoopTokens({required this.palette, required this.reduceMotion});

  final LoopPalette palette;
  final bool reduceMotion;

  @override
  LoopTokens copyWith({LoopPalette? palette, bool? reduceMotion}) => LoopTokens(
        palette: palette ?? this.palette,
        reduceMotion: reduceMotion ?? this.reduceMotion,
      );

  @override
  LoopTokens lerp(ThemeExtension<LoopTokens>? other, double t) {
    if (other is! LoopTokens) return this;
    return LoopTokens(
      palette: t < 0.5 ? palette : other.palette,
      reduceMotion: t < 0.5 ? reduceMotion : other.reduceMotion,
    );
  }
}

extension LoopContext on BuildContext {
  LoopPalette get loopColors {
    final tokens = Theme.of(this).extension<LoopTokens>();
    if (tokens != null) return tokens.palette;
    return Theme.of(this).brightness == Brightness.dark
        ? LoopPalette.dark
        : LoopPalette.light;
  }

  bool get loopReduceMotion =>
      Theme.of(this).extension<LoopTokens>()?.reduceMotion ?? false;

  Duration get loopMotion => loopReduceMotion ? Duration.zero : LoopDuration.base;
}

/// Type styles. Nunito for headings, Inter for body text.
class LoopType {
  const LoopType._();

  static const String display = 'Nunito';
  static const String body = 'Inter';

  static const TextStyle h1 = TextStyle(
    fontFamily: display,
    fontSize: 30,
    fontWeight: FontWeight.w900,
    fontVariations: [FontVariation('wght', 900)],
    letterSpacing: -0.8,
    height: 1.1,
  );
  static const TextStyle h2 = TextStyle(
    fontFamily: display,
    fontSize: 23,
    fontWeight: FontWeight.w800,
    fontVariations: [FontVariation('wght', 800)],
    letterSpacing: -0.4,
    height: 1.15,
  );
  static const TextStyle h3 = TextStyle(
    fontFamily: display,
    fontSize: 18,
    fontWeight: FontWeight.w800,
    fontVariations: [FontVariation('wght', 800)],
    letterSpacing: -0.2,
  );
  static const TextStyle label = TextStyle(
    fontFamily: body,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    fontVariations: [FontVariation('wght', 600)],
    letterSpacing: 0.1,
  );
  static const TextStyle bodyText = TextStyle(
    fontFamily: body,
    fontSize: 14,
    height: 1.45,
    fontVariations: [FontVariation('wght', 400)],
  );
  static const TextStyle caption = TextStyle(
    fontFamily: body,
    fontSize: 12,
    height: 1.3,
  );
}
