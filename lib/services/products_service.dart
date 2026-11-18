import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/product.dart';

class ProductsException implements Exception {
  const ProductsException(this.message);
  final String message;

  @override
  String toString() => message;
}

class ProductsService {
  ProductsService({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      baseUrl = baseUrl ?? defaultBaseUrl;

  static const _configuredUrl = String.fromEnvironment('API_BASE_URL');

  // Android Emulator accede al equipo anfitrión mediante 10.0.2.2.
  static String get defaultBaseUrl => _configuredUrl.isNotEmpty
      ? _configuredUrl
      : !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:8090'
      : 'http://localhost:8090';

  final http.Client _client;
  final String baseUrl;

  Future<List<Product>> fetchProducts() async {
    try {
      final url = Uri.parse(
        '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/products',
      );
      final response = await _client
          .get(url, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw ProductsException(
          'No se pudieron cargar los productos (HTTP ${response.statusCode}).',
        );
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! List) {
        throw const FormatException('Se esperaba una lista de productos.');
      }
      return data.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('El producto tiene un formato inválido.');
        }
        return Product.fromJson(item);
      }).toList();
    } on TimeoutException {
      throw const ProductsException(
        'El servidor tardó demasiado en responder.',
      );
    } on http.ClientException {
      throw const ProductsException(
        'No se pudo conectar con el servidor. Verifica la conexión e inténtalo de nuevo.',
      );
    } on FormatException {
      throw const ProductsException('El servidor devolvió datos inválidos.');
    }
  }

  void close() => _client.close();
}
