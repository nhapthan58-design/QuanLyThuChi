import 'package:material_ui/material_ui.dart';

import '../models/transaction_item.dart';
import '../utils/app_colors.dart';
import '../utils/app_icons.dart';
import '../utils/currency_formatter.dart';
import '../utils/date_utils_vn.dart';

/// Reusable transaction list row used across Overview, Sổ ghi chép, and Wallet Detail.
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    this.contextWalletId,
    this.onTap,
  });

  final TransactionModel transaction;

  /// When non-null (in Wallet Detail), transfers show +/- direction relative to this wallet.
  final int? contextWalletId;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool isTransfer = transaction.isTransfer;
    final bool isAdjustment = transaction.isAdjustment;

    final Color badgeColor;
    final IconData badgeIcon;
    final String title;

    if (isTransfer) {
      badgeColor = AppColors.transfer;
      badgeIcon = Icons.swap_horiz_rounded;
      final String fromName = transaction.walletName ?? 'Ví nguồn';
      final String toName = transaction.toWalletName ?? 'Ví đích';
      title = 'Chuyển khoản: $fromName → $toName';
    } else if (isAdjustment) {
      badgeColor = AppColors.textSecondary;
      badgeIcon = Icons.tune_rounded;
      title = 'Điều chỉnh số dư';
    } else {
      badgeColor = Color(transaction.categoryColor ?? AppColors.primary.toARGB32());
      badgeIcon = iconFromKey(transaction.categoryIcon ?? 'category');
      title = transaction.categoryName ?? 'Khác';
    }

    final DateTime dt = DateTime.fromMillisecondsSinceEpoch(transaction.date);
    final String timeStr = formatTimeVn(dt);
    final List<String> subParts = <String>[];
    if (transaction.note.trim().isNotEmpty && !isAdjustment) {
      subParts.add(transaction.note.trim());
    }
    if (!isTransfer) {
      subParts.add(transaction.walletName ?? 'Ví');
    }
    subParts.add(timeStr);
    final String subtitle = subParts.join(' · ');

    // Determine amount text and color
    final String amountText;
    final Color amountColor;

    if (isTransfer) {
      if (contextWalletId != null) {
        final bool isIncoming = transaction.toWalletId == contextWalletId;
        amountText = formatVnd(
          isIncoming ? transaction.amount : -transaction.amount,
          showSign: true,
        );
        amountColor = isIncoming ? AppColors.income : AppColors.expense;
      } else {
        amountText = formatVnd(transaction.amount);
        amountColor = AppColors.transfer;
      }
    } else if (transaction.isIncome) {
      amountText = formatVnd(transaction.amount, showSign: true);
      amountColor = AppColors.income;
    } else {
      amountText = formatVnd(-transaction.amount, showSign: true);
      amountColor = AppColors.expense;
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(badgeIcon, color: badgeColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 130),
              child: Text(
                amountText,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: amountColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
