import 'package:flutter/material.dart';

import '../design/brand.dart';
import '../design/tokens.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final reduce = context.loopReduceMotion;

    final mark = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.7, curve: Curves.easeOutBack),
    );
    final copy = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.35, 1, curve: Curves.easeOut),
    );

    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(
        children: [
          _Blob(
            alignment: const Alignment(-1.25, -1.05),
            size: 340,
            color: p.coral.withValues(alpha: p == LoopPalette.dark ? 0.16 : 0.14),
          ),
          _Blob(
            alignment: const Alignment(1.3, 0.95),
            size: 280,
            color: p.navy.withValues(alpha: p == LoopPalette.dark ? 0.5 : 0.06),
          ),
          SafeArea(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ScaleTransition(
                    scale: reduce
                        ? const AlwaysStoppedAnimation(1)
                        : Tween<double>(begin: 0.82, end: 1).animate(mark),
                    child: FadeTransition(
                      opacity: reduce ? const AlwaysStoppedAnimation(1) : mark,
                      child: LoopMark(
                        size: 132,
                        semanticLabel: 'Loop logo',
                      ),
                    ),
                  ),
                  const SizedBox(height: LoopSpace.lg),
                  FadeTransition(
                    opacity: reduce ? const AlwaysStoppedAnimation(1) : copy,
                    child: Column(
                      children: [
                        Text(
                          'loop',
                          style: TextStyle(
                            fontFamily: LoopType.display,
                            fontSize: 58,
                            fontWeight: FontWeight.w900,
                            height: 1,
                            letterSpacing: -1.8,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: LoopSpace.xs),
                        Text(
                          'Share the moment. Keep the loop.',
                          style: LoopType.bodyText.copyWith(color: p.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: LoopSpace.xxl),
                  FadeTransition(
                    opacity: reduce ? const AlwaysStoppedAnimation(1) : copy,
                    child: _LoadingDots(color: p.coral),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.alignment, required this.size, required this.color});

  final Alignment alignment;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [color, color.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadingDots extends StatefulWidget {
  const _LoadingDots({required this.color});

  final Color color;

  @override
  State<_LoadingDots> createState() => _LoadingDotsState();
}

class _LoadingDotsState extends State<_LoadingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (context.loopReduceMotion) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          3,
          (_) => Container(
            width: 7,
            height: 7,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
          ),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final t = (_c.value - index * 0.18) % 1;
            final lift = (1 - (t * 2 - 1).abs()).clamp(0.0, 1.0);
            return Container(
              width: 7,
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              transform: Matrix4.translationValues(0, -3 * lift, 0),
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: 0.4 + 0.6 * lift),
                shape: BoxShape.circle,
              ),
            );
          }),
        );
      },
    );
  }
}
