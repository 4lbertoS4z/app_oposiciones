import 'dart:convert';
import 'package:crypto/crypto.dart';

import '../models/exam.dart';
import '../models/question.dart';

class ImportError {
  final int? numero;
  final String motivo;

  ImportError({this.numero, required this.motivo});

  @override
  String toString() => numero != null ? 'Pregunta $numero: $motivo' : motivo;
}

class ImportResult {
  final Exam? exam;
  final List<Question> validQuestions;
  final List<ImportError> errors;
  final bool isExistingConflict;
  final int? existingExamId;

  ImportResult({
    this.exam,
    required this.validQuestions,
    required this.errors,
    this.isExistingConflict = false,
    this.existingExamId,
  });

  bool get hasValidData => exam != null && validQuestions.isNotEmpty;
  int get totalImported => validQuestions.length;
}

class ExamImporter {
  /// Normaliza el enunciado: minúsculas, sin acentos ni espacios extra
  static String normalizeEnunciado(String text) {
    var s = text.toLowerCase().trim();
    // Reemplazo de caracteres con acentos
    const withAccents = 'áàäâãéèëêíìïîóòöôõúùüûñç';
    const withoutAccents = 'aaaaaeeeeiiiiooooouuuunc';
    for (int i = 0; i < withAccents.length; i++) {
      s = s.replaceAll(withAccents[i], withoutAccents[i]);
    }
    // Colapsar espacios múltiples a un solo espacio
    s = s.replaceAll(RegExp(r'\s+'), ' ');
    return s;
  }

  /// Calcula el hash SHA-256 del enunciado normalizado
  static String computeHashEnunciado(String enunciado) {
    final normalized = normalizeEnunciado(enunciado);
    final bytes = utf8.encode(normalized);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Parsea y valida el contenido JSON de un examen
  static ImportResult parseJson(String jsonString) {
    dynamic decoded;
    try {
      decoded = jsonDecode(jsonString);
    } catch (e) {
      return ImportResult(
        validQuestions: [],
        errors: [ImportError(motivo: 'El archivo no contiene un JSON válido: $e')],
      );
    }

    if (decoded is! Map<String, dynamic>) {
      return ImportResult(
        validQuestions: [],
        errors: [ImportError(motivo: 'El JSON raíz debe ser un objeto')],
      );
    }

    final nombreRaw = decoded['nombre'];
    if (nombreRaw == null || nombreRaw.toString().trim().isEmpty) {
      return ImportResult(
        validQuestions: [],
        errors: [ImportError(motivo: 'Falta el campo obligatorio "nombre" o está vacío')],
      );
    }
    final nombre = nombreRaw.toString().trim();

    final anioRaw = decoded['anio'];
    int? anio;
    if (anioRaw != null) {
      anio = int.tryParse(anioRaw.toString());
    }

    final penalizacionRaw = decoded['penalizacion_error'];
    double penalizacion = 0.3333;
    if (penalizacionRaw != null) {
      final p = double.tryParse(penalizacionRaw.toString());
      if (p != null) penalizacion = p;
    }

    final preguntasRaw = decoded['preguntas'];
    if (preguntasRaw == null || preguntasRaw is! List || preguntasRaw.isEmpty) {
      return ImportResult(
        validQuestions: [],
        errors: [ImportError(motivo: 'Debe contener una lista no vacía de "preguntas"')],
      );
    }

    final exam = Exam(
      nombre: nombre,
      anio: anio,
      penalizacionError: penalizacion,
      importadoEn: DateTime.now(),
    );

    final validQuestions = <Question>[];
    final errors = <ImportError>[];
    final seenNumeros = <int>{};

    for (int i = 0; i < preguntasRaw.length; i++) {
      final item = preguntasRaw[i];
      if (item is! Map<String, dynamic>) {
        errors.add(ImportError(numero: i + 1, motivo: 'La pregunta no es un objeto válido'));
        continue;
      }

      final numeroRaw = item['numero'];
      final numero = numeroRaw is int ? numeroRaw : int.tryParse(numeroRaw?.toString() ?? '');
      if (numero == null) {
        errors.add(ImportError(numero: i + 1, motivo: 'Falta el número de pregunta válido'));
        continue;
      }

      if (seenNumeros.contains(numero)) {
        errors.add(ImportError(numero: numero, motivo: 'Número de pregunta duplicado dentro del examen'));
        continue;
      }

      final enunciado = item['enunciado']?.toString().trim() ?? '';
      if (enunciado.isEmpty) {
        errors.add(ImportError(numero: numero, motivo: 'El enunciado está vacío'));
        continue;
      }

      final opciones = item['opciones'];
      if (opciones is! Map) {
        errors.add(ImportError(numero: numero, motivo: 'Las opciones no tienen el formato esperado (mapa A, B, C, D)'));
        continue;
      }

      final opA = opciones['A']?.toString().trim() ?? '';
      final opB = opciones['B']?.toString().trim() ?? '';
      final opC = opciones['C']?.toString().trim() ?? '';
      final opD = opciones['D']?.toString().trim() ?? '';

      if (opA.isEmpty || opB.isEmpty || opC.isEmpty || opD.isEmpty) {
        errors.add(ImportError(numero: numero, motivo: 'Una o más opciones (A, B, C, D) están vacías'));
        continue;
      }

      final correcta = item['correcta']?.toString().trim().toUpperCase() ?? '';
      if (!const ['A', 'B', 'C', 'D'].contains(correcta)) {
        errors.add(ImportError(numero: numero, motivo: 'La respuesta correcta "$correcta" no es válida (debe ser A, B, C o D)'));
        continue;
      }

      final tema = item['tema']?.toString().trim();
      final bloquearOrden = item['bloquear_orden'] == true || item['bloquear_orden'] == 1;
      final reserva = item['reserva'] == true || item['reserva'] == 1;

      seenNumeros.add(numero);
      validQuestions.add(Question(
        examId: 0, // Se asigna al persistir
        numero: numero,
        enunciado: enunciado,
        opcionA: opA,
        opcionB: opB,
        opcionC: opC,
        opcionD: opD,
        correcta: correcta,
        tema: tema,
        bloquearOrden: bloquearOrden,
        reserva: reserva,
        hashEnunciado: computeHashEnunciado(enunciado),
      ));
    }

    return ImportResult(
      exam: exam,
      validQuestions: validQuestions,
      errors: errors,
    );
  }
}
