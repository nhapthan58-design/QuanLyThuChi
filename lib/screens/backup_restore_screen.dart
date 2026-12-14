import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/finance_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/app_colors.dart';
import '../utils/backup_service.dart';

class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  bool _busy = false;

  Future<void> _shareBackup() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final settings = context.read<SettingsProvider>();
      final finance = context.read<FinanceProvider>();
      final data = await finance.exportBackup(
        userName: settings.userName,
        hideBalance: settings.hideBalance,
      );
      await BackupService.shareBackup(data);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Không thể chia sẻ bản sao lưu: $e'),
            backgroundColor: AppColors.expense,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveToDevice() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final settings = context.read<SettingsProvider>();
      final finance = context.read<FinanceProvider>();
      final data = await finance.exportBackup(
        userName: settings.userName,
        hideBalance: settings.hideBalance,
      );
      final bool saved = await BackupService.saveBackupToDevice(data);
      if (mounted && saved) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã lưu file sao lưu vào máy.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Không thể lưu file sao lưu: $e'),
            backgroundColor: AppColors.expense,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await BackupService.runRestoreFlow(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Sao lưu & Khôi phục')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            color: AppColors.primaryLight,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.info_outline_rounded, color: AppColors.primary),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Dữ liệu chỉ lưu trên máy này. Hãy sao lưu định kỳ để không mất khi đổi máy hoặc gỡ app.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textPrimary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'Xuất bản sao lưu (.json)',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Gom toàn bộ ví, hạng mục, giao dịch, hạn mức và cài đặt thành 1 file sao lưu.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _shareBackup,
                          icon: const Icon(Icons.share_rounded),
                          label: const Text('Chia sẻ'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _saveToDevice,
                          icon: const Icon(Icons.save_alt_rounded),
                          label: const Text('Lưu vào máy'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'Khôi phục từ file',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Chọn file sao lưu (.json) đã xuất trước đó để khôi phục toàn bộ dữ liệu.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _restore,
                    icon: const Icon(Icons.upload_file_rounded),
                    label: const Text('Chọn file sao lưu'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
