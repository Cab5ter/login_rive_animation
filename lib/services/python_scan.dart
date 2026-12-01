import 'dart:math' as math;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

Future<String> scanPython(String path) async {
  final recognizer = TextRecognizer();
  try {
    final result = await recognizer.processImage(InputImage.fromFilePath(path));
    return transcribePython(result);
  } finally {
    await recognizer.close();
  }
}

String transcribePython(RecognizedText result) {
  final lines = [
    for (final block in result.blocks)
      for (final line in block.lines)
        if (line.text.trim().isNotEmpty) line,
  ];
  if (lines.isEmpty) return result.text.trimRight();

  // Endereza la coordenada de lectura sin modificar la foto ni el texto.
  final angles = [
    for (final line in lines)
      if (line.cornerPoints.length >= 2)
        math.atan2(
          (line.cornerPoints[1].y - line.cornerPoints[0].y).toDouble(),
          (line.cornerPoints[1].x - line.cornerPoints[0].x).toDouble(),
        ),
  ];
  final angle = _median(angles, 0);
  final sine = math.sin(angle);
  final cosine = math.cos(angle);
  final fragments = lines.map((line) {
    final x = line.cornerPoints.isEmpty
        ? line.boundingBox.left
        : line.cornerPoints.first.x.toDouble();
    final y = line.cornerPoints.isEmpty
        ? line.boundingBox.top
        : line.cornerPoints.first.y.toDouble();
    return (
      text: line.text.trim(),
      left: x * cosine + y * sine,
      top: y * cosine - x * sine,
    );
  }).toList()..sort((a, b) => a.top.compareTo(b.top));

  final height = _median(
    lines.map((line) => line.boundingBox.height).where((h) => h > 0).toList(),
    12,
  );
  final character = _median([
    for (final line in lines)
      for (final word in line.elements)
        if (word.text.length >= 2 && word.boundingBox.width > 0)
          word.boundingBox.width / word.text.length,
  ], height * .6);
  final rows = <List<({String text, double left, double top})>>[];
  for (final fragment in fragments) {
    if (rows.isEmpty || fragment.top - rows.last.first.top > height * .45) {
      rows.add([fragment]);
    } else {
      rows.last.add(fragment);
    }
  }

  for (final row in rows) {
    row.sort((a, b) => a.left.compareTo(b.left));
  }
  final margin = rows.map((row) => row.first.left).reduce(math.min);
  final indentWidth = rows
      .map((row) => row.first.left - margin)
      .where((offset) => offset > character * 1.5)
      .fold<double>(character * 4, math.min);

  return rows
      .map((row) {
        final levels = ((row.first.left - margin) / indentWidth).round().clamp(
          0,
          12,
        );
        return '${' ' * (levels * 4)}${row.map((line) => line.text).join(' ')}';
      })
      .join('\n');
}

double _median(List<double> values, double fallback) {
  if (values.isEmpty) return fallback;
  values.sort();
  final middle = values.length ~/ 2;
  return values.length.isOdd
      ? values[middle]
      : (values[middle - 1] + values[middle]) / 2;
}
