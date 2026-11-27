import 'package:flutter/material.dart';

import '../models/reto.dart';

enum AccionReto { editar, eliminar }

class RetoCard extends StatelessWidget {
  const RetoCard({
    super.key,
    required this.reto,
    required this.onOpen,
    required this.onAction,
    this.busy = false,
  });

  final Reto reto;
  final VoidCallback onOpen;
  final ValueChanged<AccionReto> onAction;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (color, asset) = switch (reto.dificultad) {
      'BASICO' => (const Color(0xff7ce8b9), 'reto-basico.webp'),
      'INTERMEDIO' => (const Color(0xff87d9ff), 'reto-intermedio.webp'),
      _ => (const Color(0xffffca89), 'reto-avanzado.webp'),
    };
    final fallback = Image.asset('assets/$asset', fit: BoxFit.cover);
    final imageUrl = reto.imageUrl;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 2.5,
            child: imageUrl == null || imageUrl.isEmpty
                ? fallback
                : Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    frameBuilder: (_, child, frame, _) =>
                        frame == null ? fallback : child,
                    errorBuilder: (_, _, _) => fallback,
                  ),
          ),
          InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${reto.categoria}  ·  ${reto.puntos} puntos',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: color,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          reto.titulo,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (reto.editable)
                    PopupMenuButton<AccionReto>(
                      enabled: !busy,
                      tooltip: 'Opciones de ${reto.titulo}',
                      onSelected: onAction,
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: AccionReto.editar,
                          child: Text('Editar reto'),
                        ),
                        PopupMenuItem(
                          value: AccionReto.eliminar,
                          child: Text('Eliminar reto'),
                        ),
                      ],
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Icon(Icons.chevron_right),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
