import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

class ImageUtils {
  ImageUtils._();

  /// Compress for backend/Supabase storage: max 160x160 JPEG quality 55 (~5-9 KB).
  /// Keeps free tier storage safe.
  static ({String base64, String visualHash}) compressTight(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return (base64: '', visualHash: '');

    final minSide = min(decoded.width, decoded.height);
    final cropX = (decoded.width - minSide) ~/ 2;
    final cropY = (decoded.height - minSide) ~/ 2;

    final cropped = img.copyCrop(
      decoded,
      x: cropX,
      y: cropY,
      width: minSide,
      height: minSide,
    );

    final resized = img.copyResize(cropped, width: 160, height: 160);
    final jpg = img.encodeJpg(resized, quality: 55);
    final b64 = base64Encode(jpg);

    final hash = computeVisualHash(decoded);
    return (base64: b64, visualHash: hash);
  }

  /// Standard product/company photo compression (~8-12 KB).
  static ({String base64, String visualHash}) compressAndHash(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return (base64: '', visualHash: '');

    final minSide = min(decoded.width, decoded.height);
    final cropX = (decoded.width - minSide) ~/ 2;
    final cropY = (decoded.height - minSide) ~/ 2;

    final cropped = img.copyCrop(
      decoded,
      x: cropX,
      y: cropY,
      width: minSide,
      height: minSide,
    );

    final resized = img.copyResize(cropped, width: 180, height: 180);
    final jpg = img.encodeJpg(resized, quality: 60);
    final b64 = base64Encode(jpg);

    final hash = computeVisualHash(decoded);
    return (base64: b64, visualHash: hash);
  }

  static String computeVisualHash(img.Image image) {
    final small = img.copyResize(image, width: 8, height: 8);
    final grays = <int>[];
    for (final p in small) {
      grays.add((p.r * 0.299 + p.g * 0.587 + p.b * 0.114).round());
    }
    final avg = grays.reduce((a, b) => a + b) / grays.length;
    final bits = StringBuffer();
    for (final g in grays) {
      bits.write(g >= avg ? '1' : '0');
    }
    final hexBits = _binaryToHex(bits.toString());

    final grid = img.copyResize(image, width: 4, height: 4);
    final rgbBuf = StringBuffer();
    for (final p in grid) {
      rgbBuf.write(p.r.toInt().clamp(0, 255).toRadixString(16).padLeft(2, '0'));
      rgbBuf.write(p.g.toInt().clamp(0, 255).toRadixString(16).padLeft(2, '0'));
      rgbBuf.write(p.b.toInt().clamp(0, 255).toRadixString(16).padLeft(2, '0'));
    }

    return '${hexBits}_${rgbBuf.toString()}';
  }

  static String _binaryToHex(String bin) {
    final padded = bin.padRight(64, '0');
    final buf = StringBuffer();
    for (var i = 0; i < 64; i += 4) {
      final chunk = padded.substring(i, i + 4);
      buf.write(int.parse(chunk, radix: 2).toRadixString(16));
    }
    return buf.toString();
  }

  static double hashSimilarity(String? a, String? b) {
    if (a == null || b == null) return 0;
    final partsA = a.split('_');
    final partsB = b.split('_');
    if (partsA.length != 2 || partsB.length != 2) return 0;
    if (partsA[0].length != partsB[0].length) return 0;

    int hamming = 0;
    final bitLen = partsA[0].length * 4;
    for (var i = 0; i < partsA[0].length; i++) {
      final va = int.parse(partsA[0][i], radix: 16);
      final vb = int.parse(partsB[0][i], radix: 16);
      hamming += _popcount(va ^ vb);
    }
    final bitScore = 1.0 - (hamming / bitLen);

    int rgbDiff = 0;
    final len = min(partsA[1].length, partsB[1].length);
    for (var i = 0; i < len; i += 2) {
      final ca = int.tryParse(partsA[1].substring(i, min(i + 2, len)), radix: 16) ?? 0;
      final cb = int.tryParse(partsB[1].substring(i, min(i + 2, len)), radix: 16) ?? 0;
      rgbDiff += (ca - cb).abs();
    }
    final rgbScore = len > 0 ? (1.0 - (rgbDiff / (len / 2 * 255.0))) : 0.0;

    return 0.6 * bitScore + 0.4 * rgbScore;
  }

  static int _popcount(int x) {
    int count = 0;
    var v = x;
    while (v > 0) {
      v &= v - 1;
      count++;
    }
    return count;
  }

  static List<Uint8List> splitRegions(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return [rawBytes];

    final w = decoded.width;
    final h = decoded.height;
    final halfW = (w / 2).round();
    final halfH = (h / 2).round();

    final regions = <img.Image>[
      img.copyCrop(decoded, x: 0, y: 0, width: halfW, height: halfH),
      img.copyCrop(decoded, x: halfW, y: 0, width: w - halfW, height: halfH),
      img.copyCrop(decoded, x: 0, y: halfH, width: halfW, height: h - halfH),
      img.copyCrop(decoded, x: halfW, y: halfH, width: w - halfW, height: h - halfH),
      img.copyCrop(
        decoded,
        x: (w * 0.15).round(),
        y: (h * 0.2).round(),
        width: (w * 0.7).round(),
        height: (h * 0.6).round(),
      ),
    ];

    return regions.map((r) => Uint8List.fromList(img.encodeJpg(r, quality: 60))).toList();
  }
}