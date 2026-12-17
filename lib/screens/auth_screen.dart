import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../design/brand.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../state/session.dart';

const demoUsername = 'bhaviniaurora';
const demoPassword = 'loop1234';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _register = false;
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  final _username = TextEditingController();
  final _fullName = TextEditingController();
  final _password = TextEditingController();

  Future<void> _editBackendUrl() async {
    final session = context.read<Session>();
    final controller = TextEditingController(
      text: session.apiBaseUrl.isEmpty ? 'http://10.12.67.10:8080' : session.apiBaseUrl,
    );
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Backend URL'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'http://192.168.1.10:8080',
            labelText: 'API base URL',
          ),
          keyboardType: TextInputType.url,
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && result.trim().isNotEmpty) {
      await session.setApiBaseUrl(result);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backend set to ${session.apiBaseUrl}')),
        );
      }
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _fullName.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _busy = true;
    });
    final session = context.read<Session>();
    if (session.apiBaseUrl.isEmpty) {
      await _editBackendUrl();
      if (session.apiBaseUrl.isEmpty) {
        if (mounted) {
          setState(() {
            _busy = false;
            _error = 'Server address is not set. Tap the DNS button at the top left and enter the server address.';
          });
        }
        return;
      }
    }
    try {
      if (_register) {
        await session.register(_username.text, _fullName.text, _password.text);
      } else {
        await session.login(_username.text, _password.text);
      }
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useDemo() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _busy = true;
    });
    final session = context.read<Session>();
    if (session.apiBaseUrl.isEmpty) {
      await _editBackendUrl();
      if (session.apiBaseUrl.isEmpty) {
        if (mounted) {
          setState(() {
            _busy = false;
            _error = 'Server address is not set. Tap the DNS button at the top left and enter the server address.';
          });
        }
        return;
      }
    }
    try {
      await session.login(demoUsername, demoPassword);
    } catch (error) {
      if (mounted) {
        final text = '$error';
        setState(() {
          _error = text.contains('Server address')
              ? text
              : 'The demo account is not ready. Start user-service, then try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(
        children: [
          SafeArea(
            child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 940;
            final form = _FormCard(
              register: _register,
              busy: _busy,
              error: _error,
              showPassword: _showPassword,
              username: _username,
              fullName: _fullName,
              password: _password,
              onModeChanged: (register) => setState(() {
                _register = register;
                _error = null;
              }),
              onTogglePassword: () => setState(() => _showPassword = !_showPassword),
              onSubmit: _busy ? null : _submit,
              onDemo: _busy ? null : _useDemo,
            );

            if (wide) {
              return Padding(
                padding: const EdgeInsets.all(LoopSpace.lg),
                child: Row(
                  children: [
                    const Expanded(flex: 6, child: _HeroPanel()),
                    const SizedBox(width: LoopSpace.lg),
                    Expanded(
                      flex: 5,
                      child: Center(
                        child: SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 470),
                            child: form,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(
                LoopSpace.md,
                LoopSpace.sm,
                LoopSpace.md,
                LoopSpace.lg,
              ),
              children: [
                const _MobileHero(),
                const SizedBox(height: LoopSpace.md),
                form,
              ],
            );
          },
            ),
          ),
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              decoration: BoxDecoration(
                color: p.surface.withValues(alpha: 0.86),
                shape: BoxShape.circle,
                border: Border.all(color: p.border),
              ),
              child: IconButton(
                tooltip: 'Set backend URL',
                onPressed: _editBackendUrl,
                icon: Icon(Icons.dns_outlined, color: p.textMuted),
              ),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              decoration: BoxDecoration(
                color: p.surface.withValues(alpha: 0.86),
                shape: BoxShape.circle,
                border: Border.all(color: p.border),
              ),
              child: IconButton(
              tooltip: 'Switch light or dark',
              onPressed: () {
                final session = context.read<Session>();
                session.setThemeMode(
                  Theme.of(context).brightness == Brightness.dark
                      ? ThemeMode.light
                      : ThemeMode.dark,
                );
              },
              icon: Icon(
                Theme.of(context).brightness == Brightness.dark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                color: p.textMuted,
              ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel();

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(LoopRadius.lg + 6),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/auth_hero.png', fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0xB314172B)],
                stops: [0.45, 1],
              ),
            ),
          ),
          Positioned(
            top: LoopSpace.lg,
            left: LoopSpace.lg,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: p.offWhite,
                borderRadius: BorderRadius.circular(LoopRadius.pill),
              ),
              child: const LoopWordmark(size: 20, color: Color(0xFF14172B)),
            ),
          ),
          Positioned(
            left: LoopSpace.lg,
            right: LoopSpace.lg,
            bottom: LoopSpace.lg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'The small things\nare the big things.',
                  style: LoopType.h1.copyWith(
                    color: p.offWhite,
                    fontSize: 34,
                    height: 1.08,
                  ),
                ),
                const SizedBox(height: LoopSpace.md),
                Row(
                  children: [
                    _Faces(),
                    const SizedBox(width: LoopSpace.sm),
                    Flexible(
                      child: Text(
                        'Photos, moments and circles. No noise.',
                        style: LoopType.caption.copyWith(
                          color: p.offWhite.withValues(alpha: 0.8),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Faces extends StatelessWidget {
  const _Faces();

  @override
  Widget build(BuildContext context) {
    const urls = [
      'https://randomuser.me/api/portraits/women/65.jpg',
      'https://randomuser.me/api/portraits/men/27.jpg',
      'https://randomuser.me/api/portraits/women/31.jpg',
    ];
    return SizedBox(
      width: 72,
      height: 30,
      child: Stack(
        children: [
          for (var i = 0; i < urls.length; i++)
            Positioned(
              left: i * 20,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Color(0xFF14172B), width: 2),
                ),
                child: ClipOval(
                  child: Image.network(
                    urls[i],
                    width: 28,
                    height: 28,
                    fit: BoxFit.cover,
                    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                    errorBuilder: (_, __, ___) => Container(
                      width: 28,
                      height: 28,
                      color: LoopPalette.dark.surfaceAlt,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MobileHero extends StatelessWidget {
  const _MobileHero();

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(LoopRadius.lg),
      child: SizedBox(
        height: 210,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset('assets/images/auth_hero.png', fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x3314172B), Color(0xB314172B)],
                ),
              ),
            ),
            Positioned(
              left: LoopSpace.md,
              right: LoopSpace.md,
              bottom: LoopSpace.md,
              child: Row(
                children: [
                  Text(
                    'Share the small things.',
                    style: LoopType.h2.copyWith(color: p.offWhite, fontSize: 20),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: p.offWhite,
                      borderRadius: BorderRadius.circular(LoopRadius.pill),
                    ),
                    child: const LoopWordmark(size: 16, color: Color(0xFF14172B)),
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

class _FormCard extends StatelessWidget {
  const _FormCard({
    required this.register,
    required this.busy,
    required this.error,
    required this.showPassword,
    required this.username,
    required this.fullName,
    required this.password,
    required this.onModeChanged,
    required this.onTogglePassword,
    required this.onSubmit,
    required this.onDemo,
  });

  final bool register;
  final bool busy;
  final String? error;
  final bool showPassword;
  final TextEditingController username;
  final TextEditingController fullName;
  final TextEditingController password;
  final ValueChanged<bool> onModeChanged;
  final VoidCallback onTogglePassword;
  final VoidCallback? onSubmit;
  final VoidCallback? onDemo;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Container(
      padding: const EdgeInsets.all(LoopSpace.lg),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(LoopRadius.lg),
        border: Border.all(color: p.border),
        boxShadow: loopShadow(p, lifted: true),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            register ? 'Make it yours' : 'Welcome back',
            style: LoopType.h1.copyWith(color: p.text, fontSize: 28),
          ),
          const SizedBox(height: 6),
          Text(
            register
                ? 'A quiet corner of the internet for your people.'
                : 'Your circle has been saving moments for you.',
            style: LoopType.bodyText.copyWith(color: p.textMuted),
          ),
          const SizedBox(height: LoopSpace.lg),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.surfaceAlt,
              borderRadius: BorderRadius.circular(LoopRadius.pill),
            ),
            child: Row(
              children: [
                _Segment(
                  label: 'Sign in',
                  active: !register,
                  onTap: busy ? null : () => onModeChanged(false),
                ),
                _Segment(
                  label: 'Create account',
                  active: register,
                  onTap: busy ? null : () => onModeChanged(true),
                ),
              ],
            ),
          ),
          const SizedBox(height: LoopSpace.lg),
          _FieldLabel('Username', color: p.textMuted),
          const SizedBox(height: 6),
          TextField(
            controller: username,
            enabled: !busy,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username],
            decoration: const InputDecoration(
              hintText: 'lowercase, 3 to 24 characters',
              prefixIcon: _FieldGlyph(LoopGlyph.profile),
            ),
          ),
          if (register) ...[
            const SizedBox(height: LoopSpace.md),
            _FieldLabel('Full name', color: p.textMuted),
            const SizedBox(height: 6),
            TextField(
              controller: fullName,
              enabled: !busy,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'How your friends see you',
                prefixIcon: _FieldGlyph(LoopGlyph.moments),
              ),
            ),
          ],
          const SizedBox(height: LoopSpace.md),
          _FieldLabel('Password', color: p.textMuted),
          const SizedBox(height: 6),
          TextField(
            controller: password,
            enabled: !busy,
            obscureText: !showPassword,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onSubmit?.call(),
            decoration: InputDecoration(
              hintText: register ? 'At least 8 characters' : 'Your password',
              prefixIcon: const _FieldGlyph(LoopGlyph.save),
              suffixIcon: TextButton(
                onPressed: onTogglePassword,
                child: Text(
                  showPassword ? 'Hide' : 'Show',
                  style: LoopType.caption.copyWith(
                    color: p.textMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: LoopSpace.md),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.coralSoft,
                borderRadius: BorderRadius.circular(LoopRadius.sm),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 18, color: p.coral),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      error!,
                      style: LoopType.caption.copyWith(
                        color: p.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: LoopSpace.lg),
          FilledButton(
            onPressed: onSubmit,
            child: busy
                ? const SizedBox(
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
                      Text(register ? 'Create my account' : 'Sign in'),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward, size: 18),
                    ],
                  ),
          ),
          const SizedBox(height: LoopSpace.md),
          Row(
            children: [
              Expanded(child: Divider(color: p.border)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'or',
                  style: LoopType.caption.copyWith(color: p.textMuted),
                ),
              ),
              Expanded(child: Divider(color: p.border)),
            ],
          ),
          const SizedBox(height: LoopSpace.md),
          OutlinedButton(
            onPressed: onDemo,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                LoopMark(size: 18),
                const SizedBox(width: 8),
                const Text('Look around with the demo account'),
              ],
            ),
          ),
          const SizedBox(height: LoopSpace.md),
          Text(
            'By continuing you agree to keep this a kind place.',
            textAlign: TextAlign.center,
            style: LoopType.caption.copyWith(color: p.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: context.loopMotion,
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          constraints: const BoxConstraints(minHeight: loopTapTarget - 8),
          decoration: BoxDecoration(
            color: active ? p.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(LoopRadius.pill),
            boxShadow: active ? loopShadow(p) : null,
          ),
          child: Text(
            label,
            style: LoopType.label.copyWith(
              color: active ? p.text : p.textMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: LoopType.caption.copyWith(
        color: color,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _FieldGlyph extends StatelessWidget {
  const _FieldGlyph(this.glyph);

  final LoopGlyph glyph;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 10),
      child: LoopIcon(glyph, size: 20, color: context.loopColors.textMuted),
    );
  }
}
