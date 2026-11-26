import 'package:flutter/material.dart';
import '../../data/database.dart';
import '../../data/models/attempt.dart';
import '../../data/models/attempt_question.dart';
import '../../domain/settings_manager.dart';

class ReviewScreen extends StatefulWidget {
  final int attemptId;

  const ReviewScreen({super.key, required this.attemptId});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  Attempt? _attempt;
  List<AttemptQuestion> _allQuestions = [];
  String _activeFilter = 'todas'; // 'todas' | 'falladas' | 'blanco' | 'marcadas'
  int _currentIndex = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final db = AppDatabase.instance;
    final attempt = await db.getAttemptById(widget.attemptId);
    final questions = await db.getAttemptQuestions(widget.attemptId);

    if (mounted) {
      setState(() {
        _attempt = attempt;
        _allQuestions = questions;
        _loading = false;
      });
    }
  }

  List<AttemptQuestion> get _filteredQuestions {
    switch (_activeFilter) {
      case 'falladas':
        return _allQuestions.where((q) => q.respuesta != null && q.esCorrecta == false).toList();
      case 'blanco':
        return _allQuestions.where((q) => q.respuesta == null).toList();
      case 'marcadas':
        return _allQuestions.where((q) => q.marcada).toList();
      case 'todas':
      default:
        return _allQuestions;
    }
  }

  void _openQuestionMap() {
    final list = _filteredQuestions;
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
                        'Mapa de revisión',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      _buildLegend(Colors.green.shade100, Colors.green.shade800, 'Acierto'),
                      _buildLegend(Colors.red.shade100, Colors.red.shade800, 'Fallo'),
                      _buildLegend(Colors.grey.shade200, Colors.grey.shade700, 'En blanco'),
                      _buildLegend(Colors.amber.shade200, Colors.amber.shade900, 'Marcada'),
                    ],
                  ),
                  const Divider(height: 20),
                  Expanded(
                    child: GridView.builder(
                      controller: scrollController,
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 55,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                      ),
                      itemCount: list.length,
                      itemBuilder: (c, idx) {
                        final aq = list[idx];
                        final isCurrent = idx == _currentIndex;

                        Color bg = Colors.grey.shade200;
                        Color textC = Colors.grey.shade800;

                        if (aq.respuesta == null) {
                          bg = Colors.grey.shade200;
                          textC = Colors.grey.shade700;
                        } else if (aq.esCorrecta == true) {
                          bg = Colors.green.shade100;
                          textC = Colors.green.shade900;
                        } else {
                          bg = Colors.red.shade100;
                          textC = Colors.red.shade900;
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
                                  '${aq.posicion}',
                                  style: TextStyle(
                                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                                    color: textC,
                                    fontSize: 14,
                                  ),
                                ),
                                if (aq.marcada)
                                  const Positioned(
                                    top: 2,
                                    right: 2,
                                    child: Icon(Icons.flag, size: 10, color: Colors.amber),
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

  Widget _buildLegend(Color bg, Color textC, String label) {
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

  @override
  Widget build(BuildContext context) {
    if (_loading || _attempt == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final filtered = _filteredQuestions;
    final fontDelta = SettingsManager.instance.fontSizeDelta;

    if (filtered.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Revisión del Test')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.filter_list_off, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              Text(
                'No hay preguntas en el filtro: $_activeFilter',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => setState(() {
                  _activeFilter = 'todas';
                  _currentIndex = 0;
                }),
                child: const Text('Ver todas las preguntas'),
              ),
            ],
          ),
        ),
      );
    }

    if (_currentIndex >= filtered.length) {
      _currentIndex = 0;
    }

    final currentAq = filtered[_currentIndex];
    final q = currentAq.question!;
    final letraCorrectaMostrada = currentAq.letraMostradaCorrecta;
    final letraElegida = currentAq.respuesta;

    return Scaffold(
      appBar: AppBar(
        title: Text('Pregunta ${currentAq.posicion} de ${_allQuestions.length}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.grid_view_rounded),
            tooltip: 'Mapa de revisión',
            onPressed: _openQuestionMap,
          ),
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
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                _buildFilterChip('todas', 'Todas (${_allQuestions.length})'),
                const SizedBox(width: 8),
                _buildFilterChip(
                  'falladas',
                  'Falladas (${_allQuestions.where((q) => q.respuesta != null && q.esCorrecta == false).length})',
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  'blanco',
                  'En blanco (${_allQuestions.where((q) => q.respuesta == null).length})',
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  'marcadas',
                  'Marcadas (${_allQuestions.where((q) => q.marcada).length})',
                ),
              ],
            ),
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Estado de acierto / fallo
                        Row(
                          children: [
                            if (currentAq.respuesta == null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade200,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.help_outline, size: 16, color: Colors.black54),
                                    SizedBox(width: 6),
                                    Text('Dejada en blanco (0 pts)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  ],
                                ),
                              )
                            else if (currentAq.esCorrecta == true)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade100,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.check_circle, size: 16, color: Colors.green.shade800),
                                    const SizedBox(width: 6),
                                    Text('Acertada (+1 pto)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade900, fontSize: 13)),
                                  ],
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade100,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.cancel, size: 16, color: Colors.red.shade800),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Fallada (-${_attempt!.penalizacionError.toStringAsFixed(4)} pts)',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red.shade900, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            const Spacer(),
                            if (q.reserva) ...[
                              Chip(
                                avatar: const Icon(Icons.bookmark_border, size: 16, color: Colors.indigo),
                                label: const Text('Pregunta de reserva'),
                                visualDensity: VisualDensity.compact,
                                backgroundColor: Colors.indigo.shade50,
                              ),
                              const SizedBox(width: 8),
                            ],
                            if (currentAq.marcada)
                              Chip(
                                avatar: const Icon(Icons.flag, size: 16, color: Colors.amber),
                                label: const Text('Marcada para revisar'),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Enunciado
                        SelectableText(
                          '${currentAq.posicion}. ${q.enunciado}',
                          style: TextStyle(
                            fontSize: 17 + fontDelta,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 20),
                        // Opciones en el orden exacto del intento
                        ...const ['A', 'B', 'C', 'D'].map((letraMostrada) {
                          final textoOpcion = currentAq.getTextoOpcionMostrada(letraMostrada);
                          final esLaCorrectaOficial = letraMostrada == letraCorrectaMostrada;
                          final fueLaElegida = letraMostrada == letraElegida;

                          Color cardBg = Colors.white;
                          Color borderC = Colors.grey.shade300;
                          Color badgeColor = Colors.grey.shade200;
                          Color badgeText = Colors.black87;
                          Widget? statusBadge;

                          if (esLaCorrectaOficial) {
                            cardBg = Colors.green.shade50;
                            borderC = Colors.green.shade600;
                            badgeColor = Colors.green.shade700;
                            badgeText = Colors.white;
                            statusBadge = Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.green.shade700,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'Respuesta correcta oficial',
                                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            );
                          } else if (fueLaElegida) {
                            cardBg = Colors.red.shade50;
                            borderC = Colors.red.shade600;
                            badgeColor = Colors.red.shade700;
                            badgeText = Colors.white;
                            statusBadge = Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.red.shade700,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'Tu respuesta (Errónea)',
                                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            );
                          }

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12.0),
                            child: Container(
                              padding: const EdgeInsets.all(14.0),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: borderC, width: (esLaCorrectaOficial || fueLaElegida) ? 2 : 1),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 32,
                                        height: 32,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: badgeColor,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          letraMostrada,
                                          style: TextStyle(
                                            color: badgeText,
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
                                  if (statusBadge != null) ...[
                                    const SizedBox(height: 8),
                                    Padding(
                                      padding: const EdgeInsets.only(left: 46.0),
                                      child: statusBadge,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Anterior'),
                      onPressed: _currentIndex > 0
                          ? () => setState(() => _currentIndex--)
                          : null,
                    ),
                    Text(
                      '${_currentIndex + 1} de ${filtered.length} filtradas',
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    FilledButton.icon(
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Siguiente'),
                      onPressed: _currentIndex < filtered.length - 1
                          ? () => setState(() => _currentIndex++)
                          : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String filterKey, String label) {
    final isSelected = _activeFilter == filterKey;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (val) {
        if (val) {
          setState(() {
            _activeFilter = filterKey;
            _currentIndex = 0;
          });
        }
      },
    );
  }
}
