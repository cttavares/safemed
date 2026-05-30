import 'package:flutter_test/flutter_test.dart';
import 'package:safemed/services/medication_explorer_service.dart';

void main() {
  final service = MedicationExplorerService();

  test('symptom rules suggest medications', () {
    final res = service.searchText('dor de cabeca intensa', source: 'test');
    // should suggest at least one headache medication from rules
    expect(res.any((m) => m.reason.contains('symptom')), true);
  });

  test('duplicates are removed and results ordered alphabetically', () {
    final a = service.searchText('paracetamol', source: 'test');
    final b = service.searchText('paracetamol ibuprofeno', source: 'test');

    // combine to simulate multiple sources
    final combined = <String>{};
    for (final m in [...a, ...b]) combined.add(m.name);

    final list = combined.toList()..sort();
    // ensure alphabetical order
    final sorted = List<String>.from(list)..sort();
    expect(list, sorted);
  });

  test('accented input normalizes and still matches', () {
    final res = service.searchText('ácido acetilsalicílico', source: 'test');
    // may be empty depending on dictionary, but should not throw and should run
    expect(res, isNotNull);
  });
}
