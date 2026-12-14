import 'package:material_ui/material_ui.dart';

import '../utils/app_colors.dart';
import '../utils/app_icons.dart';

class IconColorPicker extends StatelessWidget {
  const IconColorPicker({
    super.key,
    required this.iconKeys,
    required this.selectedIcon,
    required this.selectedColor,
    required this.onIconChanged,
    required this.onColorChanged,
  });

  final List<String> iconKeys;
  final String selectedIcon;
  final int selectedColor;
  final ValueChanged<String> onIconChanged;
  final ValueChanged<int> onColorChanged;

  @override
  Widget build(BuildContext context) {
    final Color activeColor = Color(selectedColor);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'Màu sắc',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: AppColors.paletteColors.map((int colorVal) {
            final bool selected = colorVal == selectedColor;
            return GestureDetector(
              onTap: () => onColorChanged(colorVal),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Color(colorVal),
                  shape: BoxShape.circle,
                  border: selected
                      ? Border.all(color: AppColors.textPrimary, width: 2.5)
                      : null,
                ),
                child: selected
                    ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                    : null,
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        const Text(
          'Biểu tượng',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: iconKeys.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 6,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemBuilder: (ctx, index) {
            final String key = iconKeys[index];
            final bool selected = key == selectedIcon;
            return InkWell(
              onTap: () => onIconChanged(key),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                decoration: BoxDecoration(
                  color: selected
                      ? activeColor.withValues(alpha: 0.16)
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected ? activeColor : AppColors.border,
                    width: selected ? 1.8 : 1,
                  ),
                ),
                child: Icon(
                  iconFromKey(key),
                  color: selected ? activeColor : AppColors.textSecondary,
                  size: 22,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
