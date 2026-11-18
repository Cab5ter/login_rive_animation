import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? initializationError;
  if (isFirebaseConfigured) {
    try {
      await Firebase.initializeApp(options: firebaseOptions);
    } catch (_) {
      initializationError =
          'No se pudo conectar con Firebase. Inténtalo de nuevo más tarde.';
    }
  } else {
    initializationError = 'Falta configurar Firebase para iniciar sesión.';
  }
  runApp(MainApp(initializationError: initializationError));
}

class MainApp extends StatelessWidget {
  const MainApp({super.key, this.initializationError});

  final String? initializationError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Login del osito',
      home: LoginScreen(initializationError: initializationError),
    );
  }
}
