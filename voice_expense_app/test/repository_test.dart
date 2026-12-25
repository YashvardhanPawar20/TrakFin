import 'dart:ffi';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:voice_expense_app/models/capture_event.dart';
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

  double balance() => (prefs.accounts.single['balance'] as num).toDouble();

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
    expect(balance(), 800);
    await repository.updateCapture(entry.id, amount: 300);
    expect(balance(), 700);
    await repository.deleteCapture(entry.id);
    expect(balance(), 1000);
    await repository.deleteCapture(entry.id);
    expect(balance(), 1000, reason: 'deleting twice must refund once');
  });

  test('a deleted entry is hidden but still waits to reach the server', () async {
    final entry = await lunch();
    await repository.deleteCapture(entry.id);
    expect(await repository.watch().first, isEmpty);
    expect((await isar.getUnsynced()).single.isDeleted, isTrue);
  });

  test('entries saved at the same moment all count', () async {
    await Future.wait([for (var i = 0; i < 10; i++) lunch(10)]);
    expect(balance(), 900);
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
    expect(balance(), 750);
  });

  test('a recording deleted during upload stays deleted', () async {
    final note = await repository.saveRecording('note.m4a');
    await repository.deleteCapture(note.id);
    expect(await repository.applyTranscription(note.id, {'amount': 9}), isNull);
    expect(balance(), 1000);
  });

  test('entries made before a restore count against the restored balance', () async {
    final saved = prefs.exportProfile();
    final entry = await lunch();
    await repository.mergeProfile(saved, [], firstTime: true);
    expect(balance(), 800);
    await repository.deleteCapture(entry.id);
    expect(balance(), 1000);
  });

  test('the home-screen widget never shows a deleted entry', () async {
    final entry = await lunch();
    expect(widget['last_expense_title'], 'Lunch');
    await repository.deleteCapture(entry.id);
    expect(widget['last_expense_title'], isNot('Lunch'));
  });

  test('editing an entry logged before its account existed moves no money', () async {
    final entry = await repository.saveManual(
        title: 'Auto', amount: 500, category: 'Transport', paymentSource: 'Paytm');
    await prefs.addAccount('Paytm', 'wallet', 2000);
    await repository.updateCapture(entry.id, title: 'Auto home', amount: 400);
    expect(prefs.accounts.last['balance'], 2000);
  });

  test('entries from an older version are queued and keep their account', () async {
    final id = await isar.saveCapture(entry('Tea', 20, source: 'HDFC'));
    await repository.adoptOldEntries();
    final adopted = (await isar.getCapture(id))!;
    expect(adopted.syncState, SyncState.pending);
    expect(adopted.balanceAccount, 'HDFC');
    expect(balance(), 1000);
  });

  group('two phones', () {
    test('both phones\' spending counts', () async {
      final shared = prefs.exportProfile();
      await prefs.setProfileBase(shared);
      await prefs.adjustBalance('HDFC', -100); // the other phone
      await prefs.addAccount('Paytm', 'wallet', 50);
      final other = prefs.exportProfile();
      await prefs.importProfile(shared);

      await lunch(200);
      await prefs.setWeeklyBudget(900);
      await repository.mergeProfile(other, [], firstTime: false);
      expect(prefs.accounts.first['balance'], 700);
      expect(prefs.accounts.last['name'], 'Paytm');
      expect(prefs.weeklyBudget, 900);
      expect(prefs.isProfileDirty, isTrue);
    });

    test('an upload whose reply was lost is not counted twice', () async {
      await prefs.setProfileBase(prefs.exportProfile());
      await lunch(200);
      final sent = prefs.exportProfile();
      await prefs.setProfileUpload({'rev': 'r1', 'profile': sent});
      await repository.mergeProfile(sent, ['r1'], firstTime: false);
      expect(balance(), 800);
      expect(prefs.isProfileDirty, isFalse);
    });

    test('an account removed on one phone stays removed', () async {
      final shared = prefs.exportProfile();
      await prefs.setProfileBase(shared);
      await prefs.removeAccount(prefs.accounts.single['id']);
      await repository.mergeProfile(shared, [], firstTime: false);
      expect(prefs.accounts, isEmpty);
    });
  });
}
