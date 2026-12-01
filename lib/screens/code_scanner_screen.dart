import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../services/python_scan.dart';

class CodeScannerScreen extends StatefulWidget {
  const CodeScannerScreen({super.key, required this.action});

  final String action;

  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  State<CodeScannerScreen> createState() => _CodeScannerScreenState();
}

class _CodeScannerScreenState extends State<CodeScannerScreen> {
  final _picker = ImagePicker();
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;
  XFile? _photo;

  @override
  void initState() {
    super.initState();
    if (CodeScannerScreen.supported &&
        defaultTargetPlatform == TargetPlatform.android) {
      _recoverImage();
    }
  }

  Future<void> _recoverImage() async {
    _busy = true;
    try {
      final recovered = await _picker.retrieveLostData();
      if (recovered.files case [final image, ...] when mounted) {
        await _transcribe(image);
      } else if (recovered.exception != null && mounted) {
        _error = 'No se pudo recuperar la foto. Vuelve a seleccionarla.';
      }
    } catch (_) {
      if (mounted) {
        _error = 'No se pudo recuperar la foto. Vuelve a seleccionarla.';
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final image = await _picker.pickImage(
        source: source,
        maxWidth: 2200,
        maxHeight: 2200,
        requestFullMetadata: false,
      );
      if (image != null && mounted) await _transcribe(image);
    } on PlatformException catch (error) {
      if (mounted) {
        _error = switch (error.code) {
          'camera_access_denied' || 'camera_access_restricted' =>
            'Revisa el permiso de cámara o elige una foto de la galería.',
          'photo_access_denied' || 'photo_access_restricted' =>
            'Revisa el permiso de fotos o usa la cámara.',
          _ => 'No se pudo leer la imagen. Prueba con otra foto.',
        };
      }
    } catch (_) {
      if (mounted) _error = 'No se pudo leer la imagen. Prueba con otra foto.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _transcribe(XFile image) async {
    final text = await scanPython(image.path);
    if (!mounted) return;
    if (text.trim().isEmpty) {
      _error = 'No encontré texto. Acerca la cámara y procura que el código se vea completo.';
      return;
    }
    _photo = image;
    _code.text = text;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Escáner de código')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 660),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Python en papel', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 8),
              const Text(
                'Encuadra el código de frente y con buena luz. La foto se procesa en el dispositivo.',
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _pick(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Tomar foto'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galería'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (_busy)
                const LinearProgressIndicator(semanticsLabel: 'Leyendo foto'),
              if (_error case final error?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      error,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                ),
              if (_photo case final photo?)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Ver foto original'),
                  children: [
                    Image.file(
                      File(photo.path),
                      height: 168,
                      cacheHeight: 360,
                      fit: BoxFit.contain,
                      semanticLabel: 'Foto del código',
                      errorBuilder: (_, _, _) =>
                          const Text('La foto ya no está disponible.'),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              const Text(
                'Revisa los símbolos y la sangría del código reconocido antes de usarlo.',
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _code,
                readOnly: _busy,
                onChanged: (_) => setState(() {}),
                minLines: 6,
                maxLines: 14,
                maxLength: 20000,
                keyboardType: TextInputType.multiline,
                autocorrect: false,
                enableSuggestions: false,
                smartQuotesType: SmartQuotesType.disabled,
                smartDashesType: SmartDashesType.disabled,
                style: const TextStyle(fontFamily: 'monospace'),
                decoration: const InputDecoration(labelText: 'Transcripción'),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed:
                    _busy ||
                        _code.text.trim().isEmpty ||
                        _code.text.length > 20000
                    ? null
                    : () => Navigator.of(context).pop(_code.text),
                icon: const Icon(Icons.arrow_forward),
                label: Text(widget.action),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }
}
