import 'package:flutter/services.dart';

/// Maximum allowed transaction or balance input (12 digits: 999.999.999.999).
const int kMaxTransactionAmount = 999999999999;

/// Single shared Vietnamese currency formatter: `1.500.000 đ`.
String formatVnd(
  int amount, {
  bool showSign = false,
  bool hidden = false,
}) {
  if (hidden) return '******';
  if (amount == 0) return '0 đ';
  final bool isNegative = amount < 0;
  final int absVal = amount.abs();
  final String formatted = formatPlainNumber(absVal);
  if (isNegative) {
    return '-$formatted đ';
  }
  if (showSign) {
    return '+$formatted đ';
  }
  return '$formatted đ';
}

/// Formats an integer with dot thousand separators (e.g. `1500000` -> `1.500.000`).
String formatPlainNumber(int amount) {
  final bool isNegative = amount < 0;
  final String digits = amount.abs().toString();
  final StringBuffer buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    final int remaining = digits.length - i;
    if (i > 0 && remaining % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }
  return isNegative ? '-$buffer' : buffer.toString();
}

/// Compact formatter for chart Y-axes (`0`, `500k`, `1,5tr`, `2tỷ`).
String formatCompactVnd(int amount) {
  final int absVal = amount.abs();
  final String prefix = amount < 0 ? '-' : '';
  if (absVal >= 1000000000) {
    final double val = absVal / 1000000000;
    final String s = val == val.roundToDouble()
        ? val.round().toString()
        : val.toStringAsFixed(1).replaceAll('.', ',');
    return '$prefix${s}tỷ';
  }
  if (absVal >= 1000000) {
    final double val = absVal / 1000000;
    final String s = val == val.roundToDouble()
        ? val.round().toString()
        : val.toStringAsFixed(1).replaceAll('.', ',');
    return '$prefix${s}tr';
  }
  if (absVal >= 1000) {
    final double val = absVal / 1000;
    final String s = val == val.roundToDouble()
        ? val.round().toString()
        : val.toStringAsFixed(0);
    return '$prefix${s}k';
  }
  return '$prefix$absVal';
}

/// Parses formatted VND text (e.g. `1.500.000`) into an [int], or null if invalid/empty.
int? parseVndInput(String text) {
  final String digitsOnly = text.replaceAll(RegExp(r'[^0-9]'), '');
  if (digitsOnly.isEmpty) return null;
  return int.tryParse(digitsOnly);
}

/// Formats digits with `.` thousand separators while typing, pasting, or deleting,
/// keeping the cursor accurately positioned and capping at [maxDigits] (default 12).
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  ThousandsSeparatorInputFormatter({this.maxDigits = 12});

  final int maxDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final String newRaw = newValue.text;
    // Count how many digits exist before the new cursor position.
    final int cursorOffset = newValue.selection.extentOffset.clamp(0, newRaw.length);
    int digitsBeforeCursor = 0;
    for (int i = 0; i < cursorOffset; i++) {
      final int code = newRaw.codeUnitAt(i);
      if (code >= 48 && code <= 57) {
        digitsBeforeCursor++;
      }
    }

    // Extract digits only.
    String digits = newRaw.replaceAll(RegExp(r'[^0-9]'), '');

    // Handle user pressing backspace on a separator dot (no digit removed, only dot removed).
    if (digits == oldValue.text.replaceAll(RegExp(r'[^0-9]'), '') &&
        newRaw.length < oldValue.text.length &&
        oldValue.selection.isCollapsed &&
        oldValue.selection.baseOffset > 0 &&
        oldValue.text[oldValue.selection.baseOffset - 1] == '.') {
      if (digitsBeforeCursor > 0 && digitsBeforeCursor <= digits.length) {
        digits = digits.substring(0, digitsBeforeCursor - 1) +
            digits.substring(digitsBeforeCursor);
        digitsBeforeCursor--;
      }
    }

    if (digits.length > maxDigits) {
      digits = digits.substring(0, maxDigits);
      if (digitsBeforeCursor > maxDigits) {
        digitsBeforeCursor = maxDigits;
      }
    }

    // Strip leading zeros except single "0" if user explicitly typed 0.
    if (digits.length > 1) {
      final int beforeLen = digits.length;
      digits = digits.replaceFirst(RegExp(r'^0+'), '');
      if (digits.isEmpty) {
        digits = '0';
      }
      final int removed = beforeLen - digits.length;
      digitsBeforeCursor = (digitsBeforeCursor - removed).clamp(0, digits.length);
    }

    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final String formatted = formatPlainNumber(int.parse(digits));

    // Map digitsBeforeCursor back to formatted string index.
    int newCursor = 0;
    int seenDigits = 0;
    while (newCursor < formatted.length && seenDigits < digitsBeforeCursor) {
      final int code = formatted.codeUnitAt(newCursor);
      if (code >= 48 && code <= 57) {
        seenDigits++;
      }
      newCursor++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: newCursor),
    );
  }
}
