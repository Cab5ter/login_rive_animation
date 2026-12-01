import 'package:flutter/material.dart';

import '../services/codemx_service.dart';
import '../widgets/completion_celebration.dart';
import '../widgets/remote_content.dart';
import '../widgets/study_path.dart';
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
  Future<void> _openLesson(int id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonScreen(api: widget.api, lessonId: id),
      ),
    );
    if (mounted) setState(() => _revision++);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ruta de Python')),
    body: RemoteContent<Map<String, dynamic>>(
      key: ValueKey(_revision),
      scrollKey: PageStorageKey('modulo-${widget.moduleId}'),
      load: () => widget.api.fetchModulo(widget.moduleId),
      builder: (module) {
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final lessons = List<Map<String, dynamic>>.from(
          module['lecciones'] as List,
        );
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        colors.primaryContainer,
                        colors.surfaceContainerHigh,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${module['titulo']}',
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 6),
                      Text('${module['descripcion']}'),
                      const SizedBox(height: 16),
                      StudyProgress(
                        completed: module['leccionesCompletadas'] as int,
                        total: module['totalLecciones'] as int,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (lessons.isEmpty)
                  const Text('Aún no hay lecciones en este módulo.')
                else
                  StudyPath(lessons: lessons, onOpen: _openLesson),
              ],
            ),
          ),
        );
      },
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
  int _revision = 0;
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
      if (!mounted) return;
      await celebrateCompletion(
        context,
        title: '¡Lección completada!',
        message: 'Tu progreso quedó guardado.',
        action: 'Volver a la ruta',
      );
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

  Future<void> _resolve(int retoId) async {
    final volver = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            RetoScreen(api: widget.api, retoId: retoId, desdeRuta: true),
      ),
    );
    if (!mounted) return;
    if (volver == true) {
      Navigator.of(context).pop();
    } else {
      setState(() => _revision++);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Lección')),
    body: RemoteContent<Map<String, dynamic>>(
      key: ValueKey(_revision),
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
              onPressed: () => _resolve(lesson['retoId'] as int),
              child: Text(
                lesson['completada'] == true
                    ? 'Volver a practicar'
                    : 'Resolver ejercicio',
              ),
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
