import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../transactions/add_sheet.dart';
import '../transactions/tx_widgets.dart';

/// S3 Dashboard (spec 12)
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final s = store.summary;
          return Scaffold(
            appBar: AppBar(title: const Text('AnTâm Wallet')),
            floatingActionButton: FloatingActionButton(
              tooltip: 'Ghi nhanh',
              onPressed: () => showAddSheet(context),
              child: const Icon(Icons.add),
            ),
            body: s == null
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: store.refresh,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      children: _content(context, s),
                    ),
                  ),
          );
        },
      );

  List<Widget> _content(BuildContext context, Json s) {
    final text = Theme.of(context).textTheme;
    final num total = s['budget_total'], remaining = s['remaining_month'];
    final cats = List<Json>.from(s['categories']);
    final warn = cats.where((c) => c['status'] != 'ok').toList();
    return [
      if (total == 0)
        Card(
          child: ListTile(
            leading: const Text('🌱', style: TextStyle(fontSize: 28)),
            title: const Text('Đặt ngân sách tháng để app tính giúp bạn nhé'),
            trailing: FilledButton(onPressed: () => context.go('/onboarding'), child: const Text('Bắt đầu')),
          ),
        ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(total == 0 ? 'Đã chi tháng này' : 'Còn lại tháng này', style: text.titleSmall),
            const SizedBox(height: 4),
            if (total == 0)
              Text(vnd(s['spent_month']), style: text.displaySmall)
            else if (remaining >= 0)
              Text(vnd(remaining), style: text.displaySmall?.copyWith(color: good, fontWeight: FontWeight.w600))
            else // spec 13: không hiện số âm đỏ
              Text('Vượt ${vnd(remaining)} so với kế hoạch', style: text.titleLarge?.copyWith(color: attention)),
            if (total > 0) Text('Đã chi ${vnd(s['spent_month'])} / ${vnd(total)}'),
          ]),
        ),
      ),
      Row(children: [
        Expanded(child: _stat(context, '🛡️ An toàn mỗi ngày', vnd(s['safe_per_day']), 'còn ${s['days_left']} ngày tới kỳ nhận tiền')),
        Expanded(child: _stat(context, '📅 Tuần này đã chi', vnd(s['spent_week']), 'từ thứ Hai')),
      ]),
      if (warn.isNotEmpty) _warning(context, warn),
      if (store.pending != null) _PendingCard(tx: store.pending!),
      if (cats.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 0, 0),
          child: Row(children: [
            Expanded(child: Text('Theo nhóm', style: text.titleMedium)),
            TextButton(onPressed: () => context.go('/budget'), child: const Text('Ngân sách')),
          ]),
        ),
        for (final c in cats) _categoryBar(context, c),
      ],
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 0, 8),
        child: Text('Gần đây', style: text.titleMedium),
      ),
      if (store.recent.isEmpty)
        const Padding(padding: EdgeInsets.all(16), child: Text('Chưa có khoản nào. Bấm + để ghi khoản đầu tiên.')),
      for (final tx in store.recent) TxTile(tx: tx, onTap: () => showEditSheet(context, tx)),
    ];
  }

  /// Nhóm sắp vượt / đã vượt: màu cam, lời nhẹ nhàng, có nút "Điều chỉnh" (spec 13)
  Widget _warning(BuildContext context, List<Json> warn) => Card(
        color: attention.withValues(alpha: 0.12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final c in warn)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(c['status'] == 'over'
                    ? '${store.categoryIcon(c['category_id'])} ${store.categoryName(c['category_id'])} đã hơi vượt dự kiến '
                        '${vnd(c['spent'] - c['budget'])}'
                    : '${store.categoryIcon(c['category_id'])} ${store.categoryName(c['category_id'])} sắp chạm hạn mức, '
                        'còn ${vnd(c['remaining'])}'),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(onPressed: () => context.go('/budget'), child: const Text('Điều chỉnh')),
            ),
          ]),
        ),
      );

  Widget _stat(BuildContext context, String label, String value, String sub) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: Theme.of(context).textTheme.labelLarge),
            Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
            Text(sub, style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      );

  Widget _categoryBar(BuildContext context, Json c) {
    final num budget = c['budget'], spent = c['spent'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${store.categoryIcon(c['category_id'])} ${store.categoryName(c['category_id'])}')),
          Text(budget > 0 ? '${vnd(spent)} / ${vnd(budget)}' : '${vnd(spent)} · chưa đặt ngân sách',
              style: Theme.of(context).textTheme.bodySmall),
        ]),
        const SizedBox(height: 4),
        progressBar(budget, spent, c['status']),
      ]),
    );
  }
}

/// Thanh đã chi / hạn mức. Xanh lúc bình thường, cam khi sắp vượt / đã vượt / chưa đặt hạn mức.
Widget progressBar(num budget, num spent, String? status) => LinearProgressIndicator(
      value: budget > 0 ? min(1, spent / budget) : 1,
      color: status == 'ok' && budget > 0 ? good : attention,
      backgroundColor: Colors.black12,
      minHeight: 6,
      borderRadius: BorderRadius.circular(3),
    );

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
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('🤔 Khoản này thuộc nhóm nào?', style: Theme.of(context).textTheme.titleSmall),
            Text('${vnd(tx['amount'])} · ${tx['note'] ?? tx['raw_content'] ?? ''} · ${shortTime(tx['occurred_at'])}'),
            if (store.summary!['pending_count'] > 1)
              Text('còn ${store.summary!['pending_count'] - 1} khoản khác', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final c in store.budgetCategories)
                ActionChip(label: Text('${c['icon']} ${c['name_vi']}'), onPressed: () => _pick(context, c['id'])),
            ]),
          ]),
        ),
      );
}
