import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'repositories/app_repository.dart';
import 'repositories/mock_repository.dart';
import 'screens/activation_screen.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'screens/splash_screen.dart';
import 'state/auth_provider.dart';
import 'state/chat_provider.dart';  
import 'state/items_provider.dart';
import 'state/wishlist_provider.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = await _createRepository();
  runApp(CoolstuffApp(repository: repository));
}

Future<AppRepository> _createRepository() async {
  if (kUseMock) {
    return MockRepository.create();
  }
  // The REST + WebSocket client for docs/API_BACKEND.md is not written yet.
  // Keep the switch explicit so a release build never silently falls back to
  // the demo backend.
  throw UnsupportedError(
    'Mode backend asli belum tersedia. Build dengan USE_MOCK=true atau hubungkan ApiRepository ke $kApiBaseUrl.',
  );
}

class CoolstuffApp extends StatelessWidget {
  const CoolstuffApp({super.key, required this.repository});

  final AppRepository repository;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppRepository>.value(value: repository),
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(repository)..restoreSession(),
        ),
        ChangeNotifierProxyProvider<AuthProvider, ItemsProvider>(
          create: (_) => ItemsProvider(repository),
          update: (_, auth, items) {
            items!.updateSession(auth.user);
            return items;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, WishlistProvider>(
          create: (_) => WishlistProvider(),
          update: (_, auth, wishlist) {
            wishlist!.updateUser(auth.user?.id);
            return wishlist;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, ChatProvider>(
          create: (_) => ChatProvider(repository),
          update: (_, auth, chat) {
            chat!.updateSession(auth.user);
            return chat;
          },
        ),
      ],
      child: MaterialApp(
        title: 'coolstuff',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const AuthGate(),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    if (auth.status == AuthStatus.restoring) {
      return const SplashScreen();
    }
    if (user == null) {
      return const LoginScreen();
    }
    if (user.role.isSeller && !user.isActivated) {
      return const ActivationScreen();
    }
    return MainShell(key: ValueKey('shell-${user.id}'));
  }
}
