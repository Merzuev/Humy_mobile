import 'dart:io';
import 'package:dio/dio.dart';

import '../models/world_node.dart';
import '../models/message.dart';
import '../services/api_client.dart';
import '../providers/auth_provider.dart';
import '../core/utils.dart';

/// Вспомогательная структура для попытки отправки текста
class _SendAttempt {
  final String path;
  final Map<String, dynamic> body;
  _SendAttempt({required this.path, required this.body});
}

/// Вспомогательная структура для попытки отправки файлов
class _SendFilesAttempt {
  final String path;
  final FormData form;
  _SendFilesAttempt({required this.path, required this.form});
}

class ChatService {
  final ApiClient api;
  final AuthProvider auth;

  ChatService({required this.api, required this.auth});

  // --------- МИР: кандидаты путей ----------
  static const List<String> _rootCandidates = [
    '/api/world/folders/', '/api/world/', '/api/folders/', '/api/world/nodes/',
  ];

  static const List<String> _chatRootCandidates = [
    '/api/world/chats/', '/api/chats/', '/api/rooms/',
  ];

  List<String> _childrenCandidates(String id) => [
    '/api/world/folders/$id/children/',
    '/api/world/folders/$id/',
    '/api/folders/$id/children/',
    '/api/folders/$id/',
    '/api/world/nodes/?parent=$id',
  ];

  List<String> _chatChildrenCandidates(String id) => [
    '/api/world/folders/$id/chats/',
    '/api/folders/$id/chats/',
    '/api/world/chats/?folder=$id',
    '/api/world/chats?folder=$id',
    '/api/world/chats/?folder_id=$id',
    '/api/chats/?folder=$id',
    '/api/chats/?folder_id=$id',
    '/api/rooms/?parent=$id',
    '/api/rooms/?folder=$id',
  ];

  static const List<String> _flatCandidates = [
    '/api/world/nodes/?flat=1',
    '/api/world/folders/?flat=1',
    '/api/world/tree/?flat=1',
    '/api/world/all/',
    '/api/folders/?flat=1',
    '/api/world/?flat=1',
    '/api/world/?format=flat',
  ];

  // --------- СООБЩЕНИЯ: кандидаты путей ----------
  List<String> _messagesListCandidates(String roomId) => [
    '/api/world/chats/$roomId/messages/',
    '/api/world/chats/$roomId/messages',
    '/api/chats/$roomId/messages/',
    '/api/rooms/$roomId/messages/',
    '/api/world/rooms/$roomId/messages/',
    '/api/world/chats/$roomId/history/',
    '/api/world/messages/?room=$roomId',
    '/api/world/messages?room=$roomId',
    '/api/world/messages/?room_id=$roomId',
    '/api/messages/?room=$roomId',
    '/api/messages/?room_id=$roomId',
    '/api/messages/?chat=$roomId',
    '/api/messages?chat=$roomId',
    '/api/messages?chat_id=$roomId',
  ];

  // ----- Утилиты сети -----
  Future<dynamic> _get(String path, {Map<String, dynamic>? qp}) async {
    try {
      final resp = await api.dio.get(path, queryParameters: qp);
      return resp.data;
    } on DioException catch (e) {
      throw Exception('GET $path -> HTTP ${e.response?.statusCode}\n${prettyJson(e.response?.data)}');
    }
  }

  Future<dynamic> _postJson(String path, Map<String, dynamic> body) async {
    try {
      final resp = await api.dio.post(path, data: body);
      return resp.data;
    } on DioException catch (e) {
      throw Exception('POST $path -> HTTP ${e.response?.statusCode}\n${prettyJson(e.response?.data)}');
    }
  }

  Future<dynamic> _postForm(String path, FormData form) async {
    try {
      final resp = await api.dio.post(path, data: form);
      return resp.data;
    } on DioException catch (e) {
      throw Exception('POST $path (multipart) -> HTTP ${e.response?.statusCode}\n${prettyJson(e.response?.data)}');
    }
  }

