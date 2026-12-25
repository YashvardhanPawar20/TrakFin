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
    await refreshWidget();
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
    await _applyBalance(capture);
    if (capture.paymentSource != spokenSource ||
        capture.balanceAccount != null) {
      capture.syncState = SyncState.pending;
    }
    await _isar.saveCapture(capture);
    await refreshWidget();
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
    final before = _signed(capture);
    capture
      ..rawText = title ?? capture.rawText
      ..amount = amount ?? capture.amount
      ..category = category ?? capture.category
      ..remoteId ??= const Uuid().v4()
      ..syncState = SyncState.pending;
    // Typing the amount in settles a recording the AI never got to.
    if (amount != null) capture.status = CaptureStatus.parsed;
    if (capture.balanceAccount case final account?) {
      await _prefs.adjustBalance(account, _signed(capture) - before);
    } else if (before == 0) {
      // Otherwise it was logged before its account existed: leave the balance.
      await _applyBalance(capture);
    }
    await _isar.saveCapture(capture);
    await refreshWidget();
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
    await refreshWidget();
  });

  /// Remove an entry the server says is already gone.
  Future<void> dropCapture(int id) => serialized(() async {
    final capture = await _isar.getCapture(id);
    if (capture == null) return;
    await _reverseBalance(capture);
    await _isar.deleteCapture(id);
    await refreshWidget();
  });

  Future<void> attachBill(int captureId, String imagePath) =>
      _isar.attachBill(captureId, imagePath);

  /// Bring in the server's settings and balances, keeping changes made here.
  Future<void> mergeProfile(
    Map<String, dynamic>? fetched,
    List<Object?> revisions, {
    required bool firstTime,
  }) => serialized(() async {
    final upload = _prefs.profileUpload;
    if (upload != null) {
      if (revisions.contains(upload['rev'])) {
        await _prefs.setProfileBase(upload['profile']);
      }
      await _prefs.setProfileUpload(null);
    }
    if (fetched == null) return;
    final remote = PreferencesService.tidyProfile(fetched);
    final base = _prefs.profileBase;
    if (!firstTime && base != null) {
      final merged = PreferencesService.mergeProfiles(
        base: base,
        local: _prefs.exportProfile(),
        remote: remote,
      );
      await Future.wait([
        _prefs.importProfile(merged),
        _prefs.setProfileBase(remote),
      ]);
      return;
    }
    await _prefs.importProfile(remote);
    await _prefs.setProfileBase(remote);
    // The saved balances don't yet include entries made here before this.
    for (final capture in await _isar.getUnsynced()) {
      if (capture.isDeleted) continue;
      capture.balanceAccount = null;
      if (capture.remoteId != null) await _applyBalance(capture);
      await _isar.saveCapture(capture);
    }
  });

  /// Entries from before logins existed have no shared id and were never sent
  /// to anyone's account. Queue them, and note which balance they changed.
  Future<void> adoptOldEntries() => serialized(() async {
    for (final capture in await _isar.getAllRows()) {
      if (capture.remoteId != null || capture.amount == null) continue;
      capture
        ..balanceAccount ??= _prefs.resolveAccount(capture.paymentSource)
        ..syncState = SyncState.pending;
      await _isar.saveCapture(capture);
    }
  });

  /// Keep the home-screen widget on the newest entry.
  Future<void> refreshWidget() async {
    final all = await _isar.getAllCaptures();
    final latest = all.where((c) => c.amount != null).firstOrNull;
    await (latest == null
        ? _widget.clearWidgetData()
        : _widget.updateWidgetData(latest));
  }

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
