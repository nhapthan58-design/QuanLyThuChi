import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/backup_data.dart';
import '../providers/finance_provider.dart';
import '../providers/settings_provider.dart';
import 'app_colors.dart';
import 'date_utils_vn.dart';

class BackupService {
  BackupService._();

  static String buildBackupFileName({DateTime? now}) {
    final ts = formatBackupTimestamp(now ?? DateTime.now());
    return 'so-thu-chi-sao-luu-$ts.json';
  }

  static Future<void> shareBackup(BackupData data) async {
    final dir = await getTemporaryDirectory();
    final fileName = buildBackupFileName(
      now: DateTime.fromMillisecondsSinceEpoch(data.exportedAt),
    );
    final filePath = p.join(dir.path, fileName);
    final file = File(filePath);
    await file.writeAsString(data.toJsonString(), flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(filePath, mimeType: 'application/json')],
        text: 'Bản sao lưu dữ liệu Sổ Thu Chi',
      ),
    );
  }

  /// Saves backup using Android Storage Access Framework (no storage permission needed).
  /// Returns `true` if saved, `false` if user cancelled.
  static Future<bool> saveBackupToDevice(BackupData data) async {
    final fileName = buildBackupFileName(
      now: DateTime.fromMillisecondsSinceEpoch(data.exportedAt),
    );
    final Uint8List bytes = Uint8List.fromList(utf8.encode(data.toJsonString()));
    final String? savedPath = await FilePicker.platform.saveFile(
      dialogTitle: 'Chọn nơi lưu file sao lưu',
      fileName: fileName,
      bytes: bytes,
    );
    return savedPath != null;
  }

  /// Picks and validates a backup JSON file.
  /// Returns `null` if user cancelled, or throws [BackupValidationException] / [Exception].
  static Future<BackupData?> pickAndValidateBackup() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: true,
    );
    if (result == null || result.files.isEmpty) {
      return null;
    }

    final PlatformFile file = result.files.first;
    final String rawContent;
    if (file.bytes != null) {
      rawContent = utf8.decode(file.bytes!);
    } else if (file.path != null) {
      rawContent = await File(file.path!).readAsString();
    } else {
      throw const BackupValidationException('Không thể đọc nội dung file đã chọn.');
    }

    return BackupData.parseAndValidate(rawContent);
  }

  /// Shared restore flow used by both Onboarding and Backup & Restore screens.
  static Future<bool> runRestoreFlow(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final financeProvider = context.read<FinanceProvider>();
    final settingsProvider = context.read<SettingsProvider>();

    try {
      final BackupData? backup = await pickAndValidateBackup();
      if (backup == null) return false;
      if (!context.mounted) return false;

      final exportedStr = formatDateTimeVn(
        DateTime.fromMillisecondsSinceEpoch(backup.exportedAt),
      );
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Xác nhận khôi phục dữ liệu'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Người dùng: ${backup.settings.userName}'),
              Text('Ngày sao lưu: $exportedStr'),
              const SizedBox(height: 8),
              Text('• Số ví: ${backup.wallets.length}'),
              Text('• Số hạng mục: ${backup.categories.length}'),
              Text('• Số giao dịch: ${backup.transactions.length}'),
              Text('• Số hạn mức: ${backup.budgets.length}'),
              const SizedBox(height: 12),
              const Text(
                'Dữ liệu hiện tại sẽ bị thay thế hoàn toàn bởi bản sao lưu này.',
                style: TextStyle(
                  color: AppColors.expense,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Khôi phục'),
            ),
          ],
        ),
      );

      if (confirmed != true) return false;

      await financeProvider.restoreBackup(backup);
      final int? defaultWalletId =
          backup.wallets.isNotEmpty ? backup.wallets.first.id : null;
      await settingsProvider.applyRestoredSettings(
        userName: backup.settings.userName,
        hideBalance: backup.settings.hideBalance,
        defaultWalletId: defaultWalletId,
      );

      messenger.showSnackBar(
        const SnackBar(content: Text('Đã khôi phục dữ liệu thành công.')),
      );
      return true;
    } on BackupValidationException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.expense,
        ),
      );
      return false;
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Không thể khôi phục dữ liệu: $e'),
          backgroundColor: AppColors.expense,
        ),
      );
      return false;
    }
  }
}
