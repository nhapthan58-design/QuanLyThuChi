import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:so_thu_chi/database/database_helper.dart';
import 'package:so_thu_chi/database/finance_repository.dart';
import 'package:so_thu_chi/models/transaction_item.dart';
import 'package:so_thu_chi/providers/finance_provider.dart';
import 'package:so_thu_chi/providers/settings_provider.dart';
import 'package:so_thu_chi/screens/onboarding_screen.dart';
import 'package:so_thu_chi/screens/reports_screen.dart';
import 'package:so_thu_chi/widgets/transaction_tile.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('Onboarding validates empty name', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final dbHelper = DatabaseHelper(
      databaseFactoryOverride: databaseFactoryFfi,
      dbPathOverride: inMemoryDatabasePath,
    );
    final repo = FinanceRepository(dbHelper);
    final settings = SettingsProvider();
    final finance = FinanceProvider(repo);

    await tester.runAsync(() async {
      await settings.load();
      await finance.refreshAll();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: <ChangeNotifierProvider<ChangeNotifier>>[
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ChangeNotifierProvider<FinanceProvider>.value(value: finance),
        ],
        child: const MaterialApp(
          home: OnboardingScreen(),
        ),
      ),
    );

    await tester.tap(find.text('Bắt đầu'));
    await tester.pumpAndSettle();

    expect(find.text('Vui lòng nhập tên của bạn.'), findsOneWidget);

    await tester.runAsync(() async {
      await dbHelper.close();
    });
  });

  testWidgets('TransactionTile renders without overflow on 360dp with 1.3x text scale',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tx = TransactionModel(
      id: 1,
      type: TransactionTypes.expense,
      amount: 125000000,
      walletId: 1,
      categoryId: 1,
      note: 'Thanh toán hóa đơn tiền điện và nước sinh hoạt tháng 12',
      date: DateTime(2026, 12, 14, 14, 30).millisecondsSinceEpoch,
      isAdjustment: false,
      createdAt: DateTime(2026, 12, 14, 14, 30).millisecondsSinceEpoch,
      walletName: 'Ngân hàng Vietcombank',
      categoryName: 'Hóa đơn & Tiện ích',
      categoryIcon: 'receipt_long',
      categoryColor: 0xFFF59E0B,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
          child: Scaffold(
            body: TransactionTile(transaction: tx),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('-125.000.000 đ'), findsOneWidget);
  });

  testWidgets('ReportsScreen renders without overflow on 360dp with 1.3x text scale',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'user_name': 'Minh Anh',
      'has_onboarded': true,
    });
    final dbHelper = DatabaseHelper(
      databaseFactoryOverride: databaseFactoryFfi,
      dbPathOverride: inMemoryDatabasePath,
    );
    final repo = FinanceRepository(dbHelper);
    final settings = SettingsProvider();
    final finance = FinanceProvider(repo);

    await tester.runAsync(() async {
      await settings.load();
      await finance.refreshAll();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: <ChangeNotifierProvider<ChangeNotifier>>[
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ChangeNotifierProvider<FinanceProvider>.value(value: finance),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: ReportsScreen(),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.runAsync(() async {
      await dbHelper.close();
    });
  });
}
