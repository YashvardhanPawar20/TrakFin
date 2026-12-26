import 'dart:async';
import 'dart:io';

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

  /// Whether the last sync could not finish, even with nothing left to send.
  bool lastSyncFailed = false;
  int get pendingCount => _pendingCount;

  void init() {
    _connectivity ??=
        Connectivity().onConnectivityChanged.listen((results) async {
      if (_online(results)) await syncPendingCaptures();
    });
    countPending();
  }

  bool _online(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  Future<bool> isOnline() async =>
      _online(await Connectivity().checkConnectivity());

  Future<void> countPending() async {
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
    lastSyncFailed = false;
    try {
      while (_pushWanted) {
        final fetch = _fetchWanted;
        _pushWanted = _fetchWanted = false;
        final wasRestored = isRestored;
        await _push();
        if (fetch && wasRestored) await _fetch();
      }
    } catch (e) {
      lastSyncFailed = true;
      debugPrint('Sync stopped: $e');
    } finally {
      _running = null;
    }
    await countPending();
  }

  Future<void> _fetch() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await _pull(uid);
    } catch (e) {
      lastSyncFailed = true;
      debugPrint('Fetch failed: $e');
    }
  }

  bool get isSignedIn => FirebaseAuth.instance.currentUser != null;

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
        lastSyncFailed = true;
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
        lastSyncFailed = true;
        debugPrint('Sync failed for ${capture.id}: $e');
        await _isar.updateCapture(capture.id, (c) {
          if (c.syncState == SyncState.pending) c.syncState = SyncState.failed;
        });
        // No reply at all: the rest would only wait for the same timeout.
        // A missing recording is only this entry's problem.
        if (e is! ApiException && e is! FileSystemException) return;
      }
    }
    await _repository.refreshWidget();
    if (_prefs.isProfileDirty) {
      try {
        await _syncProfile(uid);
      } catch (e) {
        lastSyncFailed = true;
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

  /// Stop if the person signed out while the server was replying.
  void _stillSignedIn(String uid) {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw StateError('Signed out during sync');
    }
  }

  Future<void> _pull(String uid) async {
    final known = {
      for (final c in await _isar.getAllRows())
        if (c.syncState == SyncState.synced) c.remoteId,
    };
    final remote = await _api.fetchExpenses();
    await _syncProfile(uid);
    await CaptureRepository.serialized(() async {
      _stillSignedIn(uid);
      await _merge(remote, known);
      await _repository.refreshWidget();
    });
    if (isRestored) return;
    _stillSignedIn(uid);
    await _prefs.setRestoredFor(uid);
  }

  Future<void> _setReminders() async {
    try {
      await NotificationService().refreshSchedule();
    } catch (e) {
      debugPrint('Could not set the reminders: $e');
    }
  }

  /// Combine this phone's settings and accounts with the server's copy.
  Future<void> _syncProfile(String uid) async {
    for (var attempt = 1;; attempt++) {
      final fetched = await _api.fetchProfile();
      final reminders = _prefs.notificationsEnabled;
      await _repository.mergeProfile(fetched.profile,
          check: () => _stillSignedIn(uid));
      if (_prefs.notificationsEnabled != reminders) await _setReminders();
      if (!_prefs.isProfileDirty) return;

      final profile = _prefs.exportProfile();
      try {
        await _api.saveProfile(profile, seen: fetched.revision);
        _stillSignedIn(uid);
        return await _prefs.setProfileBase(profile);
      } on ApiException catch (e) {
        // Another phone saved first: merge with what it wrote.
        if (e.statusCode != 409 || attempt == 3) rethrow;
      }
    }
  }

  /// Entries changed here and not yet sent win over the server's version.
  /// Only entries in [known], synced before the list was fetched, can have been
  /// deleted elsewhere; a newer one is simply not in the list yet.
  Future<void> _merge(
      List<Map<String, dynamic>> remote, Set<String?> known) async {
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
      final account =
          data['balance_account'] as String? ?? local?.balanceAccount;
      upserts.add((local ?? CaptureEvent())
        ..remoteId = data['id']
        ..rawText = data['title']
        ..amount = (data['amount'] as num?)?.toDouble()
        ..currency = data['currency']
        ..category = data['category']
        ..merchant = data['merchant']
        ..paymentSource = source
        // Never guessed: the account may be newer than the entry.
        ..balanceAccount = account
        ..transactionType = data['transaction_type'] == 'income'
            ? TransactionType.income
            : TransactionType.expense
        ..paidBy = data['paid_by']
        ..relatedExpenseNote = data['related_note']
        ..createdAt = createdAt
        ..status = CaptureStatus.parsed
        // Tell the server about a link only this phone knows.
        ..syncState = account == data['balance_account']
            ? SyncState.synced
            : SyncState.pending);
    }
    final removed = [
      for (final c in rows.values)
        if (c.syncState == SyncState.synced && known.contains(c.remoteId)) c,
    ];
    for (final c in removed) {
      await deleteLocalFiles([c.audioPath, c.imagePath]);
    }
    await _isar.applyRemote(upserts, [for (final c in removed) c.id]);
  }

  /// Remove this person's data from the phone.
  Future<void> clearLocalData() async {
    // Not waiting for a sync in progress, which could take a minute. It checks
    // who is signed in before it writes anything.
    await _wipe();
    await countPending();
  }

  /// Queued behind any write in progress, so nothing lands after it.
  Future<void> _wipe() => CaptureRepository.serialized(_wipeNow);

  Future<void> _wipeNow() async {
    await _isar.clear();
    await _prefs.clearProfile();
    await deleteAllCaptureFiles();
    try {
      await WidgetService().updateToday(const [], DateTime.now());
      await WidgetService().clearWidgetData();
      await NotificationService().refreshSchedule();
    } catch (e) {
      debugPrint('Could not clear the widget or reminders: $e');
    }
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
