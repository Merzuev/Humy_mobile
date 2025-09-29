import 'package:flutter/foundation.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/storage_service.dart';
import '../models/auth_tokens.dart';

class AuthProvider extends ChangeNotifier {
  final StorageService storage;
  late final ApiClient api;
  late final AuthService auth;

  AppUser? _user;
  bool _bootstrapping = true;
  bool _loading = false;

  AuthProvider(this.storage) {
    api = ApiClient(storage: storage);
    auth = AuthService(api);
    _bootstrap();
  }

  bool get isBootstrapping => _bootstrapping;
  bool get isLoading => _loading;
  bool get isAuthenticated => _user != null;
  AppUser? get user => _user;

  Future<void> _bootstrap() async {
    try {
      final token = await storage.readAccess();
      if (token != null && token.isNotEmpty) {
        // Пытаемся получить профиль
        _user = await auth.fetchProfile();
      }
    } catch (_) {
      // игнорируем, останемся на экране логина
    } finally {
      _bootstrapping = false;
      notifyListeners();
    }
  }

  Future<String?> signIn({required String login, required String password}) async {
    _loading = true;
    notifyListeners();
    try {
      final AuthTokens tokens = await auth.login(login: login, password: password);
      await api.setTokens(access: tokens.access, refresh: tokens.refresh);
      _user = await auth.fetchProfile();
      return null; // ок
    } catch (e) {
      return 'Неверный логин или пароль';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    _user = null;
    await api.clearAuth();
    notifyListeners();
  }
}
