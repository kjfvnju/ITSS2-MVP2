import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../dashboard/home_page.dart';

/// Ngân sách: còn lại theo tuần / tháng từng nhóm, chuyển hạn mức giữa các nhóm (spec 9.2)
class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key});

  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  bool _week = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Ngân sách'),
          actions: [
            TextButton(onPressed: () => context.go('/onboarding'), child: const Text('Sửa hạn mức')),
          ],
        ),
        body: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final s = store.summary;
            if (s == null) return const Center(child: CircularProgressIndicator());
            final cats = List<Json>.from(s['categories']).where((c) => c['budget'] > 0 || c['spent'] > 0).toList();
            final p = _week ? 'week_' : '';
            return ListView(padding: const EdgeInsets.all(16), children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Tuần này')),
                  ButtonSegment(value: false, label: Text('Tháng này')),
                ],
                selected: {_week},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setState(() => _week = v.first),
              ),
              if (_week)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Hạn mức tuần = hạn mức tháng chia theo số ngày, tính từ thứ Hai.', style: TextStyle(fontSize: 12)),
                ),
              const SizedBox(height: 8),
              if (cats.isEmpty)
                const Padding(padding: EdgeInsets.all(16), child: Text('Chưa đặt ngân sách. Bấm "Sửa hạn mức" để bắt đầu nhé.')),
              for (final c in cats) _row(context, c, c['${p}budget'], c['${p}spent'], c['${p}remaining'], c['${p}status']),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Chuyển hạn mức giữa các nhóm'),
                onPressed: cats.any((c) => c['budget'] > 0) ? () => _transfer(context, cats) : null,
              ),
            ]);
          },
        ),
      );

  Widget _row(BuildContext context, Json c, num budget, num spent, num remaining, String status) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('${store.categoryIcon(c['category_id'])} ${store.categoryName(c['category_id'])}'
                    '${c['is_essential'] == true ? ' · cần thiết' : ''}'),
              ),
              Text(
                budget == 0 ? 'chưa đặt' : remaining >= 0 ? 'còn ${vnd(remaining)}' : 'vượt ${vnd(remaining)}',
                style: TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 16, color: budget > 0 && status == 'ok' ? good : attention),
              ),
            ]),
            const SizedBox(height: 6),
            progressBar(budget, spent, status),
            const SizedBox(height: 4),
            Text('Đã chi ${vnd(spent)}${budget > 0 ? ' / ${vnd(budget)}' : ''}', style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      );

  Future<void> _transfer(BuildContext context, List<Json> cats) async {
    final done = await showDialog<bool>(context: context, builder: (_) => _TransferDialog(cats: cats));
    if (done == true) await store.refresh();
  }
}

class _TransferDialog extends StatefulWidget {
  const _TransferDialog({required this.cats});
  final List<Json> cats;

  @override
  State<_TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends State<_TransferDialog> {
  int? _from, _to;
  final _amount = TextEditingController();
  String? _error;

  Future<void> _save() async {
    final amount = int.tryParse(_amount.text) ?? 0;
    if (_from == null || _to == null || amount <= 0) return setState(() => _error = 'Chọn 2 nhóm và nhập số tiền nhé');
    try {
      await api('POST', '/api/budgets/transfer', {'from': _from, 'to': _to, 'amount': amount});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final from = widget.cats.where((c) => c['budget'] > 0);
    return AlertDialog(
      title: const Text('Chuyển hạn mức'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<int>(
          decoration: const InputDecoration(labelText: 'Lấy bớt từ nhóm'),
          items: [
            for (final c in from)
              DropdownMenuItem(
                value: c['category_id'] as int,
                child: Text('${store.categoryName(c['category_id'])} (còn ${vnd(c['remaining'] > 0 ? c['remaining'] : 0)})'),
              ),
          ],
          onChanged: (v) => _from = v,
        ),
        DropdownButtonFormField<int>(
          decoration: const InputDecoration(labelText: 'Thêm cho nhóm'),
          items: [
            for (final c in store.budgetCategories)
              DropdownMenuItem(value: c['id'] as int, child: Text('${c['icon']} ${c['name_vi']}')),
          ],
          onChanged: (v) => _to = v,
        ),
        TextField(
          controller: _amount,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: 'Số tiền', suffixText: 'đ'),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: attention))),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Thôi')),
        FilledButton(onPressed: _save, child: const Text('Chuyển')),
      ],
    );
  }
}
