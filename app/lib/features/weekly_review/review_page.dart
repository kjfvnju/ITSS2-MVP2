import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// S10 Tổng kết tuần (spec 11.4): chỉ điểm tích cực, streak, huy hiệu
class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key});

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  Json? _r;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final r = Json.from(await api('GET', '/api/review/weekly'));
      if (mounted) setState(() => _r = r);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  String _day(String ymd) => '${ymd.substring(8, 10)}/${ymd.substring(5, 7)}';

  @override
  Widget build(BuildContext context) {
    final r = _r;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Tổng kết tuần')),
      body: r == null
          ? Center(child: _error == null ? const CircularProgressIndicator() : ErrorRetry(message: _error, onRetry: _load))
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('Tuần ${_day(r['week_start'])} – ${_day(r['week_end'])}', style: text.titleMedium),
              const SizedBox(height: 8),
              for (final h in r['highlights'])
                Card(
                  color: goodSoft,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const ExcludeSemantics(child: Icon(Icons.eco_outlined, color: good)),
                      const SizedBox(width: 12),
                      Expanded(child: Text(h, style: text.bodyLarge?.copyWith(color: ink))),
                    ]),
                  ),
                ),
              const SizedBox(height: 8),
              Card(
                child: Column(children: [
                  ListTile(
                    title: const Text('Đã chi tuần qua'),
                    subtitle: r['prev_total_out'] > 0 ? Text('tuần trước đó: ${vnd(r['prev_total_out'])}') : null,
                    trailing: AmountText(r['total_out']),
                  ),
                  if (r['streak_weeks'] > 0)
                    ListTile(
                      leading: const ExcludeSemantics(child: Icon(Icons.local_fire_department_outlined, color: good)),
                      title: Text('${r['streak_weeks']} tuần liên tiếp trong ngân sách'),
                    ),
                ]),
              ),
              const SectionHeader('Huy hiệu'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final b in r['badges'])
                  // Đạt / chưa đạt nói bằng icon + chữ cho trình đọc màn hình, không chỉ bằng màu nền
                  Semantics(
                    label: '${b['label']}, ${b['earned'] == true ? 'đã đạt' : 'chưa đạt'}',
                    excludeSemantics: true,
                    child: Chip(
                      avatar: Icon(b['earned'] == true ? Icons.military_tech : Icons.lock_outline,
                          size: 18, color: b['earned'] == true ? good : inkMuted),
                      label: Text(b['label']),
                      backgroundColor: b['earned'] == true ? goodSoft : card,
                    ),
                  ),
              ]),
              if ((r['categories'] as List).isNotEmpty) ...[
                const SectionHeader('Theo nhóm'),
                Card(
                  child: Column(children: [
                    for (final c in r['categories'])
                      ListTile(
                        leading: CategoryIcon(c['category_id']),
                        title: Text(store.categoryName(c['category_id'])),
                        subtitle: c['prev'] > 0 ? Text('tuần trước đó: ${vnd(c['prev'])}') : null,
                        trailing: AmountText(c['spent']),
                      ),
                  ]),
                ),
              ],
            ]),
    );
  }
}
