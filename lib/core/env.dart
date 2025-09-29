import 'package:flutter_dotenv/flutter_dotenv.dart';

class Env {
  static String get baseUrl =>
      (dotenv.env['BASE_URL'] ?? 'http://10.0.2.2:8000').trim();

  /// Всегда возвращаем корректную ws-схему, чистим '#' и лишние пробелы.
  static String get wsBaseUrl {
    final raw = (dotenv.env['WS_BASE_URL'] ?? baseUrl).trim().replaceAll('#', '');
    if (raw.startsWith('ws://') || raw.startsWith('wss://')) return raw;
    if (raw.startsWith('https://')) return raw.replaceFirst('https://', 'wss://');
    if (raw.startsWith('http://'))  return raw.replaceFirst('http://',  'ws://');
    return 'ws://$raw';
  }
}
