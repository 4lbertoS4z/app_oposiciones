import 'package:flutter/material.dart';
import '../../data/database.dart';
import '../../data/models/exam.dart';
import '../../data/models/question.dart';
import '../../domain/test_engine.dart';
import '../../domain/settings_manager.dart';
import 'question_screen.dart';

class ConfigTestScreen extends StatefulWidget {
  final bool isFailedQuestionsOnly;

  const ConfigTestScreen({
    super.key,
    this.isFailedQuestionsOnly = false,
  });

  @override
  State<ConfigTestScreen> createState() => _ConfigTestScreenState();
}

class _ConfigTestScreenState extends State<ConfigTestScreen> {
  List<Exam> _allExams = [];
  final Set<int> _selectedExamIds = {};
  bool _excludeReserva = true;
  String _modo = 'examen'; // 'examen' | 'practica'
  int _numQuestions = 100;
  bool _enableTimer = true;
  int _timerMinutes = 90;

  int _availableQuestionsCount = 0;
  List<Question> _loadedQuestions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    setState(() => _loading = true);
    final db = AppDatabase.instance;

    if (widget.isFailedQuestionsOnly) {
      _modo = 'falladas';
      _loadedQuestions = await db.getFailedOrBlankQuestions();
      _availableQuestionsCount = _loadedQuestions.length;
      if (_loadedQuestions.isNotEmpty) {
        _numQuestions = _availableQuestionsCount.clamp(1, 100);
      }
    } else {
      _allExams = await db.getAllExams();
      // Por defecto seleccionar solo el examen más reciente para enfocar el estudio
      if (_allExams.isNotEmpty && _allExams.first.id != null) {
        _selectedExamIds.add(_allExams.first.id!);
      }
      await _calculateAvailableQuestions();
    }

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _calculateAvailableQuestions() async {
    if (widget.isFailedQuestionsOnly) return;
    final db = AppDatabase.instance;
    final questions = await db.getQuestionsByExamIds(
      _selectedExamIds.toList(),
      excludeReserva: _excludeReserva,
    );
    // Deduplicar por hash_enunciado para mostrar el número exacto único
    final uniqueHashes = <String>{};
    final uniqueList = <Question>[];
    for (final q in questions) {
      if (uniqueHashes.add(q.hashEnunciado)) {
        uniqueList.add(q);
      }
    }

    _loadedQuestions = uniqueList;
    _availableQuestionsCount = uniqueList.length;

    // Por defecto seleccionar todas las preguntas disponibles del examen
    _numQuestions = _availableQuestionsCount;
    setState(() {});
  }

  Future<void> _startTest() async {
    if (_loadedQuestions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay preguntas disponibles con la configuración actual.')),
      );
      return;
    }

    // Penalización configurada
    double penalizacion = SettingsManager.instance.defaultPenalizacion;
    if (_selectedExamIds.length == 1 && _allExams.isNotEmpty) {
      final selected = _allExams.firstWhere((e) => e.id == _selectedExamIds.first, orElse: () => _allExams.first);
      penalizacion = selected.penalizacionError;
    }

    final count = _numQuestions.clamp(1, _loadedQuestions.length);

    final generated = TestEngine.generateTest(
      availableQuestions: _loadedQuestions,
      requestedCount: count,
      modo: _modo,
      penalizacionError: penalizacion,
    );

    // Persistir en SQLite de inmediato (RF-07, 6.3)
    final db = AppDatabase.instance;
    final attemptId = await db.insertAttempt(generated.attempt);

    final questionsWithAttemptId = generated.attemptQuestions
        .map((aq) => aq.copyWith(attemptId: attemptId))
        .toList();

    await db.insertAttemptQuestions(questionsWithAttemptId);

    if (!mounted) return;

