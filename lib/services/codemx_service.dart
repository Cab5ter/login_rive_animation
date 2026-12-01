import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/reto.dart';

class CodeMxException implements Exception {
  const CodeMxException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

class CodeMxSession {
  const CodeMxSession({
    required this.token,
    required this.usuarioId,
    required this.nombre,
    required this.email,
  });
  final String token;
  final int usuarioId;
  final String nombre;
  final String email;

  factory CodeMxSession.fromJson(Map<String, dynamic> data) {
    if (data['token'] is! String ||
        (data['token'] as String).isEmpty ||
        data['usuarioId'] is! int ||
        data['nombre'] is! String ||
        data['email'] is! String) {
      throw const FormatException('Sesión inválida');
    }
    return CodeMxSession(
      token: data['token'] as String,
      usuarioId: data['usuarioId'] as int,
      nombre: data['nombre'] as String,
      email: data['email'] as String,
    );
  }
}

class CodeMxService {
  CodeMxService({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      baseUrl = baseUrl ?? defaultBaseUrl;

  static const _configured = String.fromEnvironment(
    'CODEMX_API_BASE_URL',
    defaultValue: String.fromEnvironment('API_BASE_URL'),
  );
  static String get defaultBaseUrl => _configured.isNotEmpty
      ? _configured
      : !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:8080'
      : 'http://localhost:8080';

  final http.Client _client;
  final String baseUrl;
  CodeMxSession? _session;
  CodeMxSession? get session => _session;
  VoidCallback? onSessionExpired;

  Future<void> connect(String firebaseIdToken) async {
    clearSession();
    _session = CodeMxSession.fromJson(
      await _request(
        '/auth/firebase',
        method: 'POST',
        body: {'idToken': firebaseIdToken},
        authenticated: false,
      ) as Map<String, dynamic>,
    );
  }

  Future<dynamic> _request(
    String path, {
    String method = 'GET',
    Object? body,
    bool authenticated = true,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    if (authenticated && _session == null) {
      throw const CodeMxException(
        'Inicia sesión para continuar.',
        statusCode: 401,
      );
    }
    try {
      final uri = Uri.parse('${baseUrl.replaceFirst(RegExp(r'/+$'), '')}$path');
      final headers = {
        'Accept': 'application/json',
        if (body != null) 'Content-Type': 'application/json',
        if (authenticated) 'Authorization': 'Bearer ${_session!.token}',
      };
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
      if (response.statusCode == 401) {
        clearSession();
        if (authenticated) onSessionExpired?.call();
        throw const CodeMxException(
          'Tu sesión expiró. Vuelve a iniciar sesión.',
          statusCode: 401,
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final status = response.statusCode;
        if (path == '/api/tutor') {
          throw CodeMxException(_tutorError(response), statusCode: status);
        }
        final message = switch (status) {
          400 => 'Revisa los datos del reto e inténtalo de nuevo.',
          403 => 'Tu cuenta no tiene permiso para modificar este reto.',
          404 => 'Ya no se encuentra el recurso solicitado.',
          409 => 'No se pudo guardar el cambio porque hay datos relacionados.',
          >= 500 => 'Servidor no disponible. Inténtalo de nuevo.',
          _ => 'CodeMx no pudo completar la solicitud (HTTP $status).',
        };
        throw CodeMxException(message, statusCode: status);
      }
      return response.statusCode == 204
          ? null
          : jsonDecode(utf8.decode(response.bodyBytes));
    } on TimeoutException {
      throw const CodeMxException(
        'CodeMx tardó demasiado en responder. Inténtalo de nuevo.',
      );
    } on http.ClientException {
      throw const CodeMxException(
        'Servidor no disponible. No se pudo conectar con CodeMx.',
      );
    } on FormatException {
      throw const CodeMxException('CodeMx devolvió datos inválidos.');
    }
  }

  static String _tutorError(http.Response response) {
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is Map && body['error'] is String) {
        return body['error'] as String;
      }
    } on FormatException {
      // El proxy puede devolver una página HTML si la conexión falla.
    }
    return 'No se pudo contactar al tutor. Inténtalo de nuevo.';
  }

  Future<String> consultarTutor({
    int? retoId,
    required String mensaje,
    required List<({String pregunta, String respuesta})> historial,
  }) async {
    final data = await _request(
      '/api/tutor',
      method: 'POST',
      timeout: const Duration(seconds: 28),
      body: {
        'retoId': ?retoId,
        'mensaje': mensaje,
        'historial': [
          for (final turno in historial)
            {'pregunta': turno.pregunta, 'respuesta': turno.respuesta},
        ],
      },
    );
    if (data is Map && data['respuesta'] is String) {
      final texto = data['respuesta'] as String;
      if (texto.trim().isNotEmpty) return texto;
    }
    throw const CodeMxException('El tutor no devolvió una respuesta.');
  }

  Future<List<Reto>> fetchRetos() async {
    try {
      final data = await _request('/api/retos');
      return _list(data).map(Reto.fromJson).toList();
    } on FormatException {
      throw const CodeMxException('CodeMx devolvió un catálogo inválido.');
    }
  }

  Future<Reto> fetchReto(int id) async =>
      Reto.fromJson(await _request('/api/retos/$id') as Map<String, dynamic>);

  Future<void> guardarReto({
    int? id,
    required String titulo,
    required String descripcion,
    required String dificultad,
    required String? imageUrl,
  }) async {
    await _request(
      id == null ? '/api/retos' : '/api/retos/$id',
      method: id == null ? 'POST' : 'PUT',
      body: {
        'titulo': titulo,
        'descripcion': descripcion,
        'dificultad': dificultad,
        'imageUrl': imageUrl,
      },
    );
  }

  Future<void> eliminarReto(int id) async {
    try {
      await _request('/api/retos/$id', method: 'DELETE');
    } on CodeMxException catch (error) {
      if (error.statusCode != 409) rethrow;
      throw const CodeMxException(
        'No se puede eliminar porque el reto está asociado a un curso.',
        statusCode: 409,
      );
    }
  }

  Future<Map<String, dynamic>?> fetchEjemplo(int id) async {
    try {
      return await _request('/api/retos/$id/ejemplo') as Map<String, dynamic>;
    } on CodeMxException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> enviarSolucion(
    int retoId,
    String codigo,
  ) async => await _request(
    '/api/envios',
    method: 'POST',
    body: {'retoId': retoId, 'codigoFuente': codigo},
  ) as Map<String, dynamic>;
  Future<List<Map<String, dynamic>>> fetchRanking() async =>
      _list(await _request('/api/ranking'));
  Future<List<Map<String, dynamic>>> fetchCursos() async =>
      _list(await _request('/api/cursos?usuarioId=${_session!.usuarioId}'));
  Future<Map<String, dynamic>> fetchModulo(int id) async =>
      await _request('/api/cursos/modulos/$id?usuarioId=${_session!.usuarioId}')
          as Map<String, dynamic>;
  Future<Map<String, dynamic>> fetchLeccion(int id) async => await _request(
    '/api/cursos/lecciones/$id?usuarioId=${_session!.usuarioId}',
  ) as Map<String, dynamic>;
  Future<void> completarLeccion(int id) async => _request(
    '/api/cursos/lecciones/$id/completar?usuarioId=${_session!.usuarioId}',
    method: 'POST',
  );

  static List<Map<String, dynamic>> _list(dynamic data) {
    if (data is! List || data.any((e) => e is! Map<String, dynamic>)) {
      throw const FormatException('Lista inválida');
    }
    return data.cast<Map<String, dynamic>>();
  }

  void clearSession() => _session = null;
  void close() => _client.close();
}
