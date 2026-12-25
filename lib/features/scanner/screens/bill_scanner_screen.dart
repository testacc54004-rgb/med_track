import 'package:flutter/material.dart';

import '../../sales/screens/quick_sale_screen.dart';

class BillScannerScreen extends StatelessWidget {
  const BillScannerScreen({super.key, this.mode = 'sale'});
  final String mode;

  @override
  Widget build(BuildContext context) {
    return const QuickSaleScreen();
  }
}