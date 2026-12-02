import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:login_rive_animation/screens/codemx_screen.dart';
import 'package:login_rive_animation/screens/login_screen.dart';
import 'package:login_rive_animation/screens/sign_up_screen.dart';
import 'package:login_rive_animation/screens/reset_password_screen.dart';
import 'package:login_rive_animation/services/auth_service.dart';
import 'package:login_rive_animation/services/codemx_service.dart';

import 'codemx_service_test.dart' show sessionJson;

class FakeAuth extends AuthService {
  final result = Completer<String>();
  final googleResult = Completer<String?>();
  final githubResult = Completer<String?>();
  int calls = 0;
  int signOutCalls = 0;
  int registrationCalls = 0;
  int recoveryCalls = 0;
  String? password;
  String? email;
  @override
  Future<String> signIn({required String email, required String password}) {
    calls++;
    this.email = email;
    this.password = password;
    return result.future;
  }

  @override
  Future<String?> signInWithGoogle() => googleResult.future;

  @override
  Future<String?> signInWithGitHub() => githubResult.future;

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }

  @override
  Future<void> register({
    required String email,
    required String password,
  }) async {
    registrationCalls++;
    this.email = email;
    this.password = password;
  }

  @override
  Future<void> resetPassword(String email) async {
    recoveryCalls++;
    this.email = email;
  }
}

CodeMxService createApi({
  Completer<http.Response>? exchange,
  String? expectedFirebaseToken,
  int catalogStatus = 200,
}) {
  final api = CodeMxService(
    client: MockClient((request) async {
      if (request.url.path == '/auth/firebase') {
        if (expectedFirebaseToken != null) {
          expect(jsonDecode(request.body), {'idToken': expectedFirebaseToken});
        }
        return exchange?.future ??
            Future.value(http.Response(sessionJson, 200));
      }
      if (request.url.path == '/api/retos') {
        return http.Response.bytes(
          utf8.encode(
            '[{"id":1,"titulo":"Suma","descripcion":"Suma dos números","dificultad":"BASICO"}]',
          ),
          catalogStatus,
        );
      }
      return http.Response('[]', 200);
    }),
  );
  addTearDown(api.close);
  return api;
}

Future<void> loginApp(WidgetTester tester, FakeAuth auth, CodeMxService api) =>
    tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authService: auth,
          codeMxService: api,
          animation: const SizedBox(),
        ),
      ),
    );
Future<void> submit(WidgetTester tester, {String password = 'a'}) async {
  await tester.enterText(
    find.byKey(const Key('login-email')),
    '  test@tecdesoftware.edu.mx  ',
  );
  await tester.enterText(find.byKey(const Key('login-password')), password);
  await tester.ensureVisible(find.byKey(const Key('login-submit')));
  await tester.tap(find.byKey(const Key('login-submit')));
  await tester.pump();
}

