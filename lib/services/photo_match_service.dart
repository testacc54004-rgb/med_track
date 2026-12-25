import 'dart:typed_data';

import 'package:string_similarity/string_similarity.dart';

import '../data/local/daos/product_dao.dart';
import '../data/models/product.dart';
import 'image_utils.dart';

class MatchedProduct {
  final Product product;
  final double confidence;
  final String reason;

  const MatchedProduct({
    required this.product,
    required this.confidence,
    required this.reason,
  });
}

class PhotoMatchService {
  PhotoMatchService._();

  /// Matches one photo against all stocked + global products using:
  /// 1. Visual hash similarity across 5 regions (quadrants + center)
  /// 2. Name/company/keyword token match from any OCR text (optional)
  static Future<List<MatchedProduct>> matchPhoto({
    required Uint8List imageBytes,
    String? ocrText,
  }) async {
    final products = await ProductDao.getAll();
    if (products.isEmpty) return [];

    final regions = ImageUtils.splitRegions(imageBytes);
    final queryRegions = <String>[];
    for (final r in regions) {
      final comp = ImageUtils.compressAndHash(r);
      if (comp.visualHash.isNotEmpty) queryRegions.add(comp.visualHash);
    }
    final fullComp = ImageUtils.compressAndHash(imageBytes);
    if (fullComp.visualHash.isNotEmpty) queryRegions.add(fullComp.visualHash);

    final ocrNorm = (ocrText ?? '').toLowerCase();
    final results = <MatchedProduct>[];

    for (final p in products) {
      double bestVisual = 0;
      if (p.visualHash != null && p.visualHash!.isNotEmpty) {
        for (final qh in queryRegions) {
          final sim = ImageUtils.hashSimilarity(qh, p.visualHash);
          if (sim > bestVisual) bestVisual = sim;
        }
      }

      double textScore = 0;
      if (ocrNorm.isNotEmpty) {
        final candidates = <String>[
          p.name.toLowerCase(),
          if (p.companyName != null) p.companyName!.toLowerCase(),
          if (p.keywords != null) p.keywords!.toLowerCase(),
        ];
        for (final c in candidates) {
          if (c.length >= 3 && ocrNorm.contains(c)) {
            textScore = 0.95;
            break;
          }
          final tokenMatch = StringSimilarity.compareTwoStrings(ocrNorm, c);
          if (tokenMatch > textScore) textScore = tokenMatch;
        }
      }

      final combined = (bestVisual > 0 && textScore > 0)
          ? (bestVisual * 0.55 + textScore * 0.45)
          : (bestVisual > textScore ? bestVisual : textScore * 0.85);

      if (combined >= 0.60) {
        results.add(
          MatchedProduct(
            product: p,
            confidence: combined,
            reason: bestVisual > textScore ? 'Visual' : 'Text',
          ),
        );
      }
    }

    results.sort((a, b) => b.confidence.compareTo(a.confidence));
    return results.take(6).toList();
  }
}