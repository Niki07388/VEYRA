import 'dart:async';
import 'dart:convert';
import 'dart:io' show WebSocket;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../core/notifications/fcm_service.dart';

class Session extends ChangeNotifier with WidgetsBindingObserver {
  static const _notifChannel = MethodChannel('com.example.loop/notifications');
  /// Laptop address on the demo Wi-Fi. Used when no address is saved.
  static const String _lanDefault = 'http://10.12.67.10:8080';

  final ApiClient api = ApiClient();
  String apiBaseUrl = '';

  SharedPreferences? _prefs;
  bool ready = false;
  bool busy = false;
  String? token;
  Profile? me;
  List<String> following = [];
  Set<String> liked = {};
  Map<String, List<Story>> activeStoriesByUser = {};
  Set<String> viewedStoryIds = {};
  List<NotificationItem> notifications = [];
  int unread = 0;

  bool notifyLikes = true;
  bool notifyFollows = true;
  bool notifyCircles = false;
  bool quietHours = false;
  double textScale = 1.0;
  ThemeMode themeMode = ThemeMode.dark;
  bool reduceMotion = false;
  bool onboarded = true;
  List<String> interests = [];

  Timer? _pollTimer;
  WebSocket? _ws;
  Timer? _wsReconnectTimer;
  Timer? _wsHeartbeatTimer;
  int _wsReconnectAttempts = 0;
  bool _wsConnecting = false;
  bool _appInBackground = false;
  String? activeOpenChatUserId;
  String? pendingChatUserId;

  void setPendingChatUserId(String userId) {
    if (userId.isEmpty) return;
    pendingChatUserId = userId;
    notifyListeners();
  }

  String? consumePendingChatUserId() {
    final target = pendingChatUserId;
    pendingChatUserId = null;
    return target;
  }
  Map<String, int> seenConversationAt = {};
  final Map<String, int> _notifiedConvAt = {};
  final StreamController<ChatMessage> _chatStream = StreamController<ChatMessage>.broadcast();
  Stream<ChatMessage> get incomingChatMessages => _chatStream.stream;
  final StreamController<ChatReadReceipt> _readReceiptStream = StreamController<ChatReadReceipt>.broadcast();
  Stream<ChatReadReceipt> get incomingReadReceipts => _readReceiptStream.stream;

  String get userId => me?.userId ?? '';
  bool get signedIn => token != null && token!.isNotEmpty;
  Author? get meAsAuthor => me?.asAuthor;

  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    _prefs = await SharedPreferences.getInstance();
    token = _prefs!.getString('loop_token');
    textScale = _prefs!.getDouble('loop_text_scale') ?? 1.0;
    notifyLikes = _prefs!.getBool('loop_notify_likes') ?? true;
    notifyFollows = _prefs!.getBool('loop_notify_follows') ?? true;
    notifyCircles = _prefs!.getBool('loop_notify_circles') ?? false;
    quietHours = _prefs!.getBool('loop_quiet_hours') ?? false;
    const fromDefine = String.fromEnvironment('API_BASE');
    final stored = _prefs!.getString('loop_api_base') ?? '';
    final candidates = <String>[];
    void add(String value) {
      final v = value.trim();
      if (v.isNotEmpty && !candidates.contains(v)) candidates.add(v);
    }

