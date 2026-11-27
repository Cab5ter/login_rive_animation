import 'package:flutter/material.dart';

import '../services/codemx_service.dart';
import '../widgets/remote_content.dart';
import 'reto_screen.dart';

class ModuleScreen extends StatefulWidget {
  const ModuleScreen({super.key, required this.api, required this.moduleId});
  final CodeMxService api;
  final int moduleId;
  @override
  State<ModuleScreen> createState() => _ModuleScreenState();
}

class _ModuleScreenState extends State<ModuleScreen> {
  int _revision = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Módulo')),
    body: RemoteContent<Map<String, dynamic>>(
      key: ValueKey(_revision),
      load: () => widget.api.fetchModulo(widget.moduleId),
      builder: (module) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${module['titulo']}',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          Text('${module['descripcion']}'),
          const SizedBox(height: 12),
          Text('${module['progreso']} % completado'),
          const SizedBox(height: 24),
          for (final l in module['lecciones'] as List)
            Card(
              child: ListTile(
                leading: Icon(
                  l['completada'] == true
                      ? Icons.check_circle
                      : l['tipo'] == 'TEORIA'
                      ? Icons.menu_book
                      : Icons.code,
                ),
                title: Text('${l['titulo']}'),
                subtitle: Text(l['tipo'] == 'TEORIA' ? 'Teoría' : 'Ejercicio'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LessonScreen(
                        api: widget.api,
                        lessonId: l['id'] as int,
                      ),
                    ),
                  );
                  if (mounted) setState(() => _revision++);
                },
              ),
            ),
        ],
      ),
    ),
  );
}

class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.api, required this.lessonId});
  final CodeMxService api;
  final int lessonId;
  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  bool _busy = false;
  String? _error;
  Future<void> _complete() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.completarLeccion(widget.lessonId);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is CodeMxException
              ? e.message
              : 'No se pudo guardar el progreso.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Lección')),
    body: RemoteContent<Map<String, dynamic>>(
      load: () => widget.api.fetchLeccion(widget.lessonId),
      builder: (lesson) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${lesson['titulo']}',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 20),
          SelectableText('${lesson['contenido'] ?? ''}'),
          if ((lesson['ejemploCodigo'] as String?)?.isNotEmpty ?? false)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SelectableText(
                  '${lesson['ejemploCodigo']}',
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
              ),
            ),
          const SizedBox(height: 24),
          if (lesson['tipo'] == 'EJERCICIO' && lesson['retoId'] != null)
            FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => RetoScreen(
                    api: widget.api,
                    retoId: lesson['retoId'] as int,
                  ),
                ),
              ),
              child: const Text('Resolver ejercicio'),
            )
          else if (lesson['completada'] == true)
            const Text('Ya completaste esta lección.')
          else
            FilledButton(
              onPressed: _busy ? null : _complete,
              child: Text(_busy ? 'Guardando…' : 'Marcar como completada'),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(_error!),
            ),
        ],
      ),
    ),
  );
}
