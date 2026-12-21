import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api.dart';
import '../../core/auth.dart';
import '../../core/format.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../transactions/add_sheet.dart';
import '../transactions/tx_widgets.dart';

/// S3 Dashboard (spec 12). Thứ bậc: số còn lại → hành động nhanh → việc cần xem → theo nhóm → gần đây.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([store, auth]),
        builder: (context, _) {
          final s = store.summary;
          return Scaffold(
            appBar: AppBar(title: const Text('AnTâm Wallet'), actions: [
              if (auth.user?['demo_mode'] == true)
                IconButton(
                    tooltip: 'Chế độ Demo',
                    icon: const Icon(Icons.science_outlined),
                    onPressed: () => context.go('/demo')),
            ]),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => showAddSheet(context),
              icon: const Icon(Icons.add),
              label: const Text('Ghi nhanh'),
            ),
            body: s == null
                ? (store.loadError
                    ? Center(child: ErrorRetry(onRetry: store.refresh))
                    : const Center(child: CircularProgressIndicator()))
                : RefreshIndicator(
                    onRefresh: store.refresh,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 104), // chừa chỗ cho nút Ghi nhanh
                      children: _content(context, s),
                    ),
                  ),
          );
        },
      );

  List<Widget> _content(BuildContext context, Json s) {
    final cats = List<Json>.from(s['categories']);
    final warn = cats.where((c) => c['status'] != 'ok').toList();
    final todo = <Widget>[
      if (_remind(s)) _reminder(context),
      if (warn.isNotEmpty) _warning(context, warn),
      if (store.pending != null) _PendingCard(tx: store.pending!),
    ];
    return [
      if (store.loadError)
        const Padding(
          padding: EdgeInsets.only(bottom: 4),
          child: Text('Đang hiện số liệu lần trước, chưa cập nhật được.', style: TextStyle(fontSize: 12, color: inkMuted)),
        ),
      _hero(context, s),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            icon: const Icon(Icons.eco_outlined, size: 20),
            label: const Text('Chi bất ngờ', maxLines: 2, textAlign: TextAlign.center),
            onPressed: () => context.go('/quick-check'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            icon: const Icon(Icons.bar_chart, size: 20),
            label: const Text('Biểu đồ', maxLines: 2, textAlign: TextAlign.center),
            onPressed: () => context.go('/stats'),
          ),
        ),
      ]),
      if (todo.isNotEmpty) ...[const SectionHeader('Cần bạn xem'), ...todo],
      if (cats.isNotEmpty) ...[
        SectionHeader('Theo nhóm', action: 'Ngân sách', onAction: () => context.go('/budget')),
        Card(
          child: Column(children: [for (final c in cats) _categoryRow(context, c)]),
        ),
      ],
      SectionHeader('Gần đây', action: store.recent.isEmpty ? null : 'Xem tất cả', onAction: () => context.go('/transactions')),
      if (store.recent.isEmpty)
        const EmptyState(icon: Icons.receipt_long_outlined, message: 'Chưa có khoản nào. Bấm "Ghi nhanh" để ghi khoản đầu tiên.')
      else
        Card(
          child: Column(children: [for (final tx in store.recent) TxTile(tx: tx, onTap: () => showEditSheet(context, tx))]),
        ),
    ];
  }

  /// Số quan trọng nhất: còn lại tháng này (hoặc đã chi, khi chưa đặt ngân sách) + 2 số phụ
  Widget _hero(BuildContext context, Json s) {
    final text = Theme.of(context).textTheme;
    final num total = s['budget_total'], remaining = s['remaining_month'];
    final heroLabel = total == 0 ? 'Đã chi tháng này' : 'Còn lại tháng này';
    final heroValue = total == 0 ? s['spent_month'] : remaining;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            label: remaining < 0 && total > 0
                ? 'Tháng này vượt ${vnd(remaining)} so với kế hoạch'
                : '$heroLabel ${vnd(heroValue)}',
            excludeSemantics: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(heroLabel, style: text.bodyMedium?.copyWith(color: inkMuted)),
              const SizedBox(height: 4),
              if (total > 0 && remaining < 0) // spec 13: không hiện số âm, không đỏ
                Text('Vượt ${vnd(remaining)} so với kế hoạch', style: text.titleLarge?.copyWith(color: attention))
              else
                bigNumber(vnd(heroValue), text.displaySmall?.copyWith(color: total == 0 ? ink : good)),
            ]),
          ),
          if (total > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: progressBar(total, s['spent_month'], s['status']),
            ),
          if (total > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Đã chi ${vnd(s['spent_month'])} / ${vnd(total)}', style: text.bodySmall),
            ),
          if (total == 0) ...[
            const SizedBox(height: 8),
            Text('Đặt ngân sách tháng để app tính giúp bạn còn lại bao nhiêu.', style: text.bodySmall),
            const SizedBox(height: 8),
            FilledButton(onPressed: () => context.go('/onboarding'), child: const Text('Đặt ngân sách')),
          ],
          const Divider(height: 24),
          Row(children: [
            Expanded(child: _stat(context, 'An toàn mỗi ngày', vnd(s['safe_per_day']), 'còn ${s['days_left']} ngày tới kỳ nhận tiền')),
            const SizedBox(width: 12),
            Expanded(child: _stat(context, 'Tuần này đã chi', vnd(s['spent_week']), 'từ thứ Hai')),
          ]),
        ]),
      ),
    );
  }

  Widget _stat(BuildContext context, String label, String value, String sub) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: '$label $value, $sub',
      excludeSemantics: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: text.bodySmall),
        bigNumber(value, text.titleLarge),
        Text(sub, style: text.bodySmall),
      ]),
    );
  }

  /// Nhóm sắp vượt / đã vượt: nền cam nhạt, chữ đậm, có nút "Điều chỉnh" (spec 13)
  Widget _warning(BuildContext context, List<Json> warn) => Card(
        color: attentionSoft,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final c in warn)
              Padding(
                padding: const EdgeInsets.only(bottom: 4, right: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: ExcludeSemantics(child: Icon(Icons.info_outline, size: 18, color: attention)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      c['status'] == 'over'
                          ? '${store.categoryName(c['category_id'])} đã hơi vượt dự kiến ${vnd(c['spent'] - c['budget'])}'
                          : '${store.categoryName(c['category_id'])} sắp chạm hạn mức, còn ${vnd(c['remaining'])}',
                      style: const TextStyle(color: attention),
                    ),
                  ),
                ]),
              ),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => context.go('/quick-check'), child: const Text('Đánh giá nhanh')),
              TextButton(onPressed: () => context.go('/budget'), child: const Text('Điều chỉnh')),
            ]),
          ]),
        ),
      );

  Widget _categoryRow(BuildContext context, Json c) {
    final num budget = c['budget'], spent = c['spent'];
    final name = store.categoryName(c['category_id']);
    return InkWell(
      onTap: () => context.go('/transactions?category_id=${c['category_id']}'), // chạm → lịch sử nhóm này
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          CategoryIcon(c['category_id']),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Wrap: chữ to thì nhãn trạng thái xuống dòng, không ép mất tên nhóm
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(name, style: Theme.of(context).textTheme.titleSmall),
                if (budget > 0) StatusPill(c['status']),
              ]),
              const SizedBox(height: 6),
              progressBar(budget, spent, c['status']),
              const SizedBox(height: 4),
              Text(budget > 0 ? 'Đã chi ${vnd(spent)} / ${vnd(budget)}' : 'Đã chi ${vnd(spent)}',
                  style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ]),
      ),
    );
  }

  /// Nhắc ghi chép (No.19): đã bật, hôm nay chưa ghi khoản nào, đã tới giờ hẹn. Chỉ một dòng, không trách móc.
  bool _remind(Json s) {
    final u = auth.user;
    if (u?['reminder_enabled'] != true || s['logged_today'] == true) return false;
    final [h, m] = '${u!['reminder_time']}'.split(':').map(int.parse).toList();
    final now = TimeOfDay.now();
    return now.hour * 60 + now.minute >= h * 60 + m;
  }

  Widget _reminder(BuildContext context) => Card(
        color: primarySoft,
        child: ListTile(
          leading: const ExcludeSemantics(child: Icon(Icons.edit_note, color: primary)),
          title: const Text('Hôm nay có khoản nào cần ghi không?'),
          subtitle: const Text('Ghi một chút thôi cũng được, không có thì bỏ qua nhé.'),
          trailing: TextButton(onPressed: () => showAddSheet(context), child: const Text('Ghi')),
        ),
      );
}

/// "Khoản này thuộc nhóm nào?" – một chạm là xong (spec 11.2)
class _PendingCard extends StatelessWidget {
  const _PendingCard({required this.tx});
  final Json tx;

  Future<void> _pick(BuildContext context, int id) async {
    try {
      await api('PATCH', '/api/transactions/${tx['id']}', {'category_id': id});
      await store.refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const ExcludeSemantics(child: Icon(Icons.help_outline, color: primary)),
            const SizedBox(width: 8),
            Expanded(child: Text('Khoản này thuộc nhóm nào?', style: text.titleSmall)),
          ]),
          const SizedBox(height: 4),
          Text('${vnd(tx['amount'])} · ${tx['note'] ?? tx['raw_content'] ?? ''} · ${shortTime(tx['occurred_at'])}'),
          if (store.summary!['pending_count'] > 1)
            Text('còn ${store.summary!['pending_count'] - 1} khoản khác', style: text.bodySmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in store.budgetCategories)
              ActionChip(
                avatar: Icon(categoryIconOf(c['id']), size: 18, color: primary),
                label: Text(c['name_vi']),
                onPressed: () => _pick(context, c['id']),
              ),
          ]),
        ]),
      ),
    );
  }
}
