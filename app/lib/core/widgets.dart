import 'dart:math';

import 'package:flutter/material.dart';

import 'format.dart';
import 'store.dart';
import 'theme.dart';

/// Icon theo mã nhóm chi. DB vẫn giữ emoji cũ nhưng app không hiển thị (emoji làm icon: font tải qua mạng,
/// mỗi máy một kiểu, trình đọc màn hình đọc tên emoji).
const categoryIcons = <String, IconData>{
  'food': Icons.restaurant,
  'rent': Icons.home_outlined,
  'transport': Icons.two_wheeler,
  'study': Icons.menu_book,
  'shopping': Icons.shopping_bag_outlined,
  'fun': Icons.celebration_outlined,
  'topup': Icons.account_balance_wallet_outlined,
  'other': Icons.category_outlined,
  'income': Icons.savings_outlined,
  'self_transfer': Icons.swap_horiz,
};

IconData categoryIconOf(Object? categoryId) => categoryIcons[store.category(categoryId)?['code']] ?? Icons.category_outlined;

/// Icon nhóm trong vòng tròn nền nhạt. Trang trí: tên nhóm luôn có chữ đi kèm nên ẩn khỏi trình đọc màn hình.
class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.categoryId, {super.key, this.size = 40});
  final Object? categoryId;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(color: primarySoft, shape: BoxShape.circle),
          child: Icon(categoryIconOf(categoryId), size: size * 0.5, color: primary),
        ),
      );
}

/// Số tiền không bao giờ có dấu âm (spec 13). Tiền vào có dấu "+".
/// Luôn một dòng: chật (vd phóng chữ 200%) thì thu nhỏ trong [maxWidth] thay vì gãy số hay chiếm hết chỗ của chữ bên cạnh.
class AmountText extends StatelessWidget {
  const AmountText(this.value,
      {super.key, this.income = false, this.style, this.color, this.maxWidth = 150, this.alignment = Alignment.centerRight});
  final num value;
  final bool income;
  final TextStyle? style;
  final Color? color;
  final double maxWidth;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: Text(
            '${income ? '+' : ''}${vnd(value)}',
            maxLines: 1,
            style: (style ?? Theme.of(context).textTheme.titleMedium)!
                .merge(amountStyle)
                .copyWith(color: color ?? (income ? good : null)),
          ),
        ),
      );
}

/// Người dùng phóng chữ trên 150% → các hàng "chữ trái, số phải" nên xếp dọc
bool largeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(10) > 15;

/// Số lớn (số dư, tổng chi) chiếm cả chiều ngang: một dòng, thu nhỏ khi chật
Widget bigNumber(String text, TextStyle? style) =>
    FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(text, maxLines: 1, style: style));

/// Trạng thái hạn mức bằng icon + chữ, không chỉ bằng màu. status: ok | near | over (từ /api/summary)
class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});
  final String? status;

  @override
  Widget build(BuildContext context) {
    final (icon, text, fg, bg) = switch (status) {
      'over' => (Icons.trending_up, 'Hơi vượt', attention, attentionSoft),
      'near' => (Icons.schedule, 'Sắp chạm hạn mức', attention, attentionSoft),
      _ => (Icons.check, 'Ổn', good, goodSoft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: fg),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: fg)),
      ]),
    );
  }
}

/// Thanh đã chi / hạn mức. Chưa đặt hạn mức → không vẽ thanh (thanh đầy dễ hiểu nhầm là đã vượt).
Widget progressBar(num budget, num spent, String? status) => budget <= 0
    ? const Text('Chưa đặt hạn mức', style: TextStyle(fontSize: 12, color: inkMuted))
    : LinearProgressIndicator(
        value: min(1, spent / budget).toDouble(),
        color: status == 'ok' ? good : attention,
        backgroundColor: line,
        minHeight: 8,
        borderRadius: BorderRadius.circular(4),
      );

/// Màn hình / khu trống: icon + câu hướng dẫn + nút (nếu có)
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message, this.action, this.onAction});
  final IconData icon;
  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ExcludeSemantics(child: Icon(icon, size: 40, color: primaryBase)),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: inkMuted)),
          if (action != null) ...[
            const SizedBox(height: 12),
            FilledButton.tonal(onPressed: onAction, child: Text(action!)),
          ],
        ]),
      );
}

/// Không tải được dữ liệu: nói rõ và cho thử lại (thay cho vòng quay vô tận)
class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.onRetry, this.message});
  final VoidCallback onRetry;
  final String? message;

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.cloud_off_outlined,
        message: message ?? 'Chưa tải được dữ liệu. Bạn kiểm tra mạng rồi thử lại nhé.',
        action: 'Thử lại',
        onAction: onRetry,
      );
}

/// Tiêu đề một khu trong trang, có thể kèm nút bên phải
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 0, 4),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.titleMedium))),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}
