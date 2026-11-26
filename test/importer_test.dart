import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_oposiciones/data/importer/exam_importer.dart';
import 'package:app_oposiciones/data/database.dart';
import 'package:app_oposiciones/data/models/exam.dart';
import 'package:app_oposiciones/data/models/question.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Importador JSON Tests', () {
    test('Importa el examen adjunto de cocinero dando exactamente 110 preguntas sin errores', () async {
      final file = File('examen_2025_cocinero.json');
      expect(file.existsSync(), isTrue);

      final content = await file.readAsString();
      final result = ExamImporter.parseJson(content);

      expect(result.errors, isEmpty);
      expect(result.exam, isNotNull);
      expect(result.exam!.nombre, 'Cocinero SALUD Aragón 2025');
      expect(result.exam!.anio, 2025);
      expect(result.exam!.penalizacionError, closeTo(0.3333, 0.0001));
      expect(result.validQuestions.length, 110);

      // Comprobar reserva: 101 a 110 son de reserva
      final reservas = result.validQuestions.where((q) => q.reserva).toList();
      expect(reservas.length, 10);
      expect(reservas.map((q) => q.numero).toList(), [101, 102, 103, 104, 105, 106, 107, 108, 109, 110]);

      // Comprobar preguntas con bloquear_orden
      // Según la especificación: 1, 16, 17, 19, 21, 24, 36, 45, 71, 75, 107 y 108
      final bloqueadas = result.validQuestions.where((q) => q.bloquearOrden).map((q) => q.numero).toList();
      expect(bloqueadas, [1, 16, 17, 19, 21, 24, 36, 45, 71, 75, 107, 108]);

      // Comprobar respuestas corregidas manualmente según tabla de la spec (sección 10):
      // Pregunta 43 -> C
      final q43 = result.validQuestions.firstWhere((q) => q.numero == 43);
      expect(q43.correcta, 'C');

      // Pregunta 85 -> A
      final q85 = result.validQuestions.firstWhere((q) => q.numero == 85);
      expect(q85.correcta, 'A');

      // Pregunta 99 -> D
      final q99 = result.validQuestions.firstWhere((q) => q.numero == 99);
      expect(q99.correcta, 'D');
    });

    test('Validación: rechaza pregunta con correcta fuera de A-D, opción vacía o número duplicado sin detener el resto', () {
      final jsonMock = '''
      {
        "nombre": "Test Fallos",
        "preguntas": [
          {
            "numero": 1,
            "enunciado": "¿Pregunta correcta?",
            "opciones": {"A": "1", "B": "2", "C": "3", "D": "4"},
            "correcta": "A"
          },
          {
            "numero": 2,
            "enunciado": "¿Pregunta con letra inválida?",
            "opciones": {"A": "1", "B": "2", "C": "3", "D": "4"},
            "correcta": "E"
          },
          {
            "numero": 3,
            "enunciado": "¿Pregunta con opción vacía?",
            "opciones": {"A": "1", "B": "", "C": "3", "D": "4"},
            "correcta": "A"
          },
          {
            "numero": 1,
            "enunciado": "¿Número duplicado?",
            "opciones": {"A": "1", "B": "2", "C": "3", "D": "4"},
            "correcta": "B"
          },
          {
            "numero": 4,
            "enunciado": "¿Segunda correcta?",
            "opciones": {"A": "1", "B": "2", "C": "3", "D": "4"},
            "correcta": "C"
          }
        ]
      }
      ''';

      final result = ExamImporter.parseJson(jsonMock);
      expect(result.validQuestions.length, 2); // 1 y 4
      expect(result.errors.length, 3); // Error en 2, 3 y duplicado de 1
      expect(result.validQuestions.map((q) => q.numero).toList(), [1, 4]);
    });

    test('Normalización de enunciado elimina acentos, mayúsculas y espacios', () {
      final h1 = ExamImporter.computeHashEnunciado('¿Qué   es esto?  ');
      final h2 = ExamImporter.computeHashEnunciado('¿que es esto?');
      expect(h1, equals(h2));
    });
  });

  group('Base de datos SQLite en memoria Tests', () {
    test('Guarda y recupera examen con preguntas', () async {
      final db = AppDatabase.instance;
      await db.initInMemory();

      final examId = await db.insertExam(Exam(
        nombre: 'Examen Test 1',
        anio: 2024,
        importadoEn: DateTime.now(),
      ));

      expect(examId, greaterThan(0));

      final q = Question(
        examId: examId,
        numero: 1,
        enunciado: 'Enunciado de prueba',
        opcionA: 'Opción A',
        opcionB: 'Opción B',
        opcionC: 'Opción C',
        opcionD: 'Opción D',
        correcta: 'A',
        hashEnunciado: 'hash123',
      );
      await db.insertQuestions([q]);

      final count = await db.countQuestionsForExam(examId);
      expect(count, 1);

      final exams = await db.getAllExams();
      expect(exams.length, 1);
      expect(exams.first.nombre, 'Examen Test 1');

      // Borrado en cascada
      await db.deleteExam(examId);
      final remaining = await db.getAllExams();
      expect(remaining, isEmpty);
    });
  });
}
