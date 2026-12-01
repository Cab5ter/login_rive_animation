import 'package:flutter/material.dart';

import '../services/codemx_service.dart';

class RemoteContent<T> extends StatefulWidget {
  const RemoteContent({
    super.key,
    required this.load,
    required this.builder,
    this.scrollKey,
  });
  final Future<T> Function() load;
  final Widget Function(T) builder;
  final PageStorageKey<String>? scrollKey;
  @override
  State<RemoteContent<T>> createState() => _RemoteContentState<T>();
}

class _RemoteContentState<T> extends State<RemoteContent<T>> {
  late Future<T> _future;
  @override
  void initState() {
    super.initState();
    _future = Future.sync(widget.load);
  }

  Future<void> _refresh() async {
    final future = Future<T>.sync(widget.load);
    setState(() {
      _future = future;
    });
    try {
      await future;
    } catch (_) {
      /* FutureBuilder muestra el error. */
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        final e = snapshot.error;
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 48),
                const SizedBox(height: 16),
                Text(
                  e is CodeMxException
                      ? e.message
                      : 'No se pudieron cargar los datos de CodeMx.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _refresh,
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        );
      }
      return RefreshIndicator(
        onRefresh: _refresh,
        child: SingleChildScrollView(
          key: widget.scrollKey,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: widget.builder(snapshot.data as T),
        ),
      );
    },
  );
}
