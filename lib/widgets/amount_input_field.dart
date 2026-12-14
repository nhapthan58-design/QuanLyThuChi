import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../utils/app_colors.dart';
import '../utils/currency_formatter.dart';

class AmountInputField extends StatelessWidget {
  const AmountInputField({
    super.key,
    required this.controller,
    this.focusNode,
    this.autofocus = false,
    this.labelText = 'Số tiền',
    this.hintText = '0',
    this.large = false,
    this.accentColor = AppColors.primary,
    this.validator,
    this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool autofocus;
  final String labelText;
  final String hintText;
  final bool large;
  final Color accentColor;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      inputFormatters: <TextInputFormatter>[
        ThousandsSeparatorInputFormatter(maxDigits: 12),
      ],
      style: large
          ? TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: accentColor,
            )
          : const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        suffixText: 'đ',
        suffixStyle: TextStyle(
          fontSize: large ? 22 : 16,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
        ),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accentColor, width: 1.8),
        ),
      ),
      validator: validator,
      onChanged: onChanged,
    );
  }
}
