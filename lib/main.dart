import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';
import 'services/codemx_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? error;
  if (isFirebaseConfigured) {
    try {
      await Firebase.initializeApp(options: firebaseOptions);
    } catch (_) {
      error = 'No se pudo inicializar Firebase. Revisa la configuración de esta plataforma.';
    }
  } else {
    error = 'Falta configurar Firebase para iniciar sesión.';
  }
  runApp(MainApp(initializationError: error));
}

class MainApp extends StatefulWidget {
  const MainApp({super.key, this.initializationError});
  final String? initializationError;
  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  final _auth = AuthService();
  final _api = CodeMxService();
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'CodeMx',
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff10b981),
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color(0xff0b1120),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    ),
    // Cada apertura comienza en el osito, aunque Firebase conserve su usuario local.
    home: LoginScreen(
      authService: _auth,
      codeMxService: _api,
      initializationError: widget.initializationError,
    ),
  );
  @override
  void dispose() {
    _api.close();
    super.dispose();
  }
}
