import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:login_rive_animation/main.dart' as app;
import 'package:login_rive_animation/screens/codemx_screen.dart';
import 'package:login_rive_animation/screens/login_screen.dart';
import 'package:login_rive_animation/services/auth_service.dart';
import 'package:login_rive_animation/services/codemx_service.dart';
import 'package:login_rive_animation/widgets/reto_card.dart';

const _email = String.fromEnvironment('TEST_EMAIL');
const _password = String.fromEnvironment('TEST_PASSWORD');
const _local = bool.fromEnvironment('TEST_USE_LOCAL_LOGIN');
const _recording = bool.fromEnvironment('TEST_RECORDING');

class _LocalAuth extends AuthService {
  @override
  Future<void> signOut() async {}
}

class _LocalClient extends http.BaseClient {
  final _client = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request.url.path != '/auth/firebase') return _client.send(request);
    final url = request.url;
    if (url.host != '10.0.2.2' && url.host != '127.0.0.1') {
      throw StateError(
        'La sesión de prueba solo se permite con una API local.',
      );
    }
    return _client.send(
      http.Request('POST', url.replace(path: '/auth/login'))
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode({'email': _email, 'contrasena': _password}),
    );
  }

  @override
  void close() => _client.close();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final limit = DateTime.now().add(const Duration(seconds: 35));
    while (finder.evaluate().isEmpty && DateTime.now().isBefore(limit)) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(finder, findsOneWidget);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await waitFor(tester, finder);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 450));
  }

  Future<void> showStep(WidgetTester tester) async {
    if (_recording) await tester.pump(const Duration(seconds: 3));
  }

  Finder cardTitle(String title) =>
      find.descendant(of: find.byType(RetoCard), matching: find.text(title));

  testWidgets('Hito 2: búsqueda, filtro y CRUD de retos en Android', (
    tester,
  ) async {
    tester.testTextInput.register();
    addTearDown(tester.testTextInput.unregister);
    expect(_email.isNotEmpty && _password.isNotEmpty, isTrue);
    if (_local) {
      final api = CodeMxService(client: _LocalClient());
      addTearDown(api.close);
      await api.connect('prueba-local');
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xff10b981),
              brightness: Brightness.dark,
            ),
            scaffoldBackgroundColor: const Color(0xff0b1120),
          ),
          home: CodeMxScreen(authService: _LocalAuth(), api: api),
        ),
      );
    } else {
      await app.main();
      await tester.pump();
      await tester.enterText(find.byKey(const Key('login-email')), _email);
      await tester.enterText(
        find.byKey(const Key('login-password')),
        _password,
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 450));
      await tap(tester, find.byKey(const Key('login-submit')));
    }

    await showStep(tester);
    final title =
        'Cuadrado de un número ${DateTime.now().millisecondsSinceEpoch % 10000}';
    final edited = '$title editada';
    await waitFor(tester, find.text('Catálogo de retos'));
    await showStep(tester);

    final search = find.widgetWithText(TextField, 'Buscar por título');
    await tester.enterText(search, 'area');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 450));
    await tap(tester, find.widgetWithText(ChoiceChip, 'Básico'));
    await waitFor(tester, find.text('Área del cuadrado'));
    await showStep(tester);
    await tap(tester, find.widgetWithText(ChoiceChip, 'Todos'));
    await tap(tester, find.byTooltip('Limpiar búsqueda'));
    await tap(tester, find.text('Nuevo reto'));

    final titleField = find.widgetWithText(TextFormField, 'Título');
    await tester.enterText(titleField, title);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Enunciado'),
      'Imprime el cuadrado de un número entero.',
    );
    await showStep(tester);
    await tap(tester, find.text('Guardar reto'));
    await waitFor(tester, search);
    await tester.enterText(search, title);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 450));
    await waitFor(tester, cardTitle(title));
    await tap(tester, find.byTooltip('Opciones de $title'));
    await tap(tester, find.text('Editar reto'));
    await tester.enterText(titleField, edited);
    await tap(tester, find.text('Guardar reto'));
    await waitFor(tester, cardTitle(edited));
    await showStep(tester);
    await tap(tester, find.byTooltip('Opciones de $edited'));
    await tap(tester, find.text('Eliminar reto'));
    await showStep(tester);
    await tap(tester, find.widgetWithText(TextButton, 'Eliminar'));
    await waitFor(
      tester,
      find.text('No se encontraron retos con esos criterios.'),
    );
    await tap(tester, find.byTooltip('Configuración'));
    if (!_local) await waitFor(tester, find.text('UID de Firebase'));
    await showStep(tester);
    await tap(tester, find.text('Cerrar sesión'));
    await waitFor(tester, find.byType(LoginScreen));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
