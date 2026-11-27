import 'package:flutter/material.dart';

import '../models/reto.dart';
import '../services/codemx_service.dart';

class RetoEditorScreen extends StatefulWidget {
  const RetoEditorScreen({super.key, required this.api, this.reto});

  final CodeMxService api;
  final Reto? reto;

  @override
  State<RetoEditorScreen> createState() => _RetoEditorScreenState();
}

class _RetoEditorScreenState extends State<RetoEditorScreen> {
  final _form = GlobalKey<FormState>();
  late final _titulo = TextEditingController(text: widget.reto?.titulo);
  late final _descripcion = TextEditingController(
    text: widget.reto?.descripcion,
  );
  late final _imageUrl = TextEditingController(text: widget.reto?.imageUrl);
  late String _dificultad = widget.reto?.dificultad ?? 'BASICO';
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final imageUrl = _imageUrl.text.trim();
      await widget.api.guardarReto(
        id: widget.reto?.id,
        titulo: _titulo.text.trim(),
        descripcion: _descripcion.text.trim(),
        dificultad: _dificultad,
        imageUrl: imageUrl.isEmpty ? null : imageUrl,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on CodeMxException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.reto == null ? 'Nuevo reto' : 'Editar reto'),
    ),
    body: SafeArea(
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _titulo,
                      enabled: !_saving,
                      maxLength: 150,
                      decoration: const InputDecoration(labelText: 'Título'),
                      validator: (value) => value!.trim().isEmpty
                          ? 'Escribe el título del reto.'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descripcion,
                      enabled: !_saving,
                      minLines: 3,
                      maxLines: 8,
                      decoration: const InputDecoration(labelText: 'Enunciado'),
                      validator: (value) => value!.trim().isEmpty
                          ? 'Escribe el enunciado del reto.'
                          : null,
                    ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      initialValue: _dificultad,
                      decoration: const InputDecoration(
                        labelText: 'Dificultad',
                      ),
                      items: [
                        for (final item in Reto.dificultades.entries)
                          DropdownMenuItem(
                            value: item.key,
                            child: Text(item.value),
                          ),
                      ],
                      onChanged: _saving
                          ? null
                          : (value) => _dificultad = value!,
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _imageUrl,
                      enabled: !_saving,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'URL pública de la portada',
                        helperText: 'Opcional · Supabase Storage',
                      ),
                      validator: (value) {
                        final url = value!.trim();
                        if (url.isEmpty) return null;
                        final uri = Uri.tryParse(url);
                        if (url.length > 2048 ||
                            uri == null ||
                            uri.scheme != 'https' ||
                            uri.host.isEmpty) {
                          return 'Escribe una URL HTTPS válida.';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error case final error?) ...[
                    Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Guardando…' : 'Guardar reto'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  void dispose() {
    _titulo.dispose();
    _descripcion.dispose();
    _imageUrl.dispose();
    super.dispose();
  }
}
