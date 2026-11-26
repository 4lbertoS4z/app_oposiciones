class Question {
  final int? id;
  final int examId;
  final int numero;
  final String enunciado;
  final String opcionA;
  final String opcionB;
  final String opcionC;
  final String opcionD;
  final String correcta; // 'A', 'B', 'C', 'D'
  final String? tema;
  final bool bloquearOrden;
  final bool reserva;
  final String hashEnunciado;

  Question({
    this.id,
    required this.examId,
    required this.numero,
    required this.enunciado,
    required this.opcionA,
    required this.opcionB,
    required this.opcionC,
    required this.opcionD,
    required this.correcta,
    this.tema,
    this.bloquearOrden = false,
    this.reserva = false,
    required this.hashEnunciado,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'exam_id': examId,
      'numero': numero,
      'enunciado': enunciado,
      'opcion_a': opcionA,
      'opcion_b': opcionB,
      'opcion_c': opcionC,
      'opcion_d': opcionD,
      'correcta': correcta,
      'tema': tema,
      'bloquear_orden': bloquearOrden ? 1 : 0,
      'reserva': reserva ? 1 : 0,
      'hash_enunciado': hashEnunciado,
    };
  }

  factory Question.fromMap(Map<String, dynamic> map) {
    return Question(
      id: map['id'] as int?,
      examId: map['exam_id'] as int,
      numero: map['numero'] as int,
      enunciado: map['enunciado'] as String,
      opcionA: map['opcion_a'] as String,
      opcionB: map['opcion_b'] as String,
      opcionC: map['opcion_c'] as String,
      opcionD: map['opcion_d'] as String,
      correcta: map['correcta'] as String,
      tema: map['tema'] as String?,
      bloquearOrden: (map['bloquear_orden'] as int? ?? 0) == 1,
      reserva: (map['reserva'] as int? ?? 0) == 1,
      hashEnunciado: map['hash_enunciado'] as String,
    );
  }

  Question copyWith({
    int? id,
    int? examId,
    int? numero,
    String? enunciado,
    String? opcionA,
    String? opcionB,
    String? opcionC,
    String? opcionD,
    String? correcta,
    String? tema,
    bool? bloquearOrden,
    bool? reserva,
    String? hashEnunciado,
  }) {
    return Question(
      id: id ?? this.id,
      examId: examId ?? this.examId,
      numero: numero ?? this.numero,
      enunciado: enunciado ?? this.enunciado,
      opcionA: opcionA ?? this.opcionA,
      opcionB: opcionB ?? this.opcionB,
      opcionC: opcionC ?? this.opcionC,
      opcionD: opcionD ?? this.opcionD,
      correcta: correcta ?? this.correcta,
      tema: tema ?? this.tema,
      bloquearOrden: bloquearOrden ?? this.bloquearOrden,
      reserva: reserva ?? this.reserva,
      hashEnunciado: hashEnunciado ?? this.hashEnunciado,
    );
  }

  String getOptionByLetter(String letter) {
    switch (letter.toUpperCase()) {
      case 'A':
        return opcionA;
      case 'B':
        return opcionB;
      case 'C':
        return opcionC;
      case 'D':
        return opcionD;
      default:
        return '';
    }
  }
}
