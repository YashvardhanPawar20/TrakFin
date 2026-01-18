import '../models/capture_event.dart';
import '../services/isar_service.dart';
import '../services/widget_service.dart';

class CaptureRepository {
  final IsarService _isarService = IsarService();
  final WidgetService _widgetService = WidgetService();

  Future<void> saveCapture(String text, {double? amount, String? category, String? merchant, String? audioPath}) async {
    final capture = CaptureEvent()
      ..rawText = text
      ..amount = amount
      ..category = category
      ..merchant = merchant
      ..audioPath = audioPath
      ..createdAt = DateTime.now()
      ..status = amount != null ? CaptureStatus.parsed : CaptureStatus.captured
      ..syncState = SyncState.pending;

    await _isarService.saveCapture(capture);
    
    // Update Widget
    await _widgetService.updateWidgetData(capture);
  }

  Future<List<CaptureEvent>> getRecentCaptures() async {
    return await _isarService.getAllCaptures();
  }

  Future<void> attachBill(int captureId, String imagePath) async {
    await _isarService.attachBill(captureId, imagePath);
  }
}
