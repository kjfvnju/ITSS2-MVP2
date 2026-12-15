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
              ListTile(
                leading: const Icon(Icons.account_balance),
                title: const Text('Liên kết ngân hàng'),
                subtitle: const Text('Qua SePay (MB, BIDV, ACB…) hoặc email biên lai Vietcombank. Chỉ đọc, không chuyển tiền.'),
                onTap: () => context.go('/settings/bank'),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.edit_note),
                title: const Text('Nhắc ghi chép'),
                subtitle: Text(u['reminder_enabled'] == true
                    ? 'Nhắc nhẹ trên Trang chủ lúc ${u['reminder_time']} nếu hôm đó chưa ghi khoản nào'
                    : 'Tắt. Bật nếu bạn muốn được nhắc mỗi ngày'),
                value: u['reminder_enabled'] == true,
                onChanged: (v) => _set(context, {'reminder_enabled': v}),
              ),
              if (u['reminder_enabled'] == true)
                ListTile(
                  leading: const SizedBox(width: 24),
                  title: const Text('Giờ nhắc'),
                  trailing: Text('${u['reminder_time']}', style: Theme.of(context).textTheme.titleMedium),
                  onTap: () async {
                    final [h, m] = '${u['reminder_time']}'.split(':').map(int.parse).toList();
                    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: h, minute: m));
                    if (t != null && context.mounted) {
                      String two(int n) => n.toString().padLeft(2, '0');
                      await _set(context, {'reminder_time': '${two(t.hour)}:${two(t.minute)}'});
                    }
                  },
                ),
              SwitchListTile(
                secondary: const Icon(Icons.account_balance_wallet_outlined),
                title: const Text('Không tính khoản nạp ví vào tổng chi'),
                subtitle: const Text('Bật nếu bạn tự ghi các khoản tiêu bằng MoMo/ZaloPay, để không bị đếm hai lần'),
                value: u['exclude_topup'] == true,
                onChanged: (v) => _set(context, {'exclude_topup': v}),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.science_outlined),
                title: const Text('Chế độ Demo'),
                subtitle: const Text('Giả lập giao dịch ngân hàng, không cần liên kết thật'),
                value: u['demo_mode'] == true,
                onChanged: (v) => _set(context, {'demo_mode': v}),
              ),
              if (u['role'] == 'admin')
                ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: const Text('Kiểm duyệt cộng đồng'),
                  onTap: () => context.go('/settings/admin'),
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
