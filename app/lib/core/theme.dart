import 'package:flutter/material.dart';

// Bảng màu (spec 13: không dùng đỏ). Mỗi màu 3 lớp, đã đo theo WCAG:
//   soft = nền thẻ / chip, base = minh hoạ trang trí, tên gọn = chữ, thanh tiến độ, nút
//   (tên gọn đạt ≥4.6:1 trên trắng, trên nền app và trên nền soft của chính nó).
const primarySoft = Color(0xFFEBF1FD);
const primaryBase = Color(0xFF5B8DEF);
const primary = Color(0xFF1F63E9);

const goodSoft = Color(0xFFE8F6EF);
const goodBase = Color(0xFF3CB179);
const good = Color(0xFF297A53);

const attentionSoft = Color(0xFFFDF4EB);
const attentionBase = Color(0xFFF2A65A);
const attention = Color(0xFFA85B0D);

// Tím nhạt cho mức "cần hỗ trợ" ở Đánh giá nhanh (spec 13: cam nhạt / tím nhạt thay cho đỏ)
const calmSoft = Color(0xFFF1EFF8);
const calmBase = Color(0xFF8E7CC3);
const calm = Color(0xFF735DB5);

const ink = Color(0xFF1F2430); // chữ chính 14.6:1
const inkMuted = Color(0xFF5B6170); // chữ phụ 5.8:1
const line = Color(0xFFE4E7EE); // viền thẻ, nền thanh tiến độ
const background = Color(0xFFF7F8FC);
const card = Color(0xFFFFFFFF);

const _radius = 16.0;

final appTheme = ThemeData(
  fontFamily: 'BeVietnamPro',
  colorScheme: ColorScheme.fromSeed(
    seedColor: primaryBase,
    primary: primary,
    onPrimary: card,
    error: attention,
    surface: background,
    onSurface: ink,
    onSurfaceVariant: inkMuted,
    outline: inkMuted,
    outlineVariant: line,
  ),
  scaffoldBackgroundColor: background,
  // Thang chữ 12/14/16/20/24/32; số tiền lớn dùng displaySmall
  textTheme: const TextTheme(
    displaySmall: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, height: 1.2),
    headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.25),
    titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, height: 1.3),
    titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.4),
    titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.4),
    bodyLarge: TextStyle(fontSize: 16, height: 1.5),
    bodyMedium: TextStyle(fontSize: 14, height: 1.5),
    bodySmall: TextStyle(fontSize: 12, height: 1.45, color: inkMuted),
    labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: inkMuted),
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: background,
    foregroundColor: ink,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
    titleTextStyle: TextStyle(fontFamily: 'BeVietnamPro', fontSize: 20, fontWeight: FontWeight.w600, color: ink),
  ),
  // Thẻ phẳng viền mảnh (Minimalism & Swiss): không bóng, không phủ màu tint của Material 3
  cardTheme: const CardThemeData(
    color: card,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    margin: EdgeInsets.symmetric(vertical: 6),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(_radius)),
      side: BorderSide(color: line),
    ),
  ),
  chipTheme: const ChipThemeData(
    side: BorderSide(color: line),
    shape: StadiumBorder(),
    labelStyle: TextStyle(fontFamily: 'BeVietnamPro', fontSize: 14, color: ink),
  ),
  inputDecorationTheme: const InputDecorationTheme(
    filled: true,
    fillColor: card,
    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(color: line),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(48, 48),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 48),
      side: const BorderSide(color: line),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
    ),
  ),
  navigationBarTheme: const NavigationBarThemeData(
    backgroundColor: card,
    surfaceTintColor: Colors.transparent,
    indicatorColor: primarySoft,
  ),
  floatingActionButtonTheme: const FloatingActionButtonThemeData(
    backgroundColor: primary,
    foregroundColor: card,
  ),
  snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  dividerTheme: const DividerThemeData(color: line),
);

/// Số tiền: đậm, luôn căn phải ở nơi hiển thị (font không có chữ số đều cột)
const amountStyle = TextStyle(fontWeight: FontWeight.w600);
