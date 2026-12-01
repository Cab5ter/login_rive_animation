import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:login_rive_animation/screens/course_screens.dart';
import 'package:login_rive_animation/screens/python_tutor_screen.dart';

import 'codemx_service_test.dart' show apiWith;

http.Response _json(Object data, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), status);

void main() {
  testWidgets(
    'El tutor presenta un problema y conserva el contexto al revisar el intento',
    (tester) async {
      const enunciado = 'Lee un número e imprime su doble.';
      var requests = 0;
      final api = apiWith((request) async {
        expect(request.url.path, '/api/tutor');
        expect(request.headers['Authorization'], 'Bearer codemx-jwt');
        final data = jsonDecode(request.body) as Map<String, dynamic>;
        if (++requests == 1) {
          expect(data['mensaje'], contains('problema corto de Python'));
          expect(data['historial'], isEmpty);
          return _json({'respuesta': enunciado});
        }
        expect(data['mensaje'], 'Usé print(n + 2). ¿Qué hice mal?');
        expect(data['historial'], [
          {
            'pregunta': 'Dame un problema corto de Python para practicar.',
            'respuesta': enunciado,
          },
        ]);
        return _json({
          'respuesta': 'Multiplica por dos. Sumar dos da otro resultado.',
        });
      });
      await api.connect('token');
      await tester.pumpWidget(MaterialApp(home: PythonTutorScreen(api: api)));

      await tester.tap(find.text('Dame un problema'));
      await tester.pumpAndSettle();
      expect(find.text(enunciado), findsOneWidget);

      await tester.enterText(
        find.byType(TextField),
        'Usé print(n + 2). ¿Qué hice mal?',
      );
      await tester.tap(find.byTooltip('Enviar mensaje'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Multiplica por dos'), findsOneWidget);
    },
  );

  testWidgets(
    'Solo un envío aceptado celebra y actualiza la siguiente lección',
    (tester) async {
      var solved = false;
      var attempts = 0;
      final api = apiWith((request) async {
        switch (request.url.path) {
          case '/api/cursos/modulos/2':
            return _json({
              'titulo': 'Primeros programas',
              'descripcion': 'Practica Python',
              'leccionesCompletadas': solved ? 1 : 0,
              'totalLecciones': 2,
              'lecciones': [
                {
                  'id': 5,
                  'titulo': 'Dobla un número',
                  'tipo': 'EJERCICIO',
                  'completada': solved,
                },
                {
                  'id': 6,
                  'titulo': 'Aprende variables',
                  'tipo': 'TEORIA',
                  'completada': false,
                },
              ],
            });
          case '/api/cursos/lecciones/5':
            return _json({
              'titulo': 'Dobla un número',
              'tipo': 'EJERCICIO',
              'contenido': 'Practica los operadores',
              'retoId': 9,
              'completada': solved,
            });
          case '/api/retos/9':
            return _json({
              'id': 9,
              'titulo': 'Dobla un número',
              'descripcion': 'Lee un entero e imprime su doble.',
              'dificultad': 'BASICO',
            });
          case '/api/retos/9/ejemplo':
            return _json({'inputData': '5', 'outputEsperado': '10'});
          case '/api/envios':
            final data = jsonDecode(request.body) as Map<String, dynamic>;
            expect(data['retoId'], 9);
            solved = ++attempts == 2;
            expect(
              data['codigoFuente'],
              solved ? 'print(int(input()) * 2)' : 'print(2)',
            );
            return _json({
              'veredicto': solved ? 'ACEPTADO' : 'INCORRECTO',
            }, 201);
          default:
            fail('Petición inesperada: ${request.url}');
        }
      });
      await api.connect('token');
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: ModuleScreen(api: api, moduleId: 2),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('0 de 2 lecciones'), findsOneWidget);
      expect(find.text('Siguiente'), findsOneWidget);

      await tester.tap(find.text('Dobla un número'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resolver ejercicio'));
      await tester.pumpAndSettle();

      final submit = find.text('Enviar solución');
      await tester.enterText(find.byType(TextField), 'print(2)');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.textContaining('INCORRECTO'), findsOneWidget);
      expect(find.text('¡Reto resuelto!'), findsNothing);

      await tester.enterText(find.byType(TextField), 'print(int(input()) * 2)');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('¡Reto resuelto!'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Volver a la ruta'));
      await tester.pumpAndSettle();
      expect(find.text('1 de 2 lecciones'), findsOneWidget);
      expect(find.text('Completada'), findsOneWidget);
      expect(find.text('Siguiente'), findsOneWidget);
    },
  );
}
