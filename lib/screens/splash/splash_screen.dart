import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../auth/login_screen.dart';
import '../home/home_screen.dart';

class SplashScreen extends StatelessWidget {
  static const routeName = '/';
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (_, auth, __) {
        if (auth.isBootstrapping) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (auth.isAuthenticated) {
          // Уже вошли
          Future.microtask(() =>
              Navigator.of(context).pushReplacementNamed(HomeScreen.routeName));
        } else {
          Future.microtask(() =>
              Navigator.of(context).pushReplacementNamed(LoginScreen.routeName));
        }
        return const SizedBox.shrink();
      },
    );
  }
}
