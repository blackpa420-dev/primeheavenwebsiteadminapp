// Prime Heaven Admin — native Flutter app.
//
// Opens straight into the console: NO login screen (Jabir's decision —
// personal use, only he runs it). The shell is the navy sidebar from the
// web Admin App: permanent panel on wide screens, drawer on phones.
// 15 sections in 6 groups, same as the web admin.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'theme.dart';
import 'widgets/common.dart';
import 'screens/dashboard_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/products_screen.dart';
import 'screens/categories_screen.dart';
import 'screens/customers_screen.dart';
import 'screens/payments_screen.dart';
import 'screens/coupons_screen.dart';
import 'screens/expenses_screen.dart';
import 'screens/homepage_screen.dart';
import 'screens/delivery_screen.dart';
import 'screens/reviews_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/engagement_screen.dart';
import 'screens/settings_screen.dart';

void main() {
  runApp(const PrimeHeavenAdminApp());
}

class PrimeHeavenAdminApp extends StatelessWidget {
  const PrimeHeavenAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Prime Heaven Admin',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      home: const AdminShell(),
    );
  }
}

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  String _current = 'dashboard';
  int? _openOrderId;
  final List<String> _history = [];

  void _navigate(String id) {
    if (id == _current) return;
    setState(() {
      _history.add(_current);
      _current = id;
      if (id != 'orders') _openOrderId = null;
    });
  }

  void _handleBack() {
    if (_history.isNotEmpty) {
      setState(() => _current = _history.removeLast());
    } else if (_current != 'dashboard') {
      setState(() => _current = 'dashboard');
    } else {
      SystemNavigator.pop();
    }
  }

  Widget _buildScreen() {
    switch (_current) {
      case 'dashboard':
        return DashboardScreen(
          onOpenOrder: (id) {
            setState(() => _openOrderId = id);
            _navigate('orders');
          },
        );
      case 'orders':
        return OrdersScreen(
          openOrderId: _openOrderId,
          onOrderOpened: () {
            setState(() => _openOrderId = null);
          },
        );
      case 'products':
        return const ProductsScreen();
      case 'categories':
        return const CategoriesScreen();
      case 'customers':
        return const CustomersScreen();
      case 'payments':
        return const PaymentsScreen();
      case 'coupons':
        return const CouponsScreen();
      case 'expenses':
        return const ExpensesScreen();
      case 'homepage':
        return const HomepageScreen();
      case 'delivery':
        return const DeliveryScreen();
      case 'reviews':
        return const ReviewsScreen();
      case 'chat':
        return const ChatScreen();
      case 'notifications':
        return const NotificationsScreen();
      case 'engagement':
        return const EngagementScreen();
      case 'settings':
        return const SettingsScreen();
      default:
        return const DashboardScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: AdminScaffold(
        current: _current,
        onNavigate: _navigate,
        body: _buildScreen(),
      ),
    );
  }
}
