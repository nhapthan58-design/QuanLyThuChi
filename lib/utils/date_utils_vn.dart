import 'package:intl/intl.dart';

enum ReportPeriod {
  thisMonth,
  lastMonth,
  thisYear,
  allTime,
  custom,
}

extension ReportPeriodX on ReportPeriod {
  String get label {
    switch (this) {
      case ReportPeriod.thisMonth:
        return 'Tháng này';
      case ReportPeriod.lastMonth:
        return 'Tháng trước';
      case ReportPeriod.thisYear:
        return 'Năm nay';
      case ReportPeriod.allTime:
        return 'Tất cả';
      case ReportPeriod.custom:
        return 'Tùy chọn';
    }
  }
}

/// Half-open local date range `[start, endExclusive)`.
/// Null bounds mean unbounded (used for [ReportPeriod.allTime]).
class LocalDateRange {
  const LocalDateRange({this.start, this.endExclusive});

  final DateTime? start;
  final DateTime? endExclusive;

  int? get startMillis => start?.millisecondsSinceEpoch;
  int? get endExclusiveMillis => endExclusive?.millisecondsSinceEpoch;
}

final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');
final DateFormat _timeFormat = DateFormat('HH:mm');
final DateFormat _dateTimeFormat = DateFormat('dd/MM/yyyy HH:mm');
final DateFormat _backupFileFormat = DateFormat('yyyyMMdd-HHmm');

const List<String> _vietnameseWeekdays = <String>[
  'Thứ Hai',
  'Thứ Ba',
  'Thứ Tư',
  'Thứ Năm',
  'Thứ Sáu',
  'Thứ Bảy',
  'Chủ Nhật',
];

String formatDateVn(DateTime dt) => _dateFormat.format(dt);

String formatTimeVn(DateTime dt) => _timeFormat.format(dt);

String formatDateTimeVn(DateTime dt) => _dateTimeFormat.format(dt);

String formatBackupTimestamp(DateTime dt) => _backupFileFormat.format(dt);

DateTime localDayOnlyFromDateTime(DateTime dt) =>
    DateTime(dt.year, dt.month, dt.day);

DateTime localDayOnlyFromMillis(int epochMillis) {
  final dt = DateTime.fromMillisecondsSinceEpoch(epochMillis);
  return DateTime(dt.year, dt.month, dt.day);
}

/// Formats day group header: `Hôm nay`, `Hôm qua`, or `Thứ Hai, 14/12/2026`.
String formatDayGroupHeader(DateTime date, {DateTime? now}) {
  final ref = now ?? DateTime.now();
  final today = DateTime(ref.year, ref.month, ref.day);
  final target = DateTime(date.year, date.month, date.day);
  final int diffDays = today.difference(target).inDays;

  if (diffDays == 0) return 'Hôm nay';
  if (diffDays == 1) return 'Hôm qua';

  final String weekday = _vietnameseWeekdays[target.weekday - 1];
  return '$weekday, ${formatDateVn(target)}';
}

/// Computes half-open `[start, endExclusive)` in local time for the given period.
LocalDateRange computePeriodRange(
  ReportPeriod period, {
  DateTime? now,
  DateTime? customStart,
  DateTime? customEnd,
}) {
  final ref = now ?? DateTime.now();
  switch (period) {
    case ReportPeriod.thisMonth:
      final start = DateTime(ref.year, ref.month, 1);
      final endExclusive = DateTime(ref.year, ref.month + 1, 1);
      return LocalDateRange(start: start, endExclusive: endExclusive);
    case ReportPeriod.lastMonth:
      final start = DateTime(ref.year, ref.month - 1, 1);
      final endExclusive = DateTime(ref.year, ref.month, 1);
      return LocalDateRange(start: start, endExclusive: endExclusive);
    case ReportPeriod.thisYear:
      final start = DateTime(ref.year, 1, 1);
      final endExclusive = DateTime(ref.year + 1, 1, 1);
      return LocalDateRange(start: start, endExclusive: endExclusive);
    case ReportPeriod.allTime:
      return const LocalDateRange();
    case ReportPeriod.custom:
      final s = customStart ?? DateTime(ref.year, ref.month, 1);
      final e = customEnd ?? ref;
      final normalizedStart = DateTime(s.year, s.month, s.day);
      final normalizedEnd = DateTime(e.year, e.month, e.day);
      final start = normalizedStart.isAfter(normalizedEnd)
          ? normalizedEnd
          : normalizedStart;
      final end = normalizedStart.isAfter(normalizedEnd)
          ? normalizedStart
          : normalizedEnd;
      return LocalDateRange(
        start: start,
        endExclusive: DateTime(end.year, end.month, end.day + 1),
      );
  }
}

LocalDateRange currentMonthRange({DateTime? now}) =>
    computePeriodRange(ReportPeriod.thisMonth, now: now);
