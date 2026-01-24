import '../models/capture_event.dart';
import '../services/isar_service.dart';
import '../services/widget_service.dart';

class CaptureRepository {
  final IsarService _isarService = IsarService();
  final WidgetService _widgetService = WidgetService();

  Future<void> saveCapture(String text, {
    double? amount, 
    String? category, 
    String? merchant, 
    String? audioPath, 
    String? currency,
    String? paymentSource,
    bool isSynced = false,
  }) async {
    final capture = CaptureEvent()
      ..rawText = text
      ..amount = amount
      ..currency = currency
      ..category = category
      ..merchant = merchant
      ..audioPath = audioPath
      ..paymentSource = paymentSource
      ..createdAt = DateTime.now()
      ..status = amount != null ? CaptureStatus.parsed : CaptureStatus.captured
      ..syncState = isSynced ? SyncState.synced : SyncState.pending;

    await _isarService.saveCapture(capture);
    
    // Update Widget
    await _widgetService.updateWidgetData(capture);
  }

  Future<int> savePendingCapture({required String audioPath, String? rawText}) async {
    final capture = CaptureEvent()
      ..rawText = rawText ?? "Voice Capture (Pending)"
      ..audioPath = audioPath
      ..createdAt = DateTime.now()
      ..status = CaptureStatus.captured
      ..syncState = SyncState.pending;

    return await _isarService.saveCapture(capture);
  }

  Future<List<CaptureEvent>> getRecentCaptures() async {
    return await _isarService.getAllCaptures();
  }

  Future<List<CaptureEvent>> getPendingCaptures() async {
    return await _isarService.getCapturesByStatus(CaptureStatus.captured);
  }

  Future<void> updateCaptureWithAiResults(int id, {String? title, double? amount, String? category, String? merchant}) async {
    await _isarService.updateCapture(id, (capture) {
      capture.rawText = title ?? capture.rawText;
      capture.amount = amount;
      capture.category = category;
      capture.merchant = merchant;
      capture.status = CaptureStatus.parsed;
      capture.syncState = SyncState.synced;
    });
  }

  Future<void> markCaptureSyncFailed(int id) async {
    await _isarService.updateCapture(id, (capture) {
      capture.syncState = SyncState.failed;
    });
  }

  Future<void> updateCapture(int id, {String? title, double? amount, String? category}) async {
    await _isarService.updateCapture(id, (capture) {
      if (title != null) capture.rawText = title;
      if (amount != null) capture.amount = amount;
      if (category != null) capture.category = category;
    });
  }

  Future<void> deleteCapture(int id) async {
    await _isarService.deleteCapture(id);
  }

  Future<void> attachBill(int captureId, String imagePath) async {
    await _isarService.attachBill(captureId, imagePath);
  }
}
