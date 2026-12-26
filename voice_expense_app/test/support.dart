import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voice_expense_app/models/capture_event.dart';
import 'package:voice_expense_app/services/preferences_service.dart';
import 'package:voice_expense_app/theme/app_theme.dart';
import 'package:voice_expense_app/widgets/live_captures.dart';

CaptureEvent entry(
  String title,
  double? amount, {
  String category = 'Food',
  String source = 'HDFC Savings',
  DateTime? at,
  String? paidBy,
  bool income = false,
  bool waiting = false,
}) =>
    CaptureEvent()
      ..rawText = title
      ..amount = amount
      ..category = category
      ..paymentSource = source
      ..createdAt = at ?? DateTime.now()
      ..paidBy = paidBy
      ..audioPath = waiting ? 'a.m4a' : null
      ..transactionType =
          income ? TransactionType.income : TransactionType.expense
      ..status = waiting ? CaptureStatus.captured : CaptureStatus.parsed
      ..syncState = waiting ? SyncState.pending : SyncState.synced;

Future<PreferencesService> preparePrefs([Map<String, Object> values = const {}]) async {
  SharedPreferences.setMockInitialValues(values);
  final prefs = PreferencesService();
  await prefs.init();
  return prefs;
}

Future<void> loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(File(f).readAsBytes().then((b) => ByteData.view(b.buffer)));
    }
    await loader.load();
  }

  await load('Anek', [
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold'])
      'assets/fonts/AnekLatin-$w.ttf',
  ]);
  await load('AnekDisplay', ['assets/fonts/AnekDisplay-Bold.ttf']);
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    await load('MaterialIcons',
        ['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  }
}

/// Show [screen] on a Galaxy A50-sized display.
Future<void> showScreen(
  WidgetTester tester,
  Widget screen, {
  bool dark = false,
  double textScale = 1,
  List<CaptureEvent> entries = const [],
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.625;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  LiveCaptures.source = () => Stream.value(entries);
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: dark ? TrakFinTheme.darkTheme : TrakFinTheme.lightTheme,
    home: screen,
  ));
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
}
