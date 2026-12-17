import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'design/preview.dart';
import 'core/media/media_cache_manager.dart';
import 'core/notifications/fcm_service.dart';
import 'design/theme.dart';
import 'screens/auth_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/shell.dart';
import 'state/session.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }
  MediaCacheManager.configure();
  final session = Session();
  await session.init();
  await FcmService.instance.init(session);
  runApp(ChangeNotifierProvider.value(value: session, child: const LoopApp()));
}

class LoopApp extends StatelessWidget {
  const LoopApp({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    return MaterialApp(
      title: 'Loop',
      debugShowCheckedModeBanner: false,
      theme: buildLoopThemeData(Brightness.light, reduceMotion: session.reduceMotion),
      darkTheme: buildLoopThemeData(Brightness.dark, reduceMotion: session.reduceMotion),
      themeMode: session.themeMode,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(session.textScale),
            disableAnimations: session.reduceMotion,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: Uri.base.queryParameters['preview'] == 'design'
          ? const DesignPreviewScreen()
          : const _Gate(),
    );
  }
}

class _Gate extends StatefulWidget {
  const _Gate();

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  static const _splashTime = Duration(milliseconds: 2000);
  bool _splashDone = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_splashTime, () {
      if (mounted) setState(() => _splashDone = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final preview = Uri.base.queryParameters['preview'];
    if (preview == 'splash') return const SplashScreen();
    if (!_splashDone || !session.ready) return const SplashScreen();
    if (!session.signedIn) return const AuthScreen();
    if (!session.onboarded ||
        Uri.base.queryParameters['preview'] == 'onboarding') {
      return const OnboardingScreen();
    }
    return const AppShell();
  }
}
