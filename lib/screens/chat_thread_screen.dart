import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../state/session.dart';
import '../widgets/common.dart';
import 'profile_screen.dart';

class ChatThreadScreen extends StatefulWidget {
  const ChatThreadScreen({
    super.key,
    required this.otherUserId,
    this.conversationId,
    this.person,
  });

  final String otherUserId;
  final String? conversationId;
  final Profile? person;

  @override
  State<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends State<ChatThreadScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();
  List<ChatMessage> _messages = [];
  bool _loading = true;
  bool _sending = false;
  String? _conversationId;
  Timer? _refreshTimer;
  StreamSubscription<ChatMessage>? _wsSub;
  StreamSubscription<ChatReadReceipt>? _readReceiptSub;
  ChatMessage? _replyTo;
  final Map<String, Set<String>> _reactions = {};
  final Set<String> _heartAnimating = {};
  bool _atBottom = true;
  bool _markingRead = false;
  final Set<String> _readMessageIds = <String>{};

  @override
  void initState() {
    super.initState();
    _conversationId = widget.conversationId;
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      final pos = _scroll.position;
      _atBottom = pos.pixels >= pos.maxScrollExtent - 80;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      final session = context.read<Session>();
      _wsSub = session.incomingChatMessages.listen((msg) {
        if (msg.senderId == widget.otherUserId && mounted) {
          _load(silent: true);
          if (_atBottom) _scrollToEnd();
        }
      });
      _readReceiptSub = session.incomingReadReceipts.listen((receipt) {
        if (receipt.conversationId != _conversationId || !mounted) return;
        setState(() => _readMessageIds.add(receipt.messageId));
      });
    });
    _refreshTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted && !_sending) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _wsSub?.cancel();
    _readReceiptSub?.cancel();
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    final session = context.read<Session>();
    var id = _conversationId;
    try {
      if (id == null || id.isEmpty) {
        final found = await session.api.get('/api/conversations/find', {
          'user1': session.userId,
          'user2': widget.otherUserId,
        });
        if (found is Map) id = s(found['conversationId']);
        _conversationId = id;
      }
      if (id != null && id.isNotEmpty) {
        final data = await session.api.get('/api/conversations/$id/messages');
        final list = data is List ? data : (data is Map ? data['messages'] : null);
        final fetched = (list is List ? list : const [])
            .whereType<Map>()
            .map((item) => ChatMessage.fromJson(Map<String, dynamic>.from(item), session.userId))
            .toList();
        if (!mounted) return;
        setState(() {
          _messages = fetched;
          _loading = false;
        });
        if (!silent && _atBottom) _scrollToEnd();
        _markReadForUnread();
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    if (!silent) {
      setState(() => _loading = false);
    }
  }

  bool _isBackendId(String id) => int.tryParse(id.trim()) != null;

  void _updateSeen() {
    final session = context.read<Session>();
    final convId = _conversationId;
    if (convId == null || convId.isEmpty) return;
    final last = _messages.isNotEmpty ? _messages.last.createdAt : null;
    session.markConversationSeen(convId, last?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch);
  }

  Future<void> _markReadForUnread() async {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    final session = context.read<Session>();
    final convId = _conversationId;
    if (convId == null || convId.isEmpty || session.userId.isEmpty) return;

    final unreadIncoming = _messages
        .where((m) => !m.mine && !(m.read || _readMessageIds.contains(m.id)) && _isBackendId(m.id))
        .map((m) => m.id)
        .toList();
    if (unreadIncoming.isEmpty) {
      _updateSeen();
      return;
    }
    if (_markingRead) return;
    _markingRead = true;
    try {
      await session.api.post('/api/conversations/$convId/read', {
        'userId': session.userId,
        'messageIds': unreadIncoming,
      });
      if (!mounted) return;
      setState(() => _readMessageIds.addAll(unreadIncoming));
      _updateSeen();
    } catch (_) {}
    finally {
      _markingRead = false;
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    final session = context.read<Session>();
    if (text.isEmpty || session.userId.isEmpty || _sending) return;
    setState(() => _sending = true);
    _input.clear();
    final tempId = 'local-${DateTime.now().microsecondsSinceEpoch}';
    setState(() {
      _messages.add(ChatMessage(
        id: tempId,
        text: text,
        mine: true,
        senderId: session.userId,
        createdAt: DateTime.now(),
      ));
    });
    if (_atBottom) _scrollToEnd();
    try {
      await session.api.post('/chat/send', null, {
        'fromUser': session.userId,
        'toUser': widget.otherUserId,
        'message': text,
      });
      await _load(silent: true);
    } catch (error) {
      if (mounted) {
        setState(() => _messages.removeWhere((m) => m.id == tempId));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send message: $error')),
        );
      }
    }
    if (mounted) {
      setState(() {
        _sending = false;
        _replyTo = null;
      });
    }
  }

  Future<void> _sendHeart() async {
    final session = context.read<Session>();
    if (session.userId.isEmpty) return;
    await session.api.post('/chat/send', null, {
      'fromUser': session.userId,
      'toUser': widget.otherUserId,
      'message': '\u2764\ufe0f',
    });
    await _load(silent: true);
    if (_atBottom) _scrollToEnd();
  }

  String _dayLabel(DateTime? value) {
    if (value == null) return '';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(value.year, value.month, value.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'TODAY';
    if (diff == 1) return 'YESTERDAY';
    return '${value.day}/${value.month}/${value.year}';
  }

  void _toggleReaction(String messageId, String emoji) {
    setState(() {
      final set = _reactions.putIfAbsent(messageId, () => <String>{});
      if (set.contains(emoji)) {
        set.remove(emoji);
      } else {
        set.add(emoji);
      }
    });
  }

  void _onDoubleTap(ChatMessage msg) {
    setState(() => _heartAnimating.add(msg.id));
    _toggleReaction(msg.id, '\u2764\ufe0f');
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _heartAnimating.remove(msg.id));
    });
  }

  Future<void> _copyMessage(ChatMessage msg) async {
    await Clipboard.setData(ClipboardData(text: msg.text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied')));
  }

  void _showMessageActions(ChatMessage msg) {
    final p = context.loopColors;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(LoopRadius.lg)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.reply_outlined, color: p.text),
              title: Text('Reply', style: TextStyle(color: p.text)),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _replyTo = msg);
                _focus.requestFocus();
              },
            ),
            ListTile(
              leading: Icon(Icons.copy_outlined, color: p.text),
              title: Text('Copy', style: TextStyle(color: p.text)),
              onTap: () {
                Navigator.pop(ctx);
                _copyMessage(msg);
              },
            ),
            ListTile(
              leading: Icon(Icons.favorite_border, color: p.text),
              title: Text('React', style: TextStyle(color: p.text)),
              onTap: () {
                Navigator.pop(ctx);
                _toggleReaction(msg.id, '\u{1f602}');
              },
            ),
            if (msg.mine)
              ListTile(
                leading: Icon(Icons.delete_outline, color: p.coral),
                title: Text('Delete for me', style: TextStyle(color: p.coral)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _messages.removeWhere((m) => m.id == msg.id));
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openAttachmentSheet() async {
    final p = context.loopColors;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(LoopRadius.lg)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.photo_library_outlined, color: p.text),
              title: Text('Gallery', style: TextStyle(color: p.text)),
              onTap: () => Navigator.pop(ctx),
            ),
            ListTile(
              leading: Icon(Icons.camera_alt_outlined, color: p.text),
              title: Text('Camera', style: TextStyle(color: p.text)),
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }

  bool _isImageUrl(String text) {
    final t = text.trim().toLowerCase();
    if (!(t.startsWith('http://') || t.startsWith('https://'))) return false;
    return t.contains('.jpg') || t.contains('.jpeg') || t.contains('.png') ||
        t.contains('.gif') || t.contains('.webp') || t.contains('/image/upload/');
  }

  bool _isVideoUrl(String text) {
    final t = text.trim().toLowerCase();
    if (!(t.startsWith('http://') || t.startsWith('https://'))) return false;
    return t.contains('.mp4') || t.contains('.webm') || t.contains('.mov') ||
        t.contains('/video/upload/');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final person = widget.person;
    String? dayHeader;

    return Scaffold(
      backgroundColor: p.bg,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              height: 62,
              padding: const EdgeInsets.symmetric(horizontal: LoopSpace.xs),
              decoration: BoxDecoration(
                color: p.surface,
                border: Border(bottom: BorderSide(color: p.border)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: loopTapTarget,
                    height: loopTapTarget,
                    child: IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.chevron_left, color: p.text, size: 26),
                    ),
                  ),
                  LoopAvatar(
                    url: person?.avatar ?? '',
                    size: 38,
                    initials: person?.username ?? widget.otherUserId,
                  ),
                  const SizedBox(width: LoopSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          person?.name ?? widget.otherUserId,
                          overflow: TextOverflow.ellipsis,
                          style: LoopType.label.copyWith(
                            color: p.text,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Active now',
                          style: LoopType.caption.copyWith(
                            color: p.success,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: loopTapTarget,
                    height: loopTapTarget,
                    child: IconButton(
                      tooltip: 'Call',
                      onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Calls come later.')),
                      ),
                      icon: Icon(Icons.phone_outlined, color: p.text, size: 21),
                    ),
                  ),
                  SizedBox(
                    width: loopTapTarget,
                    height: loopTapTarget,
                    child: IconButton(
                      tooltip: 'Video call',
                      onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Video calls come later.')),
                      ),
                      icon: Icon(Icons.videocam_outlined, color: p.text, size: 21),
                    ),
                  ),
                  SizedBox(
                    width: loopTapTarget,
                    height: loopTapTarget,
                    child: IconButton(
                      tooltip: 'Info',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => ProfileScreen(userId: widget.otherUserId)),
                        );
                      },
                      icon: Icon(Icons.info_outline, color: p.text, size: 21),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const LoadingList()
                  : _messages.isEmpty
                      ? const EmptyState(
                          title: 'No messages yet',
                          body: 'Say hello to start the conversation.',
                          icon: Icons.waving_hand_outlined,
                        )
                      : ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(
                            LoopSpace.md,
                            LoopSpace.md,
                            LoopSpace.md,
                            LoopSpace.sm,
                          ),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) {
                            final message = _messages[index];
                            final label = _dayLabel(message.createdAt);
                            final showDay = label.isNotEmpty && label != dayHeader;
                            if (showDay) dayHeader = label;

                            final prev = index > 0 ? _messages[index - 1] : null;
                            final next = index < _messages.length - 1 ? _messages[index + 1] : null;
                            final isFirstInGroup = prev == null || prev.senderId != message.senderId;
                            final isLastInGroup = next == null || next.senderId != message.senderId;

                            final reactions = _reactions[message.id] ?? const <String>{};

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (showDay)
                                  Padding(
                                    padding: const EdgeInsets.only(top: LoopSpace.xs, bottom: LoopSpace.sm),
                                    child: Text(
                                      label,
                                      textAlign: TextAlign.center,
                                      style: LoopType.caption.copyWith(
                                        color: p.textMuted,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ),
                                GestureDetector(
                                  onDoubleTap: () => _onDoubleTap(message),
                                  onLongPress: () => _showMessageActions(message),
                                  child: Align(
                                    alignment: message.mine ? Alignment.centerRight : Alignment.centerLeft,
                                    child: Container(
                                      margin: EdgeInsets.only(
                                        top: isFirstInGroup ? 6 : 2,
                                        bottom: isLastInGroup ? 6 : 2,
                                        left: message.mine ? 60 : 0,
                                        right: message.mine ? 0 : 60,
                                      ),
                                      child: Column(
                                        crossAxisAlignment: message.mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            padding: _isImageUrl(message.text) || _isVideoUrl(message.text)
                                                ? const EdgeInsets.all(4)
                                                : const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                            constraints: const BoxConstraints(maxWidth: 280),
                                            decoration: BoxDecoration(
                                              color: message.mine ? p.coral : p.surface,
                                              borderRadius: BorderRadius.only(
                                                topLeft: Radius.circular(isFirstInGroup ? 18 : 6),
                                                topRight: Radius.circular(isFirstInGroup ? 18 : 6),
                                                bottomLeft: Radius.circular(message.mine ? (isLastInGroup ? 18 : 6) : (isLastInGroup ? 6 : 6)),
                                                bottomRight: Radius.circular(message.mine ? (isLastInGroup ? 6 : 6) : (isLastInGroup ? 18 : 6)),
                                              ),
                                              border: message.mine ? null : Border.all(color: p.border),
                                            ),
                                            child: _isImageUrl(message.text)
                                                ? ClipRRect(
                                                    borderRadius: BorderRadius.circular(14),
                                                    child: Image.network(
                                                      message.text.trim(),
                                                      width: 220,
                                                      fit: BoxFit.cover,
                                                      errorBuilder: (_, __, ___) => Text(
                                                        message.text,
                                                        style: LoopType.bodyText.copyWith(color: message.mine ? p.onCoral : p.text),
                                                      ),
                                                    ),
                                                  )
                                                : _isVideoUrl(message.text)
                                                    ? Stack(
                                                        alignment: Alignment.center,
                                                        children: [
                                                          Container(
                                                            width: 220,
                                                            height: 140,
                                                            color: p.surfaceAlt,
                                                            child: Icon(Icons.play_circle_fill, size: 44, color: p.coral),
                                                          ),
                                                        ],
                                                      )
                                                    : Text(
                                                        message.text,
                                                        style: LoopType.bodyText.copyWith(
                                                          color: message.mine ? p.onCoral : p.text,
                                                        ),
                                                      ),
                                          ),
                                          if (reactions.isNotEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 2),
                                              child: Wrap(
                                                spacing: 4,
                                                children: reactions
                                                    .map((e) => Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                          decoration: BoxDecoration(
                                                            color: p.surface,
                                                            borderRadius: BorderRadius.circular(LoopRadius.pill),
                                                            border: Border.all(color: p.border),
                                                          ),
                                                          child: Text(e, style: const TextStyle(fontSize: 12)),
                                                        ))
                                                    .toList(),
                                              ),
                                            ),
                                          if (_heartAnimating.contains(message.id))
                                            const Padding(
                                              padding: EdgeInsets.only(top: 2),
                                              child: Icon(Icons.favorite, color: Colors.redAccent, size: 18),
                                            ),
                                          if (message.mine && isLastInGroup)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 2, right: 2),
                                              child: (message.read || _readMessageIds.contains(message.id))
                                                  ? Text(
                                                      'Seen',
                                                      style: LoopType.caption.copyWith(
                                                        color: p.textMuted,
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    )
                                                  : Icon(Icons.done_all, size: 12, color: p.textMuted),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
            ),
            if (_replyTo != null)
              Container(
                padding: const EdgeInsets.fromLTRB(LoopSpace.sm, 6, LoopSpace.sm, 0),
                child: Row(
                  children: [
                    Container(
                      width: 3,
                      height: 34,
                      decoration: BoxDecoration(color: p.coral, borderRadius: BorderRadius.circular(2)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _replyTo!.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LoopType.caption.copyWith(color: p.textMuted, fontSize: 12),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, size: 16, color: p.textMuted),
                      onPressed: () => setState(() => _replyTo = null),
                    ),
                  ],
                ),
              ),
            Container(
              padding: EdgeInsets.fromLTRB(
                LoopSpace.sm,
                LoopSpace.xs,
                LoopSpace.sm,
                LoopSpace.sm + MediaQuery.of(context).viewInsets.bottom,
              ),
              decoration: BoxDecoration(
                color: p.surface,
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  GestureDetector(
                    onTap: _openAttachmentSheet,
                    child: Container(
                      width: loopTapTarget,
                      height: loopTapTarget,
                      decoration: BoxDecoration(color: p.surfaceAlt, shape: BoxShape.circle, border: Border.all(color: p.border)),
                      alignment: Alignment.center,
                      child: Icon(Icons.add, size: 22, color: p.text),
                    ),
                  ),
                  const SizedBox(width: LoopSpace.xs),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: LoopSpace.md, vertical: 4),
                      decoration: BoxDecoration(
                        color: p.surfaceAlt,
                        borderRadius: BorderRadius.circular(LoopRadius.pill),
                        border: Border.all(color: p.border),
                      ),
                      child: TextField(
                        controller: _input,
                        focusNode: _focus,
                        minLines: 1,
                        maxLines: 5,
                        style: LoopType.bodyText.copyWith(color: p.text),
                        decoration: InputDecoration(
                          hintText: 'Message\u2026',
                          hintStyle: LoopType.bodyText.copyWith(color: p.textMuted),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                  ),
                  const SizedBox(width: LoopSpace.xs),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _input,
                    builder: (context, value, _) {
                      final hasText = value.text.trim().isNotEmpty;
                      if (hasText) {
                        return GestureDetector(
                          onTap: _sending ? null : _send,
                          child: Container(
                            width: loopTapTarget,
                            height: loopTapTarget,
                            decoration: BoxDecoration(color: p.coral, shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: _sending
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2.2, color: p.onCoral),
                                  )
                                : Icon(Icons.arrow_upward_rounded, color: p.onCoral, size: 20),
                          ),
                        );
                      }
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: () {},
                            child: Container(
                              width: loopTapTarget,
                              height: loopTapTarget,
                              decoration: BoxDecoration(color: p.surfaceAlt, shape: BoxShape.circle, border: Border.all(color: p.border)),
                              alignment: Alignment.center,
                              child: Icon(Icons.camera_alt_outlined, size: 20, color: p.text),
                            ),
                          ),
                          const SizedBox(width: 2),
                          GestureDetector(
                            onTap: _sendHeart,
                            child: Container(
                              width: loopTapTarget,
                              height: loopTapTarget,
                              decoration: BoxDecoration(color: p.coral, shape: BoxShape.circle),
                              alignment: Alignment.center,
                              child: Icon(Icons.favorite, color: p.onCoral, size: 18),
                            ),
                          ),
                        ],
                      );
                    },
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
