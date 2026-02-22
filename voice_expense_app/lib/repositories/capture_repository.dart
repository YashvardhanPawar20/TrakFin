import '../models/capture_event.dart';
import '../services/isar_service.dart';
import '../services/widget_service.dart';
import '../services/preferences_service.dart';

class CaptureRepository {
  final IsarService _isarService = IsarService();
  final WidgetService _widgetService = WidgetService();
  final PreferencesService _prefs = PreferencesService();

  Future<void> saveCapture(String text, {
    double? amount, 
    String? category, 
    String? merchant, 
    String? audioPath, 
    String? currency,
    String? paymentSource,
    TransactionType transactionType = TransactionType.expense,
    String? paidBy,
    String? relatedExpenseNote,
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
      ..transactionType = transactionType
      ..paidBy = paidBy
      ..relatedExpenseNote = relatedExpenseNote
      ..createdAt = DateTime.now()
      ..status = amount != null ? CaptureStatus.parsed : CaptureStatus.captured
      ..syncState = isSynced ? SyncState.synced : SyncState.pending;

    await _isarService.saveCapture(capture);
    
    // Handle balance based on transaction type
    if (amount != null && amount > 0 && paymentSource != null && paymentSource.isNotEmpty) {
      if (transactionType == TransactionType.income) {
        // Income: Add to account balance
        await _prefs.addToAccount(paymentSource, amount);
      } else {
        // Expense: Deduct from account balance
        await _prefs.deductFromAccount(paymentSource, amount);
      }
    }
    
    // Update Widget
    await _widgetService.updateWidgetData(capture);
  }

  Future<int> savePendingCapture({
    required String audioPath, 
    String? rawText, 
    String? paymentSource,
  }) async {
    final capture = CaptureEvent()
      ..rawText = rawText ?? "Voice Capture (Pending)"
      ..audioPath = audioPath
      ..paymentSource = paymentSource
      ..transactionType = TransactionType.expense // Default, will be updated after AI processing
      ..createdAt = DateTime.now()
      ..status = CaptureStatus.captured
      ..syncState = SyncState.pending;

    return await _isarService.saveCapture(capture);
  }

  Future<List<CaptureEvent>> getRecentCaptures() async {
    return await _isarService.getAllCaptures();
  }

  Future<List<CaptureEvent>> getPendingCaptures() async {
    return await _isarService.getPendingSyncCaptures();
  }

  Future<void> updateCaptureWithAiResults(
    int id, {
    String? title, 
    double? amount, 
    String? category, 
    String? merchant,
    TransactionType? transactionType,
    String? paidBy,
    String? relatedNote,
  }) async {
    await _isarService.updateCapture(id, (capture) {
      capture.rawText = title ?? capture.rawText;
      capture.amount = amount;
      capture.category = category;
      capture.merchant = merchant;
      if (transactionType != null) {
        capture.transactionType = transactionType;
      }
      capture.paidBy = paidBy;
      capture.relatedExpenseNote = relatedNote;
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

  Future<CaptureEvent?> getCapture(int id) async {
    return await _isarService.getCapture(id);
  }

  Future<void> deleteCapture(int id, {
    double? amount, 
    String? paymentSource,
    TransactionType transactionType = TransactionType.expense,
  }) async {
    // Reverse the balance change based on transaction type
    if (amount != null && amount > 0 && paymentSource != null && paymentSource.isNotEmpty) {
      if (transactionType == TransactionType.income) {
        // Deleting income: Remove from account (it was added before)
        await _prefs.deductFromAccount(paymentSource, amount);
      } else {
        // Deleting expense: Refund to account (it was deducted before)
        await _prefs.refundToAccount(paymentSource, amount);
      }
    }
    
    await _isarService.deleteCapture(id);
  }

  Future<void> attachBill(int captureId, String imagePath) async {
    await _isarService.attachBill(captureId, imagePath);
  }
}
