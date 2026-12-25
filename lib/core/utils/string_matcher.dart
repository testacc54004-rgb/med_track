import 'package:string_similarity/string_similarity.dart';

class StringMatcher {
  StringMatcher._();

  static String normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static ({int index, double score})? bestMatch(
    String ocrLine,
    List<String> productNames,
  ) {
    if (productNames.isEmpty) return null;

    final q = normalize(ocrLine);
    if (q.length < 3) return null;

    int bestIdx = -1;
    double bestScore = 0.0;

    for (int i = 0; i < productNames.length; i++) {
      final candidate = normalize(productNames[i]);
      if (candidate.isEmpty) continue;

      final score = StringSimilarity.compareTwoStrings(q, candidate);
      if (score > bestScore) {
        bestScore = score;
        bestIdx = i;
      }
    }

    if (bestIdx < 0 || bestScore < 0.55) return null;

    return (index: bestIdx, score: bestScore);
  }
}