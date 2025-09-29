import 'package:dio/dio.dart';

import '../services/api_client.dart';
import '../providers/auth_provider.dart';
import '../core/utils.dart';
import '../models/dm_thread.dart';
import '../models/dm_peer.dart';

class DmService {
  final ApiClient api;
  final AuthProvider auth;
  DmService({required this.api, required this.auth});

  // ---------- NET ----------
  Future<dynamic> _get(String path, {Map<String, dynamic>? qp}) async {
    try {
      final resp = await api.dio.get(path, queryParameters: qp);
      return resp.data;
    } on DioException catch (e) {
      throw Exception(
        'GET $path -> HTTP ${e.response?.statusCode}\n${prettyJson(e.response?.data)}',
      );
    }
  }

  Future<dynamic> _post(String path, Map<String, dynamic> data) async {
    try {
      final resp = await api.dio.post(path, data: data);
      return resp.data;
    } on DioException catch (e) {
      throw Exception(
        'POST $path -> HTTP ${e.response?.statusCode}\n${prettyJson(e.response?.data)}',
      );
    }
  }

  Future<void> _delete(String path) async {
    try {
      await api.dio.delete(path);
    } on DioException catch (e) {
      throw Exception(
        'DELETE $path -> HTTP ${e.response?.statusCode}\n${prettyJson(e.response?.data)}',
      );
    }
  }

  // ---------- LIST CANDIDATES ----------
  static const _listCandidates = <String>[
    '/api/dm/threads/',
    '/api/dms/',
    '/api/dialogs/',
    '/api/direct/threads/',
    '/api/direct/',
    '/api/messages/dm/threads/',
    '/api/chats/?type=dm',
    '/api/world/chats/?type=dm',
  ];

