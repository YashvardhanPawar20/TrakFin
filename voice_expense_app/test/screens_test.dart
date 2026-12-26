import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voice_expense_app/models/capture_event.dart';
import 'package:voice_expense_app/models/spending.dart';
import 'package:voice_expense_app/screens/auth_screen.dart';
import 'package:voice_expense_app/screens/budget_screen.dart';
import 'package:voice_expense_app/screens/calendar_screen.dart';
import 'package:voice_expense_app/screens/dashboard_screen.dart';
import 'package:voice_expense_app/screens/expense_history_screen.dart';
import 'package:voice_expense_app/screens/notifications_screen.dart';
import 'package:voice_expense_app/screens/onboarding_screen.dart';
import 'package:voice_expense_app/services/capture_controller.dart';
import 'package:voice_expense_app/widgets/main_layout.dart';
import 'package:voice_expense_app/widgets/record_screen.dart';

import 'support.dart';

/// Set SHOTS=/some/folder to also save each screen as a picture.
final shots = Platform.environment['SHOTS'];

class FakeCapture extends ChangeNotifier implements CaptureController {
  FakeCapture(this.phase, [this.entry]);
  @override
  CapturePhase phase;
  @override
  CaptureEvent? entry;
  @override
  bool paused = false;
  @override
  bool needsSignIn = false;
  @override
  Duration recorded = Duration.zero;
  final calls = <String>[];
  void move(CapturePhase to) {
    phase = to;
    notifyListeners();
  }

  @override
  Future<void> start() async => calls.add('start');
  @override
  Future<void> stop() async {
    calls.add('stop');
    move(CapturePhase.done);
  }

  @override
  Future<void> cancel() async => calls.add('cancel');
  @override
  final levels = ValueNotifier([
    for (var i = 0; i < CaptureController.barCount; i++) (i * 37 % 100) / 100,
  ]);
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

List<CaptureEvent> sample() {
  final today = dayOf(DateTime.now());
  DateTime ago(int days) =>
      addDays(today, -days).add(const Duration(hours: 9, minutes: 20));
  return [
    entry('Filter coffee', 60, source: 'Cash', at: ago(0)),
    entry('Auto to office', 120, category: 'Transport', source: 'Paytm', at: ago(0)),
    entry('Rahul, dinner share', 800,
        category: 'Contribution', income: true, paidBy: 'Rahul', at: ago(0)),
    entry('Voice note', null, waiting: true, at: ago(0)),
    entry('Groceries at DMart', 1840, category: 'Groceries', at: ago(1)),
    entry('Movie night', 640, category: 'Entertainment', source: 'ICICI Credit', at: ago(2)),
    entry('Electricity bill', 2210, category: 'Bills', at: ago(3)),
    entry('Headphones', 3499, category: 'Shopping', source: 'ICICI Credit', at: ago(4)),
    entry('Lunch', 260, at: ago(5)),
  ];
}

const settings = <String, Object>{
  'user_accounts':
      '[{"id":"1","name":"HDFC Savings","type":"bank","balance":48250},'
          '{"id":"2","name":"Paytm","type":"wallet","balance":1320},'
          '{"id":"3","name":"ICICI Credit","type":"credit","balance":-4139}]',
  'weekly_budget': 9000.0,
  'monthly_budget': 30000.0,
  'primary_payment_source': 'HDFC Savings',
  'welcome_tutorial_shown': true,
  'notifications_enabled': true,
};

void main() {
  setUpAll(loadFonts);

  Future<void> check(WidgetTester tester, String name) async {
    expect(tester.takeException(), isNull);
    if (shots == null) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byType(RepaintBoundary).first);
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.4);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  final screens = <String, Widget Function()>{
    'main': () => const MainLayout(),
    'insights': () => const DashboardScreen(),
    'calendar': () => const CalendarScreen(),
    'money': () => const BudgetScreen(),
    'history': () => const ExpenseHistoryScreen(),
    'notifications': () => const NotificationsScreen(),
    'onboarding': () => OnboardingScreen(onComplete: () {}),
    'auth': () => const AuthScreen(),
    'recording': () => RecordScreen(controller: FakeCapture(CapturePhase.recording)),
    'starting': () => RecordScreen(controller: FakeCapture(CapturePhase.idle)),
    'held': () => RecordScreen(
        controller: FakeCapture(CapturePhase.recording),
        letGo: ValueNotifier(LetGo.finishes)),
    'paused': () => RecordScreen(
        controller: FakeCapture(CapturePhase.recording)..paused = true),
    'done': () => RecordScreen(
        controller: FakeCapture(CapturePhase.done, entry('Coffee at Starbucks', 250))),
    'later': () => RecordScreen(controller: FakeCapture(CapturePhase.savedForLater)),
  };

