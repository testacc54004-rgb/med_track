import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../data/models/product.dart';

class ProductDetailScreen extends StatelessWidget {
  const ProductDetailScreen({super.key, required this.product});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget imageWidget;
    if (product.imageBase64 != null && product.imageBase64!.isNotEmpty) {
      try {
        imageWidget = ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Image.memory(
            base64Decode(product.imageBase64!),
            height: 200,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
        );
      } catch (_) {
        imageWidget = Container(
          height: 160,
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(Icons.medication, size: 72),
        );
      }
    } else {
      imageWidget = Container(
        height: 160,
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.medication, size: 72),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(product.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () async {
              await context.push('/product-form', extra: product);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          imageWidget,
          const SizedBox(height: 16),
          Text(
            product.name,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          if (product.companyName != null)
            Text(
              'Company: ${product.companyName}',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  _row('Price', Money.format(product.pricePaise)),
                  _row('Measure', product.measure),
                  _row('Stock Quantity', '${product.stockQty}'),
                  if (product.dateSystem != null)
                    _row('Date System', product.dateSystem),
                  if (product.mfgDate != null) _row('Mfg Date', product.mfgDate!),
                  if (product.expiryDate != null)
                    _row('Expiry Date', product.expiryDate!),
                  if (product.rack != null || product.col != null)
                    _row(
                      'Location',
                      '${product.rack ?? '-'} / ${product.col ?? '-'}',
                    ),
                ],
              ),
            ),
          ),
          if (product.remark != null && product.remark!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Private Remark',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(product.remark!),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(k, style: const TextStyle(color: Colors.grey))),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}