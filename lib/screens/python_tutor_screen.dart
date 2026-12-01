import 'package:flutter/material.dart';

import '../models/reto.dart';
import '../services/codemx_service.dart';
import 'code_scanner_screen.dart';

class PythonTutorScreen extends StatefulWidget {
  const PythonTutorScreen({
    super.key,
    required this.api,
    this.reto,
    this.codigoInicial,
    this.veredicto,
  });

  final CodeMxService api;
  final Reto? reto;
  final String? codigoInicial;
  final String? veredicto;

  @override
  State<PythonTutorScreen> createState() => _PythonTutorScreenState();
}

class _PythonTutorScreenState extends State<PythonTutorScreen> {
  final _mensaje = TextEditingController();
  final _scroll = ScrollController();
  final _historial = <({String pregunta, String respuesta})>[];
  String? _codigo;
  String? _pendiente;
  String? _error;

  static const _problema = 'Dame un problema corto de Python para practicar.';
  static const _pista = 'Dame una pista para empezar este reto.';
  static const _revision = '¿En qué me estoy equivocando?';

  bool get _ocupado => _pendiente != null;

  @override
  void initState() {
    super.initState();
    _codigo = widget.codigoInicial;
  }

  Future<void> _escanear() async {
    final codigo = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const CodeScannerScreen(action: 'Adjuntar al mensaje'),
      ),
    );
    if (mounted && codigo != null) setState(() => _codigo = codigo);
  }

  Future<void> _enviar(String texto) async {
    final limpio = texto.trim();
    if (_ocupado || (limpio.isEmpty && _codigo == null)) return;

    final codigo = _codigo;
    final pregunta = StringBuffer(limpio.isEmpty ? _revision : limpio);
    if (codigo != null) {
      final veredicto = widget.veredicto;
      if (veredicto != null && codigo == widget.codigoInicial) {
        pregunta.write('\n\nVeredicto del evaluador: $veredicto');
      }
      pregunta.write('\n\nCódigo del estudiante:\n```python\n$codigo\n```');
    }
    final turno = pregunta.toString();
    if (turno.length > 20400) {
      setState(
        () => _error = 'Acorta el código o la pregunta antes de enviarlos.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _pendiente = turno;
      _error = null;
    });
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
    try {
      final respuesta = await widget.api.consultarTutor(
        retoId: widget.reto?.id,
        mensaje: turno,
        historial: _historial.sublist(
          (_historial.length - 5).clamp(0, _historial.length),
        ),
      );
      if (!mounted) return;
      setState(() {
        _historial.add((pregunta: turno, respuesta: respuesta));
        _mensaje.clear();
        _codigo = null;
      });
    } on CodeMxException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _pendiente = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reto = widget.reto;
    final bienvenida = reto == null
        ? 'Pídeme un problema de Python o cuéntame dónde te atoraste.'
        : 'Podemos revisar tu intento de «${reto.titulo}» o ver cómo empezar.';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tutor de Python'),
        actions: [
          if (CodeScannerScreen.supported)
            IconButton(
              tooltip: 'Escanear código',
              onPressed: _ocupado ? null : _escanear,
              icon: const Icon(Icons.document_scanner_outlined),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  controller: _scroll,
                  reverse: _historial.isNotEmpty || _ocupado,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  children: [
                    if (_pendiente case final pendiente?) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: LinearProgressIndicator(
                          semanticsLabel: 'El tutor está escribiendo',
                        ),
                      ),
                      _Burbuja(texto: pendiente, estudiante: true),
                    ],
                    for (final turno in _historial.reversed) ...[
                      _Burbuja(texto: turno.respuesta),
                      _Burbuja(texto: turno.pregunta, estudiante: true),
                    ],
                    _Burbuja(texto: bienvenida),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_error case final error?)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              error,
                              style: TextStyle(color: colors.error),
                            ),
                          ),
                        ),
                      if (_codigo != null)
                        InputChip(
                          label: const Text('Código adjunto'),
                          avatar: const Icon(Icons.code, size: 18),
                          onDeleted: _ocupado
                              ? null
                              : () => setState(() => _codigo = null),
                        )
                      else if (_historial.isEmpty && !_ocupado)
                        ActionChip(
                          avatar: const Icon(Icons.lightbulb_outline, size: 18),
                          label: Text(
                            reto == null
                                ? 'Dame un problema'
                                : 'Dame una pista',
                          ),
                          onPressed: () {
                            final pregunta = reto == null ? _problema : _pista;
                            _mensaje.text = pregunta;
                            _enviar(pregunta);
                          },
                        ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _mensaje,
                              readOnly: _ocupado,
                              minLines: 1,
                              maxLines: 4,
                              maxLength: 20000,
                              smartQuotesType: SmartQuotesType.disabled,
                              smartDashesType: SmartDashesType.disabled,
                              style: theme.textTheme.bodyMedium,
                              decoration: const InputDecoration(
                                hintText: 'Escribe tu pregunta o pega código',
                                counterText: '',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            tooltip: 'Enviar mensaje',
                            onPressed: _ocupado
                                ? null
                                : () => _enviar(_mensaje.text),
                            icon: const Icon(Icons.arrow_upward),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _mensaje.dispose();
    _scroll.dispose();
    super.dispose();
  }
}

class _Burbuja extends StatelessWidget {
  const _Burbuja({required this.texto, this.estudiante = false});

  final String texto;
  final bool estudiante;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final partes = texto.split('```');
    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: estudiante ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: constraints.maxWidth * .92),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: estudiante
                ? colors.primaryContainer
                : colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(16),
          ),
          child: SelectionArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < partes.length; i++)
                  if (i.isOdd)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        partes[i]
                            .replaceFirst(RegExp(r'^\w*\r?\n'), '')
                            .trimRight(),
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
                    )
                  else if (partes[i].trim().isNotEmpty)
                    Text(
                      partes[i].trim(),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: estudiante
                            ? colors.onPrimaryContainer
                            : colors.onSurface,
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