  // ----- Нормализация сообщения (чтобы author был строковым id) -----
  Map<String, dynamic> _normalizeMessageMap(Map<String, dynamic> m) {
    Map<String, dynamic>? pickMap(dynamic v) =>
        v is Map ? Map<String, dynamic>.from(v) : null;

    void flatten(String key) {
      final obj = pickMap(m[key]);
      if (obj != null) {
        final id = obj['id'] ?? obj['pk'] ?? obj['uuid'];
        if (id != null) m[key] = id.toString();
        // полезные подстановки
        m['author_name'] ??= (obj['nickname'] ?? obj['username'] ?? obj['name'])?.toString();
        m['avatar_url'] ??= (obj['avatar'] ?? obj['avatar_url'])?.toString();
      }
    }

    for (final k in ['author', 'user', 'sender', 'from', 'from_user']) {
      flatten(k);
    }
    return m;
  }

  // ---------- парсеры Мира ----------
  bool _looksLikeDmRaw(Map m) {
    final id = '${m['id'] ?? m['uuid'] ?? ''}'.toLowerCase();
    final title = (m['title'] ?? m['name'] ?? '').toString().toLowerCase();
    final t = (m['type'] ?? m['kind'] ?? '').toString().toLowerCase();
    return id.startsWith('dm:') || title.startsWith('dm:') || t == 'dm' || m['is_dm'] == true;
  }

  List<WorldNode> _parseNodes(dynamic raw, {NodeType? forceType}) {
    List list = const [];
    if (raw is List) {
      list = raw;
    } else if (raw is Map) {
      if (raw['nodes'] is List) list = raw['nodes'];
      else if (raw['results'] is List) list = raw['results'];
      else if (raw['children'] is List) list = raw['children'];
      else if (raw['data'] is List) list = raw['data'];
      else if (raw['items'] is List) list = raw['items'];
      else if (raw['children'] is Map) {
        final ch = raw['children'] as Map;
        list = <dynamic>[
          ...((ch['folders'] as List?) ?? const []),
          ...((ch['chats'] as List?) ?? const []),
          ...((ch['rooms'] as List?) ?? const []),
          ...((ch['nodes'] as List?) ?? const []),
          ...((ch['results'] as List?) ?? const []),
        ];
      } else {
        final merged = <dynamic>[];
        for (final key in ['folders', 'chats', 'rooms']) {
          final v = raw[key];
          if (v is List) merged.addAll(v);
          if (v is Map) {
            if (v['results'] is List) merged.addAll(v['results'] as List);
            if (v['items'] is List) merged.addAll(v['items'] as List);
          }
        }
        if (merged.isNotEmpty) list = merged;
      }
    }
    final maps = list.whereType<Map>().where((m) => !_looksLikeDmRaw(m)).toList();
    final nodes = maps
        .map((e) => WorldNode.fromJson(Map<String, dynamic>.from(e)))
        .map((n) => forceType == null ? n : n.asType(forceType))
        .toList();
    return nodes;
  }

  Future<List<WorldNode>> _tryPaths(List<String> paths, {NodeType? forceType}) async {
    Exception? last;
    for (final p in paths) {
      try {
        final raw = await _get(p);
        final nodes = _parseNodes(raw, forceType: forceType);
        return nodes;
      } catch (e) {
        last = e is Exception ? e : Exception(e.toString());
      }
    }
    throw (last ?? Exception('Не удалось получить список (все пути провалились)'));
  }

  Future<void> _ensureFlatIndex() async {
    if (_flatLoaded) return;
    Exception? last;
    for (final p in _flatCandidates) {
      try {
        final raw = await _get(p);
        final nodes = _parseNodes(raw);
        _byParent.clear();
        for (final n in nodes) {
          final key = n.parentId;
          (_byParent[key] ??= []).add(n);
        }
        _flatLoaded = true;
        return;
      } catch (e) {
        last = e is Exception ? e : Exception(e.toString());
      }
    }
    throw (last ?? Exception('Не удалось собрать плоский индекс дерева'));
  }

  List<WorldNode> _mergeById(List<WorldNode> a, List<WorldNode> b) {
    final map = <String, WorldNode>{};
    for (final n in [...a, ...b]) map[n.id] = n;
    return map.values.toList();
  }

  List<WorldNode> _sortFoldersFirst(List<WorldNode> xs) {
    final l = [...xs];
    l.sort((x, y) => x.type == y.type ? x.title.compareTo(y.title)
        : (x.type == NodeType.folder ? -1 : 1));
    return l;
  }

  // ---------- ПУБЛИЧНО: мир ----------
  final Map<String?, List<WorldNode>> _byParent = {};
  bool _flatLoaded = false;

