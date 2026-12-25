import 'package:uuid/uuid.dart';

import '../models/capture_event.dart';
import '../services/isar_service.dart';
import '../services/local_files.dart';
import '../services/preferences_service.dart';
import '../services/widget_service.dart';
import 'package:flutter/foundation.dart';

class CaptureRepository {
  final IsarService _isar = IsarService();
  final WidgetService _widget = WidgetService();
  final PreferencesService _prefs = PreferencesService();

  static Future<void> _queue = Future.value();

  /// Run changes one at a time: each reads an entry and writes it back, so two
  /// at once could undo one another.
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
    _countTowardsAccount(capture);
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
          _prefs.resolveAccount(spokenSource)?['name'] ?? spokenSource;
    }
    // The server only knows what was said; tell it the account actually used.
    _countTowardsAccount(capture);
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
    final wasEmpty = (capture.amount ?? 0) == 0;
    capture
      ..rawText = title ?? capture.rawText
      ..amount = amount ?? capture.amount
      ..category = category ?? capture.category
      ..remoteId ??= const Uuid().v4()
      ..syncState = SyncState.pending;
    // Typing the amount in settles a recording the AI never got to.
    if (amount != null) capture.status = CaptureStatus.parsed;
    // Any other entry without an account was logged before the account existed,
    // so its starting balance already allows for it.
    if (wasEmpty) _countTowardsAccount(capture);
    await _isar.saveCapture(capture);
    await refreshWidget();
  });

  /// Hide the entry now; the sync service removes it from the server.
  Future<void> deleteCapture(int id) => serialized(() async {
    final capture = await _isar.getCapture(id);
    if (capture == null || capture.isDeleted) return;
    await deleteLocalFiles([capture.audioPath, capture.imagePath]);
    capture
      ..remoteId ??= const Uuid().v4()
      ..audioPath = null
      ..imagePath = null
      ..isDeleted = true
      ..syncState = SyncState.pending;
    await _isar.saveCapture(capture);
    await refreshWidget();
  });

  /// Remove an entry the server says is already gone.
  Future<void> dropCapture(int id) => serialized(() async {
    final capture = await _isar.getCapture(id);
    if (capture == null) return;
    await deleteLocalFiles([capture.audioPath, capture.imagePath]);
    await _isar.deleteCapture(id);
    await refreshWidget();
  });

  Future<void> attachBill(int captureId, String imagePath) =>
      _isar.attachBill(captureId, imagePath);

  /// Bring in the server's settings and accounts, keeping changes made here.
  Future<void> mergeProfile(Map<String, dynamic>? fetched) =>
      serialized(() async {
        if (fetched == null) return;
        final base = _prefs.profileBase;
        final remote = PreferencesService.tidyProfile(fetched);
        final merged = PreferencesService.mergeProfiles(
          base: base,
          local: _prefs.exportProfile(),
          remote: remote,
        );
        await Future.wait([
          _prefs.importProfile(merged),
          _prefs.setProfileBase(remote),
        ]);
        if (base == null) await _joinSameAccounts();
      });

  /// Someone who set up again before their data was restored has "HDFC" twice.
  /// Keep the restored one, which comes first, and move the entries over.
  Future<void> _joinSameAccounts() async {
    final kept = <String, Map<String, dynamic>>{};
    final moved = <String, String>{};
    for (final account in _prefs.accounts) {
      final name = (account['name'] as String).trim().toLowerCase();
      final first = kept.putIfAbsent(name, () => account);
      if (first['id'] != account['id']) moved[account['id']] = first['id'];
    }
    if (moved.isEmpty) return;
    for (final capture in await _isar.getAllRows()) {
      final target = moved[capture.balanceAccount];
      if (target == null) continue;
      capture
        ..balanceAccount = target
        ..syncState = SyncState.pending;
      await _isar.saveCapture(capture);
    }
    await _prefs.saveAccounts(kept.values.toList());
  }

  /// Entries from before logins existed have no shared id and were never sent
  /// to anyone's account. Queue them, and link them to the account whose
  /// balance they changed, raising its starting balance to match.
  Future<void> adoptOldEntries() => serialized(() async {
    final accounts = _prefs.accounts;
    final ids = <String>{};
    for (final a in accounts) {
      // Two accounts added in the same instant used to get the same id.
      if (!ids.add(a['id'])) a['id'] = const Uuid().v4();
    }
    await _prefs.saveAccounts(accounts);

    final adopted = <CaptureEvent>[];
    for (final capture in await _isar.getAllRows()) {
      if (capture.remoteId != null || capture.amount == null) continue;
      if (capture.balanceAccount == null) {
        final id = _prefs.resolveAccount(capture.paymentSource)?['id'];
        for (final a in accounts.where((a) => a['id'] == id)) {
          a['balance'] = (a['balance'] as num) - capture.signedAmount;
        }
        capture.balanceAccount = id;
      }
      adopted.add(capture..syncState = SyncState.pending);
    }
    if (adopted.isEmpty) return;
    await _prefs.saveAccounts(accounts);
    await _isar.applyRemote(adopted, []);
  });

  /// Keep the home-screen widget on the newest entry. The entry is already
  /// saved, so a widget problem is only logged.
  Future<void> refreshWidget() async {
    try {
      final all = await _isar.getAllCaptures();
      final latest = all.where((c) => c.amount != null).firstOrNull;
      await (latest == null
          ? _widget.clearWidgetData()
          : _widget.updateWidgetData(latest));
    } catch (e) {
      debugPrint('Could not update the widget: $e');
    }
  }

  void _countTowardsAccount(CaptureEvent capture) => capture.balanceAccount =
      _prefs.resolveAccount(capture.paymentSource)?['id'];
}
