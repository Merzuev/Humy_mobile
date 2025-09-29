import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import 'profile_setup_screen.dart';

class RegisterScreen extends StatefulWidget {
  static const routeName = '/register';
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _loginCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _pass2Ctrl = TextEditingController();

  final _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  final _phoneRe = RegExp(r'^\+\d{6,15}$'); // E.164 лайтово

  bool _isPhone = false; // текущее положение тумблера
  String _interfaceLanguage = 'ru';

  @override
  void dispose() {
    _loginCtrl.dispose();
    _passCtrl.dispose();
    _pass2Ctrl.dispose();
    super.dispose();
  }

  void _autoDetectContactType(String v) {
    final t = v.trim();
    // если номер в формате +цифры — включаем "телефон"
    if (_phoneRe.hasMatch(t) && !_isPhone) {
      setState(() => _isPhone = true);
      return;
    }
    // если содержит '@' и выглядит как email — включаем "email"
    if (_emailRe.hasMatch(t) && _isPhone) {
      setState(() => _isPhone = false);
    }
  }

  String? _validateLogin(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return _isPhone ? 'Введите телефон' : 'Введите email';
    if (_isPhone) {
      if (!_phoneRe.hasMatch(t)) return 'Телефон в формате +123456789';
    } else {
      if (!_emailRe.hasMatch(t)) return 'Введите корректный email';
    }
    return null;
  }

  String? _validatePassword(String? v) {
    if (v == null || v.isEmpty) return 'Введите пароль';
    if (v.length < 6) return 'Минимум 6 символов';
    return null;
  }

  void _toProfileSetup() {
    if (!_formKey.currentState!.validate()) return;

    final loginValue = _loginCtrl.text.trim();
    final password = _passCtrl.text;

    // Формируем account, но с доп. безопасностью:
    // если пользователь по ошибке выбрал "email", но ввёл телефон (или наоборот),
    // мы всё равно отправим в правильное поле.
    final isPhoneLike = _phoneRe.hasMatch(loginValue);
    final isEmailLike = _emailRe.hasMatch(loginValue);

    final Map<String, dynamic> account = {
      if ((_isPhone && isPhoneLike) || (!isEmailLike && isPhoneLike)) 'phone': loginValue,
      if ((!_isPhone && isEmailLike) || (!isPhoneLike && isEmailLike)) 'email': loginValue,
      // fallback (если оба regex не сработали, но форма прошла валидацию — такое маловероятно):
      if (!isPhoneLike && !isEmailLike) (_isPhone ? 'phone' : 'email'): loginValue,
      'password': password,
      'interface_language': _interfaceLanguage,
    };

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfileSetupScreen(accountData: account),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<AuthProvider>().isLoading;

    return Scaffold(
      appBar: AppBar(title: const Text('Создать аккаунт')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: ListView(
                children: [
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Email'), icon: Icon(Icons.email_outlined)),
                      ButtonSegment(value: true, label: Text('Телефон'), icon: Icon(Icons.phone_iphone)),
                    ],
                    selected: {_isPhone},
                    onSelectionChanged: (s) => setState(() => _isPhone = s.first),
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _loginCtrl,
                    decoration: InputDecoration(
                      labelText: _isPhone ? 'Телефон' : 'Email',
                      hintText: _isPhone ? '+33XXXXXXXXX' : 'user@example.com',
                    ),
                    keyboardType: _isPhone ? TextInputType.phone : TextInputType.emailAddress,
                    autofillHints: _isPhone ? const [AutofillHints.telephoneNumber] : const [AutofillHints.email],
                    validator: _validateLogin,
                    onChanged: _autoDetectContactType,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _passCtrl,
                    decoration: const InputDecoration(labelText: 'Пароль'),
                    obscureText: true,
                    validator: _validatePassword,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _pass2Ctrl,
                    decoration: const InputDecoration(labelText: 'Повторите пароль'),
                    obscureText: true,
                    validator: (v) => (v != _passCtrl.text) ? 'Пароли не совпадают' : null,
                  ),
                  const SizedBox(height: 12),

                  DropdownButtonFormField<String>(
                    value: _interfaceLanguage,
                    items: const [
                      DropdownMenuItem(value: 'ru', child: Text('Русский')),
                      DropdownMenuItem(value: 'en', child: Text('English')),
                      DropdownMenuItem(value: 'fr', child: Text('Français')),
                      DropdownMenuItem(value: 'de', child: Text('Deutsch')),
                    ],
                    onChanged: (v) => setState(() => _interfaceLanguage = v ?? 'ru'),
                    decoration: const InputDecoration(labelText: 'Язык интерфейса'),
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: isLoading ? null : _toProfileSetup,
                      child: const Text('Далее'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