  Future<List<WorldNode>> fetchRoot() async {
    final folders = await _tryPaths(_rootCandidates);
    var filtered = folders.where((n) => n.type == NodeType.folder).toList();
    if (filtered.any((n) => n.parentId != null)) {
      filtered = filtered.where((n) => n.parentId == null).toList();
    } else if (filtered.isEmpty) {
      await _ensureFlatIndex();
      filtered = (_byParent[null] ?? const []).where((n) => n.type == NodeType.folder).toList();
    }
    return _sortFoldersFirst(filtered);
  }

  Future<List<WorldNode>> fetchChildren(String folderId) async {
    final foldersOrMixed = await _tryPaths(_childrenCandidates(folderId));
    List<WorldNode> chats = [];
    try {
      chats = await _tryPaths(_chatChildrenCandidates(folderId), forceType: NodeType.chat);
    } catch (_) {}
    var combined = _mergeById(foldersOrMixed, chats);
    if (combined.isEmpty || combined.every((n) => n.parentId == null)) {
      await _ensureFlatIndex();
      combined = _mergeById(combined, _byParent[folderId] ?? const []);
    }
    return _sortFoldersFirst(combined);
  }

  // ---------- ПУБЛИЧНО: сообщения ----------
  List<Map<String, dynamic>> _extractMessageList(dynamic raw) {
    List list = const [];
    if (raw is List) list = raw;
    else if (raw is Map) {
      for (final k in ['messages','results','items','data','list']) {
        if (raw[k] is List) { list = raw[k]; break; }
      }
    }
    return list.whereType<Map>()
        .map((e)=>_normalizeMessageMap(Map<String,dynamic>.from(e)))
        .toList();
  }

  Future<List<ChatMessage>> fetchMessages(String roomId, {String? beforeId, int limit = 30}) async {
    // много вариантов, чтобы получить именно последние сообщения
    final qpVariants = <Map<String, dynamic>>[
      {'limit': limit},
      {'limit': limit, 'ordering': '-created_at'},
      {'limit': limit, 'sort': 'desc'},
      {'limit': limit, 'order': 'desc'},
      {'page_size': limit, 'ordering': '-created_at'},
      if (beforeId != null) {'limit': limit, 'before_id': beforeId},
      if (beforeId != null) {'limit': limit, 'cursor': beforeId},
      if (beforeId != null) {'limit': limit, 'before': beforeId},
      if (beforeId != null) {'limit': limit, 'lt_id': beforeId},
    ];

    final paths = _messagesListCandidates(roomId);
    final errs = <String>[];
    for (final p in paths) {
      for (final qp in qpVariants) {
        try {
          final raw = await _get(p, qp: qp);
          var maps = _extractMessageList(raw);
          final myId = '${auth.user?.id ?? ''}';
          final msgs = maps.map((e) => ChatMessage.fromJson(e, myId)).toList()
            ..sort((a,b) => a.createdAt.compareTo(b.createdAt)); // стабильно снизу-вверх
          if (msgs.isNotEmpty) return msgs;
        } catch (e) {
          errs.add('$p ${prettyJson(qp)}\n$e');
        }
      }
    }
    throw Exception('Не удалось загрузить историю (пробовали ${paths.length} путей)\n${errs.take(6).join('\n---\n')}');
  }

  // ----- Отправка текста -----
  List<_SendAttempt> _sendTextCandidates(String roomId, String text, {String? replyTo}) {
    final textBodies = <Map<String, dynamic>>[
      {'text': text},
      {'message': text},
      {'content': text},
      {'body': text},
    ];
    final withReply = <Map<String, dynamic>>[];
    for (final b in textBodies) {
      withReply.add({...b, if (replyTo != null) 'reply_to': replyTo});
      withReply.add({...b, if (replyTo != null) 'reply_to_id': replyTo});
      withReply.add({...b, if (replyTo != null) 'replyId': replyTo});
    }

    final attempts = <_SendAttempt>[];
    final direct = [
      '/api/world/chats/$roomId/messages/',
      '/api/chats/$roomId/messages/',
      '/api/rooms/$roomId/messages/',
    ];
    for (final p in direct) {
      for (final b in withReply) {
        attempts.add(_SendAttempt(path: p, body: b));
      }
    }

    final roomKeys = ['room', 'chat', 'room_id', 'chat_id'];
    for (final k in roomKeys) {
      for (final b in withReply) {
        attempts.add(_SendAttempt(path: '/api/messages/',       body: {k: roomId, ...b}));
        attempts.add(_SendAttempt(path: '/api/world/messages/', body: {k: roomId, ...b}));
      }
    }
    return attempts;
  }

