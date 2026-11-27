import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:login_rive_animation/services/codemx_service.dart';

const sessionJson =
    '{"token":"codemx-jwt","usuarioId":7,"nombre":"Test","email":"test@tecdesoftware.edu.mx"}';
CodeMxService apiWith(Future<http.Response> Function(http.Request) handle) {
  final api = CodeMxService(
    baseUrl: 'http://localhost:8080/',
    client: MockClient((request) async {
      if (request.url.path == '/auth/firebase') {
        return http.Response(sessionJson, 200);
      }
      return handle(request);
    }),
  );
  addTearDown(api.close);
  return api;
}

void main() {
  test('CRUD usa POST, PUT y DELETE con el JWT y la URL de portada', () async {
    const cover =
        'https://ejemplo.supabase.co/storage/v1/object/public/productos/reto.webp';
    const data = <String, dynamic>{
      'titulo': 'Área',
      'descripcion': 'Calcula un área',
      'dificultad': 'BASICO',
      'imageUrl': cover,
    };
    final calls = <String>[];
    final api = apiWith((request) async {
      calls.add('${request.method} ${request.url.path}');
      expect(request.headers['Authorization'], 'Bearer codemx-jwt');
      if (request.method == 'DELETE') return http.Response('', 204);
      if (request.method != 'GET') expect(jsonDecode(request.body), data);
      return http.Response.bytes(
        utf8.encode(jsonEncode({'id': 31, ...data, 'editable': true})),
        request.method == 'POST' ? 201 : 200,
      );
    });
    await api.connect('token');
    await api.guardarReto(
      titulo: 'Área',
      descripcion: 'Calcula un área',
      dificultad: 'BASICO',
      imageUrl: cover,
    );
    final reto = await api.fetchReto(31);
    expect(reto.imageUrl, cover);
    expect(reto.editable, isTrue);
    await api.guardarReto(
      id: reto.id,
      titulo: reto.titulo,
      descripcion: reto.descripcion,
      dificultad: reto.dificultad,
      imageUrl: reto.imageUrl,
    );
    await api.eliminarReto(reto.id);
    expect(calls, [
      'POST /api/retos',
      'GET /api/retos/31',
      'PUT /api/retos/31',
      'DELETE /api/retos/31',
    ]);
  });

  test(
    'Intercambia ID token y manda JWT de CodeMx al catálogo UTF-8',
    () async {
      final paths = <String>[];
      final api = CodeMxService(
        baseUrl: 'http://localhost:8080/',
        client: MockClient((request) async {
          paths.add(request.url.path);
          if (request.url.path == '/auth/firebase') {
            expect(request.method, 'POST');
            expect(jsonDecode(request.body), {'idToken': 'firebase-token'});
            expect(request.headers['Authorization'], isNull);
            return http.Response(sessionJson, 200);
          }
          expect(request.headers['Authorization'], 'Bearer codemx-jwt');
          return http.Response.bytes(
            utf8.encode(
              '[{"id":1,"titulo":"Área","descripcion":"Calcula el área","dificultad":"BASICO"}]',
            ),
            200,
          );
        }),
      );
      addTearDown(api.close);
      await api.connect('firebase-token');
      final retos = await api.fetchRetos();
      expect(paths, ['/auth/firebase', '/api/retos']);
      expect(retos.single.titulo, 'Área');
      expect(retos.single.categoria, 'Básico');
      expect(retos.single.puntos, 10);
    },
  );
  test('Sin sesión no hace peticiones protegidas', () async {
    final api = apiWith((_) async => fail('No debe llamar HTTP'));
    await expectLater(api.fetchRetos(), throwsA(isA<CodeMxException>()));
  });
  test('401 elimina sesión y avisa a la navegación', () async {
    final api = apiWith((_) async => http.Response('{}', 401));
    await api.connect('firebase-token');
    var expired = false;
    api.onSessionExpired = () => expired = true;
    await expectLater(
      api.fetchRetos(),
      throwsA(
        isA<CodeMxException>().having((e) => e.statusCode, 'status', 401),
      ),
    );
    expect(api.session, isNull);
    expect(expired, isTrue);
  });
  test('Una lista vacía es válida', () async {
    final api = apiWith((_) async => http.Response('[]', 200));
    await api.connect('token');
    expect(await api.fetchRetos(), isEmpty);
  });
  for (final body in ['invalid json', '{}', '[{"id":1}]', '[null]']) {
    test('Rechaza catálogo inválido: $body', () async {
      final api = apiWith((_) async => http.Response(body, 200));
      await api.connect('token');
      await expectLater(api.fetchRetos(), throwsA(isA<CodeMxException>()));
    });
  }
  test(
    'Errores de conexión y HTTP no se confunden con listas vacías',
    () async {
      final api = apiWith((_) async => throw http.ClientException('offline'));
      await api.connect('token');
      await expectLater(
        api.fetchRetos(),
        throwsA(
          isA<CodeMxException>().having(
            (e) => e.message,
            'message',
            contains('conectar'),
          ),
        ),
      );
      final unavailable = apiWith(
        (_) async => http.Response('Unavailable', 503),
      );
      await unavailable.connect('token');
      await expectLater(
        unavailable.fetchRetos(),
        throwsA(
          isA<CodeMxException>().having((e) => e.statusCode, 'status', 503),
        ),
      );
    },
  );
  test(
    'Envío solo incluye reto y código; autor lo decide el servidor',
    () async {
      final api = apiWith((request) async {
        expect(request.url.path, '/api/envios');
        expect(jsonDecode(request.body), {
          'retoId': 1,
          'codigoFuente': 'print(1)',
        });
        return http.Response('{"veredicto":"ACEPTADO"}', 201);
      });
      await api.connect('token');
      expect(
        (await api.enviarSolucion(1, 'print(1)'))['veredicto'],
        'ACEPTADO',
      );
    },
  );
}
