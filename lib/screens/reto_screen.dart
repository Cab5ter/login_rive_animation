import 'package:flutter/material.dart';

import '../models/reto.dart';
import '../services/codemx_service.dart';
import '../widgets/remote_content.dart';

class RetoScreen extends StatelessWidget {
  const RetoScreen({
    super.key,
    required this.api,
    required this.retoId,
    this.initialReto,
  });
  final CodeMxService api;
  final int retoId;
  final Reto? initialReto;
  Future<(Reto, Map<String, dynamic>?)> _load() async {
    final reto = initialReto ?? await api.fetchReto(retoId);
    return (reto, await api.fetchEjemplo(retoId));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Resolver reto')),
    body: RemoteContent<(Reto, Map<String, dynamic>?)>(
      load: _load,
      builder: (data) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            data.$1.titulo,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          Text('${data.$1.categoria} · ${data.$1.puntos} puntos'),
          const SizedBox(height: 24),
          SelectableText(data.$1.descripcion),
          if (data.$2 != null) ...[
            const SizedBox(height: 24),
            Text('Ejemplo', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SelectableText(
                  'Entrada:\n${data.$2!['inputData'] ?? ''}\n\nSalida esperada:\n${data.$2!['outputEsperado'] ?? ''}',
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          _SolutionEditor(api: api, retoId: retoId),
        ],
      ),
    ),
  );
}

class _SolutionEditor extends StatefulWidget {
  const _SolutionEditor({required this.api, required this.retoId});
  final CodeMxService api;
  final int retoId;
  @override
  State<_SolutionEditor> createState() => _SolutionEditorState();
}

class _SolutionEditorState extends State<_SolutionEditor> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _result;
  Future<void> _send() async {
    if (_busy) return;
    if (_code.text.trim().isEmpty) {
      setState(() => _result = 'Escribe tu solución antes de enviarla.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      final response = await widget.api.enviarSolucion(
        widget.retoId,
        _code.text,
      );
      if (mounted) {
        setState(
          () => _result = response['veredicto'] == 'ACEPTADO'
              ? '¡Solución aceptada!'
              : '${response['veredicto']}\n${response['mensajeError'] ?? ''}',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _result = e is CodeMxException
              ? e.message
              : 'No se pudo evaluar tu solución.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Tu solución en Python',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _code,
        enabled: !_busy,
        minLines: 7,
        maxLines: 16,
        maxLength: 20000,
        keyboardType: TextInputType.multiline,
        autocorrect: false,
        enableSuggestions: false,
        style: const TextStyle(fontFamily: 'monospace'),
        decoration: const InputDecoration(hintText: 'print("Hola, Mundo!")'),
      ),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: _busy ? null : _send,
        icon: _busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.play_arrow),
        label: Text(_busy ? 'Evaluando…' : 'Enviar solución'),
      ),
      if (_result != null)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Semantics(liveRegion: true, child: Text(_result!)),
        ),
    ],
  );
  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }
}
