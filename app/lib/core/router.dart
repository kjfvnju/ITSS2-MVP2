import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/admin/admin_page.dart';
import '../features/auth/login_page.dart';
import '../features/bank/bank_page.dart';
import '../features/budget/budget_page.dart';
import '../features/community/community_page.dart';
import '../features/community/new_post_page.dart';
import '../features/community/post_page.dart';
import '../features/dashboard/home_page.dart';
import '../features/demo/demo_page.dart';
import '../features/onboarding/onboarding_page.dart';
import '../features/quick_check/quick_check_page.dart';
import '../features/settings/settings_page.dart';
import '../features/stats/stats_page.dart';
import '../features/transactions/transactions_page.dart';
import '../features/weekly_review/review_page.dart';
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
            GoRoute(path: 'stats', builder: (context, state) => const StatsPage()),
            GoRoute(path: 'review', builder: (context, state) => const ReviewPage()),
            GoRoute(path: 'quick-check', builder: (context, state) => const QuickCheckPage()),
            GoRoute(path: 'demo', builder: (context, state) => const DemoPage()),
          ],
        ),
        GoRoute(
          path: '/transactions',
          builder: (context, state) => TransactionsPage(
            key: ValueKey(state.uri.query), // mở từ Dashboard / biểu đồ với nhóm khác → dựng lại bộ lọc
            category: int.tryParse(state.uri.queryParameters['category_id'] ?? ''),
            range: state.uri.queryParameters['range'],
          ),
        ),
        GoRoute(
          path: '/community',
          builder: (context, state) => CommunityPage(
            key: ValueKey(state.uri.query), // đổi bộ lọc qua URL → dựng lại danh sách
            difficulty: state.uri.queryParameters['difficulty_type'],
            amount: state.uri.queryParameters['amount_range'],
          ),
          routes: [
            GoRoute(
              path: 'new',
              builder: (context, state) => NewPostPage(difficulty: state.uri.queryParameters['difficulty_type']),
            ),
            GoRoute(path: 'post/:id', builder: (context, state) => PostPage(id: state.pathParameters['id']!)),
          ],
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsPage(),
          routes: [
            GoRoute(path: 'bank', builder: (context, state) => const BankPage()),
            GoRoute(path: 'admin', builder: (context, state) => const AdminPage()),
          ],
        ),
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
