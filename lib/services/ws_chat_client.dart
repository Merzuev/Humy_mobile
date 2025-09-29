import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../core/env.dart';
import '../services/storage_service.dart';
import '../models/message.dart';

class WsChatClient {
  final StorageService storage;
  WebSocketChannel? _channel;
  StreamSubscription? _sub;

  final _incoming = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get rawStream => _incoming.stream;
  bool get isConnected => _channel != null;

  WsChatClient({required this.storage});

  Future<void> connect(String roomId) async {
    await disconnect();
    final token = await storage.readAccess();

    // Собираем и чистим URL
    final base = Env.wsBaseUrl.replaceAll('#', '');
    final wsUrl = '$base/ws/chat/$roomId/?token=$token';

    _channel = WebSocketChannel.connect(Uri.parse(wsUrl));
    _sub = _channel!.stream.listen((event) {
      try {
        final data = event is String ? json.decode(event) : event;
        if (data is Map<String, dynamic>) _incoming.add(data);
      } catch (_) {}
    }, onDone: () => disconnect(), onError: (_) => disconnect());
  }


  Future<void> sendText(String text) async {
    final ch = _channel;
    if (ch == null) return;
    final payload = json.encode({'type': 'message', 'text': text});
    ch.sink.add(payload);
  }

  Future<void> disconnect() async {
    await _sub?.cancel();
    _sub = null;
    await _channel?.sink.close();
    _channel = null;
  }

  void dispose() {
    _incoming.close();
    disconnect();
  }

  /// Пробуем превратить сырой WS-пакет в ChatMessage (популярные варианты)
  static ChatMessage? tryParseMessage(Map<String, dynamic> data, String myUserId) {
    final type = data['type']?.toString();
    dynamic m = data['message'] ?? data['payload'] ?? data['data'] ?? data;
    if (type != null && type != 'message' && type != 'chat.message') return null;
    if (m is Map<String, dynamic>) {
      return ChatMessage.fromJson(m, myUserId);
    }
    return null;
  }
}
