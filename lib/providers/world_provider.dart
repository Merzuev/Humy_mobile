import 'package:flutter/foundation.dart';
import '../models/world_node.dart';
import '../services/chat_service.dart';

class WorldProvider extends ChangeNotifier {
  final ChatService chat;

  WorldProvider({required this.chat});

  final Map<String?, List<WorldNode>> _cache = {}; // parentId -> nodes
  bool _loading = false;
  String? _lastParent;
  String? _error; // <-- добавили

  bool get isLoading => _loading;
  String? get error => _error;

  List<WorldNode> nodesFor(String? parentId) => _cache[parentId] ?? const [];

  Future<void> loadRoot() => loadChildren(null);

  Future<void> loadChildren(String? parentId) async {
    if (_loading) return;
    _loading = true;
    _error = null;
    _lastParent = parentId;
    notifyListeners();
    try {
      List<WorldNode> res;
      if (parentId == null) {
        res = await chat.fetchRoot();
      } else {
        res = await chat.fetchChildren(parentId);
      }
      _cache[parentId] = res;
    } catch (e) {
      _error = e.toString(); // сохраним разжёванную ошибку
      _cache[parentId] = const [];
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    await loadChildren(_lastParent);
  }
}
