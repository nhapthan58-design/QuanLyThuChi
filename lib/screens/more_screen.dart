import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/finance_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/app_colors.dart';
import '../widgets/confirm_dialogs.dart';
import 'backup_restore_screen.dart';
import 'budgets_screen.dart';
import 'categories_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Khác & Cài đặt')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
        children: <Widget>[
          // User Profile Card
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              leading: CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                child: const Icon(
                  Icons.person_rounded,
                  color: AppColors.primary,
                  size: 26,
                ),
              ),
              title: Text(
                settings.userName,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: const Text('Bấm để đổi tên hiển thị'),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _showRenameDialog(context, settings.userName),
            ),
          ),
          const SizedBox(height: 12),

          // Features Card
          Card(
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(
                    Icons.track_changes_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('Hạn mức chi tiêu'),
                  subtitle: const Text('Đặt ngân sách hàng tháng và cảnh báo'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const BudgetsScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(
                    Icons.category_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('Quản lý hạng mục'),
                  subtitle: const Text('Thêm, sửa, xóa hạng mục Thu / Chi'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CategoriesScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(
                    Icons.save_alt_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('Sao lưu & Khôi phục'),
                  subtitle: const Text('Xuất hoặc nhập dữ liệu qua file JSON'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const BackupRestoreScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Danger Zone Card
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.delete_forever_rounded,
                color: AppColors.expense,
              ),
              title: const Text(
                'Xóa toàn bộ dữ liệu',
                style: TextStyle(
                  color: AppColors.expense,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: const Text(
                'Đặt lại ứng dụng về trạng thái ban đầu',
              ),
              onTap: () => _wipeAllData(context),
            ),
          ),
          const SizedBox(height: 16),

          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Sổ Thu Chi cá nhân · Hoạt động hoàn toàn ngoại tuyến (100% Offline).',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showRenameDialog(
    BuildContext context,
    String currentName,
  ) async {
    final formKey = GlobalKey<FormState>();
    final ctrl = TextEditingController(text: currentName);

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đổi tên hiển thị'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Tên của bạn',
              border: OutlineInputBorder(),
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) {
                return 'Tên không được để trống.';
              }
              return null;
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.of(ctx).pop(true);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );

    final String newName = ctrl.text.trim();
    ctrl.dispose();

    if (saved == true && context.mounted) {
      await context.read<SettingsProvider>().updateUserName(newName);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã cập nhật tên hiển thị.')),
        );
      }
    }
  }

  Future<void> _wipeAllData(BuildContext context) async {
    final bool confirmed = await showWipeAllConfirmDialog(context);
    if (!confirmed || !context.mounted) return;

    final finance = context.read<FinanceProvider>();
    final settings = context.read<SettingsProvider>();

    await finance.resetAllData();
    await settings.resetAll();
    finance.setTabIndex(0);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã xóa toàn bộ dữ liệu.')),
      );
    }
  }
}
