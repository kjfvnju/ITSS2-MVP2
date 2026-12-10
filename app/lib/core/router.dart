import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/login_page.dart';
import '../features/budget/budget_page.dart';
import '../features/dashboard/home_page.dart';
import '../features/onboarding/onboarding_page.dart';
import '../features/settings/settings_page.dart';
import 'auth.dart';

final rootKey = GlobalKey<NavigatorState>();

/// 4 tab của thanh điều hướng (spec 12)
const _tabs = [
  ('/', Icons.home_outlined, 'Trang chủ'),
  ('/transactions', Icons.receipt_long_outlined, 'Lịch sử'),
  ('/community', Icons.forum_outlined, 'Cộng đồng'),
  ('/settings', Icons.settings_outlined, 'Cài đặt'),
];

final router = GoRouter(
  navigatorKey: rootKey,
  refreshListenable: auth,
  redirect: (context, state) {
    final atLogin = state.matchedLocation == '/login';
    if (auth.user == null) return atLogin ? null : '/login';
    return atLogin ? '/' : null;
  },
  routes: [
    ShellRoute(
      builder: (context, state, child) => _Shell(location: state.matchedLocation, child: child),
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const HomePage(),
          routes: [
            GoRoute(path: 'onboarding', builder: (context, state) => const OnboardingPage()),
            GoRoute(path: 'budget', builder: (context, state) => const BudgetPage()),
          ],
        ),
        // ponytail: 2 tab dưới là khung chờ, màn hình thật làm ở task No.13 (Cộng đồng) và No.14 (Lịch sử)
        GoRoute(path: '/transactions', builder: (context, state) => const _Soon('Lịch sử')),
        GoRoute(path: '/community', builder: (context, state) => const _Soon('Đồng cảnh ngộ')),
        GoRoute(path: '/settings', builder: (context, state) => const SettingsPage()),
      ],
    ),
    GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
  ],
);

class _Shell extends StatelessWidget {
  const _Shell({required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final i = _tabs.indexWhere((t) => t.$1 != '/' && location.startsWith(t.$1));
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: i < 0 ? 0 : i,
        onDestinationSelected: (i) => context.go(_tabs[i].$1),
        destinations: [for (final t in _tabs) NavigationDestination(icon: Icon(t.$2), label: t.$3)],
      ),
    );
  }
}

class _Soon extends StatelessWidget {
  const _Soon(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: const Center(child: Text('🌱 Màn hình này đang được làm, sắp có nhé.')),
      );
}
