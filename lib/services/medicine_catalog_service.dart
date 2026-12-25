import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:string_similarity/string_similarity.dart';

import '../data/models/product.dart';

class CatalogMedicine {
  final String name;
  final String brand;
  final String unit;
  final String keywords;

  const CatalogMedicine({
    required this.name,
    required this.brand,
    required this.unit,
    required this.keywords,
  });

  factory CatalogMedicine.fromMap(Map<String, dynamic> m) => CatalogMedicine(
        name: (m['name'] ?? '').toString(),
        brand: (m['brand'] ?? '').toString(),
        unit: (m['unit'] ?? 'pack').toString(),
        keywords: (m['keywords'] ?? '').toString(),
      );
}

class MedicineCatalogService {
  MedicineCatalogService._();

  static List<CatalogMedicine>? _cache;

  static Future<List<CatalogMedicine>> load() async {
    if (_cache != null) return _cache!;
    try {
      final raw = await rootBundle.loadString('assets/catalog/medicines.json');
      final list = (jsonDecode(raw) as List)
          .map((e) => CatalogMedicine.fromMap(e as Map<String, dynamic>))
          .toList();
      _cache = list;
      return list;
    } catch (_) {
      _cache = [];
      return [];
    }
  }

  static Future<List<CatalogMedicine>> search(String query) async {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return [];
    final all = await load();
    final results = <({CatalogMedicine item, double score})>[];

    for (final item in all) {
      final nameL = item.name.toLowerCase();
      final brandL = item.brand.toLowerCase();
      final kwL = item.keywords.toLowerCase();

      double score = 0;
      if (nameL.startsWith(q)) {
        score = 1.0;
      } else if (nameL.contains(q)) {
        score = 0.85;
      } else if (brandL.contains(q) || kwL.contains(q)) {
        score = 0.75;
      } else {
        final words = q.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
        if (words.isNotEmpty) {
          bool allMatch = true;
          for (final w in words) {
            if (!nameL.contains(w) && !brandL.contains(w) && !kwL.contains(w)) {
              allMatch = false;
              break;
            }
          }
          if (allMatch) score = 0.7;
        }
      }

      if (score > 0) {
        results.add((item: item, score: score));
      }
    }

    // Fuzzy fallback for typos when no direct hit
    if (results.isEmpty && q.length >= 4) {
      final names = all.map((e) => e.name).toList();
      final best = StringSimilarity.findBestMatch(q, names);
      final rating = best.bestMatch.rating ?? 0.0;
      final idx = best.bestMatchIndex;
      if (rating >= 0.55 && idx >= 0 && idx < all.length) {
        results.add((item: all[idx], score: rating));
      }
    }

    results.sort((a, b) => b.score.compareTo(a.score));
    return results.take(8).map((e) => e.item).toList();
  }

  /// Parses spoken sale text against the shop's currently stocked products.
  /// Example: "patanjali balm 2, crocin 1" -> [(Patanjali Balm, 2), (Crocin 500, 1)]
  static List<({Product product, int qty})> parseVoiceSale(
    String spoken,
    List<Product> stocked,
  ) {
    if (spoken.trim().isEmpty || stocked.isEmpty) return [];

    final segments = spoken
        .split(RegExp(r',|\band\b|\n', caseSensitive: false))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final out = <({Product product, int qty})>[];

    for (final seg in segments) {
      final clean = seg.toLowerCase();
      int qty = 1;

      // Try trailing number: "patanjali balm 2"
      final trailingNum = RegExp(r'(\d+)\s*$').firstMatch(clean);
      String namePart = clean;
      if (trailingNum != null) {
        final n = int.tryParse(trailingNum.group(1)!);
        if (n != null && n > 0 && n <= 999) {
          qty = n;
          namePart = clean.substring(0, trailingNum.start).trim();
        }
      } else {
        // Try leading number: "2 patanjali balm"
        final leadingNum = RegExp(r'^(\d+)\s+').firstMatch(clean);
        if (leadingNum != null) {
          final n = int.tryParse(leadingNum.group(1)!);
          if (n != null && n > 0 && n <= 999) {
            qty = n;
            namePart = clean.substring(leadingNum.end).trim();
          }
        }
      }

      if (namePart.isEmpty) continue;

      final names = stocked.map((p) => p.name).toList();
      int bestIdx = -1;
      double bestScore = 0;

      for (var i = 0; i < names.length; i++) {
        final pName = names[i].toLowerCase();
        double score = StringSimilarity.compareTwoStrings(namePart, pName);
        if (pName.contains(namePart) || namePart.contains(pName)) {
          score = score < 0.92 ? 0.92 : score;
        }
        if (score > bestScore) {
          bestScore = score;
          bestIdx = i;
        }
      }

      if (bestIdx >= 0 && bestScore >= 0.55) {
        out.add((product: stocked[bestIdx], qty: qty));
      }
    }

    return out;
  }
}