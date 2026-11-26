import 'package:flutter/material.dart';
import '../../data/database.dart';
import '../../data/models/attempt.dart';
import 'review_screen.dart';
import 'config_test_screen.dart';
import 'home_screen.dart';

class ResultsScreen extends StatefulWidget {
  final int attemptId;

  const ResultsScreen({super.key, required this.attemptId});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  Attempt? _attempt;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAttempt();
  }

  Future<void> _loadAttempt() async {
    setState(() => _loading = true);
    final attempt = await AppDatabase.instance.getAttemptById(widget.attemptId);
    if (mounted) {
      setState(() {
        _attempt = attempt;
        _loading = false;
      });
    }
  }

  String _formatDuration(int? totalSeconds) {
    if (totalSeconds == null || totalSeconds <= 0) return '0 s';
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    if (m == 0) return '$s s';
    return '$m min $s s';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _attempt == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final a = _attempt!;
    final nota = a.nota ?? 0.0;
    final esAprobado = nota >= 5.0;
    final puntosBrutos = a.puntosBrutos;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
        );
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Resultado del Test'),
          leading: IconButton(
            icon: const Icon(Icons.home),
            tooltip: 'Inicio',
            onPressed: () {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const HomeScreen()),
                (route) => false,
              );
            },
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: Column(
                children: [
                  // Tarjeta de Calificación
                  Card(
                    elevation: 3,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32.0, horizontal: 24.0),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: esAprobado ? Colors.green.shade50 : Colors.red.shade50,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: esAprobado ? Colors.green.shade400 : Colors.red.shade400,
                                width: 3,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  nota.toStringAsFixed(2),
                                  style: TextStyle(
                                    fontSize: 48,
                                    fontWeight: FontWeight.bold,
                                    color: esAprobado ? Colors.green.shade800 : Colors.red.shade800,
                                  ),
                                ),
                                Text(
                                  'sobre 10',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: esAprobado ? Colors.green.shade700 : Colors.red.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            esAprobado ? '¡APROBADO!' : 'NO SUPERADO',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                              color: esAprobado ? Colors.green.shade800 : Colors.red.shade800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Modo: ${a.modo.toUpperCase()} • ${a.total} preguntas',
                            style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Desglose de Puntuación
                  Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        children: [
                          _buildDetailRow(
                            icon: Icons.check_circle_rounded,
                            color: Colors.green,
                            title: 'Respuestas correctas (+1 c/u)',
                            value: '${a.aciertos ?? 0}',
                          ),
                          const Divider(height: 20),
                          _buildDetailRow(
                            icon: Icons.cancel_rounded,
                            color: Colors.red,
                            title: 'Respuestas erróneas (-${a.penalizacionError.toStringAsFixed(4)} c/u)',
                            value: '${a.errores ?? 0}',
                          ),
                          const Divider(height: 20),
                          _buildDetailRow(
                            icon: Icons.help_outline_rounded,
                            color: Colors.grey.shade600,
                            title: 'Respuestas en blanco (no resta)',
                            value: '${a.blancos ?? 0}',
                          ),
                          const Divider(height: 20),
                          _buildDetailRow(
                            icon: Icons.functions_rounded,
                            color: Colors.blue.shade800,
                            title: 'Puntos netos',
                            value: '${puntosBrutos.toStringAsFixed(2)} pts',
                            isBold: true,
                          ),
                          const Divider(height: 20),
                          _buildDetailRow(
                            icon: Icons.timer_outlined,
                            color: Colors.deepPurple,
                            title: 'Tiempo total empleado',
                            value: _formatDuration(a.duracionSeg),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Botones de acción
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton.icon(
                        icon: const Icon(Icons.rate_review_outlined),
                        label: const Text('Revisar examen'),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.blue.shade700,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                        ),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ReviewScreen(attemptId: a.id!),
                            ),
                          );
                        },
                      ),
                      if ((a.errores ?? 0) > 0 || (a.blancos ?? 0) > 0)
                        OutlinedButton.icon(
                          icon: const Icon(Icons.replay_circle_filled),
                          label: const Text('Repetir solo falladas'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.orange.shade800,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ConfigTestScreen(isFailedQuestionsOnly: true),
                              ),
                            );
                          },
                        ),
                      TextButton.icon(
                        icon: const Icon(Icons.home_outlined),
                        label: const Text('Volver al inicio'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        ),
                        onPressed: () {
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(builder: (_) => const HomeScreen()),
                            (route) => false,
                          );
                        },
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

  Widget _buildDetailRow({
    required IconData icon,
    required Color color,
    required String title,
    required String value,
    bool isBold = false,
  }) {
    return Row(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}
