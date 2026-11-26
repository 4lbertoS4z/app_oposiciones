class Exam {
  final int? id;
  final String nombre;
  final int? anio;
  final double penalizacionError;
  final DateTime importadoEn;

  Exam({
    this.id,
    required this.nombre,
    this.anio,
    this.penalizacionError = 0.3333,
    required this.importadoEn,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'nombre': nombre,
      'anio': anio,
      'penalizacion_error': penalizacionError,
      'importado_en': importadoEn.toIso8601String(),
    };
  }

  factory Exam.fromMap(Map<String, dynamic> map) {
    return Exam(
      id: map['id'] as int?,
      nombre: map['nombre'] as String,
      anio: map['anio'] as int?,
      penalizacionError: (map['penalizacion_error'] as num?)?.toDouble() ?? 0.3333,
      importadoEn: DateTime.parse(map['importado_en'] as String),
    );
  }
}
