import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/budget.dart';
import '../models/category.dart';
import '../providers/finance_provider.dart';
import '../utils/accounting_helpers.dart';
import '../utils/app_colors.dart';
import '../utils/app_icons.dart';
import '../utils/currency_formatter.dart';
import '../widgets/amount_input_field.dart';
import '../widgets/confirm_dialogs.dart';
import '../widgets/empty_state.dart';

class BudgetsScreen extends StatelessWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final budgets = finance.budgetProgressList;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Hạn mức chi tiêu'),
        actions: <Widget>[
          IconButton(
            onPressed: () => _showBudgetDialog(context),
            tooltip: 'Thêm hạn mức',
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
      body: budgets.isEmpty
          ? EmptyState(
              icon: Icons.track_changes_rounded,
              title: 'Chưa có hạn mức nào',
              message:
                  'Đặt hạn mức tổng tháng hoặc theo từng hạng mục chi để kiểm soát chi tiêu hiệu quả.',
              actionLabel: 'Thêm hạn mức',
              onAction: () => _showBudgetDialog(context),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              itemCount: budgets.length,
              itemBuilder: (ctx, index) {
                final bp = budgets[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _BudgetCard(
                    progress: bp,
                    onEdit: () => _showBudgetDialog(context, existing: bp),
                    onDelete: () => _deleteBudget(context, bp),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _showBudgetDialog(
    BuildContext context, {
    BudgetProgress? existing,
  }) async {
    final finance = context.read<FinanceProvider>();
    final formKey = GlobalKey<FormState>();
    final amountCtrl = TextEditingController(
      text: existing != null ? formatPlainNumber(existing.budget.amount) : '',
    );

    final Set<int?> usedTargets = finance.budgetProgressList
        .map((b) => b.budget.categoryId)
        .toSet();
    final List<CategoryModel> expenseCats = finance.expenseCategories;

    int? selectedCategoryId = existing?.budget.categoryId;
    if (existing == null) {
      if (usedTargets.contains(null)) {
        final available = expenseCats
            .where((c) => !usedTargets.contains(c.id))
            .toList();
        if (available.isNotEmpty) {
          selectedCategoryId = available.first.id;
        }
      } else {
        selectedCategoryId = null;
      }
    }

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            title: Text(existing == null ? 'Thêm hạn mức' : 'Sửa hạn mức'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (existing == null)
                    DropdownButtonFormField<int?>(
                      initialValue: selectedCategoryId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Áp dụng cho',
                        border: OutlineInputBorder(),
                      ),
                      items: <DropdownMenuItem<int?>>[
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Hạn mức tổng tháng'),
                        ),
                        ...expenseCats.map(
                          (c) => DropdownMenuItem<int?>(
                            value: c.id,
                            child: Text(c.name),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => selectedCategoryId = v),
                    )
                  else
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        existing.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text('Hạn mức lặp lại hàng tháng'),
                    ),
                  const SizedBox(height: 12),
                  AmountInputField(
                    controller: amountCtrl,
                    autofocus: true,
                    labelText: 'Số tiền hạn mức / tháng',
                    validator: (v) {
                      final amt = parseVndInput(v ?? '');
                      if (amt == null || amt <= 0) {
                        return 'Vui lòng nhập số tiền lớn hơn 0.';
                      }
                      return null;
                    },
                  ),
                ],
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
          );
        },
      ),
    );

    final int? amount = parseVndInput(amountCtrl.text);
    amountCtrl.dispose();

    if (saved == true && amount != null && context.mounted) {
      await finance.saveBudget(
        categoryId: existing != null ? existing.budget.categoryId : selectedCategoryId,
        amount: amount,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã lưu hạn mức chi tiêu.')),
        );
      }
    }
  }

  Future<void> _deleteBudget(BuildContext context, BudgetProgress bp) async {
    final bool confirmed = await showDeleteConfirmDialog(
      context,
      title: 'Xóa hạn mức?',
      message: 'Bạn chắc chắn muốn xóa "${bp.title}"?',
    );
    if (!confirmed || !context.mounted || bp.budget.id == null) return;
    await context.read<FinanceProvider>().deleteBudget(bp.budget.id!);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã xóa hạn mức.')),
      );
    }
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({
    required this.progress,
    required this.onEdit,
    required this.onDelete,
  });

  final BudgetProgress progress;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final Color statusColor;
    switch (progress.status) {
      case BudgetStatus.exceeded:
        statusColor = AppColors.expense;
        break;
      case BudgetStatus.warning:
        statusColor = AppColors.warning;
        break;
      case BudgetStatus.normal:
        statusColor = AppColors.primary;
        break;
    }

    final double barValue = (progress.percent / 100.0).clamp(0.0, 1.0);
    final bool isOver = progress.remaining < 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: (progress.category != null
                            ? Color(progress.category!.color)
                            : AppColors.primary)
                        .withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    progress.category != null
                        ? iconFromKey(progress.category!.icon)
                        : Icons.account_balance_wallet_rounded,
                    color: progress.category != null
                        ? Color(progress.category!.color)
                        : AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    progress.title,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${progress.percent.toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'edit') onEdit();
                    if (v == 'delete') onDelete();
                  },
                  itemBuilder: (_) => const <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(value: 'edit', child: Text('Sửa')),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Text(
                        'Xóa',
                        style: TextStyle(color: AppColors.expense),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: barValue,
                minHeight: 10,
                backgroundColor: AppColors.background,
                valueColor: AlwaysStoppedAnimation<Color>(statusColor),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Flexible(
                  child: Text(
                    'Đã chi: ${formatVnd(progress.spent)} / ${formatVnd(progress.budget.amount)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    isOver
                        ? 'Vượt ${formatVnd(progress.remaining.abs())}'
                        : 'Còn ${formatVnd(progress.remaining)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isOver ? AppColors.expense : AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
