import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:collection/collection.dart';

import '../models/message.dart';
import '../services/chat_service.dart';
import '../services/ws_chat_client.dart';
import '../services/storage_service.dart';
import '../providers/auth_provider.dart';

class ChatProvider extends ChangeNotifier {
  final ChatService chat;
  final StorageService storage;
  final AuthProvider auth;
  WsChatClient? _ws;

  String? _roomId;
  bool _loading = false;
  bool _sending = false;
  bool _historyExhausted = false;
  String? _error;
  ChatMessage? _replyTo;

  final List<ChatMessage> _messages = [];
  StreamSubscription? _wsSub;

  ChatProvider({required this.chat, required this.storage, required this.auth});

  bool get isLoading => _loading;
  bool get isSending => _sending;
  String? get error => _error;
  ChatMessage? get replyTo => _replyTo;
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  Future<void> openRoom(String roomId) async {
    await closeRoom();
    _roomId = roomId;
    _loading = true;
    _error = null;
    _historyExhausted = false;
    _messages.clear();
    notifyListeners();

    try {
      final latest = await chat.fetchMessages(roomId, limit: 30);
      _messages.addAll(latest);
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }

    // WS-подключение
    _ws = WsChatClient(storage: storage);
    await _ws!.connect(roomId);
    _wsSub = _ws!.rawStream.listen((data) {
      final msg = WsChatClient.tryParseMessage(data, '${auth.user?.id ?? ''}');
      if (msg != null && msg.roomId == _roomId) {
        if (_messages.firstWhereOrNull((m) => m.id == msg.id) == null) {
          _messages.add(msg);
          notifyListeners();
        }
      }
    });
  }

  Future<void> loadOlder() async {
    if (_loading || _historyExhausted || _roomId == null) return;
    _loading = true;
    notifyListeners();
    try {
      final beforeId = _messages.isNotEmpty ? _messages.first.id : null;
      final older = await chat.fetchMessages(_roomId!, beforeId: beforeId, limit: 30);
      if (older.isEmpty) {
        _historyExhausted = true;
      } else {
        _messages.insertAll(0, older);
      }
    } catch (_) {
      // ignore
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void setReplyTo(ChatMessage? m) {
    _replyTo = m;
    notifyListeners();
  }

  ChatMessage _localMessage({required String text}) {
    final myId = '${auth.user?.id ?? ''}';
    return ChatMessage(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      roomId: _roomId ?? '',
      authorId: myId,
      authorName: auth.user?.email ?? 'Me',
      avatarUrl: auth.user?.avatarUrl,
      replyToId: _replyTo?.id,
      text: text,
      createdAt: DateTime.now(),
      isMine: true,
      attachments: const [],
    );
  }

  Future<void> _refreshLatest() async {
    if (_roomId == null) return;
    try {
      final latest = await chat.fetchMessages(_roomId!, limit: 30);
      final map = {for (final m in latest) m.id: m};
      for (final m in _messages) { map[m.id] = m; } // сохраняем локальные, если их ещё нет на сервере
      final merged = map.values.toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      _messages
        ..clear()
        ..addAll(merged);
      notifyListeners();
    } catch (_) { /* молчим */ }
  }

  Future<void> sendText(String text) async {
    if (_roomId == null || text.trim().isEmpty || _sending) return;
    _sending = true; notifyListeners();
    try {
      final sent = await chat.sendText(_roomId!, text.trim(), replyTo: _replyTo?.id);
      _messages.add(sent);
      _replyTo = null;
    } catch (e) {
      // оптимистическое отображение
      _messages.add(_localMessage(text: text.trim()));
      _error = e.toString(); // на экран не лезем, но лог сохраним
    } finally {
      _sending = false; notifyListeners();
      // мягкий рефреш истории, чтобы заменить локальное сообщение настоящим
      unawaited(_refreshLatest());
    }
  }

  Future<void> sendFiles(List<File> files, {String? text}) async {
    if (_roomId == null || files.isEmpty || _sending) return;
    _sending = true; notifyListeners();
    try {
      final sent = await chat.sendFiles(_roomId!, files, text: text, replyTo: _replyTo?.id);
      _messages.add(sent);
      _replyTo = null;
    } catch (e) {
      // покажем заглушку-сообщение хотя бы с текстом
      if ((text ?? '').trim().isNotEmpty) {
        _messages.add(_localMessage(text: text!.trim()));
      }
      _error = e.toString();
    } finally {
      _sending = false; notifyListeners();
      unawaited(_refreshLatest());
    }
  }

  Future<void> closeRoom() async {
    await _wsSub?.cancel(); _wsSub = null;
    await _ws?.disconnect(); _ws = null;
  }

  @override
  void dispose() {
    closeRoom();
    super.dispose();
  }
}
