import 'package:flutter_test/flutter_test.dart';
import 'package:safemed/screens/medication_explorer/medication_match_engine.dart';

void main() {
  test('updateOcrText updates ocrMatches and lastOcrSnippet', () {
    final engine = MedicationExplorerMatchEngine();
    engine.updateOcrText('paracetamol 500mg');
    expect(engine.ocrMatches, isNotEmpty);
    expect(engine.lastOcrSnippet, contains('paracetamol'));
  });

  test('searchManual yields manualMatches and recomputes matches', () {
    final engine = MedicationExplorerMatchEngine();
    engine.searchManual('ibuprofeno');
    expect(engine.manualMatches, isNotEmpty);
    expect(engine.matches, contains(engine.manualMatches.first));
  });
}
