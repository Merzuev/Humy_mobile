import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../home/home_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  static const routeName = '/login';
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _loginCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _loginFocus = FocusNode();
  final _passFocus = FocusNode();

  bool _isPhone = false; // переключатель "email / телефон"
  bool _obscure = true;  // показать/скрыть пароль
  String? _error;

  @override
  void dispose() {
    _loginCtrl.dispose();
    _passCtrl.dispose();
    _loginFocus.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    final auth = context.read<AuthProvider>();
    setState(() => _error = null);

    final err = await auth.signIn(
      login: _loginCtrl.text.trim(),
      password: _passCtrl.text,
    );

    if (!mounted) return;

    if (err == null) {
      Navigator.of(context).pushReplacementNamed(HomeScreen.routeName);
    } else {
      setState(() => _error = err);
    }
  }

  String? _validateLogin(String? v) {
    final val = v?.trim() ?? '';
    if (val.isEmpty) {
      return _isPhone ? 'Введите телефон' : 'Введите email';
    }
    if (_isPhone) {
      // очень мягкая проверка телефона в формате +цифры
      final phoneOk = RegExp(r'^\+\d{6,}$').hasMatch(val);
      if (!phoneOk) return 'Неверный формат телефона (пример: +33XXXXXXXXX)';
    } else {
      // базовая проверка email
      final emailOk = RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(val);
      if (!emailOk) return 'Неверный email';
    }
    return null;
  }

  String? _validatePassword(String? v) {
    if (v == null || v.isEmpty) return 'Введите пароль';
    if (v.length < 6) return 'Минимум 6 символов';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final loading = context.watch<AuthProvider>().isLoading;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Humy', style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  const Text('Вход в аккаунт', style: TextStyle(fontSize: 16)),
                  const SizedBox(height: 24),

                  if (_error != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(_error!, style: const TextStyle(color: Colors.red)),
                    ),

                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment(value: false, label: Text('Email'), icon: Icon(Icons.email_outlined)),
                              ButtonSegment(value: true, label: Text('Телефон'), icon: Icon(Icons.phone_iphone)),
                            ],
                            selected: {_isPhone},
                            onSelectionChanged: (s) {
                              setState(() {
                                _isPhone = s.first;
                                _error = null;
                              });
                              _loginCtrl.selection = TextSelection.collapsed(offset: _loginCtrl.text.length);
                              _loginFocus.requestFocus();
                            },
                          ),
                        ),
                        const SizedBox(height: 12),

                        TextFormField(
                          controller: _loginCtrl,
                          focusNode: _loginFocus,
                          decoration: InputDecoration(
                            labelText: _isPhone ? 'Телефон' : 'Email',
                            hintText: _isPhone ? '+33XXXXXXXXX' : 'user@example.com',
                            prefixIcon: Icon(_isPhone ? Icons.phone_iphone : Icons.email_outlined),
                          ),
                          keyboardType: _isPhone ? TextInputType.phone : TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: _isPhone ? const [AutofillHints.telephoneNumber] : const [AutofillHints.email],
                          validator: _validateLogin,
                          onChanged: (_) => setState(() => _error = null),
                          onFieldSubmitted: (_) => _passFocus.requestFocus(),
                        ),

                        const SizedBox(height: 12),

                        TextFormField(
                          controller: _passCtrl,
                          focusNode: _passFocus,
                          decoration: InputDecoration(
                            labelText: 'Пароль',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              onPressed: () => setState(() => _obscure = !_obscure),
                              icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                              tooltip: _obscure ? 'Показать пароль' : 'Скрыть пароль',
                            ),
                          ),
                          obscureText: _obscure,
                          textInputAction: TextInputAction.done,
                          validator: _validatePassword,
                          onChanged: (_) => setState(() => _error = null),
                          onFieldSubmitted: (_) => _submit(),
                        ),

                        const SizedBox(height: 20),

                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: loading ? null : _submit,
                            child: loading
                                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Text('Войти'),
                          ),
                        ),

                        const SizedBox(height: 12),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton(
                              onPressed: () {
                                Navigator.of(context).pushNamed(RegisterScreen.routeName);
                              },
                              child: const Text('Создать аккаунт'),
                            ),
                            TextButton(
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Восстановление пароля подключим позже')),
                                );
                              },
                              child: const Text('Забыли пароль?'),
                            ),
                          ],
                        ),
                      ],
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