    if (generated.fewerThanRequested) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Solo había ${_loadedQuestions.length} preguntas disponibles. Se incluirán todas.'),
        ),
      );
    }

    // Navegar a la pantalla de test
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => QuestionScreen(
          attemptId: attemptId,
          timerDurationMinutes: _enableTimer ? _timerMinutes : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isFailedQuestionsOnly ? 'Repasar Preguntas Falladas' : 'Configurar Test'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.isFailedQuestionsOnly) ...[
                        _buildFailedQuestionsBanner(),
                        const SizedBox(height: 20),
                      ] else ...[
                        _buildExamsSelectorCard(),
                        const SizedBox(height: 20),
                      ],
                      _buildTestOptionsCard(),
                      const SizedBox(height: 24),
                      _buildStartButton(),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildFailedQuestionsBanner() {
    return Card(
      color: Colors.orange.shade50,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Icon(Icons.replay_circle_filled, color: Colors.orange.shade800, size: 36),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Preguntas falladas o en blanco',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.orange.shade900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _availableQuestionsCount > 0
                        ? 'Se han encontrado $_availableQuestionsCount preguntas cuya última respuesta fue errónea o quedó en blanco.'
                        : 'No tienes preguntas pendientes de corregir. ¡Buen trabajo!',
                    style: TextStyle(color: Colors.brown.shade800),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExamsSelectorCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Exámenes de origen',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_selectedExamIds.length == _allExams.length) {
                        _selectedExamIds.clear();
                      } else {
                        _selectedExamIds.addAll(_allExams.where((e) => e.id != null).map((e) => e.id!));
                      }
                      _calculateAvailableQuestions();
                    });
                  },
                  child: Text(
                    _selectedExamIds.length == _allExams.length
                        ? 'Deseleccionar todos'
                        : 'Seleccionar todos',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ..._allExams.map((exam) {
              final isChecked = _selectedExamIds.contains(exam.id);
              return CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(exam.nombre),
                subtitle: exam.anio != null ? Text('Año ${exam.anio}') : null,
                value: isChecked,
                onChanged: (val) {
                  setState(() {
                    if (val == true && exam.id != null) {
                      _selectedExamIds.add(exam.id!);
                    } else if (exam.id != null) {
                      _selectedExamIds.remove(exam.id!);
                    }
                    _calculateAvailableQuestions();
                  });
                },
              );
            }),
            const Divider(height: 24),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Excluir preguntas de reserva'),
              subtitle: const Text('Las preguntas adicionales de reserva no se incluirán en el test'),
              value: _excludeReserva,
              onChanged: (val) {
                setState(() {
                  _excludeReserva = val ?? true;
                  _calculateAvailableQuestions();
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTestOptionsCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Parámetros del test',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            // Número de preguntas
            Row(
              children: [
                const Expanded(
                  child: Text('Número de preguntas:'),
                ),
                DropdownButton<int>(
                  value: _numQuestions,
                  items: () {
                    final options = <int>{
                      if (_availableQuestionsCount > 0) _availableQuestionsCount,
                      10, 20, 25, 50, 75, 100,
                    }.where((n) => n > 0 && n <= _availableQuestionsCount).toList()..sort();

                    return options.map((n) {
                      final isAll = n == _availableQuestionsCount;
                      return DropdownMenuItem(
                        value: n,
                        child: Text(isAll ? 'Todas ($n preguntas)' : '$n preguntas'),
                      );
                    }).toList();
                  }(),
                  onChanged: (val) {
                    if (val != null) setState(() => _numQuestions = val);
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 18, color: Colors.blue.shade700),
                  const SizedBox(width: 8),
                  Text(
                    'Disponibles en banco seleccionado: $_availableQuestionsCount preguntas únicas.',
                    style: TextStyle(color: Colors.blue.shade900, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Modo de test
            if (!widget.isFailedQuestionsOnly) ...[
              const Text('Modo de realización:'),
              const SizedBox(height: 8),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                title: const Text('Modo Examen (Recomendado)'),
                subtitle: const Text('Sin feedback durante la prueba. La nota y corrección se ven al finalizar.'),
                value: 'examen',
                groupValue: _modo,
                onChanged: (val) => setState(() => _modo = val!),
              ),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                title: const Text('Modo Práctica'),
                subtitle: const Text('Muestra inmediatamente si la respuesta es correcta o errónea tras pulsar.'),
                value: 'practica',
                groupValue: _modo,
                onChanged: (val) => setState(() => _modo = val!),
              ),
              const Divider(height: 24),
            ],

            // Temporizador
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Temporizador con cuenta atrás'),
              subtitle: Text(
                _enableTimer
                    ? 'Límite de $_timerMinutes minutos con aviso visual'
                    : 'Sin límite de tiempo',
              ),
              value: _enableTimer,
              onChanged: (val) => setState(() => _enableTimer = val),
            ),
            if (_enableTimer) ...[
              Slider(
                value: _timerMinutes.toDouble(),
                min: 10,
                max: 180,
                divisions: 34, // Saltos de 5 min
                label: '$_timerMinutes minutos',
                onChanged: (val) => setState(() => _timerMinutes = val.toInt()),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStartButton() {
    final canStart = _availableQuestionsCount > 0;
    return SizedBox(
      height: 52,
      child: FilledButton.icon(
        icon: const Icon(Icons.play_arrow, size: 24),
        label: Text(
          'Empezar Test (${_numQuestions.clamp(1, _availableQuestionsCount > 0 ? _availableQuestionsCount : 1)} preguntas)',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: Colors.blue.shade700,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: canStart ? _startTest : null,
      ),
    );
  }
}
