// Prueba optativa: crea una cuenta REAL y solicita UN correo de recuperación.
// Ejecutar solo con una dirección autorizada mediante TEST_EMAIL y TEST_PASSWORD.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:login_rive_animation/main.dart' as app;
import 'package:login_rive_animation/screens/login_screen.dart';
import 'package:login_rive_animation/screens/codemx_screen.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const email = String.fromEnvironment('TEST_EMAIL');
  const password = String.fromEnvironment('TEST_PASSWORD');
  const register = bool.fromEnvironment(
    'TEST_CREATE_ACCOUNT',
    defaultValue: true,
  );
  const sendRecovery = bool.fromEnvironment(
    'TEST_SEND_RECOVERY',
    defaultValue: true,
  );
  const captureScreenshots = bool.fromEnvironment(
    'TEST_SCREENSHOTS',
    defaultValue: false,
  );
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final limit = DateTime.now().add(const Duration(seconds: 60));
    while (finder.evaluate().isEmpty && DateTime.now().isBefore(limit)) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(finder, findsWidgets);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> screenshot(WidgetTester tester, String name) async {
    if (!captureScreenshots) return;
    await tester.pump(const Duration(milliseconds: 500));
    await binding.takeScreenshot(name);
  }

  testWidgets('Hito 1 real: Firebase, CodeMx y recuperación en Android', (
    tester,
  ) async {
    expect(
      email.endsWith('@tecdesoftware.edu.mx'),
      isTrue,
      reason: 'Indica un correo institucional autorizado.',
    );
    expect(
      password.isNotEmpty,
      isTrue,
      reason: 'Proporciona una contraseña temporal por configuración local.',
    );
    await app.main();
    await tester.pump(const Duration(seconds: 3));
    if (captureScreenshots) await binding.convertFlutterSurfaceToImage();
    await tester.pump();
    await screenshot(tester, '01-login-rive');
    // Rechazo real de Firebase: no se indica qué campo falló.
    await tester.enterText(find.byKey(const Key('login-email')), email);
    await tester.enterText(
      find.byKey(const Key('login-password')),
      'ClaveIncorrecta!987',
    );
    await tap(tester, find.byKey(const Key('login-submit')));
    await waitFor(tester, find.byKey(const Key('login-error')));
    await screenshot(tester, '02-error-global');
    await tester.enterText(find.byKey(const Key('login-password')), '');
    if (register) {
      await tap(tester, find.text('Crear cuenta · Sign up'));
      await tester.enterText(find.byKey(const Key('signup-email')), email);
      await tester.enterText(
        find.byKey(const Key('signup-password')),
        password,
      );
      await tester.enterText(find.byKey(const Key('signup-confirm')), password);
      // Se ocultan los valores de contraseña por defecto.
      await screenshot(tester, '03-registro-institucional');
      await tap(tester, find.text('Crear mi cuenta'));
      await waitFor(tester, find.byType(LoginScreen));
      await screenshot(tester, '04-cuenta-creada');
    }
    await tester.enterText(find.byKey(const Key('login-email')), email);
    await tester.enterText(find.byKey(const Key('login-password')), password);
    await tap(tester, find.byKey(const Key('login-submit')));
    await waitFor(tester, find.byType(CodeMxScreen));
    await waitFor(tester, find.text('Hola, Mundo'));
    await screenshot(tester, '05-catalogo-codemx');
    await tap(tester, find.text('Hola, Mundo'));
    await waitFor(tester, find.text('Tu solución en Python'));
    await tester.enterText(find.byType(TextField), 'print("Hola, Mundo!")');
    await tap(tester, find.text('Enviar solución'));
    await waitFor(tester, find.text('¡Solución aceptada!'));
    await screenshot(tester, '06-reto-codemx');
    await tester.pageBack();
    await tester.pump(const Duration(milliseconds: 500));
    await tap(tester, find.text('Cursos'));
    await waitFor(tester, find.text('Tu ruta de aprendizaje'));
    await screenshot(tester, '07-cursos-codemx');
    await tap(tester, find.text('Ranking'));
    await waitFor(tester, find.text('Tabla de posiciones'));
    await screenshot(tester, '08-ranking-codemx');
    await tap(tester, find.byTooltip('Cerrar sesión'));
    await waitFor(tester, find.byType(LoginScreen));
    expect(FirebaseAuth.instance.currentUser, isNull);
    await screenshot(tester, '09-sesion-cerrada');
    if (sendRecovery) {
      await tap(tester, find.text('¿Olvidaste tu contraseña?'));
      await tester.enterText(find.byKey(const Key('reset-email')), email);
      await tap(tester, find.text('Enviar enlace de recuperación'));
      await waitFor(tester, find.text('Revisa tu correo'));
      await screenshot(tester, '10-recuperacion-solicitada');
    }
  }, timeout: const Timeout(Duration(minutes: 8)));
}
