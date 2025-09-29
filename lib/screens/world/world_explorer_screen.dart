import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/world_node.dart';
import '../../providers/world_provider.dart';
import '../chat/chat_room_screen.dart';

class WorldExplorerScreen extends StatefulWidget {
  final String? parentId;
  final String title;

  const WorldExplorerScreen({super.key, this.parentId, this.title = 'Мировой чат'});

  @override
  State<WorldExplorerScreen> createState() => _WorldExplorerScreenState();
}

class _WorldExplorerScreenState extends State<WorldExplorerScreen> {
  @override
  void initState() {
    super.initState();
    final world = context.read<WorldProvider>();
    if (widget.parentId == null) {
      world.loadRoot();
    } else {
      world.loadChildren(widget.parentId);
    }
  }

  Future<void> _refresh() => context.read<WorldProvider>().refresh();

  @override
  Widget build(BuildContext context) {
    final world = context.watch<WorldProvider>();
    final items = world.nodesFor(widget.parentId);

    Widget body;
    if (world.isLoading && items.isEmpty && world.error == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (world.error != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 40),
              const SizedBox(height: 8),
              const Text('Не удалось загрузить список', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              SingleChildScrollView(
                child: Text(
                  world.error!,
                  style: const TextStyle(fontSize: 12, color: Colors.redAccent),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
    } else if (items.isEmpty) {
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          children: const [
            SizedBox(height: 120),
            Center(child: Text('Здесь пока пусто')),
          ],
        ),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: ListView.separated(
          itemCount: items.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, i) {
            final n = items[i];
            if (n.type == NodeType.folder) {
              return ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(n.title),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => WorldExplorerScreen(parentId: n.id, title: n.title),
                  ));
                },
              );
            } else {
              return ListTile(
                leading: const Icon(Icons.forum_outlined),
                title: Text(n.title),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => ChatRoomScreen(roomId: n.id, title: n.title)),
                  );
                },
              );
            }
          },
        ),
      );
    }

    return Scaffold(appBar: AppBar(title: Text(widget.title)), body: body);
  }
}
