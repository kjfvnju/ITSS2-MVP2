import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/store.dart';
import '../../core/theme.dart';

/// Biểu đồ + tổng kết tuần / tháng (spec 11.4). Không số âm, không màu đỏ (spec 13).
// ponytail: cột vẽ bằng Container, đủ cho 2 biểu đồ đơn giản. Cần trục, tooltip, zoom thì thêm fl_chart.
class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  String _period = 'week';
  Json? _s;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = Json.from(await api('GET', '/api/stats?period=$_period'));
      if (mounted) setState(() => _s = r);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return Scaffold(
      appBar: AppBar(title: const Text('Biểu đồ & tổng kết')),
      body: s == null
          ? Center(child: _error == null ? const CircularProgressIndicator() : Text(_error!))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'week', label: Text('Tuần này')),
                    ButtonSegment(value: 'month', label: Text('Tháng này')),
                  ],
                  selected: {_period},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) {
                    setState(() => _period = v.first);
                    _load();
                  },
                ),
                const SizedBox(height: 12),
                _summary(context, s),
                const SizedBox(height: 16),
                Text('Theo nhóm', style: Theme.of(context).textTheme.titleMedium),
                const Text('Chạm vào một nhóm để xem lịch sử của nhóm đó', style: TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                if ((s['by_category'] as List).isEmpty) const Text('Chưa có khoản chi nào trong kỳ này.'),
                ..._categoryBars(context, List<Json>.from(s['by_category'])),
                const SizedBox(height: 16),
                Text('Theo ngày', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                _dayBars(context, s),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: const Text('🌱', style: TextStyle(fontSize: 24)),
                    title: const Text('Tổng kết tuần trước'),
                    subtitle: const Text('Những điều bạn đã làm tốt, chuỗi tuần, huy hiệu'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/review'),
                  ),
                ),
              ]),
            ),
    );
  }

  /// Đã chi, còn lại, nhóm chi nhiều nhất, so với kỳ trước
  Widget _summary(BuildContext context, Json s) {
    final text = Theme.of(context).textTheme;
    final num total = s['total'], prev = s['prev_total'];
    final cats = List<Json>.from(s['by_category']);
    final sum = store.summary;
    final label = _period == 'week' ? 'tuần trước' : 'tháng trước';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_period == 'week' ? 'Đã chi tuần này' : 'Đã chi tháng này', style: text.titleSmall),
          Text(vnd(total), style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w600)),
          if (prev > 0)
            Text(
              total <= prev ? 'Ít hơn $label ${vnd(prev - total)} 🌿' : '$label bạn chi ${vnd(prev)}',
              style: TextStyle(color: total <= prev ? good : null),
            ),
          const SizedBox(height: 8),
          if (sum != null && sum['budget_total'] > 0)
            Text(sum['remaining_month'] >= 0
                ? 'Còn lại tháng này: ${vnd(sum['remaining_month'])}'
                : 'Tháng này đã hơi vượt dự kiến ${vnd(sum['remaining_month'])}'),
          if (cats.isNotEmpty)
            Text('Chi nhiều nhất: ${store.categoryIcon(cats.first['category_id'])} '
                '${store.categoryName(cats.first['category_id'])} (${vnd(cats.first['spent'])})'),
        ]),
      ),
    );
  }

  List<Widget> _categoryBars(BuildContext context, List<Json> cats) {
    final top = cats.fold<num>(1, (a, c) => max(a, max(c['spent'] as num, c['prev'] as num)));
    return [
      for (final c in cats)
        InkWell(
          onTap: () => context.go('/transactions?category_id=${c['category_id']}&range=$_period'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${store.categoryIcon(c['category_id'])} ${store.categoryName(c['category_id'])}')),
                Text(vnd(c['spent']), style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
              const SizedBox(height: 4),
              _bar(c['spent'] / top, primary, 10),
              if (c['prev'] > 0) ...[
                const SizedBox(height: 2),
                _bar(c['prev'] / top, Colors.black26, 4),
                Text('kỳ trước ${vnd(c['prev'])}', style: Theme.of(context).textTheme.bodySmall),
              ],
            ]),
          ),
        ),
    ];
  }

  Widget _bar(num ratio, Color color, double height) => FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: max(0.02, min(1, ratio.toDouble())),
        child: Container(height: height, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
      );

  /// Cột theo ngày từ đầu kỳ tới hôm nay
  Widget _dayBars(BuildContext context, Json s) {
    final byDay = {for (final d in s['by_day']) d['day'] as String: d['spent'] as num};
    final start = DateTime.parse(s['start']);
    final today = DateTime.now();
    final days = [
      for (var d = start; !d.isAfter(today); d = DateTime(d.year, d.month, d.day + 1)) d,
    ];
    final top = byDay.values.fold<num>(1, max);
    const h = 120.0;
    return SizedBox(
      height: h + 20,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final d in days)
          Expanded(
            child: Tooltip(
              message: '${d.day}/${d.month}: ${vnd(byDay[ymd(d)] ?? 0)}',
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Container(
                  height: max(2, h * (byDay[ymd(d)] ?? 0) / top),
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    color: (byDay[ymd(d)] ?? 0) > 0 ? primary : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                SizedBox(
                  height: 18,
                  child: Text(
                    _period == 'week' ? const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'][d.weekday - 1] : (d.day % 5 == 1 ? '${d.day}' : ''),
                    style: const TextStyle(fontSize: 10),
                  ),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}
