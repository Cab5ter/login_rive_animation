class Reto {
  const Reto({
    required this.id,
    required this.titulo,
    required this.descripcion,
    required this.dificultad,
    this.imageUrl,
    this.editable = false,
  });
  final int id;
  final String titulo;
  final String descripcion;
  final String dificultad;
  final String? imageUrl;
  final bool editable;

  static const dificultades = {
    'BASICO': 'Básico',
    'INTERMEDIO': 'Intermedio',
    'AVANZADO': 'Avanzado',
  };

  factory Reto.fromJson(Map<String, dynamic> json) {
    if (json['id'] is! int ||
        json['titulo'] is! String ||
        json['descripcion'] is! String ||
        !dificultades.containsKey(json['dificultad']) ||
        (json['imageUrl'] != null && json['imageUrl'] is! String)) {
      throw const FormatException('Reto inválido');
    }
    return Reto(
      id: json['id'] as int,
      titulo: json['titulo'] as String,
      descripcion: json['descripcion'] as String,
      dificultad: json['dificultad'] as String,
      imageUrl: json['imageUrl'] as String?,
      editable: json['editable'] == true,
    );
  }

  String get categoria => dificultades[dificultad]!;
  int get puntos => switch (dificultad) {
    'BASICO' => 10,
    'INTERMEDIO' => 25,
    _ => 50,
  };
}
