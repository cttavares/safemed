import 'package:flutter_test/flutter_test.dart';
import 'package:safemed/screens/medication_explorer/medication_match_engine.dart';

void main() {
  test('notifies listeners when matches change', () {
    final engine = MedicationExplorerMatchEngine();
    var notified = 0;
    engine.addListener(() {
      notified += 1;
    });

    engine.searchManual('paracetamol');
    engine.updateOcrText('paracetamol 500mg');
    engine.updateVisionTags(['paracetamol']);

    expect(notified, greaterThanOrEqualTo(1));
    expect(engine.matches, isNotEmpty);
  });

  test('recomputeMatches deduplicates same medication from multiple sources', () {
    final engine = MedicationExplorerMatchEngine();

    engine.updateOcrText('ibuprofeno');
    final before = engine.matches.length;

    engine.searchManual('ibuprofeno');
    final after = engine.matches.length;

    // should not increase matches count when same med added from another source
    expect(after, equals(before));
  });
}
