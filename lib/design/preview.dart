import 'package:flutter/material.dart';

import 'brand.dart';
import 'icons.dart';
import 'tokens.dart';

/// A living style guide. Open the app with `?preview=design` to see it.
class DesignPreviewScreen extends StatefulWidget {
  const DesignPreviewScreen({super.key});

  @override
  State<DesignPreviewScreen> createState() => _DesignPreviewScreenState();
}

class _DesignPreviewScreenState extends State<DesignPreviewScreen> {
  bool _light = false;

  @override
  Widget build(BuildContext context) {
    final palette = _light ? LoopPalette.light : LoopPalette.dark;

    if (Uri.base.queryParameters['mode'] == 'icons') {
      return Scaffold(
        backgroundColor: palette.bg,
        appBar: AppBar(
          backgroundColor: palette.bg,
          title: Text('Icons', style: LoopType.h2.copyWith(color: palette.text)),
          actions: [
            TextButton(
              onPressed: () => setState(() => _light = !_light),
              child: Text(_light ? 'Dark' : 'Light'),
            ),
          ],
        ),
        body: Center(
          child: Wrap(
            spacing: 18,
            runSpacing: 18,
            children: [
              for (final glyph in LoopGlyph.values)
                Container(
                  width: 84,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: palette.border),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          LoopIcon(glyph, size: 26, color: palette.text),
                          const SizedBox(width: 6),
                          LoopIcon(glyph, size: 26, active: true, color: palette.coral),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        glyph.name,
                        style: LoopType.caption.copyWith(color: palette.textMuted),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Theme(
      data: Theme.of(context).copyWith(
        brightness: _light ? Brightness.light : Brightness.dark,
        scaffoldBackgroundColor: palette.bg,
        extensions: [LoopTokens(palette: palette, reduceMotion: false)],
      ),
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: palette.bg,
          appBar: AppBar(
            backgroundColor: palette.bg,
            title: Text(
              'Loop design',
              style: LoopType.h2.copyWith(color: palette.text),
            ),
            actions: [
              TextButton(
                onPressed: () => setState(() => _light = !_light),
                child: Text(_light ? 'Dark' : 'Light'),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(LoopSpace.md),
            children: [
              _BrandCard(palette: palette),
              _Section('Colour', palette),
              Wrap(
                spacing: LoopSpace.sm,
                runSpacing: LoopSpace.sm,
                children: [
                  _Swatch('Coral', palette.coral, palette.onCoral),
                  _Swatch('Navy', palette.navy, palette.offWhite),
                  _Swatch('Off-white', palette.offWhite, palette.navy),
                  _Swatch('Surface', palette.surface, palette.text),
                  _Swatch('Border', palette.border, palette.text),
                  _Swatch('Muted text', palette.textMuted, palette.navy),
                ],
              ),
              _Section('Type', palette),
              Text('Share a moment', style: LoopType.h1.copyWith(color: palette.text)),
              const SizedBox(height: 4),
              Text('Nunito ExtraBold for headings', style: LoopType.h3.copyWith(color: palette.text)),
              const SizedBox(height: 6),
              Text(
                'Inter for body text. Warm, clear and easy to read at small sizes.',
                style: LoopType.bodyText.copyWith(color: palette.text),
              ),
              const SizedBox(height: 4),
              Text(
                'CAPTION · 12 PX · MUTED',
                style: LoopType.caption.copyWith(
                  color: palette.textMuted,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              _Section('Icons · outline / active', palette),
              Wrap(
                spacing: LoopSpace.lg,
                runSpacing: LoopSpace.md,
                children: [
                  for (final glyph in LoopGlyph.values)
                    _GlyphSample(glyph: glyph, palette: palette),
                ],
              ),
              _Section('Shape and space', palette),
              Row(
                children: [
                  for (final radius in [12.0, 20.0, 28.0])
                    Container(
                      width: 64,
                      height: 64,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        color: palette.coralSoft,
                        borderRadius: BorderRadius.circular(radius),
                        border: Border.all(color: palette.border),
                      ),
                      alignment: Alignment.center,
                      child: Text('${radius.toInt()}', style: LoopType.caption),
                    ),
                ],
              ),
              const SizedBox(height: LoopSpace.md),
              FilledButton(onPressed: () {}, child: const Text('Primary action')),
              const SizedBox(height: LoopSpace.xs),
              OutlinedButton(onPressed: () {}, child: const Text('Secondary action')),
              const SizedBox(height: LoopSpace.xl),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandCard extends StatelessWidget {
  const _BrandCard({required this.palette});

  final LoopPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(LoopSpace.lg),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(LoopRadius.lg),
        border: Border.all(color: palette.border),
        boxShadow: loopShadow(palette),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              LoopMark(size: 72),
              const SizedBox(width: LoopSpace.md),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Loop', style: LoopType.h1.copyWith(color: palette.text)),
                  Text(
                    'Open loop, speech bubble',
                    style: LoopType.caption.copyWith(color: palette.textMuted),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: LoopSpace.md),
          Wrap(
            spacing: LoopSpace.md,
            runSpacing: LoopSpace.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              LoopWordmark(size: 24, color: palette.text),
              LoopMark(size: 32),
              LoopMark(size: 32, color: palette.text),
              LoopMark(size: 20, color: palette.textMuted),
            ],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.palette);

  final String title;
  final LoopPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: LoopSpace.lg, bottom: LoopSpace.sm),
      child: Text(
        title.toUpperCase(),
        style: LoopType.caption.copyWith(
          color: palette.textMuted,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.label, this.color, this.onColor);

  final String label;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 104,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(LoopRadius.md),
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: LoopType.caption.copyWith(
              color: onColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
            style: LoopType.caption.copyWith(color: onColor, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _GlyphSample extends StatelessWidget {
  const _GlyphSample({required this.glyph, required this.palette});

  final LoopGlyph glyph;
  final LoopPalette palette;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 70,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              LoopIcon(glyph, size: 26, color: palette.text),
              const SizedBox(width: 6),
              LoopIcon(glyph, size: 26, active: true, color: palette.coral),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            glyph.name,
            style: LoopType.caption.copyWith(color: palette.textMuted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
