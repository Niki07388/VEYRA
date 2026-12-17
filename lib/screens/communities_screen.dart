import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/models.dart';
import '../state/session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/post_card.dart';

class CommunitiesScreen extends StatefulWidget {
  const CommunitiesScreen({super.key});

  @override
  State<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends State<CommunitiesScreen> {
  static const _categories = [
    'All',
    'Photography',
    'Programming',
    'Gaming',
    'Music',
    'Travel',
    'Cars',
    'Movies',
    'Fitness',
    'Design',
  ];

  String _tab = 'discover';
  String _category = 'All';
  final _search = TextEditingController();
  List<Community> _communities = [];
  List<Community> _joined = [];
  bool _loading = true;
  String? _error;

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
        session.api.get('/communities', {
          if (_category != 'All') 'category': _category,
        }),
        session.api.get('/communities/joined'),
      ]);
      setState(() {
        _communities = Community.list(results[0]);
        _joined = Community.list(results[1]);
        _loading = false;
      });
    } catch (error) {
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  Future<void> _join(Community community) async {
    final session = context.read<Session>();
    try {
      if (community.joined) {
        await session.api.post('/communities/${community.slug}/leave');
      } else {
        await session.api.post('/communities/${community.slug}/join');
      }
      await _load();
    } catch (_) {}
  }

  Future<void> _create() async {
    final session = context.read<Session>();
    final name = TextEditingController();
    final description = TextEditingController();
    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: LoopColors.surface,
        title: const Text('New circle'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(hintText: 'Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: description,
              decoration: const InputDecoration(hintText: 'What is it about?'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (created != true || name.text.trim().isEmpty) return;
    try {
      await session.api.post('/communities', {
        'name': name.text.trim(),
        'description': description.text.trim(),
        'category': _category == 'All' ? 'Photography' : _category,
        'visibility': 'PUBLIC',
        'creatorId': session.userId,
      });
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final source = _tab == 'joined' ? _joined : _communities;
    final items = source.where((community) {
      if (query.isEmpty) return true;
      return community.name.toLowerCase().contains(query) ||
          community.category.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Circles', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'New circle',
            onPressed: _create,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
            child: TextField(
              controller: _search,
              decoration: const InputDecoration(
                hintText: 'Find a circle',
                prefixIcon: Icon(Icons.search, color: LoopColors.muted),
                isDense: true,
              ),
            ),
          ),
          Row(
            children: [
              const SizedBox(width: 12),
              for (final tab in const [
                ['discover', 'Discover'],
                ['joined', 'Joined'],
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
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              children: [
                for (final category in _categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(category),
                      selected: _category == category,
                      onSelected: (_) {
                        setState(() => _category = category);
                        _load();
                      },
                      selectedColor: LoopColors.coral.withValues(alpha: 0.2),
                      backgroundColor: LoopColors.surface,
                      side: const BorderSide(color: LoopColors.border),
                      labelStyle: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const LoadingList()
                : _error != null
                    ? ErrorState(message: _error!, onRetry: _load)
                    : items.isEmpty
                        ? EmptyState(
                            title: _tab == 'joined' ? 'No joined circles' : 'No circles found',
                            body: _tab == 'joined'
                                ? 'Join a circle to see it here.'
                                : 'Try another category or name.',
                            icon: Icons.groups_outlined,
                          )
                        : RefreshIndicator(
                            color: LoopColors.coral,
                            onRefresh: _load,
                            child: ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: items.length,
                              itemBuilder: (context, index) {
                                final community = items[index];
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  decoration: BoxDecoration(
                                    color: LoopColors.surface,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: LoopColors.border),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => CommunityDetailScreen(
                                          communityId: community.slug,
                                        ),
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Row(
                                        children: [
                                          LoopAvatar(
                                            url: community.profileImage,
                                            size: 50,
                                            initials: community.name,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  community.name,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 15,
                                                  ),
                                                ),
                                                Text(
                                                  '${community.category} · ${community.memberCount} members',
                                                  style: const TextStyle(
                                                    color: LoopColors.muted,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          community.joined
                                              ? OutlinedButton(
                                                  onPressed: () => _join(community),
                                                  child: const Text('Joined'),
                                                )
                                              : FilledButton(
                                                  onPressed: () => _join(community),
                                                  child: const Text('Join'),
                                                ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

class CommunityDetailScreen extends StatefulWidget {
  const CommunityDetailScreen({super.key, required this.communityId});

  final String communityId;

  @override
  State<CommunityDetailScreen> createState() => _CommunityDetailScreenState();
}

class _CommunityDetailScreenState extends State<CommunityDetailScreen> {
  Community? _community;
  List<Post> _posts = [];
  List<Profile> _members = [];
  bool _loading = true;
  String? _error;
  String _tab = 'posts';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final session = context.read<Session>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        session.api.get('/communities/${widget.communityId}'),
        session.api.get('/communities/${widget.communityId}/posts'),
        session.api.get('/communities/${widget.communityId}/members'),
      ]);
      if (!mounted) return;
      setState(() {
        _community = results[0] is Map
            ? Community.fromJson(Map<String, dynamic>.from(results[0] as Map))
            : null;
        _posts = Post.list(results[1]);
        _members = (results[2] is List ? results[2] as List : const [])
            .whereType<Map>()
            .map((item) => Profile.fromJson(Map<String, dynamic>.from(item)))
            .toList();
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

  Future<void> _toggleJoin() async {
    final community = _community;
    if (community == null) return;
    final session = context.read<Session>();
    try {
      if (community.joined) {
        await session.api.post('/communities/${community.slug}/leave');
      } else {
        await session.api.post('/communities/${community.slug}/join');
      }
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final community = _community;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          community?.name ?? 'Circle',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _loading
          ? const LoadingList()
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : community == null
                  ? const EmptyState(title: 'Circle not found')
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        if (community.bannerImage.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.network(
                              community.bannerImage,
                              height: 120,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                            ),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            LoopAvatar(
                              url: community.profileImage,
                              size: 56,
                              initials: community.name,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    community.name,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    '${community.category} · ${community.memberCount} members · ${community.visibility}',
                                    style: const TextStyle(
                                      color: LoopColors.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            community.joined
                                ? OutlinedButton(
                                    onPressed: _toggleJoin,
                                    child: const Text('Joined'),
                                  )
                                : FilledButton(
                                    onPressed: _toggleJoin,
                                    child: const Text('Join'),
                                  ),
                          ],
                        ),
                        if (community.description.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(community.description),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            for (final tab in const [
                              ['posts', 'Posts'],
                              ['members', 'Members'],
                              ['about', 'About'],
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
                                    color: _tab == tab[0]
                                        ? LoopColors.coral
                                        : LoopColors.text,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (_tab == 'posts')
                          if (_posts.isEmpty)
                            const Padding(
                              padding: EdgeInsets.only(top: 30),
                              child: EmptyState(
                                title: 'No posts yet',
                                body: 'Be the first to share here.',
                                icon: Icons.dynamic_feed_outlined,
                              ),
                            )
                          else
                            for (final post in _posts)
                              PostCard(key: ValueKey(post.postId), post: post)
                        else if (_tab == 'members')
                          if (_members.isEmpty)
                            const EmptyState(title: 'No members listed')
                          else
                            for (final member in _members)
                              ListTile(
                                leading: LoopAvatar(
                                  url: member.avatar,
                                  size: 40,
                                  initials: member.username,
                                ),
                                title: Text(member.name),
                                subtitle: Text('@${member.username}'),
                              )
                        else
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  community.description.isEmpty
                                      ? 'No description yet.'
                                      : community.description,
                                ),
                                const SizedBox(height: 12),
                                Text('Visibility: ${community.visibility}'),
                                Text('Created by: ${community.creatorId}'),
                              ],
                            ),
                          ),
                      ],
                    ),
    );
  }
}
