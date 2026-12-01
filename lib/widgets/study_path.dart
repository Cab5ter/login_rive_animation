import 'package:flutter/material.dart';

class StudyProgress extends StatelessWidget {
  const StudyProgress({
    super.key,
    required this.completed,
    required this.total,
  });

  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final fraction = total > 0 ? (completed / total).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: fraction),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 650),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => LinearProgressIndicator(
            value: value,
            semanticsLabel: 'Progreso de lecciones',
            minHeight: 7,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        const SizedBox(height: 8),
        Text('$completed de $total lecciones'),
      ],
    );
  }
}

class StudyPath extends StatelessWidget {
  const StudyPath({super.key, required this.lessons, required this.onOpen});

  final List<Map<String, dynamic>> lessons;
  final ValueChanged<int> onOpen;

  static const _positions = [31.0, 61.0, 81.0, 51.0];
  double _x(int index) => _positions[index % _positions.length];

  @override
  Widget build(BuildContext context) {
    final next = lessons.indexWhere((lesson) => lesson['completada'] != true);
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < lessons.length; i++)
          _PathStep(
            lesson: lessons[i],
            current: i == next,
            center: _x(i),
            top: i == 0 ? null : (_x(i - 1) + _x(i)) / 2,
            bottom: i == lessons.length - 1 ? null : (_x(i + 1) + _x(i)) / 2,
            upperColor: i > 0 && lessons[i - 1]['completada'] == true
                ? colors.primary.withValues(alpha: .65)
                : colors.outlineVariant,
            lowerColor: lessons[i]['completada'] == true
                ? colors.primary.withValues(alpha: .65)
                : colors.outlineVariant,
            onTap: () => onOpen(lessons[i]['id'] as int),
          ),
      ],
    );
  }
}

class _PathStep extends StatelessWidget {
  const _PathStep({
    required this.lesson,
    required this.current,
    required this.center,
    required this.top,
    required this.bottom,
    required this.upperColor,
    required this.lowerColor,
    required this.onTap,
  });

  final Map<String, dynamic> lesson;
  final bool current;
  final double center;
  final double? top;
  final double? bottom;
  final Color upperColor;
  final Color lowerColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final done = lesson['completada'] == true;
    final exercise = lesson['tipo'] == 'EJERCICIO';
    final diameter = current ? 54.0 : 45.0;
    final color = current
        ? colors.primary
        : done
        ? colors.primaryContainer
        : colors.surfaceContainerHigh;
    final foreground = current
        ? colors.onPrimary
        : done
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;
    final status = done
        ? 'Completada'
        : current
        ? 'Siguiente'
        : exercise
        ? 'Ejercicio'
        : 'Teoría';

    return Stack(
      children: [
        Positioned(
          top: 0,
          bottom: 0,
          left: 0,
          width: 110,
          child: CustomPaint(
            painter: _PathLine(center, top, bottom, upperColor, lowerColor),
          ),
        ),
        Positioned(
          top: 0,
          bottom: 0,
          left: center - diameter / 2,
          width: diameter,
          child: Center(
            child: Container(
              width: diameter,
              height: diameter,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                border: Border.all(
                  color: current
                      ? colors.onPrimary.withValues(alpha: .25)
                      : colors.outlineVariant,
                ),
                boxShadow: [
                  BoxShadow(
                    color: current
                        ? colors.primary.withValues(alpha: .25)
                        : colors.shadow,
                    offset: const Offset(0, 3),
                    blurRadius: current ? 14 : 0,
                  ),
                ],
              ),
              child: Icon(
                done
                    ? Icons.check_rounded
                    : exercise
                    ? Icons.code_rounded
                    : Icons.menu_book_rounded,
                color: foreground,
              ),
            ),
          ),
        ),
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 82),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(114, 12, 8, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${lesson['titulo']}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            status,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: current || done
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: colors.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PathLine extends CustomPainter {
  const _PathLine(
    this.center,
    this.top,
    this.bottom,
    this.upperColor,
    this.lowerColor,
  );

  final double center;
  final double? top;
  final double? bottom;
  final Color upperColor;
  final Color lowerColor;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    if (top case final start?) {
      final line = Path()
        ..moveTo(start, 0)
        ..cubicTo(
          (start + center) / 2,
          middle / 2,
          center,
          middle / 2,
          center,
          middle,
        );
      canvas.drawPath(line, paint..color = upperColor);
    }
    if (bottom case final end?) {
      final line = Path()
        ..moveTo(center, middle)
        ..cubicTo(
          center,
          middle * 1.5,
          (end + center) / 2,
          middle * 1.5,
          end,
          size.height,
        );
      canvas.drawPath(line, paint..color = lowerColor);
    }
  }

  @override
  bool shouldRepaint(_PathLine oldDelegate) =>
      center != oldDelegate.center ||
      top != oldDelegate.top ||
      bottom != oldDelegate.bottom ||
      upperColor != oldDelegate.upperColor ||
      lowerColor != oldDelegate.lowerColor;
}
