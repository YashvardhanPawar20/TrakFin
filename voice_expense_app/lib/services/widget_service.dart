import 'package:home_widget/home_widget.dart';
import '../models/capture_event.dart';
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
