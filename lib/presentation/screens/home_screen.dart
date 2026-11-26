import 'package:flutter/material.dart';
import '../../data/database.dart';
import '../../data/models/attempt.dart';
import '../../main.dart' show prepopulateDefaultExams;
import 'exams_screen.dart';
import 'config_test_screen.dart';
import 'history_screen.dart';
import 'question_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Attempt? _ongoingAttempt;
  Attempt? _lastFinishedAttempt;
  int _totalExams = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final db = AppDatabase.instance;
    final ongoing = await db.getOngoingAttempt();
    final last = await db.getLastFinishedAttempt();
    var exams = await db.getAllExams();
    if (exams.isEmpty) {
      await prepopulateDefaultExams();
      exams = await db.getAllExams();
    }

    if (mounted) {
      setState(() {
        _ongoingAttempt = ongoing;
        _lastFinishedAttempt = last;
        _totalExams = exams.length;
        _loading = false;
      });
    }
  }

  Future<void> _discardOngoingAttempt() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Descartar test en curso?'),
        content: const Text('Se perderán las respuestas de este intento no finalizado.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );

    if (confirm == true && _ongoingAttempt != null) {
      await AppDatabase.instance.deleteAttempt(_ongoingAttempt!.id!);
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.school_outlined, size: 28),
            SizedBox(width: 10),
            Text(
              'OpoTest - Preparador de Oposiciones',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Ajustes',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
              _loadData();
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Tarjeta de test en curso (si existe)
                      if (_ongoingAttempt != null) ...[
                        _buildOngoingAttemptCard(),
                        const SizedBox(height: 24),
                      ],

                      // Tarjeta de última nota obtenida
                      if (_lastFinishedAttempt != null) ...[
                        _buildLastResultCard(),
                        const SizedBox(height: 24),
                      ],

                      // Acciones principales
                      const Text(
                        'Acciones principales',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          _buildActionCard(
                            icon: Icons.play_arrow_rounded,
                            title: 'Nuevo Test',
                            subtitle: 'Configura preguntas, exámenes de origen y modo de estudio',
                            color: Colors.blue.shade700,
                            onTap: () async {
                              if (_totalExams == 0) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Debes importar al menos un examen antes de realizar un test.'),
                                  ),
                                );
                                Navigator.of(context).push(
                                  MaterialPageRoute(builder: (_) => const ExamsScreen()),
                                ).then((_) => _loadData());
                                return;
                              }
                              await Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const ConfigTestScreen()),
                              );
                              _loadData();
                            },
                          ),
                          _buildActionCard(
                            icon: Icons.folder_open_rounded,
                            title: 'Mis Exámenes',
                            subtitle: '$_totalExams examen(es) disponible(s). Importar o gestionar JSON',
                            color: Colors.teal.shade700,
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const ExamsScreen()),
                              );
                              _loadData();
                            },
                          ),
                          _buildActionCard(
                            icon: Icons.history_rounded,
                            title: 'Historial de Tests',
                            subtitle: 'Consulta tus intentos anteriores, notas y revisión detallada',
                            color: Colors.deepPurple.shade700,
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const HistoryScreen()),
                              );
                              _loadData();
                            },
                          ),
                          _buildActionCard(
                            icon: Icons.replay_circle_filled_rounded,
                            title: 'Repasar Falladas',
                            subtitle: 'Genera un test exclusivo con preguntas falladas o en blanco',
                            color: Colors.orange.shade800,
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const ConfigTestScreen(isFailedQuestionsOnly: true),
                                ),
                              );
                              _loadData();
                            },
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

  Widget _buildOngoingAttemptCard() {
    return Card(
      color: Colors.amber.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.amber.shade400, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Row(
          children: [
            Icon(Icons.pending_actions_rounded, size: 48, color: Colors.amber.shade900),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '¡Tienes un test en curso!',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.amber.shade900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Modo ${_ongoingAttempt!.modo.toUpperCase()} con ${_ongoingAttempt!.total} preguntas. Iniciado el ${_ongoingAttempt!.iniciadoEn.day}/${_ongoingAttempt!.iniciadoEn.month} a las ${_ongoingAttempt!.iniciadoEn.hour.toString().padLeft(2, '0')}:${_ongoingAttempt!.iniciadoEn.minute.toString().padLeft(2, '0')}.',
                    style: TextStyle(fontSize: 14, color: Colors.brown.shade800),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            OutlinedButton(
              onPressed: _discardOngoingAttempt,
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade700),
              child: const Text('Descartar'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              icon: const Icon(Icons.play_arrow),
              label: const Text('Reanudar Test'),
              style: FilledButton.styleFrom(backgroundColor: Colors.amber.shade900),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => QuestionScreen(attemptId: _ongoingAttempt!.id!),
                  ),
                );
                _loadData();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLastResultCard() {
    final a = _lastFinishedAttempt!;
    final nota = a.nota ?? 0.0;
    final esAprobado = nota >= 5.0;

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(18.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: esAprobado ? Colors.green.shade50 : Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Text(
                nota.toStringAsFixed(2),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: esAprobado ? Colors.green.shade800 : Colors.red.shade800,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Último test realizado (${a.modo})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Aciertos: ${a.aciertos ?? 0} | Errores: ${a.errores ?? 0} | En blanco: ${a.blancos ?? 0} de ${a.total} preguntas',
                    style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.arrow_forward),
              label: const Text('Ver historial'),
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const HistoryScreen()),
                );
                _loadData();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 420,
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 32, color: color),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: Colors.grey.shade400),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
