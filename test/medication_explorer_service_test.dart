import 'package:flutter_test/flutter_test.dart';
import 'package:safemed/services/medication_explorer_service.dart';

void main() {
  final service = MedicationExplorerService();

  test('searchText matches known medication', () {
    final res = service.searchText('paracetamol', source: 'test');
    expect(res.any((m) => m.name.toLowerCase().contains('paracetamol')), true);
  });

  test('searchBarcode returns empty when no db initialized and no barcode map', () {
    final res = service.searchBarcode('123456');
    expect(res, isEmpty);
  });
}
