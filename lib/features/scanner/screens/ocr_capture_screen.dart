import 'package:flutter/material.dart';

import '../../sales/screens/quick_sale_screen.dart';

class OcrCaptureScreen extends StatelessWidget {
  const OcrCaptureScreen({super.key, this.mode = 'sale'});
  final String mode;

  @override
  Widget build(BuildContext context) {
    return const QuickSaleScreen();
  }
}