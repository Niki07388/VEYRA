import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/models.dart';
import '../core/media/media_url_resolver.dart';
import '../design/tokens.dart';
import '../state/session.dart';
import '../widgets/common.dart';
import '../widgets/post_card.dart';
import '../widgets/story_avatar.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, this.onOpenProfile});

  final void Function(String userId)? onOpenProfile;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _search = TextEditingController();
  String _tab = 'people';
  bool _loading = true;
  String? _error;
  List<Profile> _people = [];
  List<Post> _posts = [];
  List<Community> _communities = [];

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final session = context.read<Session>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        session.api.get('/user/all').catchError((_) => const []),
        session.api.post('/feed', {'userId': session.userId, 'page': 0, 'size': 40}).catchError((_) => const {'posts': []}),
        session.api.get('/communities/search').catchError((_) => const []),
      ]);
      final users = (results[0] is List ? results[0] as List : const [])
          .whereType<Map>()
          .map((item) => Profile.fromJson(Map<String, dynamic>.from(item)))
          .where((user) => user.userId.isNotEmpty)
          .toList();
      setState(() {
        _people = users;
        _posts = Post.list(results[1]);
        _communities = Community.list(results[2]);
        _loading = false;
      });
    } catch (error) {
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  Future<void> _toggleJoin(Community community) async {
    final session = context.read<Session>();
    try {
      if (community.joined) {
        await session.api.post('/communities/${community.slug}/leave');
      } else {
        await session.api.post('/communities/${community.slug}/join');
      }
      setState(() {
        community.joined = !community.joined;
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    final query = _search.text.trim().toLowerCase();
    final people = _people.where((user) {
      if (query.isEmpty) return true;
      return user.username.toLowerCase().contains(query) ||
          user.fullName.toLowerCase().contains(query);
    }).toList();
    final posts = _posts.where((post) {
      if (query.isEmpty) return true;
      return post.caption.toLowerCase().contains(query) ||
          post.author.username.toLowerCase().contains(query);
    }).toList();
    final communities = _communities.where((community) {
      if (query.isEmpty) return true;
      return community.name.toLowerCase().contains(query) ||
          community.category.toLowerCase().contains(query);
    }).toList();
    final side = _sidePadding(context);

    return ListView(
      padding: EdgeInsets.fromLTRB(side, LoopSpace.xs, side, 112),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, LoopSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Explore', style: LoopType.h1.copyWith(color: p.text)),
              const SizedBox(height: 4),
              Text(
                'Find people, moments and circles.',
                style: LoopType.caption.copyWith(color: p.textMuted, fontSize: 13),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(LoopRadius.pill),
            border: Border.all(color: p.border),
          ),
          padding: const EdgeInsets.symmetric(horizontal: LoopSpace.md),
          child: Row(
            children: [
              Icon(Icons.search, size: 20, color: p.textMuted),
              const SizedBox(width: LoopSpace.xs),
              Expanded(
                child: TextField(
                  controller: _search,
                  style: LoopType.bodyText.copyWith(color: p.text),
                  decoration: InputDecoration(
                    hintText: 'Search people, posts and circles',
                    hintStyle: LoopType.bodyText.copyWith(color: p.textMuted),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              if (_search.text.isNotEmpty)
                GestureDetector(
                  onTap: _search.clear,
                  child: Icon(Icons.close, size: 18, color: p.textMuted),
                ),
            ],
          ),
        ),
        const SizedBox(height: LoopSpace.md),
        _Tabs(value: _tab, onChanged: (value) => setState(() => _tab = value)),
        const SizedBox(height: LoopSpace.md),
        if (_loading)
          const SizedBox(height: 320, child: LoadingList())
        else if (_error != null)
          SizedBox(
            height: 340,
            child: ErrorState(message: _error!, onRetry: _load),
          )
        else if (_tab == 'people')
          ..._peopleList(people)
        else if (_tab == 'moments')
          _momentsGrid(posts)
        else if (_tab == 'posts')
          ..._postList(posts)
        else
          ..._circlesList(communities),
      ],
    );
  }

  double _sidePadding(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width > 720 ? (width - 640) / 2 : LoopSpace.md;
  }

  List<Widget> _peopleList(List<Profile> people) {
    if (people.isEmpty) {
      return [
        const SizedBox(
          height: 340,
          child: EmptyState(
            title: 'No people found',
            body: 'Try another name or username.',
            icon: Icons.person_search_outlined,
          ),
        ),
      ];
    }
    final p = context.loopColors;
    final session = context.watch<Session>();
    return [
      for (final user in people)
        Container(
          margin: const EdgeInsets.only(bottom: LoopSpace.sm),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(LoopRadius.md),
            border: Border.all(color: p.border),
            boxShadow: loopShadow(p),
          ),
          child: Row(
            children: [
              StoryAvatar(
                userId: user.userId,
                imageUrl: user.avatar,
                size: 52,
                initials: user.username,
                onFallbackTap: () => widget.onOpenProfile?.call(user.userId),
              ),
              const SizedBox(width: LoopSpace.sm),
              Expanded(
                child: GestureDetector(
                  onTap: () => widget.onOpenProfile?.call(user.userId),
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LoopType.label.copyWith(
                          color: p.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '@${user.username}',
                        style: LoopType.caption.copyWith(color: p.textMuted),
                      ),
                      if (user.followersCount > 0) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${user.followersCount} friends',
                          style: LoopType.caption.copyWith(color: p.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (user.userId != session.userId)
                _SmallButton(
                  label: session.isFollowing(user.userId) ? 'Following' : 'Follow',
                  filled: !session.isFollowing(user.userId),
                  onTap: () => session.toggleFollow(user.userId),
                ),
            ],
          ),
        ),
    ];
  }

  List<Widget> _postList(List<Post> posts) {
    if (posts.isEmpty) {
      return [
        const SizedBox(
          height: 340,
          child: EmptyState(
            title: 'No posts found',
            body: 'Try another word.',
            icon: Icons.dynamic_feed_outlined,
          ),
        ),
      ];
    }
    return [
      for (final post in posts)
        PostCard(
          key: ValueKey(post.postId),
          post: post,
          onOpenProfile: widget.onOpenProfile,
        ),
    ];
  }

  Widget _momentsGrid(List<Post> posts) {
    final media = posts.where((post) => post.mediaUri.isNotEmpty).toList();
    if (media.isEmpty) {
      return const SizedBox(
        height: 340,
        child: EmptyState(
          title: 'No moments yet',
          body: 'When people share photos, they show up here.',
          icon: Icons.grid_view_outlined,
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: 0.78,
      ),
      itemCount: media.length,
      itemBuilder: (context, index) => _MomentCell(
        post: media[index],
        onTap: () => widget.onOpenProfile?.call(media[index].author.id),
      ),
    );
  }

  List<Widget> _circlesList(List<Community> communities) {
    if (communities.isEmpty) {
      return [
        const SizedBox(
          height: 340,
          child: EmptyState(
            title: 'No circles found',
            body: 'Try another name or category.',
            icon: Icons.groups_outlined,
          ),
        ),
      ];
    }
    final p = context.loopColors;
    return [
      for (final community in communities)
        Container(
          margin: const EdgeInsets.only(bottom: LoopSpace.sm),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(LoopRadius.md),
            border: Border.all(color: p.border),
            boxShadow: loopShadow(p),
          ),
          child: Row(
            children: [
              LoopAvatar(
                url: community.profileImage,
                size: 50,
                initials: community.name,
              ),
              const SizedBox(width: LoopSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      community.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LoopType.label.copyWith(
                        color: p.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      community.category.isEmpty
                          ? '${community.memberCount} members'
                          : '${community.category} · ${community.memberCount} members',
                      style: LoopType.caption.copyWith(color: p.textMuted),
                    ),
                  ],
                ),
              ),
              _SmallButton(
                label: community.joined ? 'Joined' : 'Join',
                filled: !community.joined,
                onTap: () => _toggleJoin(community),
              ),
            ],
          ),
        ),
    ];
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  static const _items = [
    ['people', 'People'],
    ['moments', 'Moments'],
    ['posts', 'Posts'],
    ['circles', 'Circles'],
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.loopColors;
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(LoopRadius.pill),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          for (final item in _items)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(item[0]),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: context.loopMotion,
                  curve: Curves.easeOut,
                  decoration: BoxDecoration(
                    color: value == item[0] ? p.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(LoopRadius.pill),
                    boxShadow: value == item[0] ? loopShadow(p) : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    item[1],
                    style: LoopType.caption.copyWith(
                      color: value == item[0] ? p.text : p.textMuted,
                      fontSize: 12,
                      fontWeight:
                          value == item[0] ? FontWeight.w800 : FontWeight.w600,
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

class _MomentCell extends StatelessWidget {
  const _MomentCell({required this.post, required this.onTap});

  final Post post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(LoopRadius.sm),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _cover(context),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xB3000000)],
                  stops: [0.45, 1],
                ),
              ),
            ),
            if (post.isVideo)
              const Center(
                child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 26),
              ),
            Positioned(
              left: 6,
              right: 6,
              bottom: 6,
              child: Text(
                '@${post.author.username}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LoopType.caption.copyWith(
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Positioned(
              right: 6,
              top: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.42),
                  borderRadius: BorderRadius.circular(LoopRadius.pill),
                ),
                child: Text(
                  '${post.likesCount}',
                  style: LoopType.caption.copyWith(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cover(BuildContext context) {
    final p = context.loopColors;
    if (post.mediaUri.startsWith('assets/')) {
      return Image.asset(post.mediaUri, fit: BoxFit.cover);
    }
    const resolver = CloudinaryMediaResolver();
    final thumbUrl = resolver.resolveThumbnailUrl(post.mediaUri, maxWidth: 360) ??
        resolver.resolveDisplayUrl(post.mediaUri, maxWidth: 360);
    if (thumbUrl == null) {
      return Container(color: p.surfaceAlt);
    }
    return Image.network(
      thumbUrl,
      fit: BoxFit.cover,
      loadingBuilder: (_, child, progress) {
        if (progress == null) return child;
        return Container(
          color: p.surfaceAlt,
          alignment: Alignment.center,
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: p.coral),
          ),
        );
      },
      errorBuilder: (_, __, ___) => Container(color: p.surfaceAlt),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.label,
    required this.onTap,
    this.filled = true,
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
        constraints: const BoxConstraints(minHeight: 38, minWidth: 86),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: filled ? p.coral : p.surfaceAlt,
          borderRadius: BorderRadius.circular(LoopRadius.pill),
          border: Border.all(color: filled ? p.coral : p.border),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: LoopType.caption.copyWith(
            color: filled ? p.onCoral : p.text,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
