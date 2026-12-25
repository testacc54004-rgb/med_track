import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

class BarcodeScanService {
  BarcodeScanService._();

  static Future<String?> scan(BuildContext context) {
    return context.push<String>('/scanner');
  }
}