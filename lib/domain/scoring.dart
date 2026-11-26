import 'dart:math';

class Scoring {
  /// Calcula los puntos brutos: aciertos - (errores * penalización)
  static double calculatePoints({
    required int aciertos,
    required int errores,
    required double penalizacion,
  }) {
    return aciertos - (errores * penalizacion);
  }

  /// Calcula la nota sobre 10 redondeada a 2 decimales: max(0, puntos) / total * 10
  static double calculateGrade({
    required int total,
    required int aciertos,
    required int errores,
    required double penalizacion,
  }) {
    if (total <= 0) return 0.0;
    final puntos = calculatePoints(
      aciertos: aciertos,
      errores: errores,
      penalizacion: penalizacion,
    );
    final rawGrade = (max(0.0, puntos) / total) * 10.0;
    // Redondeo exacto a 2 decimales
    return double.parse(rawGrade.toStringAsFixed(2));
  }
}
