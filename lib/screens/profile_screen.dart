import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/models.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../state/session.dart';
import '../widgets/common.dart';
import '../widgets/post_card.dart';
import '../widgets/story_avatar.dart';
import 'settings_screen.dart';

/// Extra scroll room so the floating bottom bar never covers the last card.
const double loopBarClearance = 112;

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.userId,
    this.onOpenSettings,
  });

  final String? userId;
  final VoidCallback? onOpenSettings;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Profile? _profile;
  List<Post> _posts = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final session = context.read<Session>();
    final id = widget.userId ?? session.userId;
    if (id.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        session.api.post('/user/profile', {'userId': id}),
        session.api.get('/posts/user/$id'),
      ]);
      if (!mounted) return;
      unawaited(session.fetchUserStories(id));
      final profile = results[0] is Map
          ? Profile.fromJson(Map<String, dynamic>.from(results[0] as Map))
          : null;
      final posts = Post.list(results[1]);
      if (profile != null) {
        for (final post in posts) {
          if (post.author.username == profile.userId) {
            post.author = profile.asAuthor;
          }
        }
      }
      setState(() {
        _profile = profile;
        _posts = posts;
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

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final session = context.watch<Session>();
    final profile = _profile;
    final isMe = (widget.userId ?? session.userId) == session.userId;
    final following = session.isFollowing(widget.userId ?? '');
    final width = MediaQuery.of(context).size.width;
    final side = width > 720 ? (width - 640) / 2 : LoopSpace.md;

    if (_loading) return const LoadingList();
    if (_error != null) {
      return ErrorState(message: _error!, onRetry: _load);
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(side, LoopSpace.xs, side, loopBarClearance),
      children: [
        Row(
          children: [
            Text(
              isMe ? 'Your profile' : 'Profile',
              style: LoopType.h3.copyWith(color: p.text),
            ),
            const Spacer(),
            if (isMe)
              LoopIconButton(
                glyph: LoopGlyph.more,
                tooltip: 'Settings',
                onTap: widget.onOpenSettings ??
                    () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const SettingsScreen()),
                        ),
              ),
          ],
        ),
        const SizedBox(height: LoopSpace.xxs),
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(LoopRadius.lg),
            border: Border.all(color: p.border),
            boxShadow: loopShadow(p, lifted: true),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _Cover(
                userId: profile?.userId ?? widget.userId ?? session.userId,
                avatar: profile?.avatar ?? '',
                initials: profile?.username ?? '?',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  LoopSpace.md,
                  0,
                  LoopSpace.md,
                  LoopSpace.md,
                ),
                child: Column(
                  children: [
                    Text(
                      profile?.name ?? 'Your name',
                      textAlign: TextAlign.center,
                      style: LoopType.h2.copyWith(color: p.text),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '@${profile?.username ?? ''}',
                      style: LoopType.caption.copyWith(
                        color: p.textMuted,
                        fontSize: 13,
                      ),
                    ),
                    if ((profile?.bio ?? '').isNotEmpty) ...[
                      const SizedBox(height: LoopSpace.xs),
                      Text(
                        profile!.bio,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: LoopType.bodyText.copyWith(color: p.text),
                      ),
                    ],
                    const SizedBox(height: LoopSpace.md),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: LoopSpace.sm),
                      decoration: BoxDecoration(
                        color: p.surfaceAlt,
                        borderRadius: BorderRadius.circular(LoopRadius.md),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _Stat('Posts', profile?.postsCount ?? _posts.length),
                          _Stat('Friends', profile?.followersCount ?? 0),
                          _Stat('Following', profile?.followingCount ?? 0),
                        ],
                      ),
                    ),
                    const SizedBox(height: LoopSpace.md),
                    if (isMe)
                      Row(
                        children: [
                          Expanded(
                            child: _PillButton(
                              label: 'Edit profile',
                              filled: true,
                              onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Profile editing comes next.'),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: LoopSpace.xs),
                          Expanded(
                            child: _PillButton(
                              label: 'Share profile',
                              onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('A share link comes next.'),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: _PillButton(
                              label: following ? 'Following' : 'Follow',
                              filled: !following,
                              onTap: () => session.toggleFollow(widget.userId ?? ''),
                            ),
                          ),
                          const SizedBox(width: LoopSpace.xs),
                          Expanded(
                            child: _PillButton(
                              label: 'Message',
                              onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Start this chat in the Chat tab.'),
                                ),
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
        ),
        if (_posts.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: LoopSpace.xl),
            child: EmptyState(
              title: 'No posts yet',
              body: 'Shared moments will show up here.',
              icon: Icons.grid_view_outlined,
              action: isMe
                  ? LoopPrimaryButton(
                      label: 'Create a moment',
                      icon: Icons.arrow_forward,
                      onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Use the coral plus button above.')),
                      ),
                    )
                  : null,
            ),
          )
        else ...[
          const SectionTitle('Posts'),
          for (final post in _posts)
            PostCard(
              key: ValueKey(post.postId),
              post: post,
              compact: true,
              onOpenProfile: (id) => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => ProfileScreen(userId: id)),
              ),
            ),
        ],
      ],
    );
  }
}

/// A soft coral band with the avatar sitting half over it.
class _Cover extends StatelessWidget {
  const _Cover({
    required this.userId,
    required this.avatar,
    required this.initials,
  });

  final String userId;
  final String avatar;
  final String initials;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return SizedBox(
      height: 136,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 94,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [p.coral.withValues(alpha: 0.9), p.coralSoft],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              alignment: Alignment.topRight,
              padding: const EdgeInsets.all(LoopSpace.sm),
              child: Icon(
                Icons.auto_awesome,
                size: 16,
                color: p.navy.withValues(alpha: 0.28),
              ),
            ),
          ),
          StoryAvatar(
            userId: userId,
            imageUrl: avatar,
            size: 88,
            initials: initials,
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Column(
      children: [
        Text(
          '$value',
          style: LoopType.h3.copyWith(color: p.text, fontSize: 19),
        ),
        Text(
          label,
          style: LoopType.caption.copyWith(color: p.textMuted, fontSize: 11.5),
        ),
      ],
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: filled ? p.coral : p.surfaceAlt,
          borderRadius: BorderRadius.circular(LoopRadius.pill),
          border: Border.all(color: filled ? p.coral : p.border),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: LoopType.label.copyWith(
            color: filled ? p.onCoral : p.text,
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}
