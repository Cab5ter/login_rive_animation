import 'package:flutter/material.dart';

import '../models/reto.dart';
import '../services/auth_service.dart';
import '../services/codemx_service.dart';
import '../widgets/remote_content.dart';
import '../widgets/reto_card.dart';
import '../widgets/study_path.dart';
import 'code_scanner_screen.dart';
import 'login_screen.dart';
import 'python_tutor_screen.dart';
import 'reto_editor_screen.dart';
import 'reto_screen.dart';
import 'course_screens.dart';
import 'settings_screen.dart';

class CodeMxScreen extends StatefulWidget {
  const CodeMxScreen({
    super.key,
    required this.authService,
    required this.api,
    this.loginAnimation,
  });
  final AuthService authService;
  final CodeMxService api;
  final Widget? loginAnimation;
  @override
  State<CodeMxScreen> createState() => _CodeMxScreenState();
}

class _CodeMxScreenState extends State<CodeMxScreen> {
  int _tab = 0;
  int _revision = 0;
  String? _difficulty;
  final _search = TextEditingController();
  int? _deletingId;
  bool _loggingOut = false;
  @override
  void initState() {
    super.initState();
    widget.api.onSessionExpired = _logout;
  }

  Future<void> _logout() async {
    if (_loggingOut || !mounted) return;
    setState(() => _loggingOut = true);
    widget.api.clearSession();
    try {
      await widget.authService.signOut();
    } catch (_) {
      /* Se borra la sesión de CodeMx incluso sin conexión. */
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => LoginScreen(
          authService: widget.authService,
          codeMxService: widget.api,
          animation: widget.loginAnimation,
        ),
      ),
      (_) => false,
    );
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) setState(() => _revision++);
  }

  void _openTutor([String? code]) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PythonTutorScreen(api: widget.api, codigoInicial: code),
      ),
    );
  }

  Future<void> _openScanner() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const CodeScannerScreen(action: 'Revisar con el tutor'),
      ),
    );
    if (mounted && code != null) _openTutor(code);
  }

  Future<void> _edit([Reto? reto]) async {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RetoEditorScreen(api: widget.api, reto: reto),
      ),
    );
    if (!mounted || saved != true) return;
    setState(() => _revision++);
    _notice(reto == null ? 'Reto creado.' : 'Reto actualizado.');
  }

  Future<void> _delete(Reto reto) async {
    if (_deletingId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar reto'),
        content: Text('¿Quieres eliminar «${reto.titulo}» del catálogo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _deletingId != null) return;
    setState(() => _deletingId = reto.id);
    try {
      await widget.api.eliminarReto(reto.id);
      if (!mounted) return;
      setState(() => _revision++);
      _notice('Reto eliminado.');
    } on CodeMxException catch (error) {
      if (mounted) _notice(error.message);
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('CodeMx'),
      actions: [
        TextButton.icon(
          onPressed: _loggingOut ? null : _openTutor,
          icon: const Icon(Icons.chat_bubble_outline, size: 18),
          label: const Text('Tutor'),
        ),
        if (CodeScannerScreen.supported)
          IconButton(
            tooltip: 'Escanear código',
            onPressed: _loggingOut ? null : _openScanner,
            icon: const Icon(Icons.document_scanner_outlined),
          ),
        IconButton(
          tooltip: 'Configuración',
          onPressed: _loggingOut
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SettingsScreen(
                      auth: widget.authService,
                      onLogout: _logout,
                    ),
                  ),
                ),
          icon: const Icon(Icons.settings_outlined),
        ),
        IconButton(
          tooltip: 'Cerrar sesión',
          onPressed: _loggingOut ? null : _logout,
          icon: const Icon(Icons.logout),
        ),
      ],
    ),
    body: _loggingOut
        ? const Center(child: CircularProgressIndicator())
        : switch (_tab) {
            0 => RemoteContent<List<Reto>>(
              key: ValueKey('retos-$_revision'),
              load: widget.api.fetchRetos,
              builder: (retos) => _catalog(retos),
            ),
            1 => RemoteContent<List<Map<String, dynamic>>>(
              key: ValueKey('cursos-$_revision'),
              load: widget.api.fetchCursos,
              builder: (cursos) => _courses(cursos),
            ),
            _ => RemoteContent<List<Map<String, dynamic>>>(
              key: ValueKey('ranking-$_revision'),
              load: widget.api.fetchRanking,
              builder: (ranking) => _ranking(ranking),
            ),
          },
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: _loggingOut
          ? null
          : (i) => setState(() => _tab = i),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.code), label: 'Retos'),
        NavigationDestination(
          icon: Icon(Icons.school_outlined),
          label: 'Cursos',
        ),
        NavigationDestination(
          icon: Icon(Icons.emoji_events_outlined),
          label: 'Ranking',
        ),
      ],
    ),
  );

  Widget _catalog(List<Reto> retos) {
    final query = _searchText(_search.text.trim());
    final filtered = retos
        .where(
          (r) =>
              (_difficulty == null || r.dificultad == _difficulty) &&
              _searchText(r.titulo).contains(query),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Catálogo de retos',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: 'Buscar por título',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Limpiar búsqueda',
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(_search.clear),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ChoiceChip(
              label: const Text('Todos'),
              selected: _difficulty == null,
              onSelected: (_) => setState(() => _difficulty = null),
            ),
            for (final filter in Reto.dificultades.entries)
              ChoiceChip(
                label: Text(filter.value),
                selected: _difficulty == filter.key,
                onSelected: (_) => setState(() => _difficulty = filter.key),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                filtered.length == 1 ? '1 reto' : '${filtered.length} retos',
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: _edit,
              icon: const Icon(Icons.add),
              label: const Text('Nuevo reto'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Text('No se encontraron retos con esos criterios.'),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 14.0;
            final width = constraints.maxWidth >= 630
                ? (constraints.maxWidth - gap) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final reto in filtered)
                  SizedBox(
                    width: width,
                    child: RetoCard(
                      reto: reto,
                      busy: _deletingId == reto.id,
                      onOpen: () => _open(
                        RetoScreen(
                          api: widget.api,
                          retoId: reto.id,
                          initialReto: reto,
                        ),
                      ),
                      onAction: (action) => switch (action) {
                        AccionReto.editar => _edit(reto),
                        AccionReto.eliminar => _delete(reto),
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  String _searchText(String text) => text
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u');

  Widget _courses(List<Map<String, dynamic>> cursos) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final next = cursos.indexWhere((course) {
      final total = course['totalLecciones'] as int;
      return total > 0 && (course['leccionesCompletadas'] as int) < total;
    });
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Tu ruta de Python', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            const Text(
              'Avanza por las lecciones y practica con retos de CodeMx.',
            ),
            const SizedBox(height: 20),
            if (cursos.isEmpty) const Text('Aún no hay cursos disponibles.'),
            for (var index = 0; index < cursos.length; index++)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                color: index == next ? colors.primaryContainer : null,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  leading: Icon(
                    cursos[index]['progreso'] == 100
                        ? Icons.check_circle_rounded
                        : Icons.route_rounded,
                    color: index == next
                        ? colors.onPrimaryContainer
                        : colors.primary,
                  ),
                  title: Text('${cursos[index]['titulo']}'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${cursos[index]['descripcion']}'),
                      const SizedBox(height: 10),
                      StudyProgress(
                        completed: cursos[index]['leccionesCompletadas'] as int,
                        total: cursos[index]['totalLecciones'] as int,
                      ),
                      if (index == next)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'Continuar ruta',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(
                    ModuleScreen(
                      api: widget.api,
                      moduleId: cursos[index]['id'] as int,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _ranking(List<Map<String, dynamic>> ranking) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Tabla de posiciones',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 10),
      const Text('Cada reto resuelto te acerca al siguiente lugar.'),
      const SizedBox(height: 20),
      if (ranking.isEmpty)
        const Text('Todavía no hay posiciones. ¡Resuelve tu primer reto!'),
      for (var i = 0; i < ranking.length; i++)
        Card(
          child: ListTile(
            leading: CircleAvatar(child: Text('${i + 1}')),
            title: Text('${ranking[i]['nombre']}'),
            subtitle: Text('${ranking[i]['retosResueltos']} retos resueltos'),
            trailing: Text('${ranking[i]['puntajeTotal']} pts'),
          ),
        ),
    ],
  );

  @override
  void dispose() {
    _search.dispose();
    widget.api.onSessionExpired = null;
    super.dispose();
  }
}
