import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/wallet.dart';
import '../providers/finance_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/app_colors.dart';
import '../utils/app_icons.dart';
import '../utils/currency_formatter.dart';
import '../widgets/amount_input_field.dart';
import '../widgets/confirm_dialogs.dart';
import '../widgets/icon_color_picker.dart';
import 'wallet_detail_screen.dart';

class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final settings = context.watch<SettingsProvider>();
    final bool hideBalance = settings.hideBalance;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Tài khoản (Ví)'),
        actions: <Widget>[
          IconButton(
            onPressed: settings.toggleHideBalance,
            tooltip: hideBalance ? 'Hiện số dư' : 'Ẩn số dư',
            icon: Icon(
              hideBalance
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded,
            ),
          ),
          IconButton(
            onPressed: () => _showWalletFormDialog(context),
            tooltip: 'Thêm ví mới',
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: finance.refreshAll,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
          children: <Widget>[
            // Total Balance Header Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Tổng số dư các ví',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatVnd(finance.totalBalance, hidden: hideBalance),
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: (!hideBalance && finance.totalBalance < 0)
                                  ? AppColors.expense
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            ...finance.wallets.map((wallet) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _WalletCard(
                  wallet: wallet,
                  hideBalance: hideBalance,
                  canDelete: finance.wallets.length > 1,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => WalletDetailScreen(walletId: wallet.id!),
                      ),
                    );
                  },
                  onEdit: () => _showWalletFormDialog(context, existing: wallet),
                  onAdjust: () => _showAdjustBalanceDialog(context, wallet),
                  onDelete: () => _confirmDeleteWallet(context, wallet),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _showWalletFormDialog(
    BuildContext context, {
    WalletModel? existing,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final initialCtrl = TextEditingController(
      text: existing != null ? formatPlainNumber(existing.initialBalance) : '0',
    );
    String selectedType = existing?.type ?? WalletTypes.cash;
    String selectedIcon = existing?.icon ?? 'payments';
    int selectedColor = existing?.color ?? AppColors.paletteColors.first;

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
                      existing == null ? 'Thêm ví mới' : 'Chỉnh sửa ví',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tên ví',
                        hintText: 'Ví dụ: Momo, Techcombank...',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Vui lòng nhập tên ví.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedType,
                      decoration: const InputDecoration(
                        labelText: 'Loại ví',
                        border: OutlineInputBorder(),
                      ),
                      items: WalletTypes.all
                          .map(
                            (t) => DropdownMenuItem<String>(
                              value: t,
                              child: Text(WalletTypes.label(t)),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => selectedType = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    AmountInputField(
                      controller: initialCtrl,
                      labelText: 'Số dư ban đầu',
                      hintText: '0',
                      validator: (v) {
                        final val = parseVndInput(v ?? '');
                        if (val != null && val < 0) {
                          return 'Số dư ban đầu không được âm.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    IconColorPicker(
                      iconKeys: kWalletIconKeys,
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
                        final int initBal = parseVndInput(initialCtrl.text) ?? 0;
                        try {
                          if (existing == null) {
                            await finance.addWallet(
                              name: nameCtrl.text,
                              type: selectedType,
                              icon: selectedIcon,
                              color: selectedColor,
                              initialBalance: initBal,
                            );
                          } else {
                            await finance.updateWallet(
                              existing.copyWith(
                                name: nameCtrl.text,
                                type: selectedType,
                                icon: selectedIcon,
                                color: selectedColor,
                                initialBalance: initBal,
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
                      child: const Text('Lưu ví'),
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
    initialCtrl.dispose();

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(existing == null ? 'Đã thêm ví mới.' : 'Đã cập nhật ví.'),
        ),
      );
    }
  }

  Future<void> _showAdjustBalanceDialog(
    BuildContext context,
    WalletModel wallet,
  ) async {
    final formKey = GlobalKey<FormState>();
    bool isNegative = wallet.balance < 0;
    final ctrl = TextEditingController(
      text: formatPlainNumber(wallet.balance.abs()),
    );

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            title: Text('Điều chỉnh số dư: ${wallet.name}'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Số dư hiện tại: ${formatVnd(wallet.balance)}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      FilterChip(
                        label: const Text('Số âm (-)'),
                        selected: isNegative,
                        onSelected: (v) => setState(() => isNegative = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AmountInputField(
                    controller: ctrl,
                    autofocus: true,
                    labelText: 'Số dư thực tế',
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Vui lòng nhập số dư thực tế.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Ứng dụng sẽ tạo 1 giao dịch "Điều chỉnh số dư" để khớp với số tiền thực tế này.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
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
                child: const Text('Xác nhận'),
              ),
            ],
          );
        },
      ),
    );

    final int absAmount = parseVndInput(ctrl.text) ?? 0;
    final int actualBalance = isNegative ? -absAmount : absAmount;
    ctrl.dispose();

    if (confirmed != true || !context.mounted) return;
    try {
      final bool created = await context.read<FinanceProvider>().adjustWalletBalance(
            walletId: wallet.id!,
            actualBalance: actualBalance,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              created
                  ? 'Đã điều chỉnh số dư ví.'
                  : 'Số dư đã khớp, không cần điều chỉnh.',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi điều chỉnh số dư: $e'),
            backgroundColor: AppColors.expense,
          ),
        );
      }
    }
  }

  Future<void> _confirmDeleteWallet(
    BuildContext context,
    WalletModel wallet,
  ) async {
    final finance = context.read<FinanceProvider>();
    if (finance.wallets.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể xóa ví cuối cùng. Luôn phải có ít nhất 1 ví.'),
          backgroundColor: AppColors.expense,
        ),
      );
      return;
    }

    final int txCount = await finance.countTransactionsForWallet(wallet.id!);
    if (!context.mounted) return;

    final bool confirmed = await showDeleteConfirmDialog(
      context,
      title: 'Xóa ví "${wallet.name}"?',
      message: txCount > 0
          ? 'Ví này có $txCount giao dịch liên quan (bao gồm cả chuyển khoản). '
              'Toàn bộ $txCount giao dịch này sẽ bị xóa theo. Bạn chắc chắn muốn xóa?'
          : 'Bạn chắc chắn muốn xóa ví này?',
    );

    if (!confirmed || !context.mounted) return;
    await finance.deleteWallet(wallet.id!);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã xóa ví "${wallet.name}".')),
      );
    }
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.wallet,
    required this.hideBalance,
    required this.canDelete,
    required this.onTap,
    required this.onEdit,
    required this.onAdjust,
    required this.onDelete,
  });

  final WalletModel wallet;
  final bool hideBalance;
  final bool canDelete;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onAdjust;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final Color color = Color(wallet.color);
    final bool isNeg = !hideBalance && wallet.balance < 0;

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
          child: Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(iconFromKey(wallet.icon), color: color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      wallet.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      wallet.typeLabel,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatVnd(wallet.balance, hidden: hideBalance),
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: isNeg ? AppColors.expense : AppColors.textPrimary,
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (val) {
                  if (val == 'edit') onEdit();
                  if (val == 'adjust') onAdjust();
                  if (val == 'delete') onDelete();
                },
                itemBuilder: (_) => <PopupMenuEntry<String>>[
                  const PopupMenuItem<String>(
                    value: 'edit',
                    child: Text('Sửa ví'),
                  ),
                  const PopupMenuItem<String>(
                    value: 'adjust',
                    child: Text('Điều chỉnh số dư'),
                  ),
                  if (canDelete)
                    const PopupMenuItem<String>(
                      value: 'delete',
                      child: Text(
                        'Xóa ví',
                        style: TextStyle(color: AppColors.expense),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
