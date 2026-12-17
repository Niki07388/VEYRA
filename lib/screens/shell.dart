import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../design/brand.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../state/session.dart';
import '../widgets/common.dart';
import 'camera_screen.dart';
import 'communities_screen.dart';
import 'create_post_sheet.dart';
import 'explore_screen.dart';
import 'home_screen.dart';
import 'messages_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'reels_screen.dart';
import 'settings_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  int _feedRefresh = 0;

  static const _destinations = [
    _Destination('Home', LoopGlyph.home),
    _Destination('Explore', LoopGlyph.explore),
    _Destination('Reels', LoopGlyph.reels),
    _Destination('Chats', LoopGlyph.chat),
    _Destination('Profile', LoopGlyph.profile),
  ];

  void _openProfile(String userId) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProfileScreen(userId: userId)),
    );
  }

  Future<void> _create() async {
    final made = await showCreatePostSheet(context);
    if (made && mounted) setState(() => _feedRefresh++);
  }

  Future<void> _openCamera([String mode = 'photo']) async {
    final made = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => CameraScreen(initialMode: mode),
      ),
    );
    if (made == true && mounted) setState(() => _feedRefresh++);
  }

  List<Widget> get _pages => [
        _SwipeLeftToCamera(
          onSwipeLeft: _openCamera,
          child: HomeScreen(
            key: ValueKey('home-$_feedRefresh'),
            onOpenProfile: _openProfile,
            onOpenCamera: _openCamera,
            isTabActive: _index == 0,
          ),
        ),
        ExploreScreen(onOpenProfile: _openProfile),
        ReelsScreen(
          key: ValueKey('reels-$_feedRefresh'),
          onCreate: _create,
          onOpenProfile: _openProfile,
          isTabActive: _index == 2,
        ),
        const MessagesScreen(),
        ProfileScreen(
          userId: null,
          onOpenSettings: () => _push(const SettingsScreen()),
        ),
      ];

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final session = context.watch<Session>();
    if (session.pendingChatUserId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final target = session.consumePendingChatUserId();
        if (target != null) {
          Navigator.of(context).popUntil((route) => route.isFirst);
          setState(() => _index = 3);
        }
      });
    }
    final wide = MediaQuery.of(context).size.width >= 900;
    final body = IndexedStack(index: _index, children: _pages);
    final showTopBar = _index != 2;

    final topBar = _TopBar(
      onNotifications: () => _push(const NotificationsScreen()),
      onCircles: () => _push(const CommunitiesScreen()),
      onCreate: _create,
      unread: session.unread,
      avatar: session.me?.avatar ?? '',
      initials: session.me?.username ?? 'you',
      onAvatar: () => setState(() => _index = 4),
    );

    if (wide) {
      return Scaffold(
        backgroundColor: p.bg,
        body: Row(
          children: [
            _SideRail(
              index: _index,
              onSelect: (value) => setState(() => _index = value),
            ),
            VerticalDivider(width: 1, color: p.border),
            Expanded(
              child: Column(
                children: [
                  if (showTopBar) topBar,
                  Expanded(child: body),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (showTopBar) topBar,
            Expanded(child: body),
          ],
        ),
      ),
      bottomNavigationBar: _BottomBar(
        index: _index,
        onSelect: (value) => setState(() => _index = value),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.onNotifications,
    required this.onCircles,
    required this.onCreate,
    required this.unread,
    required this.avatar,
    required this.initials,
    required this.onAvatar,
  });

  final VoidCallback onNotifications;
  final VoidCallback onCircles;
  final VoidCallback onCreate;
  final int unread;
  final String avatar;
  final String initials;
  final VoidCallback onAvatar;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: LoopSpace.sm),
      child: Row(
        children: [
          const SizedBox(width: LoopSpace.xxs),
          const LoopWordmark(size: 24),
          const Spacer(),
          LoopIconButton(
            glyph: LoopGlyph.notifications,
            tooltip: 'Notifications',
            badge: unread,
            onTap: onNotifications,
          ),
          const SizedBox(width: LoopSpace.xxs),
          Semantics(
            button: true,
            label: 'Create a post',
            child: GestureDetector(
              onTap: onCreate,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.coral,
                  shape: BoxShape.circle,
                  boxShadow: loopShadow(p),
                ),
                alignment: Alignment.center,
                child: LoopIcon(
                  LoopGlyph.create,
                  size: 20,
                  active: true,
                  color: p.onCoral,
                ),
              ),
            ),
          ),
          const SizedBox(width: LoopSpace.xxs),
          GestureDetector(
            onTap: onAvatar,
            child: LoopAvatar(url: avatar, size: 36, initials: initials),
          ),
          const SizedBox(width: LoopSpace.xxs),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(LoopSpace.sm, 0, LoopSpace.sm, LoopSpace.sm),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: LoopSpace.xxs),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(LoopRadius.pill),
            border: Border.all(color: p.border),
            boxShadow: loopShadow(p, lifted: true),
          ),
          child: Row(
            children: [
              for (var i = 0; i < _AppShellState._destinations.length; i++)
                Expanded(
                  child: _NavItem(
                    destination: _AppShellState._destinations[i],
                    selected: index == i,
                    onTap: () => onSelect(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _Destination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(LoopRadius.pill),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: context.loopMotion,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? p.coralSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(LoopRadius.pill),
              ),
              child: LoopIcon(
                destination.glyph,
                size: 22,
                active: selected,
                color: selected ? p.coral : p.textMuted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              destination.label,
              style: LoopType.caption.copyWith(
                color: selected ? p.coral : p.textMuted,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SideRail extends StatelessWidget {
  const _SideRail({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Container(
      width: 84,
      color: p.surface,
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: LoopSpace.md),
              child: LoopMark(size: 30),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: LoopSpace.xs),
                children: [
                  for (var i = 0; i < _AppShellState._destinations.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 10),
                      child: InkWell(
                        onTap: () => onSelect(i),
                        borderRadius: BorderRadius.circular(LoopRadius.md),
                        child: Container(
                          height: 56,
                          decoration: BoxDecoration(
                            color: index == i ? p.coralSoft : Colors.transparent,
                            borderRadius: BorderRadius.circular(LoopRadius.md),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              LoopIcon(
                                _AppShellState._destinations[i].glyph,
                                size: 22,
                                active: index == i,
                                color: index == i ? p.coral : p.textMuted,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _AppShellState._destinations[i].label,
                                style: LoopType.caption.copyWith(
                                  color: index == i ? p.coral : p.textMuted,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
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
        ),
      ),
    );
  }
}

class _Destination {
  const _Destination(this.label, this.glyph);

  final String label;
  final LoopGlyph glyph;
}

/// Opens the camera when the home feed is swiped to the left.
class _SwipeLeftToCamera extends StatelessWidget {
  const _SwipeLeftToCamera({required this.child, required this.onSwipeLeft});

  final Widget child;
  final VoidCallback onSwipeLeft;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -300) onSwipeLeft();
      },
      child: child,
    );
  }
}
