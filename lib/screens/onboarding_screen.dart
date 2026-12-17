import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/models.dart';
import '../design/brand.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../state/session.dart';
import '../widgets/common.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _moods = [
    'Travel',
    'Music',
    'Food',
    'Art',
    'Fitness',
    'Film',
    'Design',
    'Gaming',
    'Nature',
    'Books',
    'Coffee',
    'Night walks',
  ];

  final _pages = PageController();
  final Set<String> _picked = {};
  List<Profile> _people = [];
  bool _loadingPeople = true;
  int _index = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPeople());
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _loadPeople() async {
    final session = context.read<Session>();
    try {
      final data = await session.api.get('/user/all');
      final list = (data is List ? data : const [])
          .whereType<Map>()
          .map((item) => Profile.fromJson(Map<String, dynamic>.from(item)))
          .where((user) => user.userId.isNotEmpty && user.userId != session.userId)
          .take(6)
          .toList();
      if (!mounted) return;
      setState(() {
        _people = list;
        _loadingPeople = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingPeople = false);
    }
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    final session = context.read<Session>();
    await session.saveInterests(_picked.toList());
    await session.completeOnboarding();
    if (mounted) setState(() => _saving = false);
  }

  void _next() {
    if (_index < 2) {
      _pages.nextPage(duration: context.loopMotion, curve: Curves.easeOutCubic);
    } else {
      _finish();
    }
  }

  bool get _canContinue => _index != 1 || _picked.length >= 2;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final session = context.watch<Session>();
    final firstName = (session.me?.name ?? '').split(' ').first;

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(LoopSpace.md, LoopSpace.sm, LoopSpace.xs, 0),
              child: Row(
                children: [
                  const LoopWordmark(size: 22),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Switch light or dark',
                    onPressed: () {
                      final light = Theme.of(context).brightness == Brightness.light;
                      session.setThemeMode(light ? ThemeMode.dark : ThemeMode.light);
                    },
                    icon: Icon(
                      Theme.of(context).brightness == Brightness.light
                          ? Icons.dark_mode_outlined
                          : Icons.light_mode_outlined,
                      size: 20,
                      color: p.textMuted,
                    ),
                  ),
                  TextButton(
                    onPressed: _saving ? null : _finish,
                    child: Text(
                      'Skip',
                      style: LoopType.label.copyWith(color: p.textMuted),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: LoopSpace.md, vertical: LoopSpace.sm),
              child: Row(
                children: [
                  for (var step = 0; step < 3; step++) ...[
                    Expanded(
                      child: AnimatedContainer(
                        duration: context.loopMotion,
                        height: 5,
                        decoration: BoxDecoration(
                          color: step <= _index ? p.coral : p.border,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    if (step < 2) const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (value) => setState(() => _index = value),
                children: [
                  _StepShell(
                    art: ClipRRect(
                      borderRadius: BorderRadius.circular(LoopRadius.lg),
                      child: Image.asset(
                        'assets/images/moments_cards.png',
                        height: 260,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    title: firstName.isEmpty ? 'Welcome to Loop.' : 'Welcome, $firstName.',
                    body:
                        'Moments show the last day of your people as a small stack of cards. Tap one and it opens, full screen.',
                    extra: const Wrap(
                      spacing: LoopSpace.xs,
                      runSpacing: LoopSpace.xs,
                      children: [
                        _FeatureChip('Moments', LoopGlyph.moments),
                        _FeatureChip('Reactions', LoopGlyph.like),
                        _FeatureChip('Circles', LoopGlyph.notifications),
                      ],
                    ),
                  ),
                  _StepShell(
                    title: 'What are you into?',
                    body:
                        'Pick a few moods. Your Explore page becomes a collage that fits you, not everyone else.',
                    extra: Wrap(
                      spacing: LoopSpace.xs,
                      runSpacing: LoopSpace.xs,
                      children: [
                        for (final mood in _moods)
                          _MoodChip(
                            label: mood,
                            selected: _picked.contains(mood),
                            onTap: () => setState(() {
                              if (!_picked.remove(mood)) _picked.add(mood);
                            }),
                          ),
                      ],
                    ),
                    footer: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _MoodPreview(picked: _picked),
                        const SizedBox(height: LoopSpace.sm),
                        Text(
                          _picked.length < 2
                              ? 'Pick at least 2 moods'
                              : '${_picked.length} picked',
                          style: LoopType.caption.copyWith(color: p.textMuted),
                        ),
                      ],
                    ),
                  ),
                  _StepShell(
                    title: 'Find your people.',
                    body:
                        'Follow a few accounts to fill your feed. You can change this any time.',
                    extra: _loadingPeople
                        ? SizedBox(
                            height: 220,
                            child: Center(
                              child: CircularProgressIndicator(color: p.coral),
                            ),
                          )
                        : Column(
                            children: [
                              for (final person in _people)
                                _PersonRow(
                                  profile: person,
                                  following: session.isFollowing(person.userId),
                                  onFollow: () => session.toggleFollow(person.userId),
                                ),
                              if (_people.isEmpty)
                                Text(
                                  'No people to show right now. You can find them in Explore.',
                                  style: LoopType.caption.copyWith(color: p.textMuted),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(LoopSpace.md, LoopSpace.sm, LoopSpace.md, LoopSpace.md),
              child: Row(
                children: [
                  if (_index > 0)
                    SizedBox(
                      width: 52,
                      height: 52,
                      child: OutlinedButton(
                        onPressed: () => _pages.previousPage(
                          duration: context.loopMotion,
                          curve: Curves.easeOutCubic,
                        ),
                        style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                        child: const Icon(Icons.arrow_back, size: 20),
                      ),
                    ),
                  if (_index > 0) const SizedBox(width: LoopSpace.sm),
                  Expanded(
                    child: FilledButton(
                      onPressed: _canContinue && !_saving ? _next : null,
                      child: _saving
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Color(0xFF14172B),
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(_index == 2 ? 'Enter Loop' : 'Next'),
                                const SizedBox(width: 8),
                                const Icon(Icons.arrow_forward, size: 18),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepShell extends StatelessWidget {
  const _StepShell({
    required this.title,
    required this.body,
    this.art,
    this.extra,
    this.footer,
  });

  final String title;
  final String body;
  final Widget? art;
  final Widget? extra;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(LoopSpace.md, LoopSpace.xs, LoopSpace.md, LoopSpace.md),
      children: [
        if (art != null) art!,
        if (art != null) const SizedBox(height: LoopSpace.lg),
        Text(title, style: LoopType.h1.copyWith(color: p.text)),
        const SizedBox(height: LoopSpace.xs),
        Text(body, style: LoopType.bodyText.copyWith(color: p.textMuted, fontSize: 15)),
        const SizedBox(height: LoopSpace.lg),
        if (extra != null) extra!,
        if (footer != null) ...[
          const SizedBox(height: LoopSpace.md),
          footer!,
        ],
      ],
    );
  }
}

class _FeatureChip extends StatelessWidget {
  const _FeatureChip(this.label, this.glyph);

  final String label;
  final LoopGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(LoopRadius.pill),
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LoopIcon(glyph, size: 18, color: p.coral),
          const SizedBox(width: 6),
          Text(label, style: LoopType.caption.copyWith(color: p.text, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _MoodChip extends StatelessWidget {
  const _MoodChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: context.loopMotion,
        constraints: const BoxConstraints(minHeight: loopTapTarget),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? p.coral : p.surface,
          borderRadius: BorderRadius.circular(LoopRadius.pill),
          border: Border.all(color: selected ? p.coral : p.border),
        ),
        child: Text(
          label,
          style: LoopType.label.copyWith(
            color: selected ? p.onCoral : p.text,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.profile,
    required this.following,
    required this.onFollow,
  });

  final Profile profile;
  final bool following;
  final VoidCallback onFollow;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Container(
      margin: const EdgeInsets.only(bottom: LoopSpace.xs),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(LoopRadius.md),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          LoopAvatar(url: profile.avatar, size: 44, initials: profile.username),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name,
                  style: LoopType.label.copyWith(color: p.text, fontWeight: FontWeight.w700),
                ),
                Text(
                  '@${profile.username}',
                  style: LoopType.caption.copyWith(color: p.textMuted),
                ),
              ],
            ),
          ),
          following
              ? OutlinedButton(
                  onPressed: onFollow,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(96, 40)),
                  child: const Text('Following'),
                )
              : FilledButton(
                  onPressed: onFollow,
                  style: FilledButton.styleFrom(minimumSize: const Size(96, 40)),
                  child: const Text('Follow'),
                ),
        ],
      ),
    );
  }
}


class _MoodPreview extends StatelessWidget {
  const _MoodPreview({required this.picked});

  final Set<String> picked;

  static const _fallback = ['Travel', 'Food', 'Night walks'];

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final moods = picked.isEmpty ? _fallback : picked.take(3).toList();
    final tints = [p.coralSoft, p.surfaceAlt, p.coral.withValues(alpha: 0.18)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'YOUR COLLAGE PREVIEW',
          style: LoopType.caption.copyWith(
            color: p.textMuted,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: LoopSpace.xs),
        SizedBox(
          height: 170,
          child: Stack(
            children: [
              for (var i = 0; i < moods.length; i++)
                Positioned(
                  left: i * 92.0,
                  top: i == 1 ? 18 : 6,
                  child: Transform.rotate(
                    angle: (i - 1) * 0.05,
                    child: Container(
                      width: 140,
                      height: 150 - (i == 1 ? 12 : 0),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: tints[i % tints.length],
                        borderRadius: BorderRadius.circular(LoopRadius.md),
                        border: Border.all(color: p.border),
                        boxShadow: loopShadow(p),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LoopIcon(
                            i == 0
                                ? LoopGlyph.explore
                                : i == 1
                                    ? LoopGlyph.moments
                                    : LoopGlyph.home,
                            size: 22,
                            color: p.coral,
                          ),
                          const Spacer(),
                          Text(
                            moods[i],
                            style: LoopType.label.copyWith(
                              color: p.text,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '12 moments',
                            style: LoopType.caption.copyWith(color: p.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
