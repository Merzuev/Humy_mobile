import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/dm_provider.dart';
import '../../services/dm_service.dart';
import '../../providers/auth_provider.dart';
import '../../models/dm_thread.dart';
import '../chat/chat_room_screen.dart';

class DmListScreen extends StatefulWidget {
  const DmListScreen({super.key});

  @override
  State<DmListScreen> createState() => _DmListScreenState();
}

class _DmListScreenState extends State<DmListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DmProvider>().refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<DmProvider>(
      builder: (_, dm, __) {
        if (dm.isLoading && dm.threads.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (dm.error != null && dm.threads.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(dm.error!, style: const TextStyle(color: Colors.redAccent)),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: dm.refresh,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: dm.threads.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) => _ThreadTile(thread: dm.threads[i]),
          ),
        );
      },
    );
  }
}

class _ThreadTile extends StatelessWidget {
  final DmThread thread;
  const _ThreadTile({required this.thread});

  @override
  Widget build(BuildContext context) {
    final dm = context.watch<DmProvider>();
    final peer = dm.peerFor(thread);

    final title = (peer?.displayName.isNotEmpty ?? false) ? peer!.displayName : thread.title;

    final avatarUrl = (peer?.avatarUrl != null && peer!.avatarUrl!.isNotEmpty)
        ? peer.avatarUrl
        : thread.avatarUrl;

    final avatar = CircleAvatar(
      backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty) ? NetworkImage(avatarUrl) : null,
      child: (avatarUrl == null || avatarUrl.isEmpty) ? const Icon(Icons.person) : null,
    );

    final trailing = thread.unread > 0
        ? CircleAvatar(
      radius: 10,
      backgroundColor: Theme.of(context).colorScheme.primary,
      child: Text(
        '${thread.unread}',
        style: TextStyle(color: Theme.of(context).colorScheme.onPrimary, fontSize: 12),
      ),
    )
        : null;

    return InkWell(
      onLongPress: () => _openMenu(context, thread),
      child: ListTile(
        leading: avatar,
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: thread.lastText != null
            ? Text(thread.lastText!, maxLines: 1, overflow: TextOverflow.ellipsis)
            : null,
        trailing: trailing,
        onTap: () {
          Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ChatRoomScreen(roomId: thread.id, title: title),
          ));
        },
      ),
    );
  }

  void _openMenu(BuildContext context, DmThread t) async {
    final dm = context.read<DmProvider>();
    final userId = t.peerId;
    if (userId == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Не удалось определить собеседника')));
      return;
    }
    await dm.refreshPeer(userId);
    final peer = dm.peerFor(t);

    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: Icon(peer?.isBlocked == true ? Icons.lock_open : Icons.block_outlined),
              title: Text(peer?.isBlocked == true ? 'Разблокировать' : 'Заблокировать'),
              onTap: () async {
                Navigator.pop(context);
                final ok = await dm.toggleBlock(userId);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(ok ? 'Готово' : 'Не удалось выполнить действие')),
                );
              },
            ),
            ListTile(
              leading: Icon(peer?.isFriend == true ? Icons.person_remove_alt_1 : Icons.person_add_alt),
              title: Text(peer?.isFriend == true ? 'Удалить из друзей' : 'Добавить в друзья'),
              onTap: () async {
                Navigator.pop(context);
                final ok = await dm.toggleFriend(userId);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(ok ? 'Готово' : 'Не удалось выполнить действие')),
                );
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Удалить чат'),
              onTap: () async {
                Navigator.pop(context);
                final ok = await dm.deleteThread(t.id);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(ok ? 'Чат удалён' : 'Не удалось удалить чат')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// Провайдер-обёртка для вкладки
class DmListTab extends StatelessWidget {
  const DmListTab({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();
    return ChangeNotifierProvider(
      create: (_) => DmProvider(service: DmService(api: auth.api, auth: auth)),
      child: const DmListScreen(),
    );
  }
}
