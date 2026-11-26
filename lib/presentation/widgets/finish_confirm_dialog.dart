import 'package:flutter/material.dart';

class FinishConfirmDialog extends StatelessWidget {
  final int total;
  final int contestadas;
  final int enBlanco;
  final int marcadas;

  const FinishConfirmDialog({
    super.key,
    required this.total,
    required this.contestadas,
    required this.enBlanco,
    required this.marcadas,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.assignment_turned_in, color: Colors.blueAccent),
          SizedBox(width: 8),
          Text('¿Finalizar el test?'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Se calculará tu nota y se guardará el resultado.',
            style: TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 16),
          _buildRow(Icons.check_circle_outline, 'Preguntas contestadas:', '$contestadas de $total', Colors.green),
          const SizedBox(height: 8),
          _buildRow(
            Icons.help_outline,
            'Preguntas en blanco:',
            '$enBlanco',
            enBlanco > 0 ? Colors.orange : Colors.grey,
          ),
          if (marcadas > 0) ...[
            const SizedBox(height: 8),
            _buildRow(Icons.flag_outlined, 'Marcadas para revisar:', '$marcadas', Colors.amber.shade800),
          ],
          if (enBlanco > 0) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.orange.shade800, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tienes $enBlanco preguntas sin contestar. Recuerda que las preguntas en blanco no restan puntuación.',
                      style: TextStyle(fontSize: 12, color: Colors.orange.shade900),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Volver al test'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(backgroundColor: Colors.blue.shade700),
          child: const Text('Finalizar y ver resultado'),
        ),
      ],
    );
  }

  Widget _buildRow(IconData icon, String label, String value, Color color) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
        Text(
          value,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
        ),
      ],
    );
  }
}
