import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/database.dart';
import '../../data/models/attempt.dart';
import '../../data/models/attempt_question.dart';
import '../../domain/scoring.dart';
import '../../domain/test_engine.dart';
import '../../domain/settings_manager.dart';
import '../widgets/finish_confirm_dialog.dart';
import 'results_screen.dart';

class QuestionScreen extends StatefulWidget {
  final int attemptId;
  final int? timerDurationMinutes;

  const QuestionScreen({
    super.key,
    required this.attemptId,
    this.timerDurationMinutes,
  });

  @override
  State<QuestionScreen> createState() => _QuestionScreenState();
}

class _QuestionScreenState extends State<QuestionScreen> {
  Attempt? _attempt;
  List<AttemptQuestion> _questions = [];
  int _currentIndex = 0;
  bool _loading = true;

  Timer? _timer;
  int _secondsRemaining = 0;
  int _secondsElapsed = 0;
  bool _timerExhaustedAlerted = false;

  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _loadAttemptData();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadAttemptData() async {
    setState(() => _loading = true);
    final db = AppDatabase.instance;
    final attempt = await db.getAttemptById(widget.attemptId);
    final questions = await db.getAttemptQuestions(widget.attemptId);

    if (attempt == null || questions.isEmpty) {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    _attempt = attempt;
    _questions = questions;

    // Calcular segundos transcurridos desde que se inició
    final diff = DateTime.now().difference(attempt.iniciadoEn).inSeconds;
    _secondsElapsed = diff > 0 ? diff : 0;

    if (widget.timerDurationMinutes != null) {
      final totalTimerSeconds = widget.timerDurationMinutes! * 60;
      _secondsRemaining = totalTimerSeconds - _secondsElapsed;
      if (_secondsRemaining < 0) _secondsRemaining = 0;
    }

    _startTimer();

    // Ir a la primera pregunta no contestada si la hay
    final firstUnanswered = _questions.indexWhere((q) => q.respuesta == null);
    if (firstUnanswered != -1) {
      _currentIndex = firstUnanswered;
    }

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _secondsElapsed++;
        if (widget.timerDurationMinutes != null) {
          if (_secondsRemaining > 0) {
            _secondsRemaining--;
            if (_secondsRemaining == 0 && !_timerExhaustedAlerted) {
              _timerExhaustedAlerted = true;
              _showTimeExhaustedAlert();
            }
          }
        }
      });
    });
  }

  void _showTimeExhaustedAlert() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.alarm_on, color: Colors.red),
            SizedBox(width: 8),
            Text('¡Tiempo agotado!'),
          ],
        ),
        content: const Text(
          'Se ha cumplido el límite de tiempo del temporizador. Puedes finalizar el test o continuar revisando tus respuestas si lo deseas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Continuar'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _onFinishPressed();
            },
            child: const Text('Finalizar ahora'),
          ),
        ],
      ),
    );
  }

  Future<void> _selectAnswer(String letter) async {
    final currentAq = _questions[_currentIndex];
    // Si ya tenía seleccionada esa letra, la desmarcamos (borrar respuesta)
    final bool isDeselect = currentAq.respuesta == letter;
    final String? newAnswer = isDeselect ? null : letter;

    setState(() {
      _questions[_currentIndex] = currentAq.copyWith(
        respuesta: newAnswer,
        clearRespuesta: isDeselect,
      );
    });

    // Guardado inmediato en SQLite (RF-07)
    await AppDatabase.instance.updateAttemptQuestionAnswer(
      attemptId: currentAq.attemptId,
      posicion: currentAq.posicion,
      respuesta: newAnswer,
      clearRespuesta: isDeselect,
    );
  }

  Future<void> _toggleMark() async {
    final currentAq = _questions[_currentIndex];
    final newMark = !currentAq.marcada;

    setState(() {
      _questions[_currentIndex] = currentAq.copyWith(marcada: newMark);
    });

    // Guardado inmediato en SQLite (RF-07)
    await AppDatabase.instance.toggleAttemptQuestionMark(
      attemptId: currentAq.attemptId,
      posicion: currentAq.posicion,
      marcada: newMark,
    );
  }

  void _goToPrevious() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
    }
  }

  void _goToNext() {
    if (_currentIndex < _questions.length - 1) {
      setState(() => _currentIndex++);
    } else {
      _onFinishPressed();
    }
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.keyA || key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
      _selectAnswer('A');
    } else if (key == LogicalKeyboardKey.keyB || key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) {
      _selectAnswer('B');
    } else if (key == LogicalKeyboardKey.keyC || key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) {
      _selectAnswer('C');
    } else if (key == LogicalKeyboardKey.keyD || key == LogicalKeyboardKey.digit4 || key == LogicalKeyboardKey.numpad4) {
      _selectAnswer('D');
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      _goToPrevious();
    } else if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      _goToNext();
    } else if (key == LogicalKeyboardKey.keyM) {
      _toggleMark();
    }
  }

  Future<void> _onFinishPressed() async {
    final total = _questions.length;
    final contestadas = _questions.where((q) => q.respuesta != null).length;
    final enBlanco = total - contestadas;
    final marcadas = _questions.where((q) => q.marcada).length;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => FinishConfirmDialog(
        total: total,
        contestadas: contestadas,
        enBlanco: enBlanco,
        marcadas: marcadas,
      ),
    );

    if (confirmed == true) {
      await _finalizeAndGrade();
    }
  }

  Future<void> _finalizeAndGrade() async {
    setState(() => _loading = true);

    int aciertos = 0;
    int errores = 0;
    int blancos = 0;

    final gradedQuestions = <AttemptQuestion>[];

    for (final aq in _questions) {
      if (aq.respuesta == null) {
        blancos++;
        gradedQuestions.add(aq.copyWith(esCorrecta: null));
      } else {
        final isCorrect = TestEngine.checkAnswer(
          respuestaElegida: aq.respuesta,
          ordenOpciones: aq.ordenOpciones,
          originalCorrecta: aq.question!.correcta,
        );
        if (isCorrect) {
          aciertos++;
        } else {
          errores++;
        }
        gradedQuestions.add(aq.copyWith(esCorrecta: isCorrect));
      }
    }

    final nota = Scoring.calculateGrade(
      total: _questions.length,
      aciertos: aciertos,
      errores: errores,
      penalizacion: _attempt!.penalizacionError,
    );

    await AppDatabase.instance.finalizeAttemptTransaction(
      attemptId: _attempt!.id!,
      gradedQuestions: gradedQuestions,
      aciertos: aciertos,
      errores: errores,
      blancos: blancos,
      nota: nota,
      duracionSeg: _secondsElapsed,
    );

    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResultsScreen(attemptId: _attempt!.id!),
      ),
    );
  }

  void _openQuestionMap() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.85,
          expand: false,
          builder: (_, scrollController) {
            return Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Mapa de preguntas',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Leyenda
                  Row(
                    children: [
                      _buildLegendItem(Colors.blue.shade100, Colors.blue.shade800, 'Contestada'),
                      const SizedBox(width: 12),
                      _buildLegendItem(Colors.grey.shade200, Colors.grey.shade700, 'En blanco'),
                      const SizedBox(width: 12),
                      _buildLegendItem(Colors.amber.shade200, Colors.amber.shade900, 'Marcada'),
                    ],
                  ),
                  const Divider(height: 24),
                  Expanded(
                    child: GridView.builder(
                      controller: scrollController,
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 55,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                      ),
                      itemCount: _questions.length,
                      itemBuilder: (c, idx) {
                        final q = _questions[idx];
                        final isCurrent = idx == _currentIndex;
                        final isAnswered = q.respuesta != null;
                        final isMarked = q.marcada;

                        Color bg = Colors.grey.shade100;
                        Color textC = Colors.grey.shade800;

                        if (isMarked) {
                          bg = Colors.amber.shade200;
                          textC = Colors.amber.shade900;
                        } else if (isAnswered) {
                          bg = Colors.blue.shade100;
                          textC = Colors.blue.shade900;
                        }

                        return InkWell(
                          onTap: () {
                            Navigator.of(ctx).pop();
                            setState(() => _currentIndex = idx);
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isCurrent ? Colors.blue.shade800 : Colors.transparent,
                                width: isCurrent ? 2.5 : 1.0,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Text(
                                  '${idx + 1}',
                                  style: TextStyle(
                                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                                    color: textC,
                                    fontSize: 14,
                                  ),
                                ),
                                if (isMarked)
                                  const Positioned(
                                    top: 2,
                                    right: 2,
                                    child: Icon(Icons.flag, size: 10, color: Colors.red),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildLegendItem(Color bg, Color textC, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  String _formatTimer() {
    if (widget.timerDurationMinutes != null) {
      final m = _secondsRemaining ~/ 60;
      final s = _secondsRemaining % 60;
      return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    } else {
      final m = _secondsElapsed ~/ 60;
      final s = _secondsElapsed % 60;
      return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final currentAq = _questions[_currentIndex];
    final q = currentAq.question!;
    final total = _questions.length;
    final isPractice = _attempt?.modo == 'practica';
    final fontDelta = SettingsManager.instance.fontSizeDelta;

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Pregunta ${_currentIndex + 1} de $total'),
          actions: [
            // Reloj
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              margin: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: (widget.timerDurationMinutes != null && _secondsRemaining < 300)
                    ? Colors.red.shade100
                    : Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 18,
                    color: (widget.timerDurationMinutes != null && _secondsRemaining < 300)
                        ? Colors.red.shade900
                        : Colors.blue.shade800,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _formatTimer(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: (widget.timerDurationMinutes != null && _secondsRemaining < 300)
                          ? Colors.red.shade900
                          : Colors.blue.shade800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Mapa de preguntas
            IconButton(
              icon: const Icon(Icons.grid_view_rounded),
              tooltip: 'Ver mapa de preguntas',
              onPressed: _openQuestionMap,
            ),
            // Tamaño de letra
            IconButton(
              icon: const Icon(Icons.text_fields_rounded),
              tooltip: 'Ajustar tamaño de letra',
              onPressed: () {
                final current = SettingsManager.instance.fontSizeDelta;
                final next = current >= 4.0 ? -2.0 : current + 2.0;
                SettingsManager.instance.setFontSizeDelta(next);
                setState(() {});
              },
            ),
            const SizedBox(width: 8),
            // Finalizar
            FilledButton.tonal(
              onPressed: _onFinishPressed,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.blue.shade700,
                foregroundColor: Colors.white,
              ),
              child: const Text('Finalizar'),
            ),
            const SizedBox(width: 16),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: LinearProgressIndicator(
              value: (_currentIndex + 1) / total,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.blue.shade700),
            ),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Enunciado
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (q.tema != null && q.tema!.isNotEmpty) ...[
                                Chip(
                                  label: Text(
                                    q.tema!,
                                    style: TextStyle(fontSize: 12 + fontDelta),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: Colors.grey.shade100,
                                ),
                                const SizedBox(width: 8),
                              ],
                              if (q.reserva)
                                Chip(
                                  avatar: const Icon(Icons.bookmark_border, size: 16, color: Colors.indigo),
                                  label: Text(
                                    'Pregunta de reserva',
                                    style: TextStyle(fontSize: 12 + fontDelta, color: Colors.indigo.shade900),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: Colors.indigo.shade50,
                                ),
                              const Spacer(),
                              // Botón marcar para revisar
                              TextButton.icon(
                                icon: Icon(
                                  currentAq.marcada ? Icons.flag : Icons.flag_outlined,
                                  color: currentAq.marcada ? Colors.amber.shade900 : Colors.grey,
                                ),
                                label: Text(
                                  currentAq.marcada ? 'Marcada para revisar' : 'Marcar para revisar (M)',
                                  style: TextStyle(
                                    color: currentAq.marcada ? Colors.amber.shade900 : Colors.grey.shade700,
                                  ),
                                ),
                                onPressed: _toggleMark,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SelectableText(
                            '${_currentIndex + 1}. ${q.enunciado}',
                            style: TextStyle(
                              fontSize: 17 + fontDelta,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 20),
                          // 4 Opciones
                          ...const ['A', 'B', 'C', 'D'].map((letraMostrada) {
                            final textoOpcion = currentAq.getTextoOpcionMostrada(letraMostrada);
                            final isSelected = currentAq.respuesta == letraMostrada;

                            Color cardBg = Colors.white;
                            Color borderC = Colors.grey.shade300;
                            Color letterBg = Colors.grey.shade100;
                            Color letterTextC = Colors.black87;

                            if (isSelected) {
                              cardBg = Colors.blue.shade50;
                              borderC = Colors.blue.shade600;
                              letterBg = Colors.blue.shade600;
                              letterTextC = Colors.white;
                            }

                            // Feedback en modo práctica
                            if (isPractice && currentAq.respuesta != null) {
                              final esLaCorrecta = currentAq.letraMostradaCorrecta == letraMostrada;
                              if (esLaCorrecta) {
                                cardBg = Colors.green.shade50;
                                borderC = Colors.green.shade700;
                                letterBg = Colors.green.shade700;
                                letterTextC = Colors.white;
                              } else if (isSelected) {
                                cardBg = Colors.red.shade50;
                                borderC = Colors.red.shade700;
                                letterBg = Colors.red.shade700;
                                letterTextC = Colors.white;
                              }
                            }

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12.0),
                              child: InkWell(
                                onTap: () => _selectAnswer(letraMostrada),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.all(14.0),
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: borderC, width: isSelected ? 2 : 1),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 32,
                                        height: 32,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: letterBg,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          letraMostrada,
                                          style: TextStyle(
                                            color: letterTextC,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15 + fontDelta,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.only(top: 4.0),
                                          child: Text(
                                            textoOpcion,
                                            style: TextStyle(
                                              fontSize: 15 + fontDelta,
                                              height: 1.35,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),

                  // Barra inferior de navegación
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('Anterior (←)'),
                        onPressed: _currentIndex > 0 ? _goToPrevious : null,
                      ),
                      if (currentAq.respuesta != null)
                        TextButton(
                          onPressed: () => _selectAnswer(currentAq.respuesta!),
                          child: const Text('Borrar respuesta'),
                        ),
                      FilledButton.icon(
                        icon: Icon(_currentIndex == total - 1 ? Icons.check : Icons.arrow_forward),
                        label: Text(_currentIndex == total - 1 ? 'Finalizar' : 'Siguiente (→ / Intro)'),
                        onPressed: _goToNext,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