  for (final MapEntry(key: name, value: build) in screens.entries) {
    testWidgets('$name fits, light', (tester) async {
      await preparePrefs(settings);
      await showScreen(tester, build(), entries: sample());
      await check(tester, name);
    });
    testWidgets('$name fits, dark', (tester) async {
      await preparePrefs(settings);
      await showScreen(tester, build(), entries: sample(), dark: true);
      await check(tester, '$name-dark');
    });
    testWidgets('$name fits with large text and no data', (tester) async {
      await preparePrefs();
      await showScreen(tester, build(), textScale: 1.5);
      if (name == 'main') return; // the tour covers it on a new phone
      await check(tester, '$name-large');
    });
  }

  group('the mic button', () {
    late FakeCapture capture;
    late MicPress mic;

    Future<void> press(WidgetTester tester) async {
      await preparePrefs(settings);
      late BuildContext context;
      await showScreen(tester, Scaffold(body: Builder(builder: (c) {
        context = c;
        return const Text('underneath');
      })));
      capture = FakeCapture(
          CapturePhase.recording, entry('Coffee at Starbucks', 250));
      mic = MicPress(context, controller: capture);
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('held, saves on release', (tester) async {
      await press(tester);
      expect(find.text("Let go when you're done"), findsOneWidget);
      capture.recorded = const Duration(seconds: 2);
      mic.release();
      await tester.pumpAndSettle();
      expect(capture.calls, ['start', 'stop']);
      expect(find.text('Coffee at Starbucks'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('underneath'), findsOneWidget);
    });

    testWidgets('held and slid up, throws it away', (tester) async {
      await press(tester);
      mic.move(200);
      await tester.pump();
      expect(find.text('Let go to cancel'), findsOneWidget);
      capture.recorded = const Duration(seconds: 2);
      mic.release();
      await tester.pumpAndSettle();
      expect(capture.calls, ['start', 'cancel']);
      expect(find.byType(RecordScreen), findsNothing);
    });

    testWidgets('that ends by itself while slid up, is kept', (tester) async {
      await press(tester);
      mic.move(200);
      capture.move(CapturePhase.done);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(capture.calls, ['start']);
      expect(find.text('Coffee at Starbucks'), findsOneWidget);
    });

    testWidgets('let go before the mic is on, goes on hands-free',
        (tester) async {
      await press(tester);
      capture.move(CapturePhase.idle);
      mic.release();
      await tester.pumpAndSettle();
      expect(find.text('Turning on the mic'), findsOneWidget);
      capture.move(CapturePhase.recording);
      await tester.pump();
      expect(capture.calls, ['start']);
      expect(find.text("That's it"), findsOneWidget);
    });

    testWidgets('tapped, goes on hands-free', (tester) async {
      await press(tester);
      mic.release();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(capture.calls, ['start']);
      expect(find.text("That's it"), findsOneWidget);
    });
  });

  testWidgets('home totals today without income', (tester) async {
    await preparePrefs(settings);
    await showScreen(tester, const MainLayout(), entries: sample());
    expect(find.text(money(180)), findsOneWidget);
    expect(find.textContaining('₹800 received'), findsOneWidget);
    expect(find.text('1 entry waiting to sync'), findsOneWidget);
  });
}
