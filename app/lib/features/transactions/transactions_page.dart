import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'add_sheet.dart';
import 'tx_widgets.dart';

/// S4 Lịch sử: lọc tuần / tháng / nhóm, tổng tiền của bộ lọc, sửa nhóm và ghi chú (spec 12)
class TransactionsPage extends StatefulWidget {
  const TransactionsPage({super.key, this.category, this.range});
  final int? category;
  final String? range;

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  late String _range = widget.range ?? 'month';
  late int? _category = widget.category;
  List<Json> _items = [];
  Json? _sum;
  bool _hasMore = false;
  bool _loading = true;
  static const _page = 50;

  @override
  void initState() {
    super.initState();
    _load();
    store.addListener(_reload); // giao dịch mới / đổi nhóm ở nơi khác → tải lại
  }

  @override
  void dispose() {
    store.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (!_loading) _load();
  }

  Map<String, String> get _filter {
    final now = DateTime.now();
    final from = switch (_range) {
      'week' => ymd(now.subtract(Duration(days: now.weekday - 1))),
      'month' => ymd(DateTime(now.year, now.month)),
      _ => null,
    };
    return {'from': ?from, if (_category != null) 'category_id': '$_category'};
  }

  Future<void> _load({bool more = false}) async {
    setState(() => _loading = true);
    final q = {
      ..._filter,
      'limit': '$_page',
      if (more && _items.isNotEmpty) 'before': _items.last['occurred_at'] as String,
    };
    try {
      final r = await Future.wait([
        api('GET', '/api/transactions?${Uri(queryParameters: q).query}'),
        if (!more) api('GET', '/api/transactions/sum?${Uri(queryParameters: _filter).query}'),
      ]);
      final rows = List<Json>.from(r[0]);
      if (!mounted) return;
      setState(() {
        _items = more ? [..._items, ...rows] : rows;
        if (!more) _sum = Json.from(r[1]);
        _hasMore = rows.length == _page;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _sum;
    final period = {'week': 'tuần này', 'month': 'tháng này', 'all': 'từ trước tới nay'}[_range];
    return Scaffold(
      appBar: AppBar(title: const Text('Lịch sử')),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // 2 hàng để vừa khổ 360px: kỳ (Tuần/Tháng/Tất cả) rồi nhóm
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'week', label: Text('Tuần')),
                ButtonSegment(value: 'month', label: Text('Tháng')),
                ButtonSegment(value: 'all', label: Text('Tất cả')),
              ],
              selected: {_range},
              showSelectedIcon: false,
              onSelectionChanged: (v) {
                _range = v.first;
                _load();
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int?>(
              initialValue: _category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Nhóm', isDense: true),
              items: [
                const DropdownMenuItem(value: null, child: Text('Mọi nhóm')),
                for (final c in store.categories)
                  DropdownMenuItem(
                    value: c['id'] as int,
                    child: Row(children: [
                      Icon(categoryIconOf(c['id']), size: 18, color: primary),
                      const SizedBox(width: 8),
                      Flexible(child: Text(c['name_vi'], overflow: TextOverflow.ellipsis)),
                    ]),
                  ),
              ],
              onChanged: (v) {
                _category = v;
                _load();
              },
            ),
          ]),
        ),
        if (s != null)
          Card(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Padding(
              padding: const EdgeInsets.all(16),
              // Chữ phóng to: tổng tiền xuống dưới, không ép tiêu đề thành từng chữ một
              child: Flex(
                direction: largeText(context) ? Axis.vertical : Axis.horizontal,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    // ngang: chiếm hết chỗ để tổng tiền nằm sát mép phải; dọc: co theo nội dung
                    fit: largeText(context) ? FlexFit.loose : FlexFit.tight,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_category == null ? 'Đã chi $period' : '${store.categoryName(_category)} $period',
                          style: Theme.of(context).textTheme.titleSmall),
                      Text('${s['count']} khoản', style: Theme.of(context).textTheme.bodySmall),
                      if (s['total_in'] > 0)
                        Text('Tiền vào ${vnd(s['total_in'])}', style: Theme.of(context).textTheme.bodySmall),
                    ]),
                  ),
                  if (!largeText(context)) const SizedBox(width: 8),
                  AmountText(s['total_out'],
                      style: Theme.of(context).textTheme.titleLarge,
                      maxWidth: largeText(context) ? double.infinity : 170,
                      alignment: largeText(context) ? Alignment.centerLeft : Alignment.centerRight),
                ],
              ),
            ),
          ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            if (!_loading && _items.isEmpty)
              EmptyState(
                icon: Icons.receipt_long_outlined,
                message: 'Chưa có khoản nào trong khoảng này.',
                action: 'Ghi nhanh',
                onAction: () => showAddSheet(context),
              ),
            if (_items.isNotEmpty)
              Card(child: Column(children: [for (final tx in _items) TxTile(tx: tx, onTap: () => showEditSheet(context, tx))])),
            if (_hasMore) TextButton(onPressed: _loading ? null : () => _load(more: true), child: const Text('Xem thêm')),
            if (_loading)
              const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(color: primary))),
          ]),
        ),
      ]),
    );
  }
}
