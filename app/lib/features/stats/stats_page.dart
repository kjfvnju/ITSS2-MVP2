import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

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
                Text('Chạm vào một nhóm để xem lịch sử của nhóm đó', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 8),
                if ((s['by_category'] as List).isEmpty)
                  const EmptyState(icon: Icons.bar_chart, message: 'Chưa có khoản chi nào trong kỳ này.'),
                ..._categoryBars(context, List<Json>.from(s['by_category'])),
                const SizedBox(height: 16),
                Text('Theo ngày', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Card(child: Padding(padding: const EdgeInsets.all(16), child: _dayBars(context, s))),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: const ExcludeSemantics(child: Icon(Icons.eco_outlined, color: good)),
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
          Text(_period == 'week' ? 'Đã chi tuần này' : 'Đã chi tháng này', style: text.bodyMedium?.copyWith(color: inkMuted)),
          bigNumber(vnd(total), text.displaySmall),
          if (prev > 0)
            Row(children: [
              if (total <= prev) const ExcludeSemantics(child: Icon(Icons.eco_outlined, size: 18, color: good)),
              if (total <= prev) const SizedBox(width: 4),
              Flexible(
                child: Text(
                  total <= prev ? 'Ít hơn $label ${vnd(prev - total)}' : '$label bạn chi ${vnd(prev)}',
                  style: TextStyle(color: total <= prev ? good : inkMuted),
                ),
              ),
            ]),
          const Divider(height: 24),
          if (sum != null && sum['budget_total'] > 0)
            Text(sum['remaining_month'] >= 0
                ? 'Còn lại tháng này: ${vnd(sum['remaining_month'])}'
                : 'Tháng này đã hơi vượt dự kiến ${vnd(sum['remaining_month'])}'),
          if (cats.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Text('Chi nhiều nhất:'),
              CategoryIcon(cats.first['category_id'], size: 24),
              Text('${store.categoryName(cats.first['category_id'])} (${vnd(cats.first['spent'])})'),
            ]),
          ],
        ]),
      ),
    );
  }

  List<Widget> _categoryBars(BuildContext context, List<Json> cats) {
    if (cats.isEmpty) return const [];
    final top = cats.fold<num>(1, (a, c) => max(a, max(c['spent'] as num, c['prev'] as num)));
    return [
      Card(
        child: Column(children: [
          for (final c in cats)
            InkWell(
              onTap: () => context.go('/transactions?category_id=${c['category_id']}&range=$_period'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(children: [
                  CategoryIcon(c['category_id']),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                          child: Text(store.categoryName(c['category_id']),
                              style: Theme.of(context).textTheme.titleSmall, overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 8),
                        AmountText(c['spent'], style: Theme.of(context).textTheme.titleSmall),
                      ]),
                      const SizedBox(height: 6),
                      _bar(c['spent'] / top, primary, 8),
                      if (c['prev'] > 0) ...[
                        const SizedBox(height: 3),
                        _bar(c['prev'] / top, inkMuted.withValues(alpha: 0.45), 4),
                        Text('kỳ trước ${vnd(c['prev'])}', style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ]),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    ];
  }

  /// Thanh ngang theo tỉ lệ. 0đ → không vẽ (mẩu thanh tối thiểu dễ hiểu nhầm là có chi)
  Widget _bar(num ratio, Color color, double height) => ratio <= 0
      ? SizedBox(height: height)
      : FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: max(0.03, min(1, ratio.toDouble())),
          child: Container(height: height, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        );

  /// Cột theo ngày từ đầu kỳ tới hôm nay. Tuần: nhãn T2…CN dưới từng cột.
  /// Tháng: cột chỉ rộng ~10px nên nhãn để ở hàng riêng, chỉ ghi ngày 1, 10, 20 và hôm nay.
  Widget _dayBars(BuildContext context, Json s) {
    final byDay = {for (final d in s['by_day']) d['day'] as String: d['spent'] as num};
    final start = DateTime.parse(s['start']);
    final today = DateTime.now();
    final days = [
      for (var d = start; !d.isAfter(today); d = DateTime(d.year, d.month, d.day + 1)) d,
    ];
    final top = byDay.values.fold<num>(1, max);
    final peak = byDay.entries.fold<MapEntry<String, num>?>(null, (a, e) => a == null || e.value > a.value ? e : a);
    const h = 120.0, labelStyle = TextStyle(fontSize: 12, color: inkMuted);
    final week = _period == 'week';
    final bars = Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final d in days)
        Expanded(
          child: Tooltip(
            message: '${d.day}/${d.month}: ${vnd(byDay[ymd(d)] ?? 0)}',
            child: Container(
              height: max(2, h * (byDay[ymd(d)] ?? 0) / top),
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: (byDay[ymd(d)] ?? 0) > 0 ? primary : line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
    ]);
    final labels = week
        ? Row(children: [
            for (final d in days)
              Expanded(
                child: Text(const ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'][d.weekday - 1],
                    textAlign: TextAlign.center, style: labelStyle),
              ),
          ])
        : LayoutBuilder(builder: (context, c) {
            final n = days.length;
            // ngày 1, 10, 20 và hôm nay; bỏ nhãn quá sát nhãn hôm nay để không chồng chữ
            final idx = {0, 9, 19, n - 1}.where((i) => i < n && (i == n - 1 || n - 1 - i >= 4)).toList()..sort();
            return SizedBox(
              height: 18,
              child: Stack(clipBehavior: Clip.none, children: [
                for (final i in idx)
                  Positioned(
                    left: ((i + 0.5) / n * c.maxWidth - 14).clamp(0, c.maxWidth - 28),
                    width: 28,
                    child: Text('${days[i].day}', textAlign: TextAlign.center, style: labelStyle),
                  ),
              ]),
            );
          });
    return Semantics(
      label: peak == null
          ? 'Biểu đồ chi theo ngày: chưa có khoản chi nào'
          : 'Biểu đồ chi theo ngày, nhiều nhất ${vnd(peak.value)} ngày ${peak.key.substring(8)}/${peak.key.substring(5, 7)}',
      excludeSemantics: true,
      child: Column(children: [SizedBox(height: h, child: bars), const SizedBox(height: 4), labels]),
    );
  }
}
