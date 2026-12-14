import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/category.dart';
import '../models/transaction_item.dart';
import '../models/wallet.dart';
import '../providers/finance_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/app_colors.dart';
import '../utils/app_icons.dart';
import '../utils/currency_formatter.dart';
import '../utils/date_utils_vn.dart';
import '../widgets/amount_input_field.dart';
import '../widgets/confirm_dialogs.dart';

class AddEditTransactionScreen extends StatefulWidget {
  const AddEditTransactionScreen({
    super.key,
    this.existingTransaction,
  });

  final TransactionModel? existingTransaction;

  @override
  State<AddEditTransactionScreen> createState() =>
      _AddEditTransactionScreenState();
}

class _AddEditTransactionScreenState extends State<AddEditTransactionScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _amountFocus = FocusNode();

  late String _txType;
  int? _selectedCategoryId;
  int? _selectedWalletId;
  int? _selectedToWalletId;
  late DateTime _selectedDateTime;
  bool _saving = false;

  bool get _isEditing => widget.existingTransaction != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTransaction;
    final finance = context.read<FinanceProvider>();
    final settings = context.read<SettingsProvider>();

    if (existing != null) {
      _txType = existing.type;
      _amountCtrl.text = formatPlainNumber(existing.amount);
      _noteCtrl.text = existing.note;
      _selectedCategoryId = existing.categoryId;
      _selectedWalletId = existing.walletId;
      _selectedToWalletId = existing.toWalletId;
      _selectedDateTime =
          DateTime.fromMillisecondsSinceEpoch(existing.date);
    } else {
      _txType = TransactionTypes.expense;
      _selectedDateTime = DateTime.now();
      final wallets = finance.wallets;
      if (wallets.isNotEmpty) {
        final int? lastId = settings.lastWalletId;
        final bool hasLast =
            lastId != null && wallets.any((w) => w.id == lastId);
        _selectedWalletId = hasLast ? lastId : wallets.first.id;
        if (wallets.length >= 2) {
          _selectedToWalletId = wallets
              .firstWhere((w) => w.id != _selectedWalletId)
              .id;
        }
      }
      final expCats = finance.expenseCategories;
      if (expCats.isNotEmpty) {
        _selectedCategoryId = expCats.first.id;
      }
    }

    final int initialIndex = _txType == TransactionTypes.income
        ? 1
        : (_txType == TransactionTypes.transfer ? 2 : 0);
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: initialIndex,
    );
    _tabController.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (_isEditing || _tabController.indexIsChanging) return;
    final finance = context.read<FinanceProvider>();
    setState(() {
      if (_tabController.index == 0) {
        _txType = TransactionTypes.expense;
        final cats = finance.expenseCategories;
        if (cats.isNotEmpty &&
            !cats.any((c) => c.id == _selectedCategoryId)) {
          _selectedCategoryId = cats.first.id;
        }
      } else if (_tabController.index == 1) {
        _txType = TransactionTypes.income;
        final cats = finance.incomeCategories;
        if (cats.isNotEmpty &&
            !cats.any((c) => c.id == _selectedCategoryId)) {
          _selectedCategoryId = cats.first.id;
        }
      } else {
        _txType = TransactionTypes.transfer;
        final wallets = finance.wallets;
        if (wallets.length >= 2 &&
            (_selectedToWalletId == null ||
                _selectedToWalletId == _selectedWalletId)) {
          _selectedToWalletId = wallets
              .firstWhere((w) => w.id != _selectedWalletId)
              .id;
        }
      }
    });
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  Color get _accentColor {
    switch (_txType) {
      case TransactionTypes.income:
        return AppColors.income;
      case TransactionTypes.transfer:
        return AppColors.transfer;
      case TransactionTypes.expense:
      default:
        return AppColors.expense;
    }
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: const Locale('vi', 'VN'),
    );
    if (picked == null) return;
    setState(() {
      _selectedDateTime = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _selectedDateTime.hour,
        _selectedDateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (picked == null) return;
    setState(() {
      _selectedDateTime = DateTime(
        _selectedDateTime.year,
        _selectedDateTime.month,
        _selectedDateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final finance = context.read<FinanceProvider>();
    final settings = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final int? amount = parseVndInput(_amountCtrl.text);
    if (amount == null || amount <= 0) {
      _showError('Vui lòng nhập số tiền lớn hơn 0.');
      return;
    }
    if (amount > kMaxTransactionAmount) {
      _showError('Số tiền tối đa là 12 chữ số.');
      return;
    }
    if (_selectedWalletId == null) {
      _showError('Vui lòng chọn ví.');
      return;
    }

    if (_txType == TransactionTypes.transfer) {
      if (finance.wallets.length < 2) {
        _showError('Cần ít nhất 2 ví để thực hiện chuyển khoản.');
        return;
      }
      if (_selectedToWalletId == null ||
          _selectedToWalletId == _selectedWalletId) {
        _showError('Ví nguồn và ví đích phải khác nhau.');
        return;
      }
    } else {
      if (_selectedCategoryId == null) {
        _showError('Vui lòng chọn hạng mục.');
        return;
      }
    }

    setState(() => _saving = true);
    try {
      final int nowMillis = DateTime.now().millisecondsSinceEpoch;
      final tx = TransactionModel(
        id: widget.existingTransaction?.id,
        type: _txType,
        amount: amount,
        walletId: _selectedWalletId!,
        toWalletId:
            _txType == TransactionTypes.transfer ? _selectedToWalletId : null,
        categoryId:
            _txType == TransactionTypes.transfer ? null : _selectedCategoryId,
        note: _noteCtrl.text.trim(),
        date: _selectedDateTime.millisecondsSinceEpoch,
        isAdjustment: false,
        createdAt: widget.existingTransaction?.createdAt ?? nowMillis,
      );

      final String? budgetWarning = await finance.saveTransaction(tx);
      await settings.setLastWalletId(_selectedWalletId!);

      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            budgetWarning ??
                (_isEditing
                    ? 'Đã cập nhật giao dịch.'
                    : 'Đã lưu giao dịch.'),
          ),
          backgroundColor: budgetWarning != null
              ? (budgetWarning.contains('đã vượt')
                  ? AppColors.expense
                  : const Color(0xFFD97706))
              : null,
          duration: Duration(seconds: budgetWarning != null ? 4 : 2),
        ),
      );
    } catch (e) {
      if (mounted) {
        _showError('Không thể lưu giao dịch: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _deleteExisting() async {
    final existing = widget.existingTransaction;
    if (existing?.id == null) return;
    final bool confirmed = await showDeleteConfirmDialog(
      context,
      title: 'Xóa giao dịch?',
      message: 'Giao dịch này sẽ bị xóa và số dư ví sẽ được tính lại.',
    );
    if (!confirmed || !mounted) return;

    await context.read<FinanceProvider>().deleteTransaction(existing!.id!);
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã xóa giao dịch.')),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.expense,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final hideBalance = context.watch<SettingsProvider>().hideBalance;
    final List<WalletModel> wallets = finance.wallets;
    final List<CategoryModel> categories = _txType == TransactionTypes.income
        ? finance.incomeCategories
        : finance.expenseCategories;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_isEditing ? 'Sửa giao dịch' : 'Ghi chép giao dịch'),
        actions: <Widget>[
          if (_isEditing)
            IconButton(
              onPressed: _deleteExisting,
              tooltip: 'Xóa giao dịch',
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.expense,
              ),
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          onTap: _isEditing
              ? (_) {
                  final int lockedIndex = _txType == TransactionTypes.income
                      ? 1
                      : (_txType == TransactionTypes.transfer ? 2 : 0);
                  _tabController.index = lockedIndex;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Không thể đổi loại giao dịch khi đang chỉnh sửa.',
                      ),
                    ),
                  );
                }
              : null,
          tabs: const <Tab>[
            Tab(text: 'Chi tiền'),
            Tab(text: 'Thu tiền'),
            Tab(text: 'Chuyển khoản'),
          ],
        ),
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                // Amount Input
                AmountInputField(
                  controller: _amountCtrl,
                  focusNode: _amountFocus,
                  autofocus: !_isEditing,
                  large: true,
                  accentColor: _accentColor,
                ),
                const SizedBox(height: 14),

                // Category Grid (for Expense / Income)
                if (_txType != TransactionTypes.transfer) ...<Widget>[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Hạng mục',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: categories.length,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 8,
                              childAspectRatio: 0.9,
                            ),
                            itemBuilder: (ctx, index) {
                              final cat = categories[index];
                              final bool selected =
                                  cat.id == _selectedCategoryId;
                              final Color catColor = Color(cat.color);
                              return InkWell(
                                onTap: () => setState(
                                  () => _selectedCategoryId = cat.id,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? catColor.withValues(alpha: 0.14)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                    border: selected
                                        ? Border.all(
                                            color: catColor,
                                            width: 1.6,
                                          )
                                        : null,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: <Widget>[
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: catColor.withValues(
                                            alpha: 0.15,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          iconFromKey(cat.icon),
                                          color: catColor,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        cat.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else if (wallets.length < 2) ...<Widget>[
                  Card(
                    color: AppColors.warningLight,
                    child: const Padding(
                      padding: EdgeInsets.all(14),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.info_outline_rounded,
                            color: AppColors.warning,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Cần ít nhất 2 ví để thực hiện chuyển khoản. '
                              'Hãy tạo thêm ví ở tab Tài khoản.',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Wallet Selection Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: <Widget>[
                        DropdownButtonFormField<int>(
                          key: ValueKey<String>('from_${_txType}_$_selectedWalletId'),
                          initialValue: wallets.any((w) => w.id == _selectedWalletId)
                              ? _selectedWalletId
                              : null,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: _txType == TransactionTypes.transfer
                                ? 'Từ ví'
                                : 'Ví',
                            border: const OutlineInputBorder(),
                          ),
                          items: wallets.map((w) {
                            return DropdownMenuItem<int>(
                              value: w.id,
                              child: Text(
                                '${w.name} (${formatVnd(w.balance, hidden: hideBalance)})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (v) {
                            setState(() => _selectedWalletId = v);
                          },
                        ),
                        if (_txType == TransactionTypes.transfer) ...<Widget>[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            key: ValueKey<String>('to_${_txType}_$_selectedToWalletId'),
                            initialValue: wallets.any((w) => w.id == _selectedToWalletId)
                                ? _selectedToWalletId
                                : null,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Đến ví',
                              border: OutlineInputBorder(),
                            ),
                            items: wallets.map((w) {
                              return DropdownMenuItem<int>(
                                value: w.id,
                                child: Text(
                                  '${w.name} (${formatVnd(w.balance, hidden: hideBalance)})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (v) {
                              setState(() => _selectedToWalletId = v);
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Date, Time & Note Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickDate,
                                icon: const Icon(Icons.calendar_today_rounded, size: 18),
                                label: Text(formatDateVn(_selectedDateTime)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickTime,
                                icon: const Icon(Icons.access_time_rounded, size: 18),
                                label: Text(formatTimeVn(_selectedDateTime)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _noteCtrl,
                          maxLength: 150,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Ghi chú (tùy chọn)',
                            hintText: 'Nhập diễn giải...',
                            border: OutlineInputBorder(),
                            counterText: '',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Pinned Save Button (never covered by keyboard because Scaffold resizeToAvoidBottomInset = true)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: _accentColor,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Lưu',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
