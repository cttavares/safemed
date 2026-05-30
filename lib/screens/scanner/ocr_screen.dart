import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart' as url_launcher;

import '../../models/medication_match.dart';
import '../../services/infarmed_related_services/drug_regist_service.dart';
import '../../services/infarmed_related_services/informative_bill_service.dart';
import '../../services/medication_explorer_service.dart';
import '../../services/ocr_service.dart';

class OcrScreen extends StatefulWidget {
  const OcrScreen({super.key});

  @override
  State<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends State<OcrScreen> {
  final _picker = ImagePicker();
  final _ocr = OcrService();
  final _barcodeExplorer = MedicationExplorerService();

  bool _busy = false;
  String _text = '';
  String _barcodeValue = '';
  List<MedicationMatch> _barcodeMatches = const [];
  bool _barcodeLocked = false;

  Future<void> _takePhotoAndOcr() async {
    final img = await _picker.pickImage(source: ImageSource.camera);
    if (img == null) return;

    setState(() => _busy = true);
    try {
      final text = await _ocr.recognizeTextFromFile(File(img.path));
      final trimmed = text.trim();
      if (!mounted) return;
      if (trimmed.isNotEmpty) {
        Navigator.pop(context, trimmed);
        return;
      }
      setState(() => _text = text);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _handleBarcodeDetected(BarcodeCapture capture) {
    if (_barcodeLocked || _busy) return;

    String? detectedValue;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim();
      if (value != null && value.isNotEmpty) {
        detectedValue = value;
        break;
      }
    }

    if (detectedValue == null || detectedValue == _barcodeValue) return;

    final matches = _barcodeExplorer.searchBarcode(detectedValue);
    setState(() {
      _barcodeValue = detectedValue!;
      _barcodeMatches = matches;
    });
  }

  void _clearBarcodeResult() {
    setState(() {
      _barcodeValue = '';
      _barcodeMatches = const [];
    });
  }

  Future<void> _openInfoUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null ||
        !(uri.hasScheme && (uri.scheme == 'http' || uri.scheme == 'https'))) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('URL inválida.')));
      return;
    }

    try {
      final launched = await url_launcher.launchUrl(
        uri,
        mode: url_launcher.LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível abrir o link.')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o link.')),
      );
    }
  }

  Widget _buildBarcodeResultCard(MedicationMatch match) {
    final entry = match.entryId == null
        ? null
        : drugRegistService.getEntryById(match.entryId!);
    final bill = entry == null
        ? null
        : informativeBillService.resolveFor(entry);
    final indications =
        bill?.therapeuticIndications.take(3).toList() ?? const [];
    final aliases = match.aliases.take(4).join(', ');

    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    entry?.nomeComercial ?? match.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(match.source.toUpperCase()),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(match.reason, style: Theme.of(context).textTheme.bodySmall),
            if (aliases.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Aliases: $aliases',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (entry != null) ...[
              const SizedBox(height: 8),
              Text(
                'Substância ativa: ${entry.substanciaAtiva}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                'Forma: ${entry.formaFarmaceutica}  •  Dosagem: ${entry.dosagem}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                'CNPem: ${entry.cnpem}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (indications.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Indicações: ${indications.join(', ')}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (entry?.infoUrl.isNotEmpty == true) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _openInfoUrl(entry!.infoUrl),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Abrir folheto'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBarcodeScannerSection() {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.55),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withOpacity(0.35),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Icon(
                    Icons.qr_code_scanner,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Barcode ao vivo',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Aponte a câmara para o código de barras e o medicamento correspondente aparece aqui.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            AspectRatio(
              aspectRatio: 4 / 5,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MobileScanner(onDetect: _handleBarcodeDetected),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withOpacity(0.25),
                                Colors.transparent,
                                Colors.black.withOpacity(0.32),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.55),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _barcodeValue.isEmpty
                                ? 'Sem código detetado ainda.'
                                : 'Código detetado: $_barcodeValue',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_barcodeValue.isEmpty)
              Text(
                'Quando um código válido for lido, o medicamento e as indicações principais são mostrados abaixo.',
                style: theme.textTheme.bodySmall,
              )
            else ...[
              if (_barcodeMatches.isEmpty)
                Text(
                  'Nenhum medicamento associado foi encontrado para este código.',
                  style: theme.textTheme.bodyMedium,
                )
              else ...[
                Text(
                  '${_barcodeMatches.length} medicamento(s) associado(s) encontrado(s).',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                ..._barcodeMatches.map(_buildBarcodeResultCard),
              ],
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _clearBarcodeResult,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Limpar resultado'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _ocr.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('OCR e barcode')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            _buildBarcodeScannerSection(),
            const SizedBox(height: 20),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'OCR por foto',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Se o barcode não puder ser lido, pode tirar uma foto e extrair o texto do rótulo.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _busy ? null : _takePhotoAndOcr,
                      child: const Text('Tirar foto e ler texto'),
                    ),
                    const SizedBox(height: 16),
                    if (_busy) const LinearProgressIndicator(),
                    const SizedBox(height: 16),
                    SelectableText(
                      _text.isEmpty ? 'Sem texto para exibir.' : _text,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
