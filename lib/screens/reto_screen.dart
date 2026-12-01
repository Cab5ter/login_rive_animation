import 'package:flutter/material.dart';

import '../models/reto.dart';
import '../services/codemx_service.dart';
import '../widgets/completion_celebration.dart';
import '../widgets/remote_content.dart';
import 'code_scanner_screen.dart';
import 'python_tutor_screen.dart';

class RetoScreen extends StatelessWidget {
  const RetoScreen({
    super.key,
    required this.api,
    required this.retoId,
    this.initialReto,
    this.desdeRuta = false,
  });
  final CodeMxService api;
  final int retoId;
  final Reto? initialReto;
  final bool desdeRuta;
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
          _SolutionEditor(api: api, reto: data.$1, desdeRuta: desdeRuta),
        ],
      ),
    ),
  );
}

class _SolutionEditor extends StatefulWidget {
  const _SolutionEditor({
    required this.api,
    required this.reto,
    required this.desdeRuta,
  });
  final CodeMxService api;
  final Reto reto;
  final bool desdeRuta;
  @override
  State<_SolutionEditor> createState() => _SolutionEditorState();
}

class _SolutionEditorState extends State<_SolutionEditor> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _result;
  String? _submittedCode;
  String? _veredicto;
  bool _accepted = false;

  Future<void> _scan() async {
    final codigo = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) =>
            const CodeScannerScreen(action: 'Insertar en el editor'),
      ),
    );
    if (!mounted || codigo == null) return;
    final selection = _code.selection;
    final start = selection.isValid ? selection.start : _code.text.length;
    final end = selection.isValid ? selection.end : start;
    final text = _code.text.replaceRange(start, end, codigo);
    if (text.length > 20000) {
      setState(
        () => _result = 'La solución debe tener como máximo 20 000 caracteres.',
      );
      return;
    }
    _code.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: start + codigo.length),
    );
  }

  void _openTutor() {
    final codigo = _code.text;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PythonTutorScreen(
          api: widget.api,
          reto: widget.reto,
          codigoInicial: codigo.trim().isEmpty ? null : codigo,
          veredicto: codigo == _submittedCode ? _veredicto : null,
        ),
      ),
    );
  }

  Future<void> _send() async {
    if (_busy) return;
    if (_code.text.trim().isEmpty) {
      setState(() => _result = 'Escribe tu solución antes de enviarla.');
      return;
    }
    FocusScope.of(context).unfocus();
    final codigo = _code.text;
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      final response = await widget.api.enviarSolucion(widget.reto.id, codigo);
      if (!mounted) return;
      final veredicto = response['veredicto'] as String?;
      final aceptado = veredicto == 'ACEPTADO';
      setState(() {
        _busy = false;
        _submittedCode = codigo;
        _veredicto = veredicto;
        _accepted = _accepted || aceptado;
        _result = aceptado
            ? '¡Solución aceptada!'
            : '${veredicto ?? 'No se pudo evaluar la solución.'}\n${response['mensajeError'] ?? ''}';
      });
      if (aceptado) {
        final continuar = await celebrateCompletion(
          context,
          title: '¡Reto resuelto!',
          message: 'Tu solución pasó todas las pruebas.',
          action: widget.desdeRuta ? 'Volver a la ruta' : 'Continuar',
        );
        if (mounted && continuar && widget.desdeRuta) {
          Navigator.of(context).pop(true);
        }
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
        smartQuotesType: SmartQuotesType.disabled,
        smartDashesType: SmartDashesType.disabled,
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
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          if (CodeScannerScreen.supported)
            OutlinedButton.icon(
              onPressed: _busy ? null : _scan,
              icon: const Icon(Icons.document_scanner_outlined),
              label: const Text('Escanear código'),
            ),
          TextButton.icon(
            onPressed: _busy ? null : _openTutor,
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Consultar al tutor'),
          ),
        ],
      ),
      if (_result != null)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Semantics(liveRegion: true, child: Text(_result!)),
        ),
      if (_accepted && widget.desdeRuta)
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(true),
          child: const Text('Volver a la ruta'),
        ),
    ],
  );
  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }
}
