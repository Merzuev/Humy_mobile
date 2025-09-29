import 'package:flutter/foundation.dart';

import '../models/dm_thread.dart';
import '../models/dm_peer.dart';
import '../services/dm_service.dart';

class DmProvider extends ChangeNotifier {
  final DmService service;
  DmProvider({required this.service});

  bool _loading = false;
  String? _error;
  List<DmThread> _threads = [];
  final Map<String, DmPeer> _peers = {}; // key = userId

  bool get isLoading => _loading;
  String? get error => _error;
  List<DmThread> get threads => List.unmodifiable(_threads);
  DmPeer? peerFor(DmThread t) => t.peerId != null ? _peers[t.peerId] : null;

  Future<void> refresh() async {
    _loading = true; _error = null; notifyListeners();
    try {
      _threads = await service.listThreads();
      // подгрузим профили собеседников
      final ids = _threads.map((t) => t.peerId).whereType<String>().toSet().toList();
      for (final id in ids) {
        try {
          final p = await service.fetchPeer(id);
          _peers[id] = p;
          notifyListeners();
        } catch (_) {/* молча */}
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false; notifyListeners();
    }
  }

  Future<void> refreshPeer(String userId) async {
    try {
      final p = await service.fetchPeer(userId);
      _peers[userId] = p;
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> toggleFriend(String userId) async {
    final current = _peers[userId];
    final add = !(current?.isFriend ?? false);
    final ok = await service.setFriend(userId, add);
    if (ok) {
      _peers[userId] = DmPeer(
        id: current?.id ?? userId,
        displayName: current?.displayName ?? 'Пользователь $userId',
        avatarUrl: current?.avatarUrl,
        isFriend: add,
        isBlocked: current?.isBlocked ?? false,
      );
      notifyListeners();
    }
    return ok;
  }

  Future<bool> toggleBlock(String userId) async {
    final current = _peers[userId];
    final block = !(current?.isBlocked ?? false);
    final ok = await service.setBlocked(userId, block);
    if (ok) {
      _peers[userId] = DmPeer(
        id: current?.id ?? userId,
        displayName: current?.displayName ?? 'Пользователь $userId',
        avatarUrl: current?.avatarUrl,
        isFriend: current?.isFriend ?? false,
        isBlocked: block,
      );
      notifyListeners();
    }
    return ok;
  }

  Future<bool> deleteThread(String threadId) async {
    final ok = await service.deleteThread(threadId);
    if (ok) {
      _threads.removeWhere((t) => t.id == threadId);
      notifyListeners();
    }
    return ok;
  }
}
