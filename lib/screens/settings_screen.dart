import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/session.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          _Group(
            title: 'Connection',
            children: [
              ListTile(
                leading: const Icon(Icons.dns_outlined),
                title: const Text('Backend URL'),
                subtitle: Text(session.apiBaseUrl.isEmpty ? 'Not set' : session.apiBaseUrl),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () async {
                  final controller = TextEditingController(
                    text: session.apiBaseUrl.isEmpty ? 'http://10.12.67.10:8080' : session.apiBaseUrl,
                  );
                  final result = await showDialog<String>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Backend URL'),
                      content: TextField(
                        controller: controller,
                        decoration: const InputDecoration(
                          hintText: 'http://192.168.1.10:8080',
                          labelText: 'API base URL',
                        ),
                        keyboardType: TextInputType.url,
                        autofocus: true,
                      ),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Save')),
                      ],
                    ),
                  );
                  controller.dispose();
                  if (result != null && result.trim().isNotEmpty) {
                    await session.setApiBaseUrl(result);
                  }
                },
              ),
            ],
          ),
          _Group(
            title: 'Account',
            children: [
              ListTile(
                leading: LoopAvatar(
                  url: session.me?.avatar ?? '',
                  size: 44,
                  initials: session.me?.username ?? '?',
                ),
                title: Text(
                  session.me?.name ?? '',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('@${session.me?.username ?? ''}'),
              ),
            ],
          ),
          _Group(
            title: 'Appearance',
            children: [
              const ListTile(
                title: Text('Colour mode'),
                subtitle: Text('Loop is dark for now. Light mode comes later.'),
              ),
              ListTile(
                title: const Text('Text size'),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      for (final option in const [
                        ['Small', 0.9],
                        ['Default', 1.0],
                        ['Large', 1.15],
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(option[0] as String),
                            selected: (session.textScale - (option[1] as double)).abs() < 0.01,
                            onSelected: (_) =>
                                session.setTextScale(option[1] as double),
                            selectedColor: LoopColors.coral.withValues(alpha: 0.2),
                            backgroundColor: LoopColors.surfaceAlt,
                            side: const BorderSide(color: LoopColors.border),
                            labelStyle: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          _Group(
            title: 'Notifications',
            children: [
              SwitchListTile(
                title: const Text('Likes on your posts'),
                value: session.notifyLikes,
                activeThumbColor: LoopColors.coral,
                onChanged: (value) => session.setFlag('likes', value),
              ),
              SwitchListTile(
                title: const Text('New followers'),
                value: session.notifyFollows,
                activeThumbColor: LoopColors.coral,
                onChanged: (value) => session.setFlag('follows', value),
              ),
              SwitchListTile(
                title: const Text('Circle activity'),
                value: session.notifyCircles,
                activeThumbColor: LoopColors.coral,
                onChanged: (value) => session.setFlag('circles', value),
              ),
              SwitchListTile(
                title: const Text('Quiet hours'),
                subtitle: const Text('Hold the bell between 10 pm and 7 am.'),
                value: session.quietHours,
                activeThumbColor: LoopColors.coral,
                onChanged: (value) => session.setFlag('quiet', value),
              ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => session.logout(),
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
            style: OutlinedButton.styleFrom(
              foregroundColor: LoopColors.coral,
              side: const BorderSide(color: LoopColors.coral),
              minimumSize: const Size(0, 46),
            ),
          ),
          const SizedBox(height: 16),
          const Center(
            child: Text(
              'Loop · Flutter app',
              style: TextStyle(color: LoopColors.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: LoopColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LoopColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              title.toUpperCase(),
              style: const TextStyle(
                color: LoopColors.muted,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}
