// Punto de entrada de la versión WEB de AquaLeak.
//   flutter run -d chrome -t lib/main_web.dart --dart-define=API_URL=http://localhost:8000
//   flutter build web --release -t lib/main_web.dart
// La app móvil sigue usando lib/main.dart (no se modifica).
import 'package:flutter/material.dart';

import 'web/api_client.dart';
import 'web/auth_page.dart';
import 'web/models.dart';
import 'web/shell.dart';

void main() {
  runApp(const AquaLeakWebApp());
}

class AquaLeakWebApp extends StatelessWidget {
  const AquaLeakWebApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AQUALEAK - Monitoreo Inteligente',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0B1120),
        cardColor: const Color(0xFF151E32),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF3B82F6),
          secondary: Color(0xFF10B981),
          error: Color(0xFFEF4444),
          surface: Color(0xFF151E32),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0F172A),
          elevation: 0,
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      home: const _Gate(),
    );
  }
}

class _Gate extends StatefulWidget {
  const _Gate();

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  late final Future<void> _init = ApiClient.instance.restore();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _init,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        return ValueListenableBuilder<AppUser?>(
          valueListenable: ApiClient.instance.authState,
          builder: (context, user, _) {
            if (user == null) return const AuthPage();
            return AppShell(key: ValueKey(user.id), user: user);
          },
        );
      },
    );
  }
}
