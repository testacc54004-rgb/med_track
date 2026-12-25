import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:med_track/app.dart';
import 'package:med_track/features/dashboard/providers/dashboard_provider.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('MedTrack shows Dashboard with 5 bottom tabs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // Override dashboard providers so the test never touches SQLite.
          dashboardTotalPendingProvider.overrideWith((ref) async => 0),
          dashboardDuesProvider.overrideWith((ref) async => []),
          dashboardStatsProvider.overrideWith(
            (ref) async => (customers: 0, products: 0, lowStock: 0),
          ),
          dashboardRecentSalesProvider.overrideWith((ref) async => []),
        ],
        child: const MedTrackApp(),
      ),
    );

    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.text('MedTrack'), findsOneWidget);
    expect(find.text('Total Pending'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('Products'), findsOneWidget);
    expect(find.text('Reminders'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });
}