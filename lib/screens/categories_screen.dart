import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../providers/finance_provider.dart';
import '../utils/app_colors.dart';
import '../utils/app_icons.dart';
import '../widgets/confirm_dialogs.dart';
import '../widgets/icon_color_picker.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Quản lý hạng mục'),
        actions: <Widget>[
          IconButton(
            onPressed: () {
              final String type = _tabController.index == 0
                  ? CategoryTypes.expense
                  : CategoryTypes.income;
              _showCategoryForm(context, type: type);
            },
            tooltip: 'Thêm hạng mục',
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const <Tab>[
            Tab(text: 'Chi tiêu'),
            Tab(text: 'Thu nhập'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: <Widget>[
          _CategoryList(categories: finance.expenseCategories),
          _CategoryList(categories: finance.incomeCategories),
        ],
      ),
    );
  }

  Future<void> _showCategoryForm(
    BuildContext context, {
    required String type,
    CategoryModel? existing,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    String selectedIcon = existing?.icon ?? 'category';
    int selectedColor = existing?.color ?? AppColors.paletteColors.first;
    final bool isProtected = existing?.isProtectedOther ?? false;

    final bool? saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 16,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      existing == null
                          ? 'Thêm hạng mục ${type == CategoryTypes.expense ? 'chi' : 'thu'}'
                          : 'Sửa hạng mục',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: nameCtrl,
                      enabled: !isProtected,
                      decoration: InputDecoration(
                        labelText: 'Tên hạng mục',
                        helperText: isProtected
                            ? 'Tên hạng mục "Khác" mặc định không thể đổi.'
                            : null,
                        border: const OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Vui lòng nhập tên hạng mục.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    IconColorPicker(
                      iconKeys: kCategoryIconKeys,
                      selectedIcon: selectedIcon,
                      selectedColor: selectedColor,
                      onIconChanged: (k) =>
                          setModalState(() => selectedIcon = k),
                      onColorChanged: (c) =>
                          setModalState(() => selectedColor = c),
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        final finance = context.read<FinanceProvider>();
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          if (existing == null) {
                            await finance.addCategory(
                              name: nameCtrl.text,
                              type: type,
                              icon: selectedIcon,
                              color: selectedColor,
                            );
                          } else {
                            await finance.updateCategory(
                              existing.copyWith(
                                name: nameCtrl.text,
                                icon: selectedIcon,
                                color: selectedColor,
                              ),
                            );
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop(true);
                        } catch (e) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(e.toString().replaceFirst('Bad state: ', '')),
                              backgroundColor: AppColors.expense,
                            ),
                          );
                        }
                      },
                      child: const Text('Lưu hạng mục'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    nameCtrl.dispose();

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null ? 'Đã thêm hạng mục.' : 'Đã cập nhật hạng mục.',
          ),
        ),
      );
    }
  }
}

class _CategoryList extends StatelessWidget {
  const _CategoryList({required this.categories});

  final List<CategoryModel> categories;

  @override
  Widget build(BuildContext context) {
    final parentState =
        context.findAncestorStateOfType<_CategoriesScreenState>()!;

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: categories.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (ctx, index) {
        final cat = categories[index];
        final color = Color(cat.color);
        return Card(
          child: ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(iconFromKey(cat.icon), color: color, size: 22),
            ),
            title: Text(
              cat.name,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: cat.isProtectedOther
                ? const Text('Mặc định (không thể xóa)')
                : null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Sửa',
                  onPressed: () => parentState._showCategoryForm(
                    context,
                    type: cat.type,
                    existing: cat,
                  ),
                ),
                if (!cat.isProtectedOther)
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.expense,
                    ),
                    tooltip: 'Xóa',
                    onPressed: () async {
                      final confirmed = await showDeleteConfirmDialog(
                        context,
                        title: 'Xóa hạng mục "${cat.name}"?',
                        message:
                            'Các giao dịch thuộc hạng mục này sẽ được chuyển sang hạng mục "Khác", '
                            'và hạn mức của hạng mục này (nếu có) sẽ bị xóa.',
                      );
                      if (!confirmed || !context.mounted || cat.id == null) {
                        return;
                      }
                      await context
                          .read<FinanceProvider>()
                          .deleteCategory(cat.id!);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Đã xóa hạng mục "${cat.name}".'),
                          ),
                        );
                      }
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
