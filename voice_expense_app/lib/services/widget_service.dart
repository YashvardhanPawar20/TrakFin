import 'package:home_widget/home_widget.dart';
import '../models/capture_event.dart';

class WidgetService {
  static const String appGroupId = 'group.com.trakfin.app'; // Must match iOS App Group
  static const String iOSWidgetName = 'TrakFinWidget';
  static const String androidWidgetName = 'TrakFinWidget';

  Future<void> updateWidgetData(CaptureEvent lastCapture) async {
    // Save data to shared storage
    await HomeWidget.saveWidgetData<String>('last_capture_text', lastCapture.rawText ?? 'No captures');
    await HomeWidget.saveWidgetData<String>('last_capture_time', lastCapture.createdAt.toLocal().toString().split('.')[0]);
    
    // Update the widget
    await HomeWidget.updateWidget(
      iOSName: iOSWidgetName,
      androidName: androidWidgetName,
    );
  }

  Future<void> clearWidgetData() async {
    await HomeWidget.saveWidgetData<String>('last_capture_text', 'Ready to capture');
    await HomeWidget.saveWidgetData<String>('last_capture_time', '');
    await HomeWidget.updateWidget(
      iOSName: iOSWidgetName,
      androidName: androidWidgetName,
    );
  }
}
