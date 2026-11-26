import '../data/models/question.dart';
import '../data/models/attempt.dart';
import '../data/models/attempt_question.dart';

class GeneratedTest {
  final Attempt attempt;
  final List<AttemptQuestion> attemptQuestions;
  final bool fewerThanRequested;

  GeneratedTest({
    required this.attempt,
    required this.attemptQuestions,
    this.fewerThanRequested = false,
  });
}

class TestEngine {
  /// Genera un test respetando el orden original de las preguntas y de sus opciones (A, B, C, D)
  static GeneratedTest generateTest({
    required List<Question> availableQuestions,
    required int requestedCount,
    required String modo, // 'examen' | 'practica' | 'falladas'
    required double penalizacionError,
    int? customSeed,
  }) {
    // Tomar hasta N preguntas en su orden natural
    final bool fewerThanRequested = availableQuestions.length < requestedCount;
    final selectedQuestions = availableQuestions.take(requestedCount).toList();

    final attempt = Attempt(
      modo: modo,
      estado: 'en_curso',
      iniciadoEn: DateTime.now(),
      total: selectedQuestions.length,
      penalizacionError: penalizacionError,
      semilla: 0,
    );

    final attemptQuestions = <AttemptQuestion>[];
    for (int i = 0; i < selectedQuestions.length; i++) {
      final q = selectedQuestions[i];
      attemptQuestions.add(AttemptQuestion(
        attemptId: 0,
        posicion: i + 1,
        questionId: q.id ?? 0,
        ordenOpciones: 'ABCD', // Siempre orden original A, B, C, D
        marcada: false,
        question: q,
      ));
    }

    return GeneratedTest(
      attempt: attempt,
      attemptQuestions: attemptQuestions,
      fewerThanRequested: fewerThanRequested,
    );
  }

  /// Verifica si la respuesta elegida coincide directamente con la respuesta oficial
  static bool checkAnswer({
    required String? respuestaElegida,
    required String originalCorrecta,
    String? ordenOpciones, // Opcional por compatibilidad
  }) {
    if (respuestaElegida == null) return false;
    return respuestaElegida.trim().toUpperCase() == originalCorrecta.trim().toUpperCase();
  }
}
