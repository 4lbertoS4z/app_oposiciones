class Attempt {
  final int? id;
  final String modo; // 'examen' | 'practica' | 'falladas'
  final String estado; // 'en_curso' | 'finalizado'
  final DateTime iniciadoEn;
  final DateTime? finalizadoEn;
  final int total;
  final int? aciertos;
  final int? errores;
  final int? blancos;
  final double penalizacionError;
  final double? nota;
  final int? duracionSeg;
  final int semilla;

  Attempt({
    this.id,
    required this.modo,
    required this.estado,
    required this.iniciadoEn,
    this.finalizadoEn,
    required this.total,
    this.aciertos,
    this.errores,
    this.blancos,
    required this.penalizacionError,
    this.nota,
    this.duracionSeg,
    required this.semilla,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'modo': modo,
      'estado': estado,
      'iniciado_en': iniciadoEn.toIso8601String(),
      'finalizado_en': finalizadoEn?.toIso8601String(),
      'total': total,
      'aciertos': aciertos,
      'errores': errores,
      'blancos': blancos,
      'penalizacion_error': penalizacionError,
      'nota': nota,
      'duracion_seg': duracionSeg,
      'semilla': semilla,
    };
  }

  factory Attempt.fromMap(Map<String, dynamic> map) {
    return Attempt(
      id: map['id'] as int?,
      modo: map['modo'] as String,
      estado: map['estado'] as String,
      iniciadoEn: DateTime.parse(map['iniciado_en'] as String),
      finalizadoEn: map['finalizado_en'] != null
          ? DateTime.parse(map['finalizado_en'] as String)
          : null,
      total: map['total'] as int,
      aciertos: map['aciertos'] as int?,
      errores: map['errores'] as int?,
      blancos: map['blancos'] as int?,
      penalizacionError: (map['penalizacion_error'] as num).toDouble(),
      nota: (map['nota'] as num?)?.toDouble(),
      duracionSeg: map['duracion_seg'] as int?,
      semilla: map['semilla'] as int,
    );
  }

  double get puntosBrutos {
    if (aciertos == null || errores == null) return 0.0;
    return aciertos! - (errores! * penalizacionError);
  }
}
