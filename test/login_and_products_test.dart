import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:login_rive_animation/screens/login_screen.dart';
import 'package:login_rive_animation/screens/products_screen.dart';
import 'package:login_rive_animation/services/auth_service.dart';
import 'package:login_rive_animation/services/products_service.dart';

class TestAuthService extends AuthService {
  int calls = 0;
  int signOutCalls = 0;
  String? email;
  String? password;
  final result = Completer<void>();

  @override
  Future<void> signIn({required String email, required String password}) {
    calls++;
    this.email = email;
    this.password = password;
    return result.future;
  }

  @override
  Future<void> signOut() async => signOutCalls++;
}

Future<void> enterCredentials(
  WidgetTester tester, {
  String password = 'Hola1234!',
}) async {
  await tester.enterText(
    find.byType(TextField).at(0),
    '  prueba@example.com  ',
  );
  await tester.enterText(find.byType(TextField).at(1), password);
  await tester.ensureVisible(find.text('Login'));
  await tester.tap(find.text('Login'));
  await tester.pump();
}

void main() {
  testWidgets('Formato inválido no llama a Firebase', (tester) async {
    final auth = TestAuthService();
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(authService: auth, animation: const SizedBox()),
      ),
    );
    await tester.tap(find.text('Login'));
    await tester.pump();
    expect(find.text('Email inválido'), findsOneWidget);
    expect(auth.calls, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Loading bloquea duplicados y el éxito lleva a productos', (
    tester,
  ) async {
    final auth = TestAuthService();
    final products = ProductsService(
      client: MockClient(
        (_) async => http.Response(
          '[{"name":"Guayaba","price":300,"stock":500,"category":{"category":"Frutas"}}]',
          200,
        ),
      ),
    );
    addTearDown(products.close);
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authService: auth,
          productsService: products,
          animation: const SizedBox(),
        ),
      ),
    );
    await enterCredentials(tester, password: 'Hola1234! ');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<MaterialButton>(find.byType(MaterialButton)).onPressed,
      isNull,
    );
    await tester.pump(const Duration(seconds: 2));
    expect(auth.calls, 1);
    expect(auth.email, 'prueba@example.com');
    expect(auth.password, 'Hola1234! ');
    auth.result.complete();
    await tester.pump();
    expect(find.byType(ProductsScreen), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Productos de Spring Boot'), findsOneWidget);
    expect(find.text('Guayaba'), findsOneWidget);
    expect(find.text('\$300.00'), findsOneWidget);
    expect(
      Navigator.of(tester.element(find.byType(ProductsScreen))).canPop(),
      isFalse,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Firebase rechaza credenciales y habilita reintento', (
    tester,
  ) async {
    final auth = TestAuthService();
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(authService: auth, animation: const SizedBox()),
      ),
    );
    await enterCredentials(tester);
    await tester.pump(const Duration(seconds: 2));
    auth.result.completeError(
      FirebaseAuthException(code: 'invalid-credential'),
    );
    await tester.pump();
    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
      tester.widget<MaterialButton>(find.byType(MaterialButton)).onPressed,
      isNotNull,
    );
    expect(find.byType(ProductsScreen), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Salir durante la petición no actualiza una pantalla destruida', (
    tester,
  ) async {
    final auth = TestAuthService();
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(authService: auth, animation: const SizedBox()),
      ),
    );
    await enterCredentials(tester);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(const SizedBox());
    auth.result.completeError(
      FirebaseAuthException(code: 'network-request-failed'),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Productos muestra espera, error y permite reintentar', (
    tester,
  ) async {
    final first = Completer<http.Response>();
    int requests = 0;
    final products = ProductsService(
      client: MockClient((_) {
        requests++;
        return requests == 1
            ? first.future
            : Future.value(http.Response('[]', 200));
      }),
    );
    addTearDown(products.close);
    await tester.pumpWidget(
      MaterialApp(home: ProductsScreen(productsService: products)),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    first.complete(http.Response('Unavailable', 503));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('503'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    await tester.pump();
    expect(find.text('No hay productos disponibles.'), findsOneWidget);
    expect(requests, 2);
  });

  testWidgets('Cerrar sesión borra las rutas de productos y regresa al Login', (
    tester,
  ) async {
    final auth = TestAuthService();
    final products = ProductsService(
      client: MockClient((_) async => http.Response('[]', 200)),
    );
    addTearDown(products.close);
    await tester.pumpWidget(
      MaterialApp(
        initialRoute: '/products',
        routes: {
          '/': (_) =>
              LoginScreen(authService: auth, animation: const SizedBox()),
          '/products': (_) =>
              ProductsScreen(productsService: products, authService: auth),
        },
      ),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Cerrar sesión'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(auth.signOutCalls, 1);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
      Navigator.of(tester.element(find.byType(LoginScreen))).canPop(),
      isFalse,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
