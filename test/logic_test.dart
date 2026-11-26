import 'package:flutter_test/flutter_test.dart';
import 'package:app_oposiciones/domain/scoring.dart';
import 'package:app_oposiciones/domain/test_engine.dart';
import 'package:app_oposiciones/data/models/question.dart';

void main() {
  group('Pruebas de lógica y puntuación (orden natural directo)', () {
    test('Nota: 100 preguntas, 70 aciertos, 20 errores y 10 en blanco dan 6,33', () {
      final nota = Scoring.calculateGrade(
        total: 100,
        aciertos: 70,
        errores: 20,
        penalizacion: 0.3333333333333333,
      );
      expect(nota, 6.33);

      final puntos = Scoring.calculatePoints(
        aciertos: 70,
        errores: 20,
        penalizacion: 0.3333333333333333,
      );
      expect(puntos, closeTo(63.33, 0.01));
    });

    test('Nota: Con 0 aciertos y 50 errores, la nota es 0 (no negativa)', () {
      final nota = Scoring.calculateGrade(
        total: 100,
        aciertos: 0,
        errores: 50,
        penalizacion: 0.3333,
      );
      expect(nota, 0.00);
    });

    test('Nota: Con 100 aciertos, 10,00', () {
      final nota = Scoring.calculateGrade(
        total: 100,
        aciertos: 100,
        errores: 0,
        penalizacion: 0.3333,
      );
      expect(nota, 10.00);
    });

    test('Corrección directa: coincidencia con la opción correcta oficial', () {
      expect(
        TestEngine.checkAnswer(
          respuestaElegida: 'A',
          originalCorrecta: 'A',
        ),
        isTrue,
      );

      expect(
        TestEngine.checkAnswer(
          respuestaElegida: 'B',
          originalCorrecta: 'A',
        ),
        isFalse,
      );

      expect(
        TestEngine.checkAnswer(
          respuestaElegida: null,
          originalCorrecta: 'A',
        ),
        isFalse,
      );
    });

    test('Generación de test conserva el orden natural y las 4 opciones A, B, C, D directas', () {
      final sampleQuestions = List.generate(
        10,
        (i) => Question(
          id: i + 1,
          examId: 1,
          numero: i + 1,
          enunciado: 'Pregunta $i',
          opcionA: 'A',
          opcionB: 'B',
          opcionC: 'C',
          opcionD: 'D',
          correcta: 'A',
          hashEnunciado: 'hash_$i',
        ),
      );

      final generated = TestEngine.generateTest(
        availableQuestions: sampleQuestions,
        requestedCount: 5,
        modo: 'examen',
        penalizacionError: 0.3333,
      );

      expect(generated.attemptQuestions.length, 5);
      expect(generated.attemptQuestions.map((q) => q.questionId).toList(), [1, 2, 3, 4, 5]);
      for (final aq in generated.attemptQuestions) {
        expect(aq.ordenOpciones, 'ABCD');
      }
    });
  });
}
