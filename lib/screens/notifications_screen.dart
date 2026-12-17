import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../state/session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/story_avatar.dart';
import 'profile_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _tab = 'all';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final session = context.read<Session>();
      await session.refreshNotifications();
      await session.markNotificationsRead();
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final items = session.notifications.where((item) {
      if (_tab == 'all') return true;
      if (_tab == 'likes') return item.type == 'like';
      if (_tab == 'follows') return item.type == 'follow';
      return item.type == 'community' || item.type == 'comment';
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                for (final tab in const [
                  ['all', 'All'],
                  ['likes', 'Likes'],
                  ['follows', 'Follows'],
                  ['circles', 'Circles'],
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(tab[1]),
                      selected: _tab == tab[0],
                      onSelected: (_) => setState(() => _tab = tab[0]),
                      selectedColor: LoopColors.coral.withValues(alpha: 0.2),
                      backgroundColor: LoopColors.surface,
                      side: const BorderSide(color: LoopColors.border),
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _tab == tab[0] ? LoopColors.coral : LoopColors.text,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: LoopColors.coral,
              onRefresh: () async {
                await session.refreshNotifications();
                await session.markNotificationsRead();
              },
              child: _loading
                  ? const LoadingList()
                  : items.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 80),
                            EmptyState(
                              title: 'No notifications',
                              body:
                                  'Likes, follows and circle news from other people show up here. Your own actions never do.',
                              icon: Icons.notifications_none,
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) =>
                              _NotificationRow(item: items[index]),
                        ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item});

  final NotificationItem item;

  @override
  Widget build(BuildContext context) {
    final text = item.text.isNotEmpty
        ? item.text
        : item.type == 'follow'
            ? 'started following you.'
            : 'liked your post.';

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ProfileScreen(userId: item.actorId)),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: item.read ? LoopColors.surface : LoopColors.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: LoopColors.border),
        ),
        child: Row(
          children: [
            StoryAvatar(
              userId: item.actorId,
              imageUrl: item.actorAvatar,
              size: 44,
              initials: item.actorUsername,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(color: LoopColors.text, fontSize: 14, height: 1.35),
                  children: [
                    TextSpan(
                      text: item.actorUsername,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: ' $text'),
                  ],
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  prettyDate(item.createdAt),
                  style: const TextStyle(color: LoopColors.muted, fontSize: 11),
                ),
                if (!item.read)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: CircleAvatar(radius: 3.5, backgroundColor: LoopColors.coral),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