  List<Map<String, dynamic>> _extractList(dynamic raw) {
    List list = const [];
    if (raw is List) {
      list = raw;
    } else if (raw is Map) {
      for (final k in ['results', 'items', 'threads', 'data', 'list']) {
        if (raw[k] is List) {
          list = raw[k];
          break;
        }
      }
    }
    return list
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  bool _isDmMap(Map<String, dynamic> m) {
    String s(dynamic v) => (v ?? '').toString().toLowerCase();
    final id = s(m['id'] ?? m['uuid'] ?? m['chat'] ?? m['room'] ?? m['key']);
    final title = s(m['title'] ?? m['name'] ?? m['label']);
    final type = s(m['type'] ?? m['kind']);
    final isFlag =
        m['is_dm'] == true || m['isDirect'] == true || m['direct'] == true || m['dm'] == true;
    if (isFlag) return true;
    if (type == 'dm' || type == 'direct' || type == 'private') return true;
    if (id.startsWith('dm:') || title.startsWith('dm:')) return true;
    if (m.containsKey('folder') ||
        m.containsKey('folder_id') ||
        m.containsKey('parent') ||
        m.containsKey('parent_id')) {
      return false;
    }
    return false;
  }

  String? _peerFromDmId(String dmId, String myId) {
    final re = RegExp(r'^dm:(\d+):(\d+)$', caseSensitive: false);
    final m = re.firstMatch(dmId);
    if (m == null) return null;
    final a = m.group(1)!;
    final b = m.group(2)!;
    if (a == myId) return b;
    if (b == myId) return a;
    return b;
  }

  DateTime? _parseDate(Map j) {
    for (final k in ['last_at', 'updated_at', 'modified', 'last_time']) {
      final v = j[k];
      if (v == null) continue;
      try {
        return DateTime.parse(v.toString()).toLocal();
      } catch (_) {}
    }
    return null;
  }

  // ---------- ROBUST PARSER OF ONE THREAD MAP ----------
  DmThread _parseThreadMap(Map<String, dynamic> j) {
    final myId = '${auth.user?.id ?? ''}';

    String pickS(Map m, List<String> keys, [String def = '']) {
      for (final k in keys) {
        final v = m[k];
        if (v == null) continue;
        return v.toString();
      }
      return def;
    }

    Map<String, dynamic>? pickM(Map m, List<String> keys) {
      for (final k in keys) {
        final v = m[k];
        if (v is Map) return Map<String, dynamic>.from(v);
      }
      return null;
    }

    List pickL(Map m, List<String> keys) {
      for (final k in keys) {
        final v = m[k];
        if (v is List) return v;
      }
      return const [];
    }

    String id =
    pickS(j, ['id', 'pk', 'uuid', 'room', 'chat', 'room_id', 'chat_id', 'key']);
    String title = pickS(j, ['title', 'name', 'label'], '');
    String? avatar;
    String? peerId;

    // 1) Прямые поля собеседника
    final peerDirect = pickM(j, [
      'peer',
      'user',
      'with_user',
      'other_user',
      'opponent',
      'recipient',
      'interlocutor',
      'companion',
      'second_user'
    ]);
    if (peerDirect != null) {
      peerId = pickS(peerDirect, ['id', 'pk', 'uuid', 'user_id']);
      final name =
      pickS(peerDirect, ['nickname', 'username', 'display_name', 'name', 'title'], '');
      if (title.isEmpty) title = name.isEmpty ? 'Пользователь' : name;
      final av = pickS(peerDirect, ['avatar', 'avatar_url', 'photo', 'image', 'picture'], '');
      if (av.isNotEmpty) avatar = av;
    }

    // 2) Участники: participants/users/members/recipients/memberships[{user:{...}}]
    if (peerId == null) {
      Map<String, dynamic>? otherMap;
      final lists =
      pickL(j, ['participants', 'users', 'members', 'recipients', 'memberships', 'user_memberships']);
      for (final p in lists) {
        if (p is Map) {
          final m =
          (p['user'] is Map) ? Map<String, dynamic>.from(p['user']) : Map<String, dynamic>.from(p);
          final pid = pickS(m, ['id', 'pk', 'uuid', 'user_id'], '');
          if (pid.isEmpty || pid == myId) continue;
          otherMap = m;
          break;
        } else {
          final pid = p.toString();
          if (pid == myId) continue;
          peerId = pid;
          break;
        }
      }
      if (otherMap != null) {
        peerId ??= pickS(otherMap, ['id', 'pk', 'uuid', 'user_id']);
        final name =
        pickS(otherMap, ['nickname', 'username', 'display_name', 'name', 'title'], '');
        if (title.isEmpty || title.toLowerCase().startsWith('dm:')) {
          title = name.isEmpty ? title : name;
        }
        final av = pickS(otherMap, ['avatar', 'avatar_url', 'photo', 'image', 'picture'], '');
        if (av.isNotEmpty) avatar = av;
      }
    }

    // 3) Автор последнего сообщения (если это не мы)
    if (peerId == null) {
      final last = pickM(j, ['last_message', 'last', 'lastMsg', 'preview']);
      if (last != null) {
        final author = pickM(last, ['author', 'user', 'sender', 'from']);
        if (author != null) {
          final candidate = pickS(author, ['id', 'pk', 'uuid', 'user_id']);
          if (candidate.isNotEmpty && candidate != myId) {
            peerId = candidate;
            final name =
            pickS(author, ['nickname', 'username', 'display_name', 'name', 'title'], '');
            if (title.isEmpty || title.toLowerCase().startsWith('dm:')) {
              title = name.isEmpty ? title : name;
            }
            final av =
            pickS(author, ['avatar', 'avatar_url', 'photo', 'image', 'picture'], '');
            if (av.isNotEmpty) avatar = av;
          }
        }
      }
    }

    // 4) dm:<me>:<peer>
    peerId ??= _peerFromDmId(id, myId) ?? _peerFromDmId(title, myId);

    // 5) Превью и счётчик
    String? lastText;
    final lastObj = pickM(j, ['last_message', 'last', 'lastMsg', 'preview']);
    if (lastObj != null) {
      lastText = pickS(lastObj, ['text', 'message', 'content', 'body'], '');
    } else {
      lastText = pickS(j, ['last_text', 'lastMessage', 'snippet', 'preview'], '');
    }
    final unread =
        int.tryParse(pickS(j, ['unread', 'unread_count', 'unreadMessages'], '0')) ?? 0;

    // 6) Заголовок по умолчанию
    if (title.isEmpty || title.toLowerCase().startsWith('dm:')) {
      title = peerId != null ? 'Пользователь $peerId' : 'Диалог';
    }

    return DmThread(
      id: id,
      title: title,
      peerId: (peerId?.isEmpty ?? true) ? null : peerId,
      avatarUrl: (avatar?.isEmpty ?? true) ? null : avatar,
      lastText: (lastText?.isEmpty ?? true) ? null : lastText,
      lastAt: _parseDate(j),
      unread: unread,
    );
  }

  // ---------- PUBLIC: LIST ----------
  Future<List<DmThread>> listThreads() async {
    Exception? last;
    for (final p in _listCandidates) {
      try {
        final raw = await _get(p);
        var maps = _extractList(raw).where(_isDmMap).toList();
        if (maps.isEmpty) continue;

        final xs = maps.map(_parseThreadMap).toList()
          ..sort((a, b) => (b.lastAt ?? DateTime.fromMillisecondsSinceEpoch(0))
              .compareTo(a.lastAt ?? DateTime.fromMillisecondsSinceEpoch(0)));
        if (xs.isNotEmpty) return xs;
      } catch (e) {
        last = e is Exception ? e : Exception(e.toString());
      }
    }
    throw last ?? Exception('Не удалось получить список ЛС');
  }

  // ---------- PEER PROFILE (optional, для уточнений) ----------
  static const _profileCandidates = <String>[
    '/api/users/{id}/',
    '/api/user/{id}/',
    '/api/profiles/{id}/',
    '/api/profile/{id}/',
    '/api/accounts/{id}/',
    '/api/account/{id}/',
  ];

  Future<DmPeer> fetchPeer(String userId) async {
    Exception? last;
    for (var p in _profileCandidates) {
      final path = p.replaceAll('{id}', userId);
      try {
        final data = await _get(path);
        if (data is Map) {
          return DmPeer.fromJson(Map<String, dynamic>.from(data));
        }
      } catch (e) {
        last = e is Exception ? e : Exception(e.toString());
      }
    }
    return DmPeer(id: userId, displayName: 'Пользователь $userId');
  }

  // ---------- FRIEND / BLOCK ----------
  Future<bool> setFriend(String userId, bool add) async {
    final addAttempts = <Future<dynamic> Function()>[
          () => _post('/api/friends/', {'user': userId}),
          () => _post('/api/friends/add/', {'user': userId}),
          () => _post('/api/follow/', {'user': userId}),
          () => _post('/api/follows/', {'user': userId}),
    ];
    final removeAttempts = <Future<dynamic> Function()>[
          () async {
        await _delete('/api/friends/$userId/');
        return {};
      },
          () => _post('/api/friends/remove/', {'user': userId}),
          () => _post('/api/unfollow/', {'user': userId}),
    ];
    final tries = add ? addAttempts : removeAttempts;
    for (final fn in tries) {
      try {
        await fn();
        return true;
      } catch (_) {}
    }
    return false;
  }

  Future<bool> setBlocked(String userId, bool block) async {
    final addAttempts = <Future<dynamic> Function()>[
          () => _post('/api/blocks/', {'user': userId}),
          () => _post('/api/block/', {'user': userId}),
    ];
    final removeAttempts = <Future<dynamic> Function()>[
          () async {
        await _delete('/api/blocks/$userId/');
        return {};
      },
          () => _post('/api/blocks/remove/', {'user': userId}),
          () => _post('/api/unblock/', {'user': userId}),
    ];
    final tries = block ? addAttempts : removeAttempts;
    for (final fn in tries) {
      try {
        await fn();
        return true;
      } catch (_) {}
    }
    return false;
  }

  // ---------- CREATE/OPEN & DELETE THREAD ----------
  Future<String> ensureThreadWithUser(String userId) async {
    // 1) Пытаемся создать тред разными способами
    final attempts = <Map<String, dynamic>>[
      {'p': '/api/dm/threads/', 'b': {'user': userId}},
      {'p': '/api/dm/threads/', 'b': {'user_id': userId}},
      {'p': '/api/dms/', 'b': {'user': userId}},
      {'p': '/api/dialogs/', 'b': {'user': userId}},
      {'p': '/api/direct/', 'b': {'user': userId}},
      {'p': '/api/direct/', 'b': {'peer': userId}},
      {'p': '/api/direct/', 'b': {'recipient': userId}},
      {'p': '/api/direct/', 'b': {'to': userId}},
      {'p': '/api/chats/', 'b': {'type': 'dm', 'user': userId}},
      {'p': '/api/chats/', 'b': {'type': 'dm', 'user_id': userId}},
    ];

    for (final a in attempts) {
      try {
        final data = await _post(a['p'] as String, a['b'] as Map<String, dynamic>);
        final id = (data is Map)
            ? (data['id'] ??
            data['room'] ??
            data['chat'] ??
            data['room_id'] ??
            data['chat_id'])
            : null;
        if (id != null) return id.toString();
      } catch (_) {
        // глушим и пробуем следующий вариант
      }
    }

    // 2) Возможно, диалог уже существует — найдём по peerId
    try {
      final threads = await listThreads();
      final existing = threads.firstWhere(
            (t) => t.peerId?.toString() == userId.toString(),
        orElse: () => DmThread(id: '', title: ''),
      );
      if (existing.id.isNotEmpty) return existing.id;
    } catch (_) {}

    // 3) Фолбэк: сконструировать id вида dm:<me>:<peer>
    final myId = '${auth.user?.id ?? ''}';
    if (myId.isNotEmpty) return 'dm:$myId:$userId';

    throw Exception('Не удалось открыть ЛС с пользователем $userId');
  }

  Future<bool> deleteThread(String threadId) async {
    final candidates = [
      '/api/dm/threads/$threadId/',
      '/api/direct/$threadId/',
      '/api/dialogs/$threadId/',
      '/api/chats/$threadId/',
    ];
    for (final p in candidates) {
      try {
        await _delete(p);
        return true;
      } catch (_) {}
    }
    return false;
  }
}
