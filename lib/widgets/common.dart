import 'package:flutter/material.dart';

import '../core/media/media_url_resolver.dart';
import '../design/brand.dart';
import '../design/icons.dart';
import '../design/tokens.dart';

class LoopAvatar extends StatelessWidget {
  const LoopAvatar({
    super.key,
    required this.url,
    this.size = 40,
    this.ring = false,
    this.initials = '?',
  });

  final String url;
  final double size;
  final bool ring;
  final String initials;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final resolved =
        const CloudinaryMediaResolver().resolveDisplayUrl(url, maxWidth: 400) ?? url;
    final image = ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: resolved.isEmpty
            ? _fallback(context)
            : resolved.startsWith('assets/')
                ? Image.asset(resolved, fit: BoxFit.cover)
                : Image.network(
                resolved,
                fit: BoxFit.cover,
                webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                errorBuilder: (_, __, ___) => _fallback(context),
                loadingBuilder: (_, child, progress) =>
                    progress == null ? child : _fallback(context),
              ),
      ),
    );

    if (!ring) return image;
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [p.coral, p.coral.withValues(alpha: 0.55)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(color: p.bg, shape: BoxShape.circle),
        child: image,
      ),
    );
  }

  Widget _fallback(BuildContext context) {
    final p = context.loopColors;
    return Container(
      color: p.surfaceAlt,
      alignment: Alignment.center,
      child: Text(
        initials.isEmpty ? '?' : initials.characters.first.toUpperCase(),
        style: TextStyle(
          color: p.textMuted,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.38,
        ),
      ),
    );
  }
}

class LoopLogo extends StatelessWidget {
  const LoopLogo({super.key, this.size = 28, this.showWordmark = true});

  final double size;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    return LoopWordmark(size: size, showMark: true);
  }
}

/// Three soft bars that pulse while a list loads.
class LoadingList extends StatefulWidget {
  const LoadingList({super.key});

  @override
  State<LoadingList> createState() => _LoadingListState();
}

class _LoadingListState extends State<LoadingList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final quiet = context.loopReduceMotion;
    return ListView(
      padding: const EdgeInsets.fromLTRB(LoopSpace.md, LoopSpace.md, LoopSpace.md, LoopSpace.lg),
      children: [
        for (var i = 0; i < 3; i++)
          FadeTransition(
            opacity: quiet
                ? const AlwaysStoppedAnimation(0.6)
                : Tween(begin: 0.45, end: 0.9).animate(_pulse),
            child: Container(
              height: 260,
              margin: const EdgeInsets.only(bottom: LoopSpace.md),
              decoration: BoxDecoration(
                color: p.surfaceAlt,
                borderRadius: BorderRadius.circular(LoopRadius.lg),
              ),
            ),
          ),
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.body,
    this.icon = Icons.auto_awesome_outlined,
    this.action,
  });

  final String title;
  final String? body;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(LoopSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: p.coralSoft,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 28, color: p.coral),
            ),
            const SizedBox(height: LoopSpace.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: LoopType.h3.copyWith(color: p.text),
            ),
            if (body != null) ...[
              const SizedBox(height: LoopSpace.xs),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Text(
                  body!,
                  textAlign: TextAlign.center,
                  style: LoopType.bodyText.copyWith(color: p.textMuted),
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: LoopSpace.md),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      title: 'Could not load this page',
      body: message,
      icon: Icons.cloud_off_outlined,
      action: onRetry == null
          ? null
          : OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, LoopSpace.md, 4, LoopSpace.xs),
      child: Row(
        children: [
          Text(
            text.toUpperCase(),
            style: LoopType.caption.copyWith(
              color: p.textMuted,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
            ),
          ),
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Big coral action used at the end of empty states and sheets.
class LoopPrimaryButton extends StatelessWidget {
  const LoopPrimaryButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return SizedBox(
      height: 52,
      child: FilledButton(
        onPressed: busy ? null : onTap,
        style: FilledButton.styleFrom(
          backgroundColor: p.coral,
          foregroundColor: p.onCoral,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LoopRadius.pill),
          ),
        ),
        child: busy
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: p.onCoral,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: LoopType.label.copyWith(
                      color: p.onCoral,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (icon != null) ...[
                    const SizedBox(width: 8),
                    Icon(icon, size: 18),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Small icon button with a 44px target and a soft surface.
class LoopIconButton extends StatelessWidget {
  const LoopIconButton({
    super.key,
    required this.glyph,
    this.tooltip,
    this.onTap,
    this.badge = 0,
  });

  final LoopGlyph glyph;
  final String? tooltip;
  final VoidCallback? onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Tooltip(
      message: tooltip ?? '',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(LoopRadius.pill),
        child: SizedBox(
          width: loopTapTarget,
          height: loopTapTarget,
          child: Stack(
            alignment: Alignment.center,
            children: [
              LoopIcon(glyph, size: 22, color: p.text),
              if (badge > 0)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: p.coral,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.bg, width: 1.5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
