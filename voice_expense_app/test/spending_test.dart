import 'package:flutter_test/flutter_test.dart';
import 'package:voice_expense_app/models/spending.dart';
import 'package:voice_expense_app/services/preferences_service.dart';

import 'package:voice_expense_app/widgets/ui.dart';

import 'support.dart';

void main() {
  final now = DateTime(2026, 12, 23, 15); // a Wednesday
  late PreferencesService prefs;

  setUp(() async => prefs = await preparePrefs());

  test('income never counts as spending', () {
    final all = [
      entry('Lunch', 200, at: now),
      entry('Salary', 50000, at: now, income: true, category: 'Salary'),
    ];
    expect(all.spent, 200);
    expect(all.received, 50000);
    expect(all.spentBy((e) => e.category!).map((e) => e.key), ['Food']);
    expect(all.spentByDay().values, [200]);
  });

  test('money uses the grouping of its currency', () async {
    expect(money(124000), '₹1,24,000');
    expect(money(-99.5), '-₹99.50');
    await prefs.setCurrency('USD');
    expect(money(124000), r'$124,000');
  });

  test('a streak survives until the day is over, and breaks on a gap', () {
    final yesterday = entry('a', 1, at: addDays(now, -1));
    final before = entry('b', 1, at: addDays(now, -2));
    final old = entry('c', 1, at: addDays(now, -4));
    expect([yesterday, before, old].streak(now), 2);
    expect([entry('d', 1, at: now), yesterday, before].streak(now), 3);
    expect([old].streak(now), 0);
  });

  test('the allowance spreads what is left of the week', () {
    String line(double today) => encouragement(
          [entry('Mon', 200, at: DateTime(2026, 12, 21)), entry('x', today, at: now)],
          now,
          weeklyBudget: 1200,
          monthlyBudget: 0,
        );
    // 1000 left over Wed to Sun is 200 a day.
    expect(line(50), startsWith('₹150 left for today'));
    expect(line(260), startsWith("Past today's share"));
  });

  test('amounts are read however the commas are used', () {
    for (final (text, value) in [
      ('1,250', 1250.0), ('1,00,000', 100000.0), ('1,250.50', 1250.5),
      ('12,50', 12.5), ('12,5', 12.5), ('1.250,50', 1250.5), ('80', 80.0),
      ('1.250', 1250.0), ('1.250.000', 1250000.0), ('0.125', 0.13),
      ('1250.5', 1250.5), ('1000,000', 1000000.0), ('1250,50', 1250.5),
      ('-99.5', -99.5), ('', null), ('1.2.3', null), (',', null),
    ]) {
      expect(parseAmount(text), value, reason: text);
    }
  });

  group('accounts', () {
    setUp(() async {
      await prefs.addAccount('HDFC Savings', 'bank', 1000);
      await prefs.addAccount('Wallet cash', 'cash', 100);
    });

    test('a spoken name finds its account', () {
      expect(prefs.resolveAccount('hdfc')?['name'], 'HDFC Savings');
      expect(prefs.resolveAccount('Cash')?['name'], 'Wallet cash');
      expect(prefs.resolveAccount('Axis'), isNull);
      expect(prefs.resolveAccount(null), isNull);
    });

    test('cash never lands on a card with cash in its name', () async {
      await prefs.addAccount('Amex Cashback', 'credit', 0);
      expect(prefs.resolveAccount('cash')?['name'], 'Wallet cash');
    });

    test('cash goes to a physical wallet, never to a wallet app', () async {
      await prefs.saveAccounts([]);
      await prefs.addAccount('Paytm Wallet', 'wallet', 0);
      await prefs.addAccount('Amazon Cash', 'wallet', 0);
      expect(prefs.resolveAccount('cash'), isNull);
      await prefs.addAccount('Physical Wallet', 'wallet', 0);
      expect(prefs.resolveAccount('cash')?['name'], 'Physical Wallet');
      await prefs.addAccount('Home', 'cash', 0);
      expect(prefs.resolveAccount('cash')?['name'], 'Home');
    });

    test('punctuation and scripts without spaces still match', () async {
      await prefs.addAccount('ICICI-Salary', 'bank', 0);
      await prefs.addAccount('三菱銀行', 'bank', 0);
      expect(prefs.resolveAccount('icici')?['name'], 'ICICI-Salary');
      await prefs.addAccount('KotakBank', 'bank', 0);
      expect(prefs.resolveAccount('kotak')?['name'], 'KotakBank');
      expect(prefs.resolveAccount('三菱')?['name'], '三菱銀行');
    });

    test('part of a word is not a match', () {
      expect(prefs.resolveAccount('cashback card'), isNull);
    });

    test('an ambiguous name changes no balance', () async {
      await prefs.addAccount('HDFC Credit', 'credit', 0);
      expect(prefs.resolveAccount('hdfc'), isNull);
    });

    test('settings survive a move to a new phone', () async {
      await prefs.setWeeklyBudget(3000);
      await prefs.setBillReminderDelayMinutes(30);
      final saved = prefs.exportProfile();
      await prefs.clearProfile();
      expect(prefs.accounts, isEmpty);
      await prefs.importProfile(saved);
      expect(prefs.accounts.length, 2);
      expect(prefs.weeklyBudget, 3000);
      expect(prefs.billReminderDelayMinutes, 30);
      await prefs.setProfileBase(saved);
      expect(prefs.isProfileDirty, isFalse);
    });
  });
}
