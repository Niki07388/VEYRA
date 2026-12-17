import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../state/session.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (e) {
    debugPrint('FCM background init skipped: $e');
  }
}

class FcmService {
  FcmService._();

  static final FcmService instance = FcmService._();

  static const MethodChannel _notifChannel =
      MethodChannel('com.example.loop/notifications');

  bool _initialized = false;
  bool _firebaseReady = false;
  bool get isReady => _firebaseReady;
  final Set<String> _recentMessageIds = <String>{};
  String? _currentToken;
  String? _registeredForUserId;
  Session? _session;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;

  Future<void> init(Session session) async {
    _session = session;
    if (_initialized || kIsWeb) return;
    _initialized = true;

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _firebaseReady = true;
    } catch (e) {
      debugPrint('FCM init skipped (Firebase not configured): $e');
      return;
    }

    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      _tokenRefreshSub =
          FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
        _currentToken = newToken;
        _registeredForUserId = null;
        if (_session != null && _session!.signedIn) {
          unawaited(syncToken(_session!));
        }
      });

      _foregroundSub =
          FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
      _openedAppSub =
          FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

      final initialMessage =
          await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) {
        _handleNotificationTap(initialMessage);
      }

      if (session.signedIn) {
        await syncToken(session);
      }
    } catch (e) {
      debugPrint('FCM setup error: $e');
    }
  }

  Future<void> syncToken(Session session) async {
    _session = session;
    if (!_firebaseReady || kIsWeb || !session.signedIn || session.userId.isEmpty) {
      return;
    }
    try {
      _currentToken ??= await FirebaseMessaging.instance.getToken();
      if (_currentToken == null || _currentToken!.isEmpty) return;
      if (_registeredForUserId == session.userId) return;

      if (_registeredForUserId != null &&
          _registeredForUserId != session.userId) {
        try {
          await session.api.post('/api/notifications/tokens/unregister', {
            'userId': _registeredForUserId,
            'token': _currentToken,
          });
        } catch (_) {}
      }

      await session.api.post('/api/notifications/tokens/register', {
        'userId': session.userId,
        'token': _currentToken,
        'platform': defaultTargetPlatform.name.toLowerCase(),
        'deviceId': '${defaultTargetPlatform.name}_${session.userId}',
      });
      _registeredForUserId = session.userId;
    } catch (e) {
      debugPrint('FCM token sync failed: $e');
    }
  }

  Future<void> unregister(Session session) async {
    if (!_firebaseReady || kIsWeb) return;
    final token = _currentToken;
    if (token == null || token.isEmpty) return;
    final uid = session.userId.isNotEmpty
        ? session.userId
        : (_registeredForUserId ?? '');
    if (uid.isEmpty) return;

    try {
      await session.api.post('/api/notifications/tokens/unregister', {
        'userId': uid,
        'token': token,
      });
    } catch (e) {
      debugPrint('FCM token unregister failed: $e');
    } finally {
      _registeredForUserId = null;
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    final session = _session;
    if (session == null || !session.signedIn) return;

    final msgId = message.messageId ?? message.data['messageId']?.toString() ?? '';
    if (msgId.isNotEmpty) {
      if (_recentMessageIds.contains(msgId)) return;
      _recentMessageIds.add(msgId);
      if (_recentMessageIds.length > 100) {
        _recentMessageIds.remove(_recentMessageIds.first);
      }
    }

    final data = message.data;
    final senderId = data['senderId']?.toString() ?? '';
    final senderName = data['senderName']?.toString() ??
        message.notification?.title ??
        'Loop';
    final senderAvatar = data['senderAvatar']?.toString() ?? '';
    final preview = data['preview']?.toString() ??
        message.notification?.body ??
        'New message';

    unawaited(session.refreshNotifications());

    if (senderId.isNotEmpty && session.activeOpenChatUserId == senderId) {
      return;
    }

    unawaited(
        _showNativeNotification(senderName, preview, senderId, senderAvatar));
  }

  Future<void> _showNativeNotification(
      String title, String body, String senderId, String avatarUrl) async {
    if (kIsWeb) return;
    try {
      await _notifChannel.invokeMethod('showMessageNotification', {
        'id': senderId.isNotEmpty ? 'chat-$senderId' : title,
        'title': title,
        'body': body,
        'senderId': senderId,
        'avatarUrl': avatarUrl,
      });
    } catch (e) {
      debugPrint('Native notification error: $e');
    }
  }

  void _handleNotificationTap(RemoteMessage message) {
    final senderId = message.data['senderId']?.toString() ?? '';
    if (senderId.isNotEmpty && _session != null) {
      _session!.setPendingChatUserId(senderId);
    }
  }

  void dispose() {
    _tokenRefreshSub?.cancel();
    _foregroundSub?.cancel();
    _openedAppSub?.cancel();
  }
}
