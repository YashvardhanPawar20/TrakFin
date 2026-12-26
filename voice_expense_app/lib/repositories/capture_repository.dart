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
      ..amount = switch (result['amount']) {
        final num n => (n * 100).roundToDouble() / 100,
        _ => null,
      }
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
      capture.paymentSource = spokenSource;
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
  /// [check] runs once it is this change's turn, and may call it off.
  Future<void> mergeProfile(
    Map<String, dynamic>? fetched, {
    void Function()? check,
  }) => serialized(() async {
    check?.call();
    if (fetched == null) return;
    final remote = PreferencesService.tidyProfile(fetched);
    if (_prefs.profileBase == null) await _joinSameAccounts(remote);
    final merged = PreferencesService.mergeProfiles(
      base: _prefs.profileBase,
      local: _prefs.exportProfile(),
      remote: remote,
    );
    await Future.wait([
      _prefs.importProfile(merged),
      _prefs.setProfileBase(remote),
    ]);
  });

  /// Someone who set up again before their data was restored has "HDFC" here
  /// and in the saved copy. Move the entries to the saved one and drop ours.
  Future<void> _joinSameAccounts(Map<String, dynamic> remote) async {
    String same(Map<String, dynamic> a) =>
        '${a['type']} ${(a['name'] as String).trim().toLowerCase()}';
    final saved = PreferencesService.accountsIn(remote);
    final savedIds = {for (final a in saved) a['id']};
    final moved = <String, String>{};
    for (final mine in _prefs.accounts) {
      if (savedIds.contains(mine['id'])) continue;
      final twins = saved.where((a) => same(a) == same(mine)).toList();
      if (twins.length == 1) moved[mine['id']] = twins.single['id'];
    }
    if (moved.isEmpty) return;
    final changed = <CaptureEvent>[];
    for (final capture in await _isar.getAllRows()) {
      final target = moved[capture.balanceAccount];
      if (target == null) continue;
      changed.add(
        capture
          ..balanceAccount = target
          ..syncState = SyncState.pending,
      );
    }
    await _isar.applyRemote(changed, []);
    await _prefs.saveAccounts([
      for (final a in _prefs.accounts)
        if (!moved.containsKey(a['id'])) a,
    ]);
  }

  /// Entries from before logins existed have no shared id and were never sent
  /// to anyone's account, so queue them. They stay unlinked: the balances of
  /// that version already include them.
  Future<void> adoptOldEntries() => serialized(() async {
    final accounts = _prefs.accounts;
    final ids = <String>{};
    var repeated = false;
    for (final a in accounts) {
      // Two accounts added in the same instant used to get the same id.
      if (ids.add(a['id'])) continue;
      a['id'] = const Uuid().v4();
      repeated = true;
    }
    if (repeated) await _prefs.saveAccounts(accounts);
    await _isar.applyRemote([
      for (final c in await _isar.getAllRows())
        if (c.remoteId == null && c.amount != null)
          c..syncState = SyncState.pending,
    ], []);
  });

  /// Keep the home-screen widget on the newest entry. The entry is already
  /// saved, so a widget problem is only logged.
  Future<void> refreshWidget() async {
    try {
      final all = await _isar.getAllCaptures();
      final latest = all.where((c) => c.amount != null).firstOrNull;
      await _widget.updateToday(all, DateTime.now());
      await (latest == null
          ? _widget.clearWidgetData()
          : _widget.updateWidgetData(latest));
    } catch (e) {
      debugPrint('Could not update the widget: $e');
    }
  }

  /// Also takes the account's own name, so one account never shows under two.
  void _countTowardsAccount(CaptureEvent capture) {
    final account = _prefs.resolveAccount(capture.paymentSource);
    capture.balanceAccount = account?['id'];
    if (account != null) capture.paymentSource = account['name'];
  }
}