  Future<ChatMessage> sendText(String roomId, String text, {String? replyTo}) async {
    final attempts = _sendTextCandidates(roomId, text, replyTo: replyTo);
    final errs = <String>[];
    for (final a in attempts) {
      try {
        final data = await _postJson(a.path, a.body);
        final myId = '${auth.user?.id ?? ''}';
        dynamic raw = data;
        if (raw is Map && raw['message'] is Map) raw = raw['message'];
        else if (raw is Map && raw['data'] is Map) raw = raw['data'];
        else if (raw is Map && raw['result'] is Map) raw = raw['result'];
        if (raw is! Map) throw Exception('Unexpected response shape');

        final norm = _normalizeMessageMap(Map<String, dynamic>.from(raw));
        return ChatMessage.fromJson(norm, myId);
      } catch (e) {
        errs.add('${a.path}\n$e');
      }
    }
    throw Exception('Не удалось отправить сообщение\n${errs.take(8).join('\n---\n')}');
  }

  // ----- Отправка файлов -----
  FormData _cloneFormData(FormData f) {
    final nf = FormData();
    nf.fields.addAll(List<MapEntry<String, String>>.from(f.fields));
    nf.files.addAll(List<MapEntry<String, MultipartFile>>.from(f.files));
    return nf;
  }

  List<_SendFilesAttempt> _sendFilesCandidates(String roomId, FormData form) {
    return [
      _SendFilesAttempt(path: '/api/world/chats/$roomId/messages/', form: _cloneFormData(form)),
      _SendFilesAttempt(path: '/api/chats/$roomId/messages/',      form: _cloneFormData(form)),
      _SendFilesAttempt(path: '/api/rooms/$roomId/messages/',      form: _cloneFormData(form)),
      (() { final f=_cloneFormData(form)..fields.add(MapEntry('room', roomId)); return _SendFilesAttempt(path:'/api/messages/',       form:f); })(),
      (() { final f=_cloneFormData(form)..fields.add(MapEntry('chat', roomId)); return _SendFilesAttempt(path:'/api/messages/',       form:f); })(),
      (() { final f=_cloneFormData(form)..fields.add(MapEntry('room', roomId)); return _SendFilesAttempt(path:'/api/world/messages/', form:f); })(),
    ];
  }

  Future<ChatMessage> sendFiles(String roomId, List<File> files, {String? text, String? replyTo}) async {
    final form = FormData();
    if (text != null && text.trim().isNotEmpty) {
      form.fields.add(MapEntry('text', text.trim()));
      form.fields.add(MapEntry('message', text.trim()));
      form.fields.add(MapEntry('content', text.trim()));
      form.fields.add(MapEntry('body', text.trim()));
    }
    if (replyTo != null) {
      form.fields.add(MapEntry('reply_to', replyTo));
      form.fields.add(MapEntry('reply_to_id', replyTo));
      form.fields.add(MapEntry('replyId', replyTo));
    }
    for (final f in files) {
      final name = f.path.split(Platform.pathSeparator).last;
      final part = await MultipartFile.fromFile(f.path, filename: name);
      form.files.add(MapEntry('files', part));
      form.files.add(MapEntry('attachments', part));
      form.files.add(MapEntry('file', part));
    }

    final attempts = _sendFilesCandidates(roomId, form);
    final errs = <String>[];
    for (final a in attempts) {
      try {
        final data = await _postForm(a.path, a.form);
        final myId = '${auth.user?.id ?? ''}';
        dynamic raw = data;
        if (raw is Map && raw['message'] is Map) raw = raw['message'];
        else if (raw is Map && raw['data'] is Map) raw = raw['data'];
        else if (raw is Map && raw['result'] is Map) raw = raw['result'];
        if (raw is! Map) throw Exception('Unexpected response shape');

        final norm = _normalizeMessageMap(Map<String, dynamic>.from(raw));
        return ChatMessage.fromJson(norm, myId);
      } catch (e) {
        errs.add('${a.path}\n$e');
      }
    }
    throw Exception('Не удалось отправить вложение\n${errs.take(8).join('\n---\n')}');
  }
}
