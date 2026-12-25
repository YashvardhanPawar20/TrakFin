import 'package:uuid/uuid.dart';

import '../models/capture_event.dart';
import '../services/isar_service.dart';
import '../services/preferences_service.dart';
import '../services/widget_service.dart';

class CaptureRepository {
  final IsarService _isar = IsarService();
  final WidgetService _widget = WidgetService();
  final PreferencesService _prefs = PreferencesService();

  static Future<void> _queue = Future.value();

  /// Run changes one at a time: each reads a balance and writes it back, so
  /// two at once could lose an update or count an entry twice.
  static Future<T> serialized<T>(Future<T> Function() change) {
    final result = _queue.then((_) => change());
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// All entries, newest first, again after every change.
  Stream<List<CaptureEvent>> watch() => _isar.watchCaptures();

  Future<CaptureEvent?> getCapture(int id) => _isar.getCapture(id);

  /// Save an entry typed in by hand.
  Future<CaptureEvent> saveManual({
    required String title,
    required double amount,
    required String category,
    required String paymentSource,
  }) => serialized(() async {
    final capture = CaptureEvent()
      ..remoteId = const Uuid().v4()
      ..rawText = title
      ..amount = amount
      ..category = category
      ..currency = _prefs.currency
      ..paymentSource = paymentSource
      ..createdAt = DateTime.now()
      ..status = CaptureStatus.parsed
      ..syncState = SyncState.pending;
    await _applyBalance(capture);
    capture.id = await _isar.saveCapture(capture);
    await _widget.updateWidgetData(capture);
    return capture;
  });

  /// Save a recording before anything else happens, so it can't be lost.
  Future<CaptureEvent> saveRecording(String audioPath) async {
    final capture = CaptureEvent()
      ..remoteId = const Uuid().v4()
      ..rawText = 'Voice note'
      ..audioPath = audioPath
      ..currency = _prefs.currency
      ..paymentSource = _prefs.primaryPaymentSource
      ..createdAt = DateTime.now()
      ..status = CaptureStatus.captured
      ..syncState = SyncState.pending;
    capture.id = await _isar.saveCapture(capture);
    return capture;
  }

  /// Fill in a recording from the AI's answer. Returns the updated entry, or
  /// null if it was deleted while the upload was running.
  Future<CaptureEvent?> applyTranscription(
    int id,
    Map<String, dynamic> result,
  ) => serialized(() async {
    final capture = await _isar.getCapture(id);
    if (capture == null || capture.isDeleted) return null;
    if (!capture.needsTranscription) return capture;

    final spokenSource = result['payment_source'] as String?;
    capture
      ..rawText = result['title'] ?? result['raw_text'] ?? capture.rawText
      ..amount = (result['amount'] as num?)?.toDouble()
      ..category = result['category']
      ..merchant = result['merchant']
      ..transactionType = result['transaction_type'] == 'income'
          ? TransactionType.income
          : TransactionType.expense
      ..paidBy = result['paid_by']
      ..relatedExpenseNote = result['related_note']
      ..status = CaptureStatus.parsed
      ..syncState = SyncState.synced;
    if (spokenSource != null && spokenSource.isNotEmpty) {
      capture.paymentSource =
          _prefs.resolveAccount(spokenSource) ?? spokenSource;
    }
    // The server only knows what was said; tell it the account actually used.
    if (capture.paymentSource != spokenSource) {
      capture.syncState = SyncState.pending;
    }
    await _applyBalance(capture);
    await _isar.saveCapture(capture);
    await _widget.updateWidgetData(capture);
    return capture;
  });

  Future<void> updateCapture(
    int id, {
    String? title,
    double? amount,
    String? category,
  }) => serialized(() async {
    final capture = await _isar.getCapture(id);
    if (capture == null) return;
    await _reverseBalance(capture);
    capture
      ..rawText = title ?? capture.rawText
      ..amount = amount ?? capture.amount
      ..category = category ?? capture.category
      ..remoteId ??= const Uuid().v4()
      ..syncState = SyncState.pending;
    // Typing the amount in settles a recording the AI never got to.
    if (amount != null) capture.status = CaptureStatus.parsed;
    await _applyBalance(capture);
    await _isar.saveCapture(capture);
  });

  /// Hide the entry now; the sync service removes it from the server.
  Future<void> deleteCapture(int id) => serialized(() async {
    final capture = await _isar.getCapture(id);
    if (capture == null || capture.isDeleted) return;
    await _reverseBalance(capture);
    if (capture.remoteId == null) return _isar.deleteCapture(id);
    capture
      ..isDeleted = true
      ..syncState = SyncState.pending;
    await _isar.saveCapture(capture);
  });

  /// Remove an entry the server says is already gone.
  Future<void> dropCapture(int id) => serialized(() async {
    final capture = await _isar.getCapture(id);
    if (capture == null) return;
    await _reverseBalance(capture);
    await _isar.deleteCapture(id);
  });

  Future<void> attachBill(int captureId, String imagePath) =>
      _isar.attachBill(captureId, imagePath);

  double _signed(CaptureEvent c) =>
      c.isIncome ? (c.amount ?? 0) : -(c.amount ?? 0);

  Future<void> _applyBalance(CaptureEvent capture) async {
    final account = _prefs.resolveAccount(capture.paymentSource);
    if (account == null || _signed(capture) == 0) return;
    await _prefs.adjustBalance(account, _signed(capture));
    capture.balanceAccount = account;
  }

  Future<void> _reverseBalance(CaptureEvent capture) async {
    final account = capture.balanceAccount;
    if (account == null) return;
    await _prefs.adjustBalance(account, -_signed(capture));
    capture.balanceAccount = null;
  }
}
