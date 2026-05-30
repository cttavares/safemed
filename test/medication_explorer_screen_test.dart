import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safemed/screens/medication_explorer/medication_explorer_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('renders the Medication Explorer shell', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: MedicationExplorerScreen()),
    );

    await tester.pumpAndSettle();

    expect(find.text('Medication Explorer'), findsOneWidget);
    expect(find.text('Exploração de medicamentos unificada'), findsOneWidget);
    expect(find.text('Pesquisa manual'), findsWidgets);

    await tester.drag(
      find.byType(ListView),
      const Offset(0, -1200),
    );
    await tester.pumpAndSettle();

    expect(find.text('Compatibilidades'), findsOneWidget);
    expect(find.text('Resultados combinados a partir da visão, OCR e pesquisa manual.'), findsOneWidget);
  });
}
