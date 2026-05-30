import json
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

import utils


def test_save_dcis_json(tmp_path):
    dcis = ['b', 'a', 'a']
    out = tmp_path / "outputs"
    out.mkdir()
    # override OUTPUT_DIR for test
    utils.OUTPUT_DIR = out
    p = utils.save_dcis_json(dcis, filename_prefix='test_dcis')
    assert p.exists()
    data = json.loads(p.read_text(encoding='utf-8'))
    assert data['total'] == 2
    assert sorted(data['dcis']) == ['a', 'b']


def test_export_tables_creates_files(tmp_path):
    records = [{'a': 1, 'b': 2}, {'a': 3, 'b': 4}]
    out = tmp_path / "outputs"
    out.mkdir()
    utils.OUTPUT_DIR = out
    utils.export_tables(records, filename_prefix='test_meds', csv_option=True)
    assert (out / 'test_meds.json').exists()
    assert (out / 'test_meds.csv').exists()


def test_checkpoint_write_read_delete(tmp_path):
    out = tmp_path / "outputs"
    out.mkdir()
    utils.OUTPUT_DIR = out

    # ensure clean start
    utils.delete_dci_checkpoint()
    assert utils.read_dci_checkpoint() is None


def test_real_infomed_json_contract(tmp_path):
    meds_path = ROOT.parent / "outputs" / "medicamentos_infomed.json"
    bill_path = ROOT.parent / "outputs" / "informative_bill_per_dci.json"

    meds = json.loads(meds_path.read_text(encoding='utf-8'))
    bills = json.loads(bill_path.read_text(encoding='utf-8'))

    assert meds['total'] == 4742
    assert bills['total'] == 770

    aciclovir_med = next(
        record for record in meds['records']
        if record['dci'] == 'Aciclovir' and record['nome_medicamento'] == 'Aciclovir Aurovitas'
    )
    aciclovir_bill = next(
        record for record in bills['records']
        if record['dci'] == 'Aciclovir' and record['medicamento'] == 'Aciclovir Aurovitas'
    )

    assert aciclovir_med['infoUrl'] == aciclovir_bill['pdf_url']
    assert 'med_guid=bf992090c53d11e7ade8d4a548f4eec7' in aciclovir_med['infoUrl']


def test_real_bill_entries_have_expected_provider_urls(tmp_path):
    bill_path = ROOT.parent / "outputs" / "informative_bill_per_dci.json"
    bills = json.loads(bill_path.read_text(encoding='utf-8'))

    eladynos = next(
        record for record in bills['records']
        if record['dci'] == 'Abaloparatida' and record['medicamento'] == 'Eladynos'
    )
    assert eladynos['pdf_url'] == (
        'https://www.ema.europa.eu/pt/documents/product-information/'
        'eladynos-epar-product-information_pt.pdf'
    )
    assert isinstance(eladynos['info_pdf'], dict)

    utils.write_dci_checkpoint(2, 'term', total_processed=5)
    data = utils.read_dci_checkpoint()
    assert data is not None
    assert data.get('last_completed_index') == 2

    utils.delete_dci_checkpoint()
    assert utils.read_dci_checkpoint() is None
