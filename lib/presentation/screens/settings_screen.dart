import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../../data/database.dart';
import '../../domain/settings_manager.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late double _selectedFontDelta;
  late double _selectedPenalizacion;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedFontDelta = SettingsManager.instance.fontSizeDelta;
    _selectedPenalizacion = SettingsManager.instance.defaultPenalizacion;
  }

  Future<void> _exportDatabaseBackup() async {
    try {
      final dbPath = await AppDatabase.instance.getDatabasePath();
      final dbFile = File(dbPath);
      if (!await dbFile.exists()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('La base de datos todavía no contiene registros.')),
          );
        }
        return;
      }

      setState(() => _saving = true);
      final bytes = await dbFile.readAsBytes();
      final uri = await FilePicker.saveFile(
        dialogTitle: 'Exportar copia de seguridad de la base de datos',
        fileName: 'backup_app_oposiciones.db',
        bytes: bytes,
      );
      setState(() => _saving = false);

      if (uri != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Copia de seguridad guardada con éxito en:\n${uri.path}')),
        );
      }
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al exportar copia de seguridad: $e')),
        );
      }
    }
  }

  Future<void> _importDatabaseBackup() async {
    try {
      final result = await FilePicker.pickFiles(
        dialogTitle: 'Selecciona el archivo de copia de seguridad (.db)',
        type: FileType.custom,
        allowedExtensions: ['db', 'sqlite'],
      );

      if (result.isNotEmpty) {
        final path = result.first.path;
        if (path == null) return;
        if (!mounted) return;

        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('¿Restaurar copia de seguridad?'),
            content: const Text(
              'Esta acción reemplazará todos los exámenes e historial actuales con los datos del archivo seleccionado.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Restaurar'),
              ),
            ],
          ),
        );

        if (confirm == true) {
          setState(() => _saving = true);
          await AppDatabase.instance.importBackup(path);
          await SettingsManager.instance.loadSettings();
          setState(() => _saving = false);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Base de datos restaurada con éxito.')),
            );
          }
        }
      }
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al restaurar copia: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajustes y Configuración'),
      ),
      body: _saving
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Tamaño de letra
                      Card(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Tamaño de letra en preguntas',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Permite aumentar o reducir la tipografía de enunciados y opciones para mayor legibilidad.',
                                style: TextStyle(color: Colors.grey, fontSize: 13),
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 12,
                                children: [
                                  _buildFontButton(-2.0, 'Pequeña (14pt)'),
                                  _buildFontButton(0.0, 'Mediana / Normal (16pt)'),
                                  _buildFontButton(2.0, 'Grande (18pt)'),
                                  _buildFontButton(4.0, 'Muy grande (20pt)'),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Texto de muestra para previsualización de legibilidad.',
                                  style: TextStyle(fontSize: 16 + _selectedFontDelta),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Penalización por error
                      Card(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Penalización por error por defecto',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Valor aplicado por defecto al crear nuevos tests si el examen no especifica una propia.',
                                style: TextStyle(color: Colors.grey, fontSize: 13),
                              ),
                              const SizedBox(height: 12),
                              RadioListTile<double>(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('1/3 de acierto (0,3333) - Típico oposición'),
                                subtitle: const Text('Cada 3 errores restan un acierto completo'),
                                value: 0.3333,
                                groupValue: _selectedPenalizacion,
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedPenalizacion = val);
                                    SettingsManager.instance.setDefaultPenalizacion(val);
                                  }
                                },
                              ),
                              RadioListTile<double>(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('1/4 de acierto (0,2500)'),
                                subtitle: const Text('Cada 4 errores restan un acierto completo'),
                                value: 0.25,
                                groupValue: _selectedPenalizacion,
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedPenalizacion = val);
                                    SettingsManager.instance.setDefaultPenalizacion(val);
                                  }
                                },
                              ),
                              RadioListTile<double>(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('1/2 de acierto (0,5000)'),
                                subtitle: const Text('Cada 2 errores restan un acierto'),
                                value: 0.5,
                                groupValue: _selectedPenalizacion,
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedPenalizacion = val);
                                    SettingsManager.instance.setDefaultPenalizacion(val);
                                  }
                                },
                              ),
                              RadioListTile<double>(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Sin penalización (0,0000)'),
                                subtitle: const Text('Los fallos no restan puntos'),
                                value: 0.0,
                                groupValue: _selectedPenalizacion,
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedPenalizacion = val);
                                    SettingsManager.instance.setDefaultPenalizacion(val);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Copia de seguridad
                      Card(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Copia de seguridad de la base de datos',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Exporta un único archivo .db con todos tus exámenes, preguntas y el historial de tests completo.',
                                style: TextStyle(color: Colors.grey, fontSize: 13),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  FilledButton.icon(
                                    icon: const Icon(Icons.file_download_outlined),
                                    label: const Text('Exportar copia de seguridad'),
                                    onPressed: _exportDatabaseBackup,
                                  ),
                                  const SizedBox(width: 16),
                                  OutlinedButton.icon(
                                    icon: const Icon(Icons.restore_page_outlined),
                                    label: const Text('Restaurar copia de seguridad'),
                                    onPressed: _importDatabaseBackup,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildFontButton(double delta, String label) {
    final isSelected = _selectedFontDelta == delta;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (val) {
        if (val) {
          setState(() => _selectedFontDelta = delta);
          SettingsManager.instance.setFontSizeDelta(delta);
        }
      },
    );
  }
}