void main() {
  testWidgets('Google cancela sin error o entra al mismo catálogo', (
    tester,
  ) async {
    final cancelled = FakeAuth();
    await loginApp(tester, cancelled, createApi());
    final google = find.text('Continuar con Google');
    await tester.ensureVisible(google);
    await tester.tap(google);
    cancelled.googleResult.complete(null);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-error')), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);

    final signedIn = FakeAuth();
    await tester.pumpWidget(const SizedBox());
    await loginApp(tester, signedIn, createApi());
    await tester.ensureVisible(google);
    await tester.tap(google);
    signedIn.googleResult.complete('firebase-google-token');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pumpAndSettle();
    expect(find.byType(CodeMxScreen), findsOneWidget);
    expect(find.text('Suma'), findsOneWidget);
  });

  testWidgets('GitHub intercambia el token de Firebase y abre el catálogo', (
    tester,
  ) async {
    final auth = FakeAuth();
    const token = 'firebase-github-token';
    final api = createApi(expectedFirebaseToken: token);
    await loginApp(tester, auth, api);
    final github = find.widgetWithText(OutlinedButton, 'Continuar con GitHub');
    await tester.ensureVisible(github);
    await tester.tap(github);
    await tester.pump();
    expect(tester.widget<OutlinedButton>(github).onPressed, isNull);

    auth.githubResult.complete(token);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pumpAndSettle();
    expect(find.byType(CodeMxScreen), findsOneWidget);
    expect(find.text('Suma'), findsOneWidget);
  });

  testWidgets('GitHub permite volver a intentar después de cancelar', (
    tester,
  ) async {
    final auth = FakeAuth();
    final api = createApi();
    await loginApp(tester, auth, api);
    final github = find.widgetWithText(OutlinedButton, 'Continuar con GitHub');
    await tester.ensureVisible(github);
    await tester.tap(github);
    auth.githubResult.complete(null);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-error')), findsNothing);
    expect(tester.widget<OutlinedButton>(github).onPressed, isNotNull);
    expect(api.session, isNull);
  });

  testWidgets('El catálogo reintenta y combina texto y dificultad', (
    tester,
  ) async {
    var loads = 0;
    final api = CodeMxService(
      client: MockClient((request) async {
        if (request.url.path == '/auth/firebase') {
          return http.Response(sessionJson, 200);
        }
        if (++loads == 1) throw http.ClientException('Servidor apagado');
        return http.Response.bytes(
          utf8.encode('''
          [
            {"id":1,"titulo":"Área del cuadrado","descripcion":"Área","dificultad":"BASICO"},
            {"id":2,"titulo":"Área de polígonos","descripcion":"Área","dificultad":"AVANZADO"}
          ]
        '''),
          200,
        );
      }),
    );
    addTearDown(api.close);
    await api.connect('token');
    await tester.pumpWidget(
      MaterialApp(
        home: CodeMxScreen(authService: FakeAuth(), api: api),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Servidor no disponible'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(loads, 2);
    await tester.enterText(find.byType(TextField), 'area');
    await tester.pump();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Avanzado'));
    await tester.pumpAndSettle();
    expect(find.text('Área de polígonos'), findsOneWidget);
    expect(find.text('Área del cuadrado'), findsNothing);
  });

  testWidgets(
    'Login vacío muestra solo un error global, sin errores por campo',
    (tester) async {
      final auth = FakeAuth();
      await loginApp(tester, auth, createApi());
      await tester.ensureVisible(find.byKey(const Key('login-submit')));
      await tester.tap(find.byKey(const Key('login-submit')));
      await tester.pump();
      expect(
        find.text('Credenciales inválidas. Verifica tu correo y contraseña.'),
        findsOneWidget,
      );
      for (final field in tester.widgetList<TextField>(
        find.byType(TextField),
      )) {
        expect(field.decoration?.errorText, isNull);
      }
      expect(auth.calls, 0);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Login permite contraseñas existentes sin Regex, bloquea duplicados y espera a CodeMx',
    (tester) async {
      final auth = FakeAuth();
      final exchange = Completer<http.Response>();
      final api = createApi(exchange: exchange);
      await loginApp(tester, auth, api);
      await submit(tester, password: 'a ');
      expect(auth.calls, 1);
      expect(auth.password, 'a ');
      expect(auth.email, 'test@tecdesoftware.edu.mx');
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('login-submit')))
            .onPressed,
        isNull,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      auth.result.complete('firebase-token');
      await tester.pump();
      expect(find.byType(CodeMxScreen), findsNothing);
      exchange.complete(http.Response(sessionJson, 200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.byType(CodeMxScreen), findsOneWidget);
      expect(
        find.text('Suma'),
        findsOneWidget,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data)
            .join(' | '),
      );
      expect(
        Navigator.of(tester.element(find.byType(CodeMxScreen))).canPop(),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final code in [
    'wrong-password',
    'user-not-found',
    'invalid-email',
    'network-request-failed',
  ]) {
    testWidgets('Firebase $code devuelve el mismo mensaje global', (
      tester,
    ) async {
      final auth = FakeAuth();
      await loginApp(tester, auth, createApi());
      await submit(tester);
      auth.result.completeError(FirebaseAuthException(code: code));
      await tester.pump();
      await tester.pump();
      expect(
        find.text('Credenciales inválidas. Verifica tu correo y contraseña.'),
        findsOneWidget,
      );
      expect(find.byType(CodeMxScreen), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('login-submit')))
            .onPressed,
        isNotNull,
      );
      await tester.pumpWidget(const SizedBox());
    });
  }
  testWidgets('Si CodeMx rechaza el token no entra ni conserva sesión', (
    tester,
  ) async {
    final auth = FakeAuth();
    final exchange = Completer<http.Response>();
    final api = createApi(exchange: exchange);
    await loginApp(tester, auth, api);
    await submit(tester);
    auth.result.complete('firebase-token');
    await tester.pump();
    exchange.complete(http.Response('{}', 401));
    await tester.pump();
    await tester.pump();
    expect(api.session, isNull);
    expect(auth.signOutCalls, 1);
    expect(find.byType(CodeMxScreen), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Salir de pantalla durante Firebase no actualiza widgets destruidos',
    (tester) async {
      final auth = FakeAuth();
      await loginApp(tester, auth, createApi());
      await submit(tester);
      await tester.pumpWidget(const SizedBox());
      auth.result.completeError(FirebaseAuthException(code: 'wrong-password'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Registro valida dominio institucional, complejidad y confirmación',
    (tester) async {
      final auth = FakeAuth();
      await tester.pumpWidget(
        MaterialApp(home: SignUpScreen(authService: auth)),
      );
      await tester.enterText(
        find.byKey(const Key('signup-email')),
        'test@gmail.com',
      );
      await tester.enterText(find.byKey(const Key('signup-password')), 'weak');
      await tester.enterText(
        find.byKey(const Key('signup-confirm')),
        'different',
      );
      await tester.ensureVisible(find.text('Crear mi cuenta'));
      await tester.tap(find.text('Crear mi cuenta'));
      await tester.pump();
      expect(
        find.text('Usa un correo válido @tecdesoftware.edu.mx.'),
        findsOneWidget,
      );
      expect(find.text('Las contraseñas deben coincidir.'), findsOneWidget);
      expect(auth.registrationCalls, 0);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Sign up crea cuenta y regresa al login sin entrar al catálogo', (
    tester,
  ) async {
    final auth = FakeAuth();
    await loginApp(tester, auth, createApi());
    await tester.ensureVisible(find.text('Crear cuenta · Sign up'));
    await tester.tap(find.text('Crear cuenta · Sign up'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('signup-email')),
      'Test@tecdesoftware.edu.mx',
    );
    await tester.enterText(
      find.byKey(const Key('signup-password')),
      'Segura123!',
    );
    await tester.enterText(
      find.byKey(const Key('signup-confirm')),
      'Segura123!',
    );
    await tester.ensureVisible(find.text('Crear mi cuenta'));
    await tester.tap(find.text('Crear mi cuenta'));
    await tester.pumpAndSettle();
    expect(auth.registrationCalls, 1);
    expect(auth.email, 'test@tecdesoftware.edu.mx');
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(CodeMxScreen), findsNothing);
    expect(
      find.text('Cuenta creada. Ya puedes iniciar sesión en CodeMx.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Recuperación llama Firebase y muestra confirmación sin enumerar cuentas',
    (tester) async {
      final auth = FakeAuth();
      await tester.pumpWidget(
        MaterialApp(home: ResetPasswordScreen(authService: auth)),
      );
      await tester.enterText(
        find.byKey(const Key('reset-email')),
        'test@tecdesoftware.edu.mx',
      );
      await tester.tap(find.text('Enviar enlace de recuperación'));
      await tester.pump();
      expect(auth.recoveryCalls, 1);
      expect(find.text('Revisa tu correo'), findsOneWidget);
      expect(find.textContaining('Si existe una cuenta'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Cerrar sesión borra token y vuelve al login sin rutas protegidas',
    (tester) async {
      final auth = FakeAuth();
      final api = createApi();
      await api.connect('firebase-token');
      await tester.pumpWidget(
        MaterialApp(
          home: CodeMxScreen(
            authService: auth,
            api: api,
            loginAnimation: const SizedBox(),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Cerrar sesión'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(auth.signOutCalls, 1);
      expect(api.session, isNull);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        Navigator.of(tester.element(find.byType(LoginScreen))).canPop(),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}
