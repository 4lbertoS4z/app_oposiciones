import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../../data/database.dart';
import '../../data/models/exam.dart';
import '../../data/importer/exam_importer.dart';
import '../../main.dart' show prepopulateDefaultExams;

class ExamsScreen extends StatefulWidget {
  const ExamsScreen({super.key});

  @override
  State<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamsScreenState extends State<ExamsScreen> {
  List<Exam> _exams = [];
  Map<int, int> _questionsCount = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadExams();
  }

  Future<void> _loadExams() async {
    setState(() => _loading = true);
    final db = AppDatabase.instance;
    var exams = await db.getAllExams();
    if (exams.isEmpty) {
      await prepopulateDefaultExams();
      exams = await db.getAllExams();
    }
    final counts = <int, int>{};
    for (final e in exams) {
      if (e.id != null) {
        counts[e.id!] = await db.countQuestionsForExam(e.id!);
      }
    }

    if (mounted) {
      setState(() {
        _exams = exams;
        _questionsCount = counts;
        _loading = false;
      });
    }
  }

  Future<void> _importExamJson() async {
    try {
      final pickedFiles = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        dialogTitle: 'Selecciona el archivo JSON del examen',
      );

      if (pickedFiles.isEmpty) return;

      final path = pickedFiles.first.path;
      if (path == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudo leer la ruta del archivo')),
          );
        }
        return;
      }

      final file = File(path);
      final content = await file.readAsString();
      final importResult = ExamImporter.parseJson(content);

      if (!mounted) return;

      if (!importResult.hasValidData) {
        _showSummaryDialog(
          title: 'Error en la importación',
          importedCount: 0,
          errors: importResult.errors,
          success: false,
        );
        return;
      }

      final db = AppDatabase.instance;
      final existingExam = await db.findExamByNameAndYear(
        importResult.exam!.nombre,
        importResult.exam!.anio,
      );

      bool shouldProceed = true;
      int? examIdToReplace;

      if (existingExam != null) {
        if (!mounted) return;
        final action = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('Examen ya existente'),
            content: Text(
              'Ya existe un examen con el nombre "${existingExam.nombre}"'
              '${existingExam.anio != null ? ' (${existingExam.anio})' : ''}.\n\n'
              '¿Deseas reemplazarlo con los datos del nuevo archivo o cancelar/omitir?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop('omitir'),
                child: const Text('Omitir'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop('reemplazar'),
                style: FilledButton.styleFrom(backgroundColor: Colors.orange.shade800),
                child: const Text('Reemplazar'),
              ),
            ],
          ),
        );

        if (action == 'reemplazar') {
          examIdToReplace = existingExam.id;
        } else {
          shouldProceed = false;
        }
      }

      if (!shouldProceed) return;

      // Si es reemplazo, borrar el anterior
      if (examIdToReplace != null) {
        await db.deleteExam(examIdToReplace);
      }

      // Insertar nuevo examen
      final newExamId = await db.insertExam(importResult.exam!);
      final questionsWithExamId = importResult.validQuestions
          .map((q) => q.copyWith(examId: newExamId))
          .toList();

      await db.insertQuestions(questionsWithExamId);

      await _loadExams();

      if (mounted) {
        _showSummaryDialog(
          title: 'Resumen de Importación',
          importedCount: importResult.validQuestions.length,
          errors: importResult.errors,
          success: true,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al importar archivo: $e')),
        );
      }
    }
  }

  void _showSummaryDialog({
    required String title,
    required int importedCount,
    required List<ImportError> errors,
    required bool success,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              success ? Icons.check_circle : Icons.error,
              color: success ? Colors.green : Colors.red,
            ),
            const SizedBox(width: 8),
            Text(title),
          ],
        ),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Preguntas importadas con éxito: $importedCount',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 12),
              if (errors.isNotEmpty) ...[
                Text(
                  'Preguntas con incidencias o errores (${errors.length}):',
                  style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 200),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: errors.length,
                    itemBuilder: (c, idx) {
                      final err = errors[idx];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2.0),
                        child: Text('• $err', style: const TextStyle(fontSize: 13)),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteExam(Exam exam) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar examen?'),
        content: Text(
          'Se eliminará el examen "${exam.nombre}" y todas sus preguntas asociadas. Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirm == true && exam.id != null) {
      await AppDatabase.instance.deleteExam(exam.id!);
      _loadExams();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis Exámenes'),
        actions: [
          OutlinedButton.icon(
            icon: const Icon(Icons.download_for_offline_outlined),
            label: const Text('Cargar exámenes oficiales (2022-2025)'),
            onPressed: () async {
              setState(() => _loading = true);
              await prepopulateDefaultExams();
              await _loadExams();
            },
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            icon: const Icon(Icons.file_upload_outlined),
            label: const Text('Importar JSON'),
            onPressed: _importExamJson,
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _exams.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.folder_off_outlined, size: 72, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      const Text(
                        'No hay exámenes importados todavía',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Importa exámenes en formato JSON para comenzar a practicar.',
                        style: TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        icon: const Icon(Icons.file_upload_outlined),
                        label: const Text('Importar examen JSON ahora'),
                        onPressed: _importExamJson,
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(24.0),
                  itemCount: _exams.length,
                  separatorBuilder: (_, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final exam = _exams[index];
                    final count = _questionsCount[exam.id] ?? 0;
                    return Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        leading: CircleAvatar(
                          backgroundColor: Colors.blue.shade50,
                          child: Icon(Icons.description_outlined, color: Colors.blue.shade800),
                        ),
                        title: Text(
                          exam.nombre,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Row(
                            children: [
                              if (exam.anio != null) ...[
                                Chip(
                                  label: Text('Año ${exam.anio}'),
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                ),
                                const SizedBox(width: 8),
                              ],
                              Text('$count preguntas'),
                              const SizedBox(width: 12),
                              Text(
                                'Penalización: ${exam.penalizacionError.toStringAsFixed(4)}',
                                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          tooltip: 'Borrar examen',
                          onPressed: () => _deleteExam(exam),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
