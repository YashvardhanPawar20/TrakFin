import 'dart:ffi';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:voice_expense_app/models/capture_event.dart';
import 'package:voice_expense_app/models/spending.dart';
import 'package:voice_expense_app/repositories/capture_repository.dart';
import 'package:voice_expense_app/services/isar_service.dart';
import 'package:voice_expense_app/services/preferences_service.dart';

import 'support.dart';

/// The database engine the app ships, from the package Flutter resolved.
String isarLibrary() {
  final config = File('.dart_tool/package_config.json').readAsStringSync();
  final root = RegExp(r'"rootUri": "file://([^"]*isar_community_flutter_libs[^"]*)"')
      .firstMatch(config)!
      .group(1)!;
  return Platform.isMacOS ? '$root/macos/libisar.dylib' : '$root/linux/libisar.so';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final repository = CaptureRepository();
  final isar = IsarService();
  final widget = <String, Object?>{};
  late PreferencesService prefs;
  late Directory folder;

  Future<double> balance([int account = 0]) async =>
      (await isar.getAllCaptures()).balanceOf(prefs.accounts[account]);

  Future<CaptureEvent> lunch([double amount = 200]) => repository.saveManual(
      title: 'Lunch', amount: amount, category: 'Food', paymentSource: 'HDFC');

  setUpAll(() => Isar.initializeIsarCore(
      libraries: {Abi.current(): isarLibrary()}));

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('home_widget'), (call) async {
      if (call.method == 'saveWidgetData') {
        widget[call.arguments['id']] = call.arguments['data'];
      }
      return true;
    });
    folder = await Directory.systemTemp.createTemp('trakfin_test');
    await Isar.open([CaptureEventSchema], directory: folder.path);
    prefs = await preparePrefs();
    await prefs.addAccount('HDFC', 'bank', 1000);
  });

  tearDown(() async {
    await Isar.getInstance()?.close(deleteFromDisk: true);
    await folder.delete(recursive: true);
  });

  test('a balance follows an entry through adding, editing and deleting', () async {
    final entry = await lunch();
    expect(await balance(), 800);
    await repository.updateCapture(entry.id, amount: 300);
    expect(await balance(), 700);
    await repository.deleteCapture(entry.id);
    expect(await balance(), 1000);
    await repository.deleteCapture(entry.id);
    expect(await balance(), 1000, reason: 'deleting twice must refund once');
  });

  test('an entry takes the name of the account it counts towards', () async {
    await prefs.saveAccounts([]);
    await prefs.addAccount('Physical Wallet', 'wallet', 500);
    final typed = await repository.saveManual(
        title: 'Tea', amount: 20, category: 'Food', paymentSource: 'Cash');
    expect(typed.paymentSource, 'Physical Wallet');
    final recording = await repository.saveRecording('/tmp/none.m4a');
    final heard = await repository.applyTranscription(
        recording.id, {'title': 'Tea', 'amount': 30, 'category': 'Food'});
    expect(heard?.paymentSource, 'Physical Wallet');
    expect(await balance(), 450);
  });

  test('a deleted entry is hidden but still waits to reach the server', () async {
    final entry = await lunch();
    await repository.deleteCapture(entry.id);
    expect(await repository.watch().first, isEmpty);
    expect((await isar.getUnsynced()).single.isDeleted, isTrue);
  });

  test('entries saved at the same moment all count', () async {
    await Future.wait([for (var i = 0; i < 10; i++) lunch(10)]);
    expect(await balance(), 900);
  });

  test('a recording answered twice changes the balance once', () async {
    final note = await repository.saveRecording('note.m4a');
    final answer = {
      'title': 'Coffee',
      'amount': 250,
      'category': 'Food',
      'payment_source': 'hdfc',
      'transaction_type': 'expense',
    };
    await Future.wait([
      repository.applyTranscription(note.id, answer),
      repository.applyTranscription(note.id, answer),
    ]);
    expect(await balance(), 750);
  });

  test('a recording deleted during upload stays deleted', () async {
    final note = await repository.saveRecording('note.m4a');
    await repository.deleteCapture(note.id);
    expect(await repository.applyTranscription(note.id, {'amount': 9}), isNull);
    expect(await balance(), 1000);
  });

  test('entries made before a restore count against the restored balance', () async {
    final saved = prefs.exportProfile();
    final entry = await lunch();
    await repository.mergeProfile(saved);
    expect(await balance(), 800);
    await repository.deleteCapture(entry.id);
    expect(await balance(), 1000);
  });

  test('the home-screen widget never shows a deleted entry', () async {
    final entry = await lunch();
    expect(widget['last_expense_title'], 'Lunch');
    await repository.deleteCapture(entry.id);
    expect(widget['last_expense_title'], isNot('Lunch'));
  });

  test('the home-screen widget shows what was spent today', () async {
    await lunch(1200);
    final entry = await lunch(50);
    expect(widget['today_spent'], '₹1,250');
    expect(widget['today_detail'], 'spent today, 2 expenses');
    expect(widget['today_date'],
        DateTime.now().toIso8601String().substring(0, 10));
    expect(widget['today_zero'], '₹0');
    await repository.deleteCapture(entry.id);
    expect(widget['today_spent'], '₹1,200');
    expect(widget['today_detail'], 'spent today, 1 expense');
  });

  test('editing an entry logged before its account existed moves no money', () async {
    final entry = await repository.saveManual(
        title: 'Auto', amount: 500, category: 'Transport', paymentSource: 'Paytm');
    await prefs.addAccount('Paytm', 'wallet', 2000);
    await repository.updateCapture(entry.id, title: 'Auto home', amount: 400);
    expect(await balance(1), 2000);
  });

  test('entries from an older version are queued and move no money', () async {
    final id = await isar.saveCapture(entry('Tea', 20, source: 'HDFC'));
    await repository.adoptOldEntries();
    expect((await isar.getCapture(id))!.syncState, SyncState.pending);
    expect(await balance(), 1000);
  });

  test('two saved accounts with the same name both come back', () async {
    await prefs.addAccount('HDFC', 'credit', -80);
    final saved = prefs.exportProfile();
    await prefs.clearProfile();
    await repository.mergeProfile(saved);
    expect(prefs.accounts.length, 2);
  });

  group('two phones', () {
    late Map<String, dynamic> shared;
    setUp(() async {
      shared = prefs.exportProfile();
      await prefs.setProfileBase(shared);
    });

    test('changes from both are kept', () async {
      await prefs.addAccount('Paytm', 'wallet', 50); // on the other phone
      final other = prefs.exportProfile();
      await prefs.importProfile(shared);

      await prefs.setWeeklyBudget(900);
      await prefs.addAccount('Cash', 'cash', 10);
      await repository.mergeProfile(other);
      expect(prefs.accounts.map((a) => a['name']), ['HDFC', 'Paytm', 'Cash']);
      expect(prefs.weeklyBudget, 900);
      expect(prefs.isProfileDirty, isTrue);
    });

    test('merging the same copy again changes nothing', () async {
      await lunch();
      for (var i = 0; i < 3; i++) {
        await repository.mergeProfile(shared);
      }
      expect(await balance(), 800);
      expect(prefs.isProfileDirty, isFalse);
    });

    test('an entry the other phone already deleted is refunded once', () async {
      final entry = await lunch();
      await repository.dropCapture(entry.id);
      await repository.mergeProfile(shared);
      expect(await balance(), 1000);
    });

    test('an account removed on one phone stays removed', () async {
      await prefs.removeAccount(prefs.accounts.single['id']);
      await repository.mergeProfile(shared);
      expect(prefs.accounts, isEmpty);
    });
  });

  test('setting up again before a restore does not leave two of an account', () async {
    final saved = prefs.exportProfile();
    await prefs.clearProfile();
    await prefs.addAccount('hdfc', 'bank', 5);
    await prefs.addAccount('Paytm', 'wallet', 50);
    final entry = await lunch();
    await repository.mergeProfile(saved);
    expect(prefs.accounts.map((a) => a['name']), ['HDFC', 'Paytm']);
    expect((await isar.getCapture(entry.id))!.balanceAccount,
        prefs.accounts.first['id']);
    expect(await balance(), 800);
  });
}
