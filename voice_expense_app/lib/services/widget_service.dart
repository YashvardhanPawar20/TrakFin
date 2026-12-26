import 'package:home_widget/home_widget.dart';
import '../models/capture_event.dart';
import '../models/spending.dart';
import '../services/preferences_service.dart';

class WidgetService {
  static const String appGroupId = 'group.com.trakfin.app'; // Must match iOS App Group
  static const String iOSWidgetName = 'TrakFinWidget';
  static const String androidWidgetName = 'TrakFinWidget';

  Future<void> init() async {
    await HomeWidget.setAppGroupId(appGroupId);
  }

  Future<void> updateWidgetData(CaptureEvent lastCapture) async {
    final currencySymbol = PreferencesService.getSymbol(PreferencesService().currency);
    final isSynced = lastCapture.syncState == SyncState.synced;
    
    // Save data to shared storage for widget
    await HomeWidget.saveWidgetData<String>('last_expense_title', lastCapture.rawText ?? 'No expenses');
    await HomeWidget.saveWidgetData<String>('last_expense_amount', 
      lastCapture.amount != null ? '$currencySymbol${lastCapture.amount!.toStringAsFixed(0)}' : '');
    await HomeWidget.saveWidgetData<String>('last_expense_category', lastCapture.category ?? 'General');
    await HomeWidget.saveWidgetData<bool>('last_expense_synced', isSynced);
    await HomeWidget.saveWidgetData<String>('last_expense_time', _formatTime(lastCapture.createdAt));
    
    // Update the widget
    await HomeWidget.updateWidget(
      iOSName: iOSWidgetName,
      androidName: androidWidgetName,
    );
  }

  /// Today's total for the Android widget. The date and a formatted zero let it
  /// start again after midnight without the app running.
  Future<void> updateToday(Iterable<CaptureEvent> all, DateTime now) async {
    final expenses = all
        .on(now)
        .where((c) => c.isExpense && (c.amount ?? 0) > 0)
        .toList();
    final count = expenses.length;
    for (final (key, value) in [
      ('today_date', dayOf(now).toIso8601String().substring(0, 10)),
      ('today_zero', money(0)),
      ('today_spent', money(expenses.spent)),
      (
        'today_detail',
        count == 0
            ? 'Nothing spent today'
            : 'spent today, $count ${count == 1 ? 'expense' : 'expenses'}'
      ),
    ]) {
      await HomeWidget.saveWidgetData<String>(key, value);
    }
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);
    
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  Future<void> clearWidgetData() async {
    await HomeWidget.saveWidgetData<String>('last_expense_title', 'Tap mic to add');
    await HomeWidget.saveWidgetData<String>('last_expense_amount', '');
    await HomeWidget.saveWidgetData<String>('last_expense_category', '');
    await HomeWidget.saveWidgetData<bool>('last_expense_synced', true);
    await HomeWidget.saveWidgetData<String>('last_expense_time', '');
    
    await HomeWidget.updateWidget(
      iOSName: iOSWidgetName,
      androidName: androidWidgetName,
    );
  }
}
