import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/company.dart';
import '../../data/models/customer.dart';
import '../../data/models/product.dart';
import '../../features/admin/screens/admin_panel_screen.dart';
import '../../features/admin/screens/global_companies_admin_screen.dart';
import '../../features/admin/screens/global_company_medicines_admin_screen.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/screens/forgot_password_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/signup_screen.dart';
import '../../features/customers/screens/customer_detail_screen.dart';
import '../../features/customers/screens/customer_form_screen.dart';
import '../../features/customers/screens/customer_list_screen.dart';
import '../../features/dashboard/screens/dashboard_screen.dart';
import '../../features/invoices/screens/invoice_preview_screen.dart';
import '../../features/products/screens/company_list_screen.dart';
import '../../features/products/screens/company_medicines_screen.dart';
import '../../features/products/screens/product_detail_screen.dart';
import '../../features/products/screens/product_form_screen.dart';
import '../../features/products/screens/product_import_screen.dart';
import '../../features/reminders/screens/reminders_screen.dart';
import '../../features/sales/screens/new_sale_screen.dart';
import '../../features/sales/screens/photo_sale_screen.dart';
import '../../features/scanner/screens/barcode_scanner_screen.dart';
import '../../features/scanner/screens/bill_scanner_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../../shared/widgets/app_shell.dart';

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/dashboard',
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final authLocations = ['/login', '/signup', '/forgot-password'];

      if (!auth.initialized) return loc == '/splash' ? null : '/splash';
      if (!auth.isAuthenticated) {
        return authLocations.contains(loc) ? null : '/login';
      }
      if (auth.isAuthenticated && authLocations.contains(loc)) {
        return '/dashboard';
      }
      if (loc == '/splash') return '/dashboard';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const _SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/signup', builder: (_, _) => const SignupScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(shell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/dashboard', builder: (_, _) => const DashboardScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/customers', builder: (_, _) => const CustomerListScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/products', builder: (_, _) => const CompanyListScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/reminders', builder: (_, _) => const RemindersScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
          ]),
        ],
      ),
      GoRoute(
        path: '/company-medicines',
        builder: (context, state) =>
            CompanyMedicinesScreen(company: state.extra as Company),
      ),
      GoRoute(
        path: '/product-form',
        builder: (context, state) {
          if (state.extra is Product) {
            return ProductFormScreen(existing: state.extra as Product);
          }
          if (state.extra is Map) {
            final map = Map<String, String>.from(state.extra as Map);
            return ProductFormScreen(companyContext: map);
          }
          return const ProductFormScreen();
        },
      ),
      GoRoute(
        path: '/product-detail',
        builder: (context, state) =>
            ProductDetailScreen(product: state.extra as Product),
      ),
      GoRoute(
        path: '/customer-form',
        builder: (context, state) =>
            CustomerFormScreen(existing: state.extra as Customer?),
      ),
      GoRoute(
        path: '/customer-detail',
        builder: (context, state) =>
            CustomerDetailScreen(customer: state.extra as Customer),
      ),
      GoRoute(
        path: '/product-import',
        builder: (_, _) => const ProductImportScreen(),
      ),
      GoRoute(path: '/scanner', builder: (_, _) => const BarcodeScannerScreen()),
      GoRoute(path: '/photo-sale', builder: (_, _) => const PhotoSaleScreen()),
      GoRoute(path: '/quick-sale', builder: (_, _) => const PhotoSaleScreen()),
      GoRoute(path: '/bill-scan', builder: (_, _) => const BillScannerScreen()),
      GoRoute(
        path: '/new-sale',
        builder: (context, state) =>
            NewSaleScreen(initialCustomer: state.extra as Customer?),
      ),
      GoRoute(
        path: '/invoice-preview',
        builder: (context, state) =>
            InvoicePreviewScreen(args: state.extra as InvoicePreviewArgs),
      ),
      GoRoute(
        path: '/admin-panel',
        builder: (_, _) => const AdminPanelScreen(),
      ),
      GoRoute(
        path: '/admin-global-companies',
        builder: (_, _) => const GlobalCompaniesAdminScreen(),
      ),
      GoRoute(
        path: '/admin-company-medicines',
        builder: (context, state) =>
            GlobalCompanyMedicinesAdminScreen(company: state.extra as Company),
      ),
    ],
  );
});