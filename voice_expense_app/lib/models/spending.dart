import 'package:intl/intl.dart';

import '../services/preferences_service.dart';
import 'capture_event.dart';

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

DateTime addDays(DateTime day, int n) =>
    DateTime(day.year, day.month, day.day + n);

DateTime weekStart(DateTime t) => addDays(dayOf(t), 1 - t.weekday);

/// "₹1,24,000" in rupees, "$124,000" elsewhere.
String money(num amount, {bool compact = false}) {
  final code = PreferencesService().currency;
  final symbol = PreferencesService.getSymbol(code);
  final locale = code == 'INR' ? 'en_IN' : 'en_US';
  final value = amount.abs();
  final format = compact && value >= 1000
      ? (NumberFormat.compact(locale: locale)..maximumFractionDigits = 1)
      : NumberFormat(value % 1 == 0 ? '#,##0' : '#,##0.00', locale);
  if (code == 'INR' && !(compact && value >= 1000)) {
    return '${amount < 0 ? '-' : ''}$symbol'
        '${NumberFormat(value % 1 == 0 ? '#,##,##0' : '#,##,##0.00', locale).format(value)}';
  }
  return '${amount < 0 ? '-' : ''}$symbol${format.format(value)}';
}

extension Spending on Iterable<CaptureEvent> {
  Iterable<CaptureEvent> between(DateTime from, DateTime until) =>
      where((c) => !c.createdAt.isBefore(from) && c.createdAt.isBefore(until));

  Iterable<CaptureEvent> on(DateTime day) =>
      between(dayOf(day), addDays(dayOf(day), 1));

  double get spent =>
      where((c) => c.isExpense).fold(0, (sum, c) => sum + (c.amount ?? 0));

  double get received =>
      where((c) => c.isIncome).fold(0, (sum, c) => sum + (c.amount ?? 0));

  /// Expenses only, largest first.
  List<MapEntry<String, double>> spentBy(String Function(CaptureEvent) key) {
    final totals = <String, double>{};
    for (final c in where((c) => c.isExpense && (c.amount ?? 0) > 0)) {
      totals.update(key(c), (v) => v + c.amount!, ifAbsent: () => c.amount!);
    }
    return totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  /// What [account] holds now: its starting balance plus these entries.
  double balanceOf(Map<String, dynamic> account) {
    final total = where((c) => c.balanceAccount == account['id'])
        .fold<double>((account['balance'] as num).toDouble(),
            (sum, c) => sum + c.signedAmount);
    return (total * 100).roundToDouble() / 100;
  }

  Map<DateTime, double> spentByDay() {
    final totals = <DateTime, double>{};
    for (final c in where((c) => c.isExpense)) {
      totals.update(dayOf(c.createdAt), (v) => v + (c.amount ?? 0),
          ifAbsent: () => c.amount ?? 0);
    }
    return totals;
  }

  /// Days in a row with an entry. Today still counts as open until midnight.
  int streak(DateTime now) {
    final days = {for (final c in this) dayOf(c.createdAt)};
    var day = dayOf(now);
    if (!days.contains(day)) day = addDays(day, -1);
    var count = 0;
    while (days.contains(day)) {
      count++;
      day = addDays(day, -1);
    }
    return count;
  }
}

/// One honest, specific line for the top of Home.
String encouragement(
  List<CaptureEvent> all,
  DateTime now, {
  required double weeklyBudget,
  required double monthlyBudget,
}) {
  final today = dayOf(now);
  final spentToday = all.on(today).spent;

  double? allowance;
  if (weeklyBudget > 0) {
    final before = all.between(weekStart(now), today).spent;
    allowance = (weeklyBudget - before) / (8 - now.weekday);
  } else if (monthlyBudget > 0) {
    final before = all.between(DateTime(now.year, now.month), today).spent;
    final daysLeft = DateTime(now.year, now.month + 1, 0).day - now.day + 1;
    allowance = (monthlyBudget - before) / daysLeft;
  }
  if (allowance != null) {
    final left = allowance - spentToday;
    if (left >= 1)
      return '${money(left.floor())} left for today to stay on budget';
    if (allowance > 0) return "Past today's share. Tomorrow evens it out";
    return 'Over budget. Every entry helps you see why';
  }

  final streak = all.streak(now);
  if (all.on(today).isEmpty) {
    if (streak >= 2) return 'Say one thing to keep your $streak-day streak';
    return 'Hold the mic and say what you spent';
  }
  if (streak >= 2) return '$streak days in a row. Nicely kept up';
  return 'Good start. Come back tomorrow for a streak';
}
