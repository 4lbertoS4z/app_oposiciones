import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'data/database.dart';
import 'data/importer/exam_importer.dart';
import 'domain/settings_manager.dart';
import 'presentation/screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppDatabase.initFfi();

  // Cargar configuración de usuario
  await SettingsManager.instance.loadSettings();

  // Cargar exámenes iniciales (2024 y 2025)
  await prepopulateDefaultExams();

  runApp(const OposicionesApp());
}

Future<void> prepopulateDefaultExams() async {
  final db = AppDatabase.instance;
  final jsonFiles = [
    'examen_2022_cocinero.json',
    'examen_2023_cocinero.json',
    'examen_2024_cocinero.json',
    'examen_2025_cocinero.json',
  ];
  for (final filename in jsonFiles) {
    try {
      String? content;
      // 1. Intentar desde asset empaquetado (rootBundle)
      try {
        content = await rootBundle.loadString(filename);
      } catch (_) {}

      // 2. Si no, intentar desde archivo en ruta actual o ruta de la app
      if (content == null || content.isEmpty) {
        final localFile = File(filename);
        if (await localFile.exists()) {
          content = await localFile.readAsString();
        }
      }

      // 3. Si no, intentar desde ruta fija del proyecto
      if (content == null || content.isEmpty) {
        final absFile = File('/Users/albertdev91/Desktop/app oposiciones/$filename');
        if (await absFile.exists()) {
          content = await absFile.readAsString();
        }
      }

      if (content != null && content.isNotEmpty) {
        final result = ExamImporter.parseJson(content);
        if (result.hasValidData) {
          final existing = await db.findExamByNameAndYear(
            result.exam!.nombre,
            result.exam!.anio,
          );
          if (existing == null) {
            final examId = await db.insertExam(result.exam!);
            final questionsWithId = result.validQuestions
                .map((q) => q.copyWith(examId: examId))
                .toList();
            await db.insertQuestions(questionsWithId);
          }
        }
      }
    } catch (e) {
      debugPrint('Error al importar $filename: $e');
    }
  }
}

class OposicionesApp extends StatelessWidget {
  const OposicionesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: SettingsManager.instance,
      builder: (context, _) {
        return MaterialApp(
          title: 'OpoTest - Tests de Oposiciones',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.blue.shade700,
              brightness: Brightness.light,
            ),
            scaffoldBackgroundColor: const Color(0xFFF8F9FA),
            appBarTheme: const AppBarTheme(
              elevation: 0,
              centerTitle: false,
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              titleTextStyle: TextStyle(
                color: Color(0xFF1E293B),
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
              iconTheme: IconThemeData(color: Color(0xFF334155)),
            ),
            cardTheme: CardThemeData(
              color: Colors.white,
              elevation: 1.0,
              shadowColor: Colors.black.withValues(alpha: 0.06),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            dividerTheme: DividerThemeData(
              color: Colors.grey.shade200,
              thickness: 1,
            ),
          ),
          home: const HomeScreen(),
        );
      },
    );
  }
}
