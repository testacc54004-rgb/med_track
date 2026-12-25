import '../constants/app_constants.dart';

class Money {
  Money._();

  static String format(int paise) {
    final negative = paise < 0;
    final abs = paise.abs();
    final rupees = abs ~/ 100;
    final cents = abs % 100;
    final s = '$rupees.${cents.toString().padLeft(2, '0')}';
    return '${negative ? '-' : ''}${AppConstants.currencySymbol} $s';
  }

  static String formatPlain(int paise) {
    final rupees = paise / 100;
    return rupees.toStringAsFixed(2);
  }

  static int fromRupeesString(String input) {
    final clean = input.trim().replaceAll(',', '');
    if (clean.isEmpty) return 0;
    final v = double.tryParse(clean);
    if (v == null) return 0;
    return (v * 100).round();
  }

  static double toRupees(int paise) => paise / 100;
}