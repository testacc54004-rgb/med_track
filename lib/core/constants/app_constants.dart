class AppConstants {
  AppConstants._();

  static const String appName = 'MedTrack';
  static const String currencySymbol = '₹';

  // Defaults (editable in Settings — Phase 6)
  static const int defaultLowStockThreshold = 5;
  static const int defaultReminderHour = 10;
  static const int defaultReminderMinute = 0;

  // Auto follow-up offsets (days after a credit sale) — Phase 5
  static const List<int> followupOffsetsDays = [7, 14, 21, 28];

  // Dashboard due-age thresholds (Phase 5)
  static const int dueRecentMaxDays = 7;
  static const int dueMediumMaxDays = 30;

  // Document numbering prefixes (Phase 4)
  static const String invoicePrefix = 'INV';
  static const String receiptPrefix = 'RCP';

  // Misc
  static const int maxBulkImportRows = 5000;
  static const Duration searchDebounce = Duration(milliseconds: 300);
  static const Duration syncDebounce = Duration(seconds: 2);
}