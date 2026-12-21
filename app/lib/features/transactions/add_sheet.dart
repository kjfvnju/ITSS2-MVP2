import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/store.dart';
import '../../core/widgets.dart';

/// Nhập nhanh tiền mặt / ví điện tử, ≤ 3 thao tác: số tiền → (ghi chú) → Lưu (spec 11.3)
Future<void> showAddSheet(BuildContext context) =>
    showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => const AddSheet());

const _wallets = {'cash': 'Tiền mặt', 'momo': 'MoMo', 'zalopay': 'ZaloPay'};

class AddSheet extends StatefulWidget {
  const AddSheet({super.key});

  @override
  State<AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<AddSheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  bool _income = false;
  int? _category; // null = để server tự phân loại theo ghi chú
  bool _picked = false; // người dùng tự bấm chọn nhóm → không ghi đè bằng gợi ý nữa
  String _wallet = 'cash';
  bool _addToBudget = true;
  int? _budgetCategory; // null = cộng vào ngân sách tháng chung
  bool _busy = false;
  String? _error; // lỗi khi lưu (mạng, server): hiện cạnh nút Lưu
  String? _amountError; // lỗi ô số tiền: hiện ngay dưới ô
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// Gõ ghi chú → hỏi server nhóm gợi ý (từ điển + quy tắc đã học của mình)
  void _onNote(String text) {
    _debounce?.cancel();
    if (_picked || _income || text.trim().length < 2) return;
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      try {
        final r = await api('GET', '/api/classify?${Uri(queryParameters: {'text': text.trim()}).query}');
        if (mounted && !_picked) setState(() => _category = r['category_id']);
      } catch (_) {
        // không gợi ý được thì thôi, server vẫn tự phân loại khi lưu
      }
    });
  }

  Future<void> _save() async {
    final amount = int.tryParse(_amount.text);
    if (amount == null || amount <= 0) return setState(() => _amountError = 'Nhập số tiền nhé');
    setState(() => _busy = true);
    try {
      await api('POST', '/api/transactions', {
        'direction': _income ? 'in' : 'out',
        'amount': amount,
        if (!_income && _category != null) 'category_id': _category,
        'wallet': _wallet,
        if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
      });
      if (_income && _addToBudget) {
        await api('POST', '/api/budgets/add', {'amount': amount, 'category_id': _budgetCategory});
        await store.refresh();
      }
      if (mounted) Navigator.pop(context); // Dashboard tự cập nhật qua SSE
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, icon: Icon(Icons.arrow_upward), label: Text('Tiền ra')),
              ButtonSegment(value: true, icon: Icon(Icons.arrow_downward), label: Text('Tiền vào')),
            ],
            selected: {_income},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => _income = v.first),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: Theme.of(context).textTheme.headlineSmall,
            decoration: InputDecoration(
              labelText: 'Số tiền',
              suffixText: 'đ',
              errorText: _amountError,
              helperText: (int.tryParse(_amount.text) ?? 0) > 0 ? '= ${vnd(int.parse(_amount.text))}' : null,
            ),
            onChanged: (_) => setState(() => _amountError = null),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in [10, 20, 50, 100])
              ActionChip(
                label: Text('${k}k'),
                onPressed: () => setState(() {
                  _amount.text = '${k * 1000}';
                  _amountError = null;
                }),
              ),
          ]),
          TextField(
            controller: _note,
            decoration: InputDecoration(labelText: _income ? 'Từ đâu? (làm thêm, gia đình gửi…)' : 'Ghi chú (vd: cơm trưa, grab)'),
            maxLength: 200,
            onChanged: _onNote,
          ),
          if (!_income) ...[
            Text(_category == null ? 'Nhóm: để app tự đoán' : 'Nhóm (chạm để đổi)',
                style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final c in store.budgetCategories)
                ChoiceChip(
                  avatar: Icon(categoryIconOf(c['id']), size: 18),
                  label: Text(c['name_vi']),
                  selected: _category == c['id'],
                  onSelected: (_) => setState(() {
                    _category = c['id'];
                    _picked = true;
                  }),
                ),
            ]),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: [for (final w in _wallets.entries) ButtonSegment(value: w.key, label: Text(w.value))],
              selected: {_wallet},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _wallet = s.first),
            ),
          ] else ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Cộng vào ngân sách tháng này'),
              value: _addToBudget,
              onChanged: (v) => setState(() => _addToBudget = v),
            ),
            if (_addToBudget)
              DropdownButtonFormField<int?>(
                initialValue: _budgetCategory,
                decoration: const InputDecoration(labelText: 'Cộng thêm cho nhóm (không bắt buộc)'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Chỉ ngân sách chung')),
                  for (final c in store.budgetCategories)
                    DropdownMenuItem(value: c['id'] as int, child: Text(c['name_vi'])),
                ],
                onChanged: (v) => _budgetCategory = v,
              ),
          ],
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: error))),
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : _save, child: const Text('Lưu')),
        ]),
      ),
    );
  }
}
