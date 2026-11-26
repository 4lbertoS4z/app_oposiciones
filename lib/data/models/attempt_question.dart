import 'question.dart';

class AttemptQuestion {
  final int attemptId;
  final int posicion; // 1 a total
  final int questionId;
  final String ordenOpciones; // Permutación ej: "CADB"
  final String? respuesta; // 'A', 'B', 'C', 'D' o null
  final bool? esCorrecta;
  final bool marcada;

  final Question? question;

  AttemptQuestion({
    required this.attemptId,
    required this.posicion,
    required this.questionId,
    required this.ordenOpciones,
    this.respuesta,
    this.esCorrecta,
    this.marcada = false,
    this.question,
  });

  Map<String, dynamic> toMap() {
    return {
      'attempt_id': attemptId,
      'posicion': posicion,
      'question_id': questionId,
      'orden_opciones': ordenOpciones,
      'respuesta': respuesta,
      'es_correcta': esCorrecta == null ? null : (esCorrecta! ? 1 : 0),
      'marcada': marcada ? 1 : 0,
    };
  }

  factory AttemptQuestion.fromMap(Map<String, dynamic> map, [Question? q]) {
    return AttemptQuestion(
      attemptId: map['attempt_id'] as int,
      posicion: map['posicion'] as int,
      questionId: map['question_id'] as int,
      ordenOpciones: map['orden_opciones'] as String,
      respuesta: map['respuesta'] as String?,
      esCorrecta: map['es_correcta'] == null
          ? null
          : (map['es_correcta'] as int == 1),
      marcada: (map['marcada'] as int? ?? 0) == 1,
      question: q,
    );
  }

  AttemptQuestion copyWith({
    int? attemptId,
    int? posicion,
    int? questionId,
    String? ordenOpciones,
    String? respuesta,
    bool clearRespuesta = false,
    bool? esCorrecta,
    bool? marcada,
    Question? question,
  }) {
    return AttemptQuestion(
      attemptId: attemptId ?? this.attemptId,
      posicion: posicion ?? this.posicion,
      questionId: questionId ?? this.questionId,
      ordenOpciones: ordenOpciones ?? this.ordenOpciones,
      respuesta: clearRespuesta ? null : (respuesta ?? this.respuesta),
      esCorrecta: esCorrecta ?? this.esCorrecta,
      marcada: marcada ?? this.marcada,
      question: question ?? this.question,
    );
  }

  /// Retorna la letra correcta oficial
  String? get letraMostradaCorrecta {
    return question?.correcta.toUpperCase();
  }

  /// Retorna el texto de la opción según la letra ('A', 'B', 'C', 'D').
  String getTextoOpcionMostrada(String letraMostrada) {
    if (question == null) return '';
    return question!.getOptionByLetter(letraMostrada);
  }
}
