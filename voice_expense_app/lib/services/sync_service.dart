import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/capture_event.dart';
import '../repositories/capture_repository.dart';
import 'api_service.dart';
import 'isar_service.dart';
import 'notification_service.dart';
import 'preferences_service.dart';
import 'local_files.dart';
import 'widget_service.dart';

/// Keeps this phone and the server in step. The phone is always written first,
/// so the app works the same with no connection.
class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  final CaptureRepository _repository = CaptureRepository();
  final ApiService _api = ApiService();
  final IsarService _isar = IsarService();
  final PreferencesService _prefs = PreferencesService();

  final _status = StreamController<SyncStatus>.broadcast();
  Stream<SyncStatus> get syncStatusStream => _status.stream;

  StreamSubscription<List<ConnectivityResult>>? _connectivity;
  Future<void>? _running;
  bool _pushWanted = false;
  bool _fetchWanted = false;
  int _pendingCount = 0;
  int get pendingCount => _pendingCount;

  void init() {
    _connectivity ??=
        Connectivity().onConnectivityChanged.listen((results) async {
      if (_online(results)) await syncPendingCaptures();
    });
    _refreshCount();
  }

  bool _online(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  Future<bool> isOnline() async =>
      _online(await Connectivity().checkConnectivity());

  Future<void> _refreshCount() async {
    _pendingCount = (await _isar.getUnsynced()).length;
    _emit(_pendingCount > 0 ? '$_pendingCount waiting to sync' : 'All synced');
  }

  void _emit(String message, {bool isError = false}) => _status.add(SyncStatus(
        isSyncing: _running != null,
        pendingCount: _pendingCount,
        message: message,
        isError: isError,
      ));

  /// Send everything outstanding.
  Future<void> syncPendingCaptures() => _request();

  /// Send what is outstanding, then fetch what changed on other phones.
  Future<void> refresh() => _request(fetch: true);

  /// Callers that arrive mid-sync wait for it, and it goes round again so what
  /// they just saved is included.
  Future<void> _request({bool fetch = false}) {
    _pushWanted = true;
    _fetchWanted |= fetch;
    return _running ??= _run();
  }

  Future<void> _run() async {
    await null; // so _running is set before any of this can finish
    try {
      while (_pushWanted) {
        final fetch = _fetchWanted;
        _pushWanted = _fetchWanted = false;
        final wasRestored = isRestored;
        await _push();
        if (fetch && wasRestored) await _fetch();
      }
    } catch (e) {
      debugPrint('Sync stopped: $e');
    } finally {
      _running = null;
    }
    await _refreshCount();
  }

  Future<void> _fetch() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await _pull(uid);
    } catch (e) {
      debugPrint('Fetch failed: $e');
    }
  }

  /// Whether this person's saved data has reached this phone.
  bool get isRestored =>
      _prefs.restoredFor != null &&
      _prefs.restoredFor == FirebaseAuth.instance.currentUser?.uid;

  Future<void> _push() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    if (_prefs.restoredFor != uid) {
      try {
        // A sign-out that was cut short must not hand one person's entries to
        // the next.
        if (_prefs.restoredFor != null) await _wipe();
        await _repository.adoptOldEntries();
        await _pull(uid);
      } catch (e) {
        debugPrint('Restore failed: $e');
        return;
      }
    }

    for (final capture in await _isar.getUnsynced()) {
      if (FirebaseAuth.instance.currentUser?.uid != uid) return;
      _emit('Syncing...');
      try {
        await _pushOne(capture);
      } catch (e) {
        if (e is ApiException && e.statusCode == 410) {
          // Already deleted from another phone.
          await _repository.dropCapture(capture.id);
          continue;
        }
        debugPrint('Sync failed for ${capture.id}: $e');
        await _isar.updateCapture(capture.id, (c) {
          if (c.syncState == SyncState.pending) c.syncState = SyncState.failed;
        });
      }
    }
    if (_prefs.isProfileDirty) {
      try {
        await _syncProfile();
      } catch (e) {
        debugPrint('Profile sync failed: $e');
      }
    }
  }

  Future<void> _pushOne(CaptureEvent capture) async {
    if (capture.isDeleted) {
      await _api.deleteExpense(capture.remoteId!);
      return _isar.deleteCapture(capture.id);
    }
    if (capture.remoteId == null) {
      capture.remoteId = const Uuid().v4();
      await _isar.updateCapture(
          capture.id, (c) => c.remoteId = capture.remoteId);
    }
    if (capture.needsTranscription) {
      final updated = await transcribe(capture);
      if (updated == null || updated.syncState == SyncState.synced) return;
      capture = updated;
    }
    final sent = _toJson(capture);
    await _api.saveExpense(capture.remoteId!, sent);
    await _isar.updateCapture(capture.id, (c) {
      // Leave it pending if it was edited or deleted during the upload.
      if (!c.isDeleted && mapEquals(_toJson(c), sent)) {
        c.syncState = SyncState.synced;
      }
    });
  }

  /// Send a recording to the AI and fill in the entry.
  Future<CaptureEvent?> transcribe(CaptureEvent capture) async {
    final result = await _api.uploadVoice(
      await localFile(capture.audioPath!),
      clientId: capture.remoteId!,
      createdAt: capture.createdAt,
    );
    final updated = await _repository.applyTranscription(capture.id, result);
    final amount = updated?.amount ?? 0;
    if (updated != null && updated.isExpense && amount > 0) {
      await NotificationService().announceExpense(
        title: updated.rawText ?? 'Expense',
        amount: amount,
        category: updated.category ?? 'General',
        merchant: updated.merchant,
      );
      await NotificationService().scheduleBillReminder(
        expenseTitle: updated.rawText ?? 'Expense',
        amount: amount,
        captureId: updated.id,
      );
    }
    return updated;
  }

  static String? _cut(String? text, int limit) =>
      text == null || text.length <= limit ? text : text.substring(0, limit);

  Map<String, dynamic> _toJson(CaptureEvent c) => {
        // Cut to the server's limits: a rejected entry would never sync.
        'title': (c.rawText?.trim().isNotEmpty ?? false)
            ? _cut(c.rawText, 500)
            : 'Expense',
        'amount': c.amount,
        'currency': c.currency,
        'category': _cut(c.category, 100),
        'merchant': _cut(c.merchant, 200),
        'payment_source': _cut(c.paymentSource, 100),
        'balance_account': _cut(c.balanceAccount, 100),
        'transaction_type': c.transactionType.name,
        'paid_by': _cut(c.paidBy, 200),
        'related_note': _cut(c.relatedExpenseNote, 500),
        'source': c.audioPath != null ? 'voice' : 'manual',
        'created_at': c.createdAt.toUtc().toIso8601String(),
      };

  Future<void> _pull(String uid) async {
    final remote = await _api.fetchExpenses();
    await _syncProfile(firstTime: _prefs.restoredFor != uid);
    await CaptureRepository.serialized(() async {
      await _merge(remote);
      await _repository.refreshWidget();
    });
    await _prefs.setRestoredFor(uid);
  }

  /// Combine this phone's settings and balances with the server's copy.
  Future<void> _syncProfile({bool firstTime = false}) async {
    final fetched = await _api.fetchProfile();
    final revisions = [...?(fetched?['_revisions'] as List?)];
    await _repository.mergeProfile(fetched, revisions, firstTime: firstTime);

    if (!_prefs.isProfileDirty) return;
    final profile = _prefs.exportProfile();
    final revision = const Uuid().v4();
    // Noted before sending. If the reply is lost, the next sync finds the
    // revision on the server and doesn't count these changes twice.
    await _prefs.setProfileUpload({'rev': revision, 'profile': profile});
    await _api.saveProfile({
      ...profile,
      '_revisions': [...revisions.reversed.take(19).toList().reversed, revision],
    });
    await _prefs.setProfileBase(profile);
    await _prefs.setProfileUpload(null);
  }

  /// Entries changed here and not yet sent win over the server's version.
  Future<void> _merge(List<Map<String, dynamic>> remote) async {
    final rows = {
      for (final c in await _isar.getAllRows())
        if (c.remoteId != null) c.remoteId!: c,
    };
    // Saved by an older version, which kept no shared id.
    final old = [
      for (final c in await _isar.getAllRows())
        if (c.remoteId == null) c,
    ];
    final upserts = <CaptureEvent>[];
    for (final data in remote) {
      final createdAt = DateTime.parse(data['created_at']).toLocal();
      var local = rows.remove(data['id']);
      if (local != null && local.syncState != SyncState.synced) continue;
      if (local == null) {
        final twin = old.indexWhere((c) =>
            c.rawText == data['title'] &&
            c.amount == (data['amount'] as num?)?.toDouble() &&
            c.createdAt.difference(createdAt).abs() <
                const Duration(minutes: 10));
        if (twin != -1) local = old.removeAt(twin);
      }
      final source = data['payment_source'] as String?;
      upserts.add((local ?? CaptureEvent())
        ..remoteId = data['id']
        ..rawText = data['title']
        ..amount = (data['amount'] as num?)?.toDouble()
        ..currency = data['currency']
        ..category = data['category']
        ..merchant = data['merchant']
        ..paymentSource = source
        // Never guessed: undoing a change that was not made invents money.
        ..balanceAccount = data['balance_account'] ?? local?.balanceAccount
        ..transactionType = data['transaction_type'] == 'income'
            ? TransactionType.income
            : TransactionType.expense
        ..paidBy = data['paid_by']
        ..relatedExpenseNote = data['related_note']
        ..createdAt = createdAt
        ..status = CaptureStatus.parsed
        ..syncState = SyncState.synced);
    }
    final removed = [
      for (final c in rows.values)
        if (c.syncState == SyncState.synced) c.id,
    ];
    await _isar.applyRemote(upserts, removed);
  }

  /// Remove this person's data from the phone.
  Future<void> clearLocalData() async {
    await _running;
    await _wipe();
    await _refreshCount();
  }

  Future<void> _wipe() async {
    for (final c in await _isar.getAllRows()) {
      await deleteLocalFiles([c.audioPath, c.imagePath]);
    }
    await _isar.clear();
    await _prefs.clearProfile();
    await WidgetService().clearWidgetData();
    await NotificationService().refreshSchedule();
  }

}

class SyncStatus {
  final bool isSyncing;
  final int pendingCount;
  final String message;
  final bool isError;

  SyncStatus({
    required this.isSyncing,
    required this.pendingCount,
    required this.message,
    this.isError = false,
  });
}
