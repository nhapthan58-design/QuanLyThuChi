import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:so_thu_chi/utils/accounting_helpers.dart';
import 'package:so_thu_chi/utils/currency_formatter.dart';
import 'package:so_thu_chi/utils/date_utils_vn.dart';
import 'package:so_thu_chi/utils/vietnamese_search.dart';

void main() {
  group('Currency formatting & input', () {
    test('formatVnd formats Vietnamese currency properly', () {
      expect(formatVnd(0), '0 đ');
      expect(formatVnd(1500000), '1.500.000 đ');
      expect(formatVnd(-50000), '-50.000 đ');
      expect(formatVnd(1500000, showSign: true), '+1.500.000 đ');
      expect(formatVnd(-50000, showSign: true), '-50.000 đ');
      expect(formatVnd(1500000, hidden: true), '******');
    });

    test('ThousandsSeparatorInputFormatter formats and caps at 12 digits', () {
      final formatter = ThousandsSeparatorInputFormatter(maxDigits: 12);

      var val = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(
          text: '1500000',
          selection: TextSelection.collapsed(offset: 7),
        ),
      );
      expect(val.text, '1.500.000');
      expect(val.selection.baseOffset, 9);

      // Capping at 12 digits
      val = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(
          text: '123456789012345',
          selection: TextSelection.collapsed(offset: 15),
        ),
      );
      expect(val.text, '123.456.789.012');
    });
  });

  group('Vietnamese accent-insensitive search', () {
    test('removes diacritics and handles đ/Đ', () {
      expect(removeVietnameseDiacritics('Ăn uống'), 'an uong');
      expect(removeVietnameseDiacritics('Đi chợ & Điện nước'), 'di cho & dien nuoc');
      expect(matchesVietnameseQuery('Ăn uống tại quán phở', 'an uong'), isTrue);
      expect(matchesVietnameseQuery('Đi chơi Đà Lạt', 'di choi da lat'), isTrue);
      expect(matchesVietnameseQuery('Tiền lương tháng 12', 'mua sam'), isFalse);
    });
  });

  group('Date ranges & day group headers', () {
    test('computePeriodRange returns half-open local intervals', () {
      final now = DateTime(2026, 12, 14, 15, 30);

      final thisMonth = computePeriodRange(ReportPeriod.thisMonth, now: now);
      expect(thisMonth.start, DateTime(2026, 12, 1));
      expect(thisMonth.endExclusive, DateTime(2027, 1, 1));

      final lastMonth = computePeriodRange(ReportPeriod.lastMonth, now: now);
      expect(lastMonth.start, DateTime(2026, 11, 1));
      expect(lastMonth.endExclusive, DateTime(2026, 12, 1));

      final thisYear = computePeriodRange(ReportPeriod.thisYear, now: now);
      expect(thisYear.start, DateTime(2026, 1, 1));
      expect(thisYear.endExclusive, DateTime(2027, 1, 1));

      final allTime = computePeriodRange(ReportPeriod.allTime, now: now);
      expect(allTime.start, isNull);
      expect(allTime.endExclusive, isNull);

      final custom = computePeriodRange(
        ReportPeriod.custom,
        customStart: DateTime(2026, 12, 10, 14, 0),
        customEnd: DateTime(2026, 12, 14, 9, 0),
      );
      expect(custom.start, DateTime(2026, 12, 10));
      expect(custom.endExclusive, DateTime(2026, 12, 15));
    });

    test('formatDayGroupHeader formats today, yesterday, and weekday', () {
      final now = DateTime(2026, 12, 14, 14, 0); // Monday
      expect(formatDayGroupHeader(DateTime(2026, 12, 14), now: now), 'Hôm nay');
      expect(formatDayGroupHeader(DateTime(2026, 12, 13), now: now), 'Hôm qua');
      expect(
        formatDayGroupHeader(DateTime(2026, 12, 12), now: now),
        'Thứ Bảy, 12/12/2026',
      );
    });
  });

  group('Budget status thresholds', () {
    test('evaluates 80% warning and >100% exceeded', () {
      expect(
        evaluateBudgetStatus(spent: 799999, limit: 1000000),
        BudgetStatus.normal,
      );
      expect(
        evaluateBudgetStatus(spent: 800000, limit: 1000000),
        BudgetStatus.warning,
      );
      expect(
        evaluateBudgetStatus(spent: 1000000, limit: 1000000),
        BudgetStatus.warning,
      );
      expect(
        evaluateBudgetStatus(spent: 1000001, limit: 1000000),
        BudgetStatus.exceeded,
      );
    });
  });
}
