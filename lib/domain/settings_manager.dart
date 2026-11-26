import 'package:flutter/foundation.dart';
import '../data/database.dart';

class SettingsManager extends ChangeNotifier {
  static final SettingsManager instance = SettingsManager._internal();
  SettingsManager._internal();

  double _fontSizeDelta = 0.0; // -2.0, 0.0, 2.0, 4.0
  double _defaultPenalizacion = 0.3333;

  double get fontSizeDelta => _fontSizeDelta;
  double get defaultPenalizacion => _defaultPenalizacion;

  Future<void> loadSettings() async {
    final fontVal = await AppDatabase.instance.getSetting('fontSizeDelta');
    if (fontVal != null) {
      _fontSizeDelta = double.tryParse(fontVal) ?? 0.0;
    }

    final penVal = await AppDatabase.instance.getSetting('defaultPenalizacion');
    if (penVal != null) {
      _defaultPenalizacion = double.tryParse(penVal) ?? 0.3333;
    }
    notifyListeners();
  }

  Future<void> setFontSizeDelta(double value) async {
    _fontSizeDelta = value;
    notifyListeners();
    await AppDatabase.instance.setSetting('fontSizeDelta', value.toString());
  }

  Future<void> setDefaultPenalizacion(double value) async {
    _defaultPenalizacion = value;
    notifyListeners();
    await AppDatabase.instance.setSetting('defaultPenalizacion', value.toString());
  }
}
