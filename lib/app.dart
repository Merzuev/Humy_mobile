import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'providers/auth_provider.dart';
import 'services/storage_service.dart';
import 'screens/splash/splash_screen.dart';

// +++
import 'providers/world_provider.dart';
import 'services/chat_service.dart';

class HumyApp extends StatelessWidget {
  const HumyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider(StorageService())),
        // WorldProvider зависит от AuthProvider (для api)
        ChangeNotifierProxyProvider<AuthProvider, WorldProvider>(
          create: (_) => WorldProvider(
            chat: ChatService(api: _.read<AuthProvider>().api, auth: _.read<AuthProvider>()),
          ),
          update: (_, auth, prev) => prev ?? WorldProvider(
            chat: ChatService(api: auth.api, auth: auth),
          ),
        ),
      ],
      child: MaterialApp(
        title: 'Humy',
        theme: buildAppTheme(),
        onGenerateRoute: AppRouter.onGenerateRoute,
        initialRoute: SplashScreen.routeName,
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
