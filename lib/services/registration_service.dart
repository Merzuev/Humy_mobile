import 'dart:io';
import 'package:dio/dio.dart';
import '../core/utils.dart';
import '../services/api_client.dart';
import '../models/user.dart';

class RegistrationService {
  final ApiClient api;
  RegistrationService(this.api);

  // те же regex, что и на форме
  static final RegExp _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _phoneRe = RegExp(r'^\+\d{6,15}$');

  static const Map<String, String> _langCodes = {
    'english': 'en',
    'russian': 'ru',
    'german': 'de',
    'french': 'fr',
    'spanish': 'es',
    'italian': 'it',
    'dutch': 'nl',
    'turkish': 'tr',
    'arabic': 'ar',
    'chinese': 'zh',
    'japanese': 'ja',
    'korean': 'ko',
    'hindi': 'hi',
    'portuguese': 'pt',
    'ukrainian': 'uk',
    'polish': 'pl',
    'czech': 'cs',
    'romanian': 'ro',
    'persian': 'fa',
    'urdu': 'ur',
  };

  List<String> _mapLangsToCodes(List<dynamic> langs) {
    return langs.map((e) {
      final name = '$e'.toLowerCase().trim();
      return _langCodes[name] ?? name;
    }).toList();
  }

  List<String> _mapInterestsToSlugs(List<dynamic> items) {
    return items.map((e) => slugify('$e')).toList();
  }

  Future<void> registerCombined({
    required Map<String, dynamic> account,
    required Map<String, dynamic> profile,
  }) async {
    // Забираем значения и подстраховываемся: если по ошибке пришёл номер в email — перекладываем в phone.
    String? email = account['email']?.toString().trim();
    String? phone = account['phone']?.toString().trim();

    if (email != null && !_emailRe.hasMatch(email)) {
      if (_phoneRe.hasMatch(email)) {
        phone = email;
        email = null;
      } else {
        // пусть сервер скажет точнее, но поле мы не будем слать, чтобы не вызывать "Enter a valid email"
        email = null;
      }
    }
    if (phone != null && !_phoneRe.hasMatch(phone)) {
      // если вдруг это email — перекладываем
      if (_emailRe.hasMatch(phone)) {
        email = phone;
        phone = null;
      }
    }

    final isoBirth =
    profile['birth_date'] != null ? toIsoDate(profile['birth_date'] as String) : null;

    final languageCodes = _mapLangsToCodes((profile['languages'] as List?) ?? const []);
    final interestSlugs = _mapInterestsToSlugs((profile['interests'] as List?) ?? const []);

    final File? avatar = profile['avatar'] as File?;

    final form = FormData();

    // Аккаунт
    if (email != null) form.fields.add(MapEntry('email', email));
    if (phone != null) form.fields.add(MapEntry('phone', phone));
    form.fields.add(MapEntry('password', '${account['password']}'));
    if (account['interface_language'] != null) {
      form.fields.add(MapEntry('interface_language', '${account['interface_language']}'));
    }

    // Профиль
    if (profile['nickname'] != null) form.fields.add(MapEntry('nickname', '${profile['nickname']}'));
    if (isoBirth != null) form.fields.add(MapEntry('birth_date', isoBirth));
    if (profile['country'] != null) form.fields.add(MapEntry('country', '${profile['country']}'));
    if (profile['city'] != null) form.fields.add(MapEntry('city', '${profile['city']}'));

    // Массивы — как JSON-строки (под DRF удобно). Если нужно иначе — поменяем сразу после ответа.
    if (languageCodes.isNotEmpty) {
      form.fields.add(MapEntry('languages', prettyJson(languageCodes)));
    }
    if (interestSlugs.isNotEmpty) {
      form.fields.add(MapEntry('interests', prettyJson(interestSlugs)));
    }

    if (avatar != null) {
      final filename = avatar.path.split(Platform.pathSeparator).last;
      form.files.add(MapEntry(
        'avatar',
        await MultipartFile.fromFile(avatar.path, filename: filename),
      ));
    }

    try {
      await api.dio.post('/api/register/', data: form);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;
      final message = [
        'Ошибка регистрации (HTTP $status)',
        if (data != null) prettyJson(data),
      ].join('\n');
      throw Exception(message);
    }
  }

  Future<AppUser> fetchProfile() async {
    final resp = await api.dio.get('/api/profile/');
    return AppUser.fromJson(resp.data);
  }
}
