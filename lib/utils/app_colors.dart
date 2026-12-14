import 'package:material_ui/material_ui.dart';

class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF0068FF);
  static const Color primaryLight = Color(0xFFEAF2FF);
  static const Color background = Color(0xFFF4F6F9);
  static const Color surface = Colors.white;

  static const Color income = Color(0xFF16A34A);
  static const Color incomeLight = Color(0xFFDCFCE7);
  static const Color expense = Color(0xFFDC2626);
  static const Color expenseLight = Color(0xFFFEE2E2);
  static const Color transfer = Color(0xFF2563EB);
  static const Color transferLight = Color(0xFFDBEAFE);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningLight = Color(0xFFFEF3C7);

  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color border = Color(0xFFE5E7EB);
  static const Color neutralMuted = Color(0xFFD1D5DB);

  /// 12 harmonious colors for category and wallet customization (ARGB32 ints).
  static const List<int> paletteColors = <int>[
    0xFF0068FF, // Blue
    0xFF16A34A, // Green
    0xFFDC2626, // Red
    0xFFF59E0B, // Amber
    0xFFEA580C, // Orange
    0xFF9333EA, // Purple
    0xFFDB2777, // Pink
    0xFF0D9488, // Teal
    0xFF0284C7, // Sky
    0xFF4F46E5, // Indigo
    0xFF65A30D, // Lime
    0xFF64748B, // Slate
  ];
}
