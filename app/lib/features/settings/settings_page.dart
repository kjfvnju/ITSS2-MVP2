import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api.dart';
import '../../core/auth.dart';

/// S11 Cài đặt
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _set(BuildContext context, Map<String, Object> patch) async {
    try {
      await api('PATCH', '/api/me', patch);
      await auth.load();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Cài đặt')),
        body: ListenableBuilder(
          listenable: auth,
          builder: (context, _) {
            final u = auth.user;
            if (u == null) return const SizedBox();
            return ListView(children: [
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(u['display_name'] ?? u['email']),
                subtitle: Text('${u['email']}\nTên ẩn danh khi bạn chia sẻ trong cộng đồng: ${u['anon_alias']}'),
                isThreeLine: true,
              ),
              ListTile(
                leading: const Icon(Icons.savings_outlined),
                title: const Text('Ngân sách & ngày nhận tiền'),
                onTap: () => context.go('/onboarding'),
              ),
              // ponytail: màn hình liên kết làm ở task No.16 → tạm khoá lối vào
              const ListTile(
                enabled: false,
                leading: Icon(Icons.account_balance),
                title: Text('Liên kết ngân hàng'),
                subtitle: Text('Sắp có: SePay (MB, BIDV, ACB…) và email biên lai Vietcombank'),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.account_balance_wallet_outlined),
                title: const Text('Không tính khoản nạp ví vào tổng chi'),
                subtitle: const Text('Bật nếu bạn tự ghi các khoản tiêu bằng MoMo/ZaloPay, để không bị đếm hai lần'),
                value: u['exclude_topup'] == true,
                onChanged: (v) => _set(context, {'exclude_topup': v}),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Đăng xuất'),
                onTap: auth.logout,
              ),
            ]);
          },
        ),
      );
}
