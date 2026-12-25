import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/money.dart';
import '../../../data/local/daos/product_dao.dart';
import '../../../data/local/daos/stock_movement_dao.dart';
import '../../../data/sync/simple_sync.dart';
import '../providers/product_provider.dart';

class ProductImportScreen extends ConsumerStatefulWidget {
  const ProductImportScreen({super.key});

  @override
  ConsumerState<ProductImportScreen> createState() => _State();
}

class _State extends ConsumerState<ProductImportScreen> {
  List<Map<String, dynamic>> _parsed = [];
  List<String> _errors = [];
  bool _importing = false;

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
      withData: true,
    );
    if (result == null || result.files.single.bytes == null) return;

    final content = utf8.decode(result.files.single.bytes!);
    final rows = const CsvToListConverter().convert(content);

    if (rows.isEmpty) {
      setState(() {
        _parsed = [];
        _errors = ['File is empty'];
      });
      return;
    }

    final header =
        rows.first.map((e) => e.toString().toLowerCase().trim()).toList();
    final expected = [
      'name',
      'unit',
      'price',
      'stock_qty',
      'low_stock_threshold',
      'barcode',
    ];
    if (!expected.every(header.contains)) {
      setState(() {
        _parsed = [];
        _errors = [
          'Missing required columns. Expected: ${expected.join(', ')}',
        ];
      });
      return;
    }

    final idx = {for (var i = 0; i < header.length; i++) header[i]: i};
    final parsed = <Map<String, dynamic>>[];
    final errors = <String>[];

    for (var r = 1; r < rows.length; r++) {
      final row = rows[r];
      try {
        final name = row[idx['name']!].toString().trim();
        if (name.isEmpty) {
          errors.add('Row ${r + 1}: empty name — skipped');
          continue;
        }
        final price = Money.fromRupeesString(row[idx['price']!].toString());
        final stock =
            int.tryParse(row[idx['stock_qty']!].toString().trim()) ?? 0;
        final low = int.tryParse(
                row[idx['low_stock_threshold']!].toString().trim()) ??
            5;
        final barcodeRaw = row[idx['barcode']!].toString().trim();
        parsed.add({
          'name': name,
          'unit': row[idx['unit']!].toString().trim().isEmpty
              ? 'pack'
              : row[idx['unit']!].toString().trim(),
          'price_paise': price,
          'stock_qty': stock,
          'low_stock_threshold': low,
          'barcode': barcodeRaw.isEmpty ? null : barcodeRaw,
          'track_stock': true,
        });
      } catch (e) {
        errors.add('Row ${r + 1}: $e');
      }
    }

    setState(() {
      _parsed = parsed;
      _errors = errors;
    });
  }

  Future<void> _import() async {
    if (_parsed.isEmpty) return;
    setState(() => _importing = true);
    try {
      final created = await ProductDao.bulkCreate(_parsed);
      for (final p in created) {
        await SimpleSync.pushProduct(
          p.toSupabaseMap(SimpleSync.ownerId ?? ''),
        );
        final movements = await StockMovementDao.forProduct(p.id);
        for (final m in movements) {
          await SimpleSync.pushStockMovement(
            m.toSupabaseMap(SimpleSync.ownerId ?? ''),
          );
        }
      }

      if (!mounted) return;
      ref.invalidate(productListProvider);
      context.pop();
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Import Products (CSV)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'CSV columns required: name, unit, price, stock_qty, low_stock_threshold, barcode',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 8),
          const Text(
            'Template available at assets/templates/products_import_template.csv',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _pickFile,
            icon: const Icon(Icons.file_upload),
            label: const Text('Pick CSV File'),
          ),
          if (_errors.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              '${_errors.length} issues:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            ..._errors.take(5).map(
                  (e) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      '• $e',
                      style: const TextStyle(fontSize: 12, color: Colors.red),
                    ),
                  ),
                ),
          ],
          if (_parsed.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Ready to import: ${_parsed.length} products',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ..._parsed.take(5).map(
                  (p) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(p['name'] as String),
                    subtitle: Text(
                      '₹${(p['price_paise'] as int) / 100} • stock ${p['stock_qty']}',
                    ),
                  ),
                ),
            if (_parsed.length > 5)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '... and ${_parsed.length - 5} more',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _importing ? null : _import,
              icon: _importing
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(
                _importing ? 'Importing...' : 'Import ${_parsed.length} Products',
              ),
            ),
          ],
        ],
      ),
    );
  }
}