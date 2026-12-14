import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/transaction_item.dart';
import '../models/wallet.dart';
import '../providers/finance_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/app_colors.dart';
import '../utils/app_icons.dart';
import '../utils/currency_formatter.dart';
import '../utils/date_utils_vn.dart';
import '../widgets/confirm_dialogs.dart';
import '../widgets/empty_state.dart';
import '../widgets/transaction_tile.dart';
import 'add_edit_transaction_screen.dart';

class WalletDetailScreen extends StatefulWidget {
  const WalletDetailScreen({super.key, required this.walletId});

  final int walletId;

  @override
  State<WalletDetailScreen> createState() => _WalletDetailScreenState();
}

class _WalletDetailScreenState extends State<WalletDetailScreen> {
  late Future<List<TransactionModel>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = context
        .read<FinanceProvider>()
        .getWalletTransactions(widget.walletId);
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final hideBalance = context.watch<SettingsProvider>().hideBalance;

    final WalletModel? wallet = finance.wallets.cast<WalletModel?>().firstWhere(
          (w) => w?.id == widget.walletId,
          orElse: () => null,
        );

    if (wallet == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết ví')),
        body: const EmptyState(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Ví không tồn tại',
          message: 'Ví này có thể đã bị xóa.',
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(wallet.name),
      ),
      body: FutureBuilder<List<TransactionModel>>(
        future: _future,
        builder: (ctx, snapshot) {
          final txs = snapshot.data ?? <TransactionModel>[];
          final groups = _groupByDay(txs);

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            itemCount: groups.isEmpty ? 2 : groups.length + 1,
            itemBuilder: (ctx, index) {
              if (index == 0) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Color(wallet.color).withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            iconFromKey(wallet.icon),
                            color: Color(wallet.color),
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                wallet.typeLabel,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatVnd(wallet.balance, hidden: hideBalance),
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: (!hideBalance && wallet.balance < 0)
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
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting &&
                  groups.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              if (groups.isEmpty) {
                return const EmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: 'Ví chưa có giao dịch',
                  message:
                      'Các khoản thu, chi hoặc chuyển khoản qua ví này sẽ hiển thị tại đây.',
                );
              }

              final group = groups[index - 1];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                      child: Text(
                        formatDayGroupHeader(group.day),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ...group.items.map(
                      (tx) => TransactionTile(
                        transaction: tx,
                        contextWalletId: wallet.id,
                        onTap: () => _onTapTx(tx),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _onTapTx(TransactionModel tx) async {
    if (tx.isAdjustment) {
      final del = await showAdjustmentDetailDialog(context, transaction: tx);
      if (del && mounted && tx.id != null) {
        await context.read<FinanceProvider>().deleteTransaction(tx.id!);
        setState(_reload);
      }
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddEditTransactionScreen(existingTransaction: tx),
      ),
    );
    if (mounted) {
      setState(_reload);
    }
  }

  List<({DateTime day, List<TransactionModel> items})> _groupByDay(
    List<TransactionModel> txs,
  ) {
    final Map<DateTime, List<TransactionModel>> map =
        <DateTime, List<TransactionModel>>{};
    for (final tx in txs) {
      final day = localDayOnlyFromMillis(tx.date);
      map.putIfAbsent(day, () => <TransactionModel>[]).add(tx);
    }
    return map.entries
        .map((e) => (day: e.key, items: e.value))
        .toList();
  }
}
