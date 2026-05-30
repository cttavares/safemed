import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('medicamentos_infomed.json contains expected real records', () {
    final data = jsonDecode(
      _findWorkspaceFile('drug_info_webscraping/outputs/medicamentos_infomed.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(data['total'], 4742);

    final records = (data['records'] as List).cast<Map<String, dynamic>>();
    final aciclovir = records.firstWhere(
      (record) =>
          record['dci'] == 'Aciclovir' &&
          record['nome_medicamento'] == 'Aciclovir Aurovitas',
    );

    expect(
      aciclovir['infoUrl'],
      'http://extranet.infarmed.pt/INFOMED-fo/detalhes-medicamento.xhtml?med_guid=bf992090c53d11e7ade8d4a548f4eec7',
    );
    expect(aciclovir['cnpem'], isA<int>());
    expect(aciclovir['isGeneric'], anyOf(false, true));
  });

  test('informative_bill_per_dci.json contains expected real bill entries', () {
    final data = jsonDecode(
      _findWorkspaceFile('drug_info_webscraping/outputs/informative_bill_per_dci.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(data['total'], 770);

    final records = (data['records'] as List).cast<Map<String, dynamic>>();

    final eladynos = records.firstWhere(
      (record) =>
          record['dci'] == 'Abaloparatida' &&
          record['medicamento'] == 'Eladynos',
    );
    expect(
      eladynos['pdf_url'],
      'https://www.ema.europa.eu/pt/documents/product-information/eladynos-epar-product-information_pt.pdf',
    );
    expect(eladynos['info_pdf'], isA<Map>());

    final aciclovir = records.firstWhere(
      (record) =>
          record['dci'] == 'Aciclovir' &&
          record['medicamento'] == 'Aciclovir Aurovitas',
    );
    expect(
      aciclovir['pdf_url'],
      'http://extranet.infarmed.pt/INFOMED-fo/detalhes-medicamento.xhtml?med_guid=bf992090c53d11e7ade8d4a548f4eec7',
    );
    expect(aciclovir['info_pdf'], isA<Map>());
  });

  test('real bill and medication records are aligned for Aciclovir', () {
    final meds = jsonDecode(
      _findWorkspaceFile('drug_info_webscraping/outputs/medicamentos_infomed.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    final bills = jsonDecode(
      _findWorkspaceFile('drug_info_webscraping/outputs/informative_bill_per_dci.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;

    final medsRecords = (meds['records'] as List).cast<Map<String, dynamic>>();
    final billRecords = (bills['records'] as List).cast<Map<String, dynamic>>();

    final medRecord = medsRecords.firstWhere(
      (record) => record['nome_medicamento'] == 'Aciclovir Aurovitas',
    );
    final billRecord = billRecords.firstWhere(
      (record) => record['medicamento'] == 'Aciclovir Aurovitas',
    );

    expect(billRecord['pdf_url'], medRecord['infoUrl']);
    expect(billRecord['dci'], medRecord['dci']);
  });
}

File _findWorkspaceFile(String relativePath) {
  final candidates = <File>[
    File(relativePath),
    File('..${Platform.pathSeparator}$relativePath'),
    File('..${Platform.pathSeparator}..${Platform.pathSeparator}$relativePath'),
  ];

  for (final candidate in candidates) {
    if (candidate.existsSync()) {
      return candidate;
    }
  }

  throw StateError('Unable to locate $relativePath from ${Directory.current.path}');
}
