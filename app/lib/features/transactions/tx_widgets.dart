import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Nguồn của giao dịch: ngân hàng / tiền mặt / ví / demo
String sourceLabel(Json tx) => switch (tx['source']) {
      'sepay' || 'email' => 'Ngân hàng',
      'demo' => 'Demo',
      _ => const {'momo': 'MoMo', 'zalopay': 'ZaloPay', 'other': 'Ví khác'}[tx['wallet']] ?? 'Tiền mặt',
    };

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// Một dòng giao dịch, dùng chung cho Dashboard và Lịch sử
class TxTile extends StatelessWidget {
  const TxTile({super.key, required this.tx, this.onTap});
  final Json tx;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final income = tx['direction'] == 'in';
    final pending = !income && tx['category_confirmed'] != true;
    final id = tx['category_id'];
    final text = Theme.of(context).textTheme;
    final big = largeText(context);
    final title = [if (tx['counterparty'] != null) '${income ? 'Từ' : 'Cho'} ${tx['counterparty']}', tx['note'] ?? tx['raw_content']]
        .whereType<String>()
        .join(' · ')
        .ifEmpty(store.categoryName(id));
    // Số tiền to, rõ (spec 12); tiền vào màu xanh kèm dấu "+" nên không chỉ dựa vào màu.
    // Chữ phóng to: số tiền xuống dưới tên thay vì chiếm chỗ bên phải.
    final amount = AmountText(tx['amount'],
        income: income, maxWidth: big ? double.infinity : 150, alignment: big ? Alignment.centerLeft : Alignment.centerRight);
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CategoryIcon(id, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: big ? 2 : 1, overflow: TextOverflow.ellipsis, style: text.bodyLarge),
                Text('${shortTime(tx['occurred_at'])} · ${pending ? 'chưa rõ nhóm' : store.categoryName(id)} · ${sourceLabel(tx)}',
                    style: text.bodySmall?.copyWith(color: pending ? attention : null)),
                if (big) amount,
              ]),
            ),
            if (!big) ...[const SizedBox(width: 8), amount],
          ]),
        ),
      ),
    );
  }
}

/// Sửa nhóm / ghi chú / xoá một giao dịch. Lưu xong Dashboard tự tải lại.
Future<void> showEditSheet(BuildContext context, Json tx) async {
  final changed = await showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, builder: (_) => _EditSheet(tx: tx));
  if (changed == true) await store.refresh();
}

class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.tx});
  final Json tx;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late int? _category = widget.tx['category_id'];
  late final _note = TextEditingController(text: widget.tx['note']);
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  Future<void> _save() => _run(() => api('PATCH', '/api/transactions/${widget.tx['id']}', {
        'category_id': _category,
        'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      }));

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Xoá khoản này?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Thôi')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Xoá')),
        ],
      ),
    );
    if (ok == true) await _run(() => api('DELETE', '/api/transactions/${widget.tx['id']}'));
  }

  @override
  Widget build(BuildContext context) {
    final tx = widget.tx;
    final income = tx['direction'] == 'in';
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Align(
            alignment: Alignment.centerLeft,
            child: AmountText(tx['amount'],
                income: income,
                style: Theme.of(context).textTheme.headlineSmall,
                maxWidth: double.infinity,
                alignment: Alignment.centerLeft),
          ),
          Text('${shortTime(tx['occurred_at'])} · ${sourceLabel(tx)}'
              '${tx['counterparty'] != null ? '\n${income ? 'Từ' : 'Người nhận'}: ${tx['counterparty']}' : ''}'
              '${tx['raw_content'] != null ? '\nNội dung: ${tx['raw_content']}' : ''}'),
          const SizedBox(height: 12),
          if (!income) ...[
            Text('Khoản này thuộc nhóm nào?', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in store.spendCategories)
                ChoiceChip(
                  avatar: Icon(categoryIconOf(c['id']), size: 18),
                  label: Text(c['name_vi']),
                  selected: _category == c['id'],
                  onSelected: (_) => setState(() => _category = c['id']),
                ),
            ]),
            const SizedBox(height: 12),
          ],
          TextField(controller: _note, decoration: const InputDecoration(labelText: 'Ghi chú')),
          if (_error != null)
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: const Text('Lưu')),
          TextButton(onPressed: _delete, child: const Text('Xoá khoản này')),
        ]),
      ),
    );
  }
}
