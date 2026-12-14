import 'package:material_ui/material_ui.dart';

import '../models/transaction_item.dart';
import '../utils/app_colors.dart';
import '../utils/currency_formatter.dart';
import '../utils/date_utils_vn.dart';

Future<bool> showDeleteConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Xóa',
}) async {
  final bool? result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result == true;
}

/// Two-layer confirmation dialog for wiping all app data (requires typing "XOA").
Future<bool> showWipeAllConfirmDialog(BuildContext context) async {
  final bool firstConfirm = await showDeleteConfirmDialog(
    context,
    title: 'Xóa toàn bộ dữ liệu?',
    message:
        'Tất cả ví, giao dịch, hạng mục tùy chỉnh và hạn mức sẽ bị xóa sạch. '
        'Hành động này không thể hoàn tác nếu bạn chưa sao lưu.',
    confirmLabel: 'Tiếp tục',
  );
  if (!firstConfirm || !context.mounted) return false;

  final controller = TextEditingController();
  final bool? secondConfirm = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final bool canDelete = controller.text.trim().toUpperCase() == 'XOA';
        return AlertDialog(
          title: const Text('Xác nhận lần cuối'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Nhập chữ XOA (không phân biệt hoa thường) để mở khóa nút xóa vĩnh viễn:',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  hintText: 'Nhập XOA',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
              onPressed: canDelete ? () => Navigator.of(ctx).pop(true) : null,
              child: const Text('Xóa vĩnh viễn'),
            ),
          ],
        );
      },
    ),
  );
  controller.dispose();
  return secondConfirm == true;
}

/// Read-only inspection + delete dialog for balance adjustment transactions (`is_adjustment = 1`).
Future<bool> showAdjustmentDetailDialog(
  BuildContext context, {
  required TransactionModel transaction,
}) async {
  final dt = DateTime.fromMillisecondsSinceEpoch(transaction.date);
  final String signedAmount = formatVnd(
    transaction.isIncome ? transaction.amount : -transaction.amount,
    showSign: true,
  );
  final bool? deleteRequested = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Giao dịch điều chỉnh số dư'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Ví: ${transaction.walletName ?? 'Ví'}'),
          const SizedBox(height: 6),
          Text(
            'Số tiền điều chỉnh: $signedAmount',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color:
                  transaction.isIncome ? AppColors.income : AppColors.expense,
            ),
          ),
          const SizedBox(height: 6),
          Text('Thời gian: ${formatDateTimeVn(dt)}'),
          const SizedBox(height: 10),
          const Text(
            'Giao dịch điều chỉnh số dư không hỗ trợ chỉnh sửa trực tiếp. '
            'Nếu muốn thay đổi, hãy xóa giao dịch này hoặc dùng chức năng Điều chỉnh số dư trên ví.',
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Đóng'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Xóa'),
        ),
      ],
    ),
  );
  return deleteRequested == true;
}
