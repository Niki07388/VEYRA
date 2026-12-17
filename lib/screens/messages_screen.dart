import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../state/session.dart';
import '../widgets/common.dart';
import 'chat_thread_screen.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final _search = TextEditingController();
  List<Conversation> _conversations = [];
  List<Profile> _people = [];
  bool _loading = true;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final session = context.read<Session>();
    if (session.userId.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        session.api.get('/api/conversations/user/${session.userId}'),
        session.api.get('/users/${session.userId}/following').catchError((_) => const []),
        session.api.get('/users/${session.userId}/followers').catchError((_) => const []),
      ]);
      if (!mounted) return;
      final followingList = (results[1] is List ? results[1] as List : const [])
          .whereType<Map>()
          .map((item) => Profile.fromJson(Map<String, dynamic>.from(item)))
          .where((p) => p.userId.isNotEmpty)
          .toList();
      final followerList = (results[2] is List ? results[2] as List : const [])
          .whereType<Map>()
          .map((item) => Profile.fromJson(Map<String, dynamic>.from(item)))
          .where((p) => p.userId.isNotEmpty)
          .toList();

      final followerIds = followerList.map((p) => p.userId).toSet();
      final friends = followingList
          .where((p) => p.userId != session.userId && followerIds.contains(p.userId))
          .toList();

      // Also keep profile map of any conversation partner from following/followers
      final knownById = <String, Profile>{
        for (final p in followingList) p.userId: p,
        for (final p in followerList) p.userId: p,
      };

      setState(() {
        _conversations = (results[0] is List ? results[0] as List : const [])
            .whereType<Map>()
            .map((item) => Conversation.fromJson(Map<String, dynamic>.from(item)))
            .where((item) => item.otherUserId.isNotEmpty)
            .toList();
        _people = friends.isNotEmpty
            ? friends
            : knownById.values.where((p) => p.userId != session.userId).toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  Profile? _person(String userId) {
    for (final person in _people) {
      if (person.userId == userId) return person;
    }
    return null;
  }

  List<Conversation> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _conversations;
    return _conversations.where((conversation) {
      final person = _person(conversation.otherUserId);
      final name = (person?.name ?? conversation.otherUserId).toLowerCase();
      final username = (person?.username ?? '').toLowerCase();
      final preview = conversation.lastMessage.toLowerCase();
      return name.contains(q) || username.contains(q) || preview.contains(q);
    }).toList();
  }

  List<Profile> get _activePeople {
    final seen = <String>{};
    final result = <Profile>[];
    for (final conversation in _conversations) {
      if (!seen.add(conversation.otherUserId)) continue;
      final person = _person(conversation.otherUserId);
      if (person != null) result.add(person);
      if (result.length >= 6) break;
    }
    return result;
  }

  Future<void> _openThread(Conversation conversation) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatThreadScreen(
          otherUserId: conversation.otherUserId,
          conversationId: conversation.conversationId,
          person: _person(conversation.otherUserId),
        ),
      ),
    );
    _load();
  }

  Future<void> _openPerson(Profile person) async {
    final existing =
        _conversations.where((item) => item.otherUserId == person.userId).toList();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatThreadScreen(
          otherUserId: person.userId,
          conversationId: existing.isEmpty ? null : existing.first.conversationId,
          person: person,
        ),
      ),
    );
    if (mounted) _load();
  }

  Future<void> _startNewChat() async {
    final p = context.loopColors;
    final choice = await showModalBottomSheet<Profile>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(LoopRadius.lg)),
      ),
      builder: (sheetContext) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: LoopSpace.sm),
              decoration: BoxDecoration(
                color: p.border,
                borderRadius: BorderRadius.circular(LoopRadius.pill),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(LoopSpace.md),
              child: Text('Start a chat', style: LoopType.h3.copyWith(color: p.text)),
            ),
            Divider(height: 1, color: p.border),
            Expanded(
              child: _people.isEmpty
                  ? const EmptyState(title: 'No people loaded')
                  : ListView.builder(
                      itemCount: _people.length,
                      itemBuilder: (context, index) {
                        final person = _people[index];
                        return ListTile(
                          leading: LoopAvatar(
                            url: person.avatar,
                            size: 42,
                            initials: person.username,
                          ),
                          title: Text(person.name, style: TextStyle(color: p.text)),
                          subtitle: Text(
                            '@${person.username}',
                            style: TextStyle(color: p.textMuted),
                          ),
                          onTap: () => Navigator.pop(context, person),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    await _openPerson(choice);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final session = context.watch<Session>();
    final width = MediaQuery.of(context).size.width;
    final side = width > 720 ? (width - 640) / 2 : LoopSpace.md;
    final filtered = _filtered;
    final active = _activePeople;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(side, LoopSpace.xs, side, LoopSpace.sm),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Chats',
                  style: LoopType.h2.copyWith(
                    color: p.text,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: 'Start a new chat',
                child: GestureDetector(
                  onTap: _startNewChat,
                  child: Container(
                    width: loopTapTarget,
                    height: loopTapTarget,
                    decoration: BoxDecoration(
                      color: p.surfaceAlt,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.border),
                    ),
                    alignment: Alignment.center,
                    child: Icon(Icons.add, size: 22, color: p.text),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(side, 0, side, LoopSpace.sm),
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(LoopRadius.md),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                Icon(Icons.search, size: 20, color: p.textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (value) => setState(() => _query = value),
                    style: LoopType.bodyText.copyWith(color: p.text),
                    decoration: InputDecoration(
                      hintText: 'Search chats',
                      hintStyle: LoopType.bodyText.copyWith(color: p.textMuted),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                if (_query.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _search.clear();
                      setState(() => _query = '');
                    },
                    child: Icon(Icons.close, size: 18, color: p.textMuted),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const LoadingList()
              : _error != null
                  ? ErrorState(message: _error!, onRetry: _load)
                  : ListView(
                      padding: EdgeInsets.fromLTRB(side, 0, side, 112),
                      children: [
                        if (active.isNotEmpty && _query.isEmpty) ...[
                          SectionTitle('Active now'),
                          SizedBox(
                            height: 82,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: active.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 14),
                              itemBuilder: (context, index) {
                                final person = active[index];
                                return GestureDetector(
                                  onTap: () => _openPerson(person),
                                  behavior: HitTestBehavior.opaque,
                                  child: SizedBox(
                                    width: 58,
                                    child: Column(
                                      children: [
                                        _ChatAvatar(
                                          url: person.avatar,
                                          size: 52,
                                          initials: person.username,
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          person.name.split(' ').first,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: LoopType.caption.copyWith(
                                            color: p.text,
                                            fontSize: 10.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: LoopSpace.xs),
                        ],
                        if (filtered.isEmpty)
                          SizedBox(
                            height: 340,
                            child: EmptyState(
                              title: _query.isEmpty
                                  ? 'No conversations yet'
                                  : 'No chats match your search',
                              body: _query.isEmpty
                                  ? (session.following.isEmpty
                                      ? 'Follow people first, then start a chat.'
                                      : 'Start a chat with someone you follow.')
                                  : 'Try another name.',
                              icon: Icons.chat_bubble_outline,
                              action: _query.isEmpty
                                  ? LoopPrimaryButton(
                                      label: 'New chat',
                                      icon: Icons.arrow_forward,
                                      onTap: _startNewChat,
                                    )
                                  : null,
                            ),
                          )
                        else
                          for (final conversation in filtered)
                            _ConversationTile(
                              conversation: conversation,
                              person: _person(conversation.otherUserId),
                              unread: session.isConversationUnread(conversation),
                              onTap: () => _openThread(conversation),
                            ),
                      ],
                    ),
        ),
      ],
    );
  }
}

/// Rounded-square avatar used by the Chats list, as in the design.
class _ChatAvatar extends StatelessWidget {
  const _ChatAvatar({
    required this.url,
    required this.initials,
    this.size = 52,
    this.radius = 17,
  });

  final String url;
  final String initials;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final fallback = Container(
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: url.isEmpty
            ? fallback
            : url.startsWith('assets/')
                ? Image.asset(url, fit: BoxFit.cover)
                : Image.network(
                    url,
                    fit: BoxFit.cover,
                    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                    errorBuilder: (_, __, ___) => fallback,
                    loadingBuilder: (_, child, progress) =>
                        progress == null ? child : fallback,
                  ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.person,
    required this.onTap,
    this.unread = false,
  });

  final Conversation conversation;
  final Profile? person;
  final VoidCallback onTap;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final name = person?.name ?? conversation.otherUserId;
    final text = conversation.lastMessage.isEmpty ? 'Say hello' : conversation.lastMessage;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(LoopRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            _ChatAvatar(
              url: person?.avatar ?? '',
              initials: person?.username ?? conversation.otherUserId,
            ),
            const SizedBox(width: LoopSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LoopType.label.copyWith(
                      color: p.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LoopType.caption.copyWith(
                      color: unread ? p.text : p.textMuted,
                      fontSize: 13,
                      fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: LoopSpace.xs),
            if (unread)
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(color: p.coral, shape: BoxShape.circle),
              )
            else
              Text(
                prettyDate(conversation.lastMessageAt),
                style: LoopType.caption.copyWith(
                  color: p.textMuted,
                  fontSize: 11,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

