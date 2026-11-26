import 'package:flutter_test/flutter_test.dart';
import 'package:app_oposiciones/main.dart';
import 'package:app_oposiciones/data/database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Carga inicial de la app y pantalla de Inicio', (WidgetTester tester) async {
    AppDatabase.initFfi();
    await AppDatabase.instance.initInMemory();

    await tester.pumpWidget(const OposicionesApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('OpoTest - Preparador de Oposiciones'), findsOneWidget);
    expect(find.text('Nuevo Test'), findsOneWidget);
    expect(find.text('Mis Exámenes'), findsOneWidget);
    expect(find.text('Historial de Tests'), findsOneWidget);
    expect(find.text('Repasar Falladas'), findsOneWidget);
  });
}
