import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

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
            if (s == null) {
              return Center(child: store.loadError ? ErrorRetry(onRetry: store.refresh) : const CircularProgressIndicator());
            }
            final cats = List<Json>.from(s['categories']).where((c) => c['budget'] > 0 || c['spent'] > 0).toList();
            final p = _week ? 'week_' : '';
            if (cats.isEmpty) {
              return EmptyState(
                icon: Icons.savings_outlined,
                message: 'Chưa đặt ngân sách. Đặt hạn mức cho từng nhóm để app theo dõi giúp bạn nhé.',
                action: 'Đặt ngân sách',
                onAction: () => context.go('/onboarding'),
              );
            }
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
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Hạn mức tuần = hạn mức tháng chia theo số ngày, tính từ thứ Hai.',
                      style: Theme.of(context).textTheme.bodySmall),
                ),
              const SizedBox(height: 8),
              Card(
                child: Column(children: [
                  for (final c in cats) _row(context, c, c['${p}budget'], c['${p}spent'], c['${p}remaining'], c['${p}status']),
                ]),
              ),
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

  Widget _row(BuildContext context, Json c, num budget, num spent, num remaining, String status) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CategoryIcon(c['category_id']),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(store.categoryName(c['category_id']), style: text.titleSmall, overflow: TextOverflow.ellipsis),
              ),
              if (budget > 0)
                Text(remaining >= 0 ? 'còn ${vnd(remaining)}' : 'vượt ${vnd(remaining)}',
                    style: text.titleSmall?.copyWith(color: status == 'ok' ? good : attention)),
            ]),
            if (c['is_essential'] == true || budget > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(spacing: 8, runSpacing: 4, children: [
                  if (budget > 0) StatusPill(status),
                  if (c['is_essential'] == true) Text('Cần thiết', style: text.labelMedium),
                ]),
              ),
            const SizedBox(height: 8),
            progressBar(budget, spent, status),
            const SizedBox(height: 4),
            Text('Đã chi ${vnd(spent)}${budget > 0 ? ' / ${vnd(budget)}' : ''}', style: text.bodySmall),
          ]),
        ),
      ]),
    );
  }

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
  // Lỗi gắn với từng ô (hiện ngay dưới ô); _error: lỗi khi gửi (vd không đủ hạn mức)
  String? _fromError, _toError, _amountError, _error;

  Future<void> _save() async {
    final amount = int.tryParse(_amount.text) ?? 0;
    setState(() {
      _fromError = _from == null ? 'Chọn nhóm lấy bớt' : null;
      _toError = _to == null
          ? 'Chọn nhóm thêm vào'
          : _to == _from
              ? 'Chọn nhóm khác với nhóm lấy bớt'
              : null;
      _amountError = amount <= 0 ? 'Nhập số tiền nhé' : null;
      _error = null;
    });
    if (_fromError != null || _toError != null || _amountError != null) return;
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
    final amount = int.tryParse(_amount.text) ?? 0;
    return AlertDialog(
      title: const Text('Chuyển hạn mức'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<int>(
            isExpanded: true,
            decoration: InputDecoration(labelText: 'Lấy bớt từ nhóm', errorText: _fromError),
            items: [
              for (final c in from)
                DropdownMenuItem(
                  value: c['category_id'] as int,
                  child: Text('${store.categoryName(c['category_id'])} (còn ${vnd(c['remaining'] > 0 ? c['remaining'] : 0)})',
                      overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() {
              _from = v;
              _fromError = null;
            }),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            isExpanded: true,
            decoration: InputDecoration(labelText: 'Thêm cho nhóm', errorText: _toError),
            items: [
              for (final c in store.budgetCategories)
                DropdownMenuItem(value: c['id'] as int, child: Text(c['name_vi'], overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() {
              _to = v;
              _toError = null;
            }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Số tiền',
              suffixText: 'đ',
              errorText: _amountError,
              helperText: amount > 0 ? '= ${vnd(amount)}' : null,
            ),
            onChanged: (_) => setState(() => _amountError = null),
          ),
          if (_error != null)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: attention))),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Thôi')),
        FilledButton(onPressed: _save, child: const Text('Chuyển')),
      ],
    );
  }
}