    // The saved address first. If it does not answer (for example after a
    // Wi-Fi or IP change), try the built-in address and the web host.
    add(stored);
    add(fromDefine);
    add(_lanDefault);
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host.isNotEmpty) add('${Uri.base.scheme}://$host:8080');
    }
    var resolved = '';
    for (final candidate in candidates) {
      api.setBaseUrl(candidate);
      if (await api.reachable()) {
        resolved = candidate;
        break;
      }
    }
    if (resolved.isNotEmpty) {
      api.setBaseUrl(resolved);
      apiBaseUrl = resolved;
      if (stored != resolved) {
        await _prefs!.setString('loop_api_base', resolved);
      }
    } else if (stored.isNotEmpty) {
      // Nothing answered. Clear the saved address so the login screen asks
      // for a new one.
      await _prefs!.remove('loop_api_base');
    }
    reduceMotion = _prefs!.getBool('loop_reduce_motion') ?? false;
    themeMode = switch (_prefs!.getString('loop_theme_mode')) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };

    if (token != null && token!.isNotEmpty) {
      api.token = token;
      try {
        final data = await api.get('/auth/me');
        if (data is Map) {
          me = Profile.fromJson(Map<String, dynamic>.from(data));
          api.userId = me!.userId;
          await _loadLocalUserData();
          _startPolling();
          _connectWebSocket();
        } else {
          await _clearToken();
        }
      } catch (_) {
        await _clearToken();
      }
    }
    ready = true;
    notifyListeners();
  }

  Future<void> _loadLocalUserData() async {
    final id = userId;
    if (id.isEmpty) return;
    onboarded = _prefs!.getBool('loop_onboarded_$id') ?? true;
    interests = [..._prefs!.getStringList('loop_interests_$id') ?? <String>[]];
    liked = {..._prefs!.getStringList('loop_liked_$id') ?? <String>[]};
    viewedStoryIds = {..._prefs!.getStringList('loop_viewed_stories_$id') ?? <String>[]};
    following = [..._prefs!.getStringList('loop_following_$id') ?? <String>[]];
    seenConversationAt = _decodeSeenMap(_prefs!.getString('loop_seen_convs_$id'));
    if (!kIsWeb) {
      unawaited(_notifChannel.invokeMethod('requestPermission').catchError((_) {}));
    }
    unawaited(loadFollowing());
    unawaited(refreshStories());
    unawaited(refreshNotifications());
  }

  Future<void> _clearToken() async {
    token = null;
    me = null;
    api.token = null;
    api.userId = null;
    activeStoriesByUser = {};
    viewedStoryIds = {};
    seenConversationAt = {};
    _pollTimer?.cancel();
    _wsReconnectTimer?.cancel();
    _wsHeartbeatTimer?.cancel();
    _ws?.close();
    _ws = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appInBackground =
        state == AppLifecycleState.paused || state == AppLifecycleState.inactive;
    if (state == AppLifecycleState.resumed && signedIn) {
      if (_ws == null) {
        _wsReconnectAttempts = 0;
        _connectWebSocket();
      }
      unawaited(refreshNotifications());
    }
  }

  Map<String, int> _decodeSeenMap(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry('$k', v is num ? v.toInt() : 0));
      }
    } catch (_) {}
    return {};
  }

  bool isConversationUnread(Conversation c) {
    if (c.lastMessage.isEmpty) return false;
    if (c.lastMessageSenderId == userId) return false;
    final msgMs = c.lastMessageAt?.millisecondsSinceEpoch ?? 0;
    final seenMs = seenConversationAt[c.conversationId] ?? 0;
    return msgMs > seenMs;
  }

  void markConversationSeen(String conversationId, int timestampMs) {
    if (conversationId.isEmpty) return;
    final effectiveMs =
        timestampMs > 0 ? timestampMs : DateTime.now().millisecondsSinceEpoch;
    final prev = seenConversationAt[conversationId] ?? 0;
    if (effectiveMs <= prev) return;
    seenConversationAt = {...seenConversationAt, conversationId: effectiveMs};
    if (userId.isNotEmpty) {
      _prefs?.setString('loop_seen_convs_$userId', jsonEncode(seenConversationAt));
    }
    notifyListeners();
  }

  Future<void> _showNativeMessageNotification(
      String fromUser, String content) async {
    if (kIsWeb) return;
    String title = fromUser;
    String avatarUrl = '';
    try {
      final data = await api
          .post('/user/profile', {'userId': fromUser})
          .timeout(const Duration(seconds: 2));
      if (data is Map) {
        final profile = Profile.fromJson(Map<String, dynamic>.from(data));
        if (profile.fullName.isNotEmpty) {
          title = profile.fullName;
        } else if (profile.username.isNotEmpty) {
          title = profile.username;
        }
        avatarUrl = profile.avatar;
      }
    } catch (_) {}
    try {
      await _notifChannel.invokeMethod('showMessageNotification', {
        'id': 'chat-$fromUser',
        'title': title,
        'body': content,
        'senderId': fromUser,
        'avatarUrl': avatarUrl,
      });
    } catch (_) {}
  }

  void _connectWebSocket() {
    if (kIsWeb || userId.isEmpty || apiBaseUrl.isEmpty || _wsConnecting) return;
    _wsReconnectTimer?.cancel();
    _wsConnecting = true;
    final wsBase = apiBaseUrl
        .replaceFirst('https://', 'wss://')
        .replaceFirst('http://', 'ws://');
    final uri = '$wsBase/ws/chat?userId=${Uri.encodeComponent(userId)}';
    WebSocket.connect(uri).timeout(const Duration(seconds: 6)).then((socket) {
      _wsConnecting = false;
      _wsReconnectAttempts = 0;
      _ws = socket;
      socket.add('CONNECT|$userId');
      _wsHeartbeatTimer?.cancel();
      _wsHeartbeatTimer = Timer.periodic(const Duration(seconds: 20), (_) {
        try {
          _ws?.add('PING');
        } catch (_) {
          _scheduleWsReconnect();
        }
      });
      socket.listen(
        (data) {
          if (data is! String || data == 'PONG') return;
          if (data.startsWith('READ|')) {
            final parts = data.split('|');
            if (parts.length >= 3) {
              _readReceiptStream.add(ChatReadReceipt(
                conversationId: parts[1],
                messageId: parts[2],
              ));
            }
            return;
          }
          if (data.startsWith('MESSAGE|')) {
            final parts = data.split('|');
            if (parts.length >= 4) {
              final fromUser = parts[1];
              final content = parts.sublist(3).join('|');
              _chatStream.add(ChatMessage(
                id: 'ws-${DateTime.now().microsecondsSinceEpoch}',
                text: content,
                mine: fromUser == userId,
                senderId: fromUser,
                createdAt: DateTime.now(),
              ));
              if (!FcmService.instance.isReady &&
                  fromUser != userId &&
                  (_appInBackground || activeOpenChatUserId != fromUser)) {
                unawaited(_showNativeMessageNotification(fromUser, content));
              }
            }
          } else if (data.startsWith('NOTIFICATION|')) {
            final parts = data.split('|');
            if (parts.length >= 4) {
              final type = parts[1];
              final actor = parts[2];
              final text = parts.sublist(3).join('|');
              if (type == 'chat' && activeOpenChatUserId == actor && !_appInBackground) {
                return;
              }
              notifications = [
                NotificationItem(
                  id: 'ws-${DateTime.now().millisecondsSinceEpoch}',
                  type: type,
                  actorId: actor,
                  actorUsername: actor,
                  actorAvatar: '',
                  text: text,
                  createdAt: DateTime.now(),
                ),
                ...notifications,
              ];
              unread += 1;
              notifyListeners();
            }
          }
        },
        onDone: _scheduleWsReconnect,
        onError: (_) => _scheduleWsReconnect(),
      );
    }).catchError((_) {
      _wsConnecting = false;
      _scheduleWsReconnect();
    });
  }

  void _scheduleWsReconnect() {
    _wsConnecting = false;
    _wsHeartbeatTimer?.cancel();
    _ws = null;
    if (!signedIn || kIsWeb) return;
    _wsReconnectTimer?.cancel();
    _wsReconnectAttempts += 1;
    final delaySec = (1 << (_wsReconnectAttempts - 1)).clamp(1, 15);
    _wsReconnectTimer = Timer(Duration(seconds: delaySec), _connectWebSocket);
  }

  List<Story> activeStoriesFor(String targetUserId) {
    if (targetUserId.isEmpty) return const [];
    final list = activeStoriesByUser[targetUserId];
    if (list == null || list.isEmpty) return const [];
    return list.where((s) => !s.isExpired).toList(growable: false);
  }

  bool hasActiveStory(String targetUserId) =>
      activeStoriesFor(targetUserId).isNotEmpty;

  bool hasUnseenStory(String targetUserId) {
    final active = activeStoriesFor(targetUserId);
    if (active.isEmpty) return false;
    return active.any((s) => !viewedStoryIds.contains(s.id));
  }

  void setStoriesFromFeed(List<Story> stories) {
    final grouped = <String, List<Story>>{};
    for (final s in stories) {
      if (s.userId.isEmpty || s.isExpired) continue;
      grouped.putIfAbsent(s.userId, () => []).add(s);
    }
    activeStoriesByUser = grouped;
    notifyListeners();
  }

  Future<void> refreshStories() async {
    if (userId.isEmpty) return;
    try {
      final data = await api.get('/stories', {'userId': userId});
      final items = data is Map ? data['stories'] : data;
      if (items is List) {
        final stories = items
            .whereType<Map>()
            .map((item) => Story.fromJson(Map<String, dynamic>.from(item)))
            .where((s) => !s.isExpired)
            .toList();
        setStoriesFromFeed(stories);
      }
    } catch (_) {}
  }

  Future<void> fetchUserStories(String targetUserId) async {
    if (targetUserId.isEmpty) return;
    try {
      final data = await api.get('/stories/user/$targetUserId');
      final items = data is Map ? data['stories'] : data;
      if (items is List) {
        final stories = items
            .whereType<Map>()
            .map((item) => Story.fromJson(Map<String, dynamic>.from(item)))
            .where((s) => !s.isExpired)
            .toList();
        activeStoriesByUser = {
          ...activeStoriesByUser,
          targetUserId: stories,
        };
        notifyListeners();
      }
    } catch (_) {}
  }

  void markStoryViewed(String storyId) {
    if (storyId.isEmpty || viewedStoryIds.contains(storyId)) return;
    viewedStoryIds = {...viewedStoryIds, storyId};
    if (userId.isNotEmpty) {
      _prefs?.setStringList('loop_viewed_stories_$userId', viewedStoryIds.toList());
    }
    notifyListeners();
  }

  Future<void> login(String username, String password) async {
    busy = true;
    notifyListeners();
    try {
      final data = await api.post('/auth/login', {
        'username': username.trim(),
        'password': password,
      });
      await _applyAuth(data);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> register(String username, String fullName, String password) async {
    busy = true;
    notifyListeners();
    try {
      final data = await api.post('/auth/register', {
        'username': username.trim(),
        'fullName': fullName.trim(),
        'password': password,
      });
      await _applyAuth(data);
      // A new account starts with onboarding.
      onboarded = false;
      await _prefs!.setBool('loop_onboarded_$userId', false);
      notifyListeners();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _applyAuth(dynamic data) async {
    if (data is! Map) throw ApiException(500, 'The server sent an empty session.');
    final json = Map<String, dynamic>.from(data);
    token = s(json['token']);
    if (token == null || token!.isEmpty) {
      throw ApiException(500, 'The server sent no token.');
    }
    api.token = token;
    me = Profile.fromJson(json);
    api.userId = me!.userId;
    await _prefs!.setString('loop_token', token!);
    await _prefs!.setString('loop_user_id', me!.userId);
    await _loadLocalUserData();
    _startPolling();
    unawaited(FcmService.instance.syncToken(this));
    notifyListeners();
  }

  Future<void> logout() async {
    await FcmService.instance.unregister(this);
    try {
      await api.post('/auth/logout');
    } catch (_) {
      // The local session is cleared even if the server is away.
    }
    _pollTimer?.cancel();
    await _clearToken();
    await _prefs?.remove('loop_token');
    notifications = [];
    unread = 0;
    following = [];
    liked = {};
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    onboarded = true;
    await _prefs?.setBool('loop_onboarded_$userId', true);
    notifyListeners();
  }

  Future<void> saveInterests(List<String> moods) async {
    interests = moods;
    await _prefs?.setStringList('loop_interests_$userId', moods);
    notifyListeners();
  }

  Future<void> loadProfile([String? id]) async {
    final target = id ?? userId;
    if (target.isEmpty) return;
    try {
      final data = await api.post('/user/profile', {'userId': target});
      if (data is Map) {
        final profile = Profile.fromJson(Map<String, dynamic>.from(data));
        if (target == userId) me = profile;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> loadFollowing() async {
    if (userId.isEmpty) return;
    try {
      final data = await api.get('/users/$userId/following');
      if (data is List) {
        following = data
            .map((item) => item is Map ? s(item['userId'] ?? item['username']) : s(item))
            .where((id) => id.isNotEmpty)
            .toList();
        await _prefs!.setStringList('loop_following_$userId', following);
        notifyListeners();
      }
    } catch (_) {}
  }

  bool isFollowing(String id) => id.isNotEmpty && id != userId && following.contains(id);

  bool isLiked(String postId) => liked.contains(postId);

  Future<void> toggleLike(Post post) async {
    if (userId.isEmpty) return;
    final id = post.postId;
    final wasLiked = liked.contains(id);
    if (wasLiked) {
      liked.remove(id);
      post.likesCount = (post.likesCount - 1).clamp(0, 1 << 30);
    } else {
      liked.add(id);
      post.likesCount += 1;
    }
    await _prefs!.setStringList('loop_liked_$userId', liked.toList());
    notifyListeners();

    try {
      await api.post('/posts/like', {'userId': userId, 'postId': id});
    } catch (_) {
      if (wasLiked) {
        liked.add(id);
        post.likesCount += 1;
      } else {
        liked.remove(id);
        post.likesCount = (post.likesCount - 1).clamp(0, 1 << 30);
      }
      await _prefs!.setStringList('loop_liked_$userId', liked.toList());
      notifyListeners();
    }
  }

  Future<void> toggleFollow(String targetId) async {
    if (userId.isEmpty || targetId.isEmpty || targetId == userId) return;
    final wasFollowing = following.contains(targetId);
    if (wasFollowing) {
      following.remove(targetId);
    } else {
      following.add(targetId);
    }
    notifyListeners();
    try {
      await api.post('/users/follow', {'userId': userId, 'targetUserId': targetId});
      await _prefs!.setStringList('loop_following_$userId', following);
    } catch (_) {
      if (wasFollowing) {
        following.add(targetId);
      } else {
        following.remove(targetId);
      }
      notifyListeners();
    }
  }

  // ---------- notifications ----------

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      unawaited(refreshNotifications());
      unawaited(_checkUnreadConversations());
    });
  }

  Future<void> _checkUnreadConversations() async {
    if (userId.isEmpty || kIsWeb) return;
    try {
      final data = await api.get('/api/conversations/user/$userId');
      if (data is! List) return;
      for (final raw in data.whereType<Map>()) {
        final conv = Conversation.fromJson(Map<String, dynamic>.from(raw));
        if (!isConversationUnread(conv)) continue;
        final msgMs = conv.lastMessageAt?.millisecondsSinceEpoch ?? 0;
        final prevNotified = _notifiedConvAt[conv.conversationId] ?? 0;
        if (msgMs <= prevNotified) continue;
        if (activeOpenChatUserId == conv.otherUserId && !_appInBackground) continue;
        _notifiedConvAt[conv.conversationId] = msgMs;
        await _showNativeMessageNotification(conv.otherUserId, conv.lastMessage);
      }
    } catch (_) {}
  }

  Future<void> refreshNotifications() async {
    if (userId.isEmpty) return;
    try {
      final list = await api.get('/notifications', {'userId': userId});
      final items = (list is List ? list : const [])
          .whereType<Map>()
          .map((item) => NotificationItem.fromJson(Map<String, dynamic>.from(item)))
          // A user never sees an event about their own action.
          .where((item) => item.actorId != userId)
          .toList();
      notifications = items;
      unread = items.where((item) => !item.read).length;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> markNotificationsRead() async {
    if (userId.isEmpty) return;
    try {
      await api.post('/notifications/read', null, {'userId': userId});
      for (final item in notifications) {
        item.read = true;
      }
      unread = 0;
      notifyListeners();
    } catch (_) {}
  }

  // ---------- device settings ----------

  Future<void> setApiBaseUrl(String value) async {
    final v = value.trim();
    if (v.isEmpty) return;
    api.setBaseUrl(v);
    apiBaseUrl = v;
    await _prefs?.setString('loop_api_base', v);
    notifyListeners();
  }

  Future<void> setTextScale(double value) async {
    textScale = value;
    await _prefs?.setDouble('loop_text_scale', value);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    final name = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    await _prefs?.setString('loop_theme_mode', name);
    notifyListeners();
  }

  Future<void> setReduceMotion(bool value) async {
    reduceMotion = value;
    await _prefs?.setBool('loop_reduce_motion', value);
    notifyListeners();
  }

  Future<void> setFlag(String key, bool value) async {
    switch (key) {
      case 'likes':
        notifyLikes = value;
        break;
      case 'follows':
        notifyFollows = value;
        break;
      case 'circles':
        notifyCircles = value;
        break;
      case 'quiet':
        quietHours = value;
        break;
    }
    await _prefs?.setBool('loop_$key', value);
    notifyListeners();
  }
}
