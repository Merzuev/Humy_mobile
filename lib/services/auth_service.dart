import 'package:dio/dio.dart';
import '../models/auth_tokens.dart';
import '../models/user.dart';
import 'api_client.dart';

class AuthService {
  final ApiClient api;

  AuthService(this.api);

  Future<AuthTokens> login({required String login, required String password}) async {
    // Твой backend принимает либо email, либо телефон. Передадим в поле "email" или "username"?
    // На вебе обычно /auth/jwt/create/ принимает { email, password } или { username, password }.
    // Сделаем универсально: попробуем email -> если 400, попробуем username.
    try {
      final resp = await api.dio.post('/auth/jwt/create/', data: {
        'email': login,
        'password': password,
      });
      return AuthTokens.fromJson(resp.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 400 || e.response?.statusCode == 401) {
        final resp = await api.dio.post('/auth/jwt/create/', data: {
          'username': login,
          'password': password,
        });
        return AuthTokens.fromJson(resp.data);
      }
      rethrow;
    }
  }

  Future<AppUser> fetchProfile() async {
    final resp = await api.dio.get('/api/profile/');
    return AppUser.fromJson(resp.data);
  }
}
