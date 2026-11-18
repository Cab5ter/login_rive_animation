import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:login_rive_animation/services/products_service.dart';

void main() {
  test(
    'GET /products interpreta el contrato de Spring Boot y texto UTF-8',
    () async {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.toString(), 'http://localhost:8090/products');
        return http.Response.bytes(
          utf8.encode(
            jsonEncode([
              {
                'productId': 1,
                'name': 'Piña',
                'price': 300,
                'stock': 500,
                'category': {'categoryId': 1, 'category': 'Frutas y verduras'},
              },
              {'name': 'Mango', 'price': 21.50, 'stock': 250, 'category': null},
            ]),
          ),
          200,
        );
      });
      final service = ProductsService(
        client: client,
        baseUrl: 'http://localhost:8090/',
      );
      addTearDown(service.close);
      final products = await service.fetchProducts();
      expect(products.map((p) => p.name), ['Piña', 'Mango']);
      expect(products.first.price, 300.0);
      expect(products.first.stock, 500);
      expect(products.first.category, 'Frutas y verduras');
      expect(products.last.category, isNull);
    },
  );

  test('Una lista vacía es una respuesta válida', () async {
    final service = ProductsService(
      client: MockClient((_) async => http.Response('[]', 200)),
    );
    addTearDown(service.close);
    expect(await service.fetchProducts(), isEmpty);
  });

  test(
    'Un error HTTP conserva el estado y no se trata como JSON válido',
    () async {
      final service = ProductsService(
        client: MockClient((_) async => http.Response('Unavailable', 503)),
      );
      addTearDown(service.close);
      await expectLater(
        service.fetchProducts(),
        throwsA(
          isA<ProductsException>().having(
            (e) => e.message,
            'message',
            contains('503'),
          ),
        ),
      );
    },
  );

  for (final body in [
    'invalid json',
    '{"name":"Mango"}',
    '[{"name":"Mango"}]',
  ]) {
    test('Rechaza una respuesta que no cumple el contrato: $body', () async {
      final service = ProductsService(
        client: MockClient((_) async => http.Response(body, 200)),
      );
      addTearDown(service.close);
      await expectLater(
        service.fetchProducts(),
        throwsA(isA<ProductsException>()),
      );
    });
  }

  test('Convierte un fallo de red en un error legible', () async {
    final service = ProductsService(
      client: MockClient(
        (_) async => throw http.ClientException('Failed to fetch'),
      ),
    );
    addTearDown(service.close);
    await expectLater(
      service.fetchProducts(),
      throwsA(
        isA<ProductsException>().having(
          (e) => e.message,
          'message',
          contains('conectar'),
        ),
      ),
    );
  });
}
