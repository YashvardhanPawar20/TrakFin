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
  Future<int>? _running;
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

  /// Send everything outstanding. Returns how many entries were synced.
  /// Callers that arrive mid-sync share the run already in progress.
  Future<int> syncPendingCaptures() =>
      _running ??= _push().whenComplete(() async {
        _running = null;
        await _refreshCount();
      });

  Future<int> _push() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 0;
    if (_prefs.restoredFor != uid) {
      try {
        await _pull(uid);
      } catch (e) {
        debugPrint('Restore failed: $e');
        return 0;
      }
    }

    var synced = 0;
    for (final capture in await _isar.getUnsynced()) {
      _emit('Syncing...');
      try {
        await _pushOne(capture);
        synced++;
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
        // Cleared first: a change made during the upload marks it dirty again.
        await _prefs.setProfileDirty(false);
        await _api.saveProfile(_prefs.exportProfile());
      } catch (e) {
        await _prefs.setProfileDirty(true);
        debugPrint('Profile sync failed: $e');
      }
    }
    return synced;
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
      capture.audioPath!,
      clientId: capture.remoteId!,
      createdAt: capture.createdAt,
    );
    final updated = await _repository.applyTranscription(capture.id, result);
    final amount = updated?.amount ?? 0;
    if (updated != null && updated.isExpense && amount > 0) {
      await NotificationService().showExpenseNotification(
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

  Map<String, dynamic> _toJson(CaptureEvent c) => {
        'title': (c.rawText?.trim().isNotEmpty ?? false) ? c.rawText : 'Expense',
        'amount': c.amount,
        'currency': c.currency,
        'category': c.category,
        'merchant': c.merchant,
        'payment_source': c.paymentSource,
        'transaction_type': c.transactionType.name,
        'paid_by': c.paidBy,
        'related_note': c.relatedExpenseNote,
        'source': c.audioPath != null ? 'voice' : 'manual',
        'created_at': c.createdAt.toUtc().toIso8601String(),
      };

  /// Bring back this person's settings and history from the server.
  Future<void> restore() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _pull(uid);
    await _refreshCount();
  }

  Future<void> _pull(String uid) async {
    final profile = await _api.fetchProfile();
    // Unsent changes win, except on a phone that never had the saved copy.
    if (profile != null &&
        (!_prefs.isProfileDirty || _prefs.restoredFor != uid)) {
      await _prefs.importProfile(profile);
    }
    final remote = await _api.fetchExpenses();
    await CaptureRepository.serialized(() => _merge(remote));
    await _prefs.setRestoredFor(uid);
  }

  /// Entries changed here and not yet sent win over the server's version.
  Future<void> _merge(List<Map<String, dynamic>> remote) async {
    final rows = {
      for (final c in await _isar.getAllRows())
        if (c.remoteId != null) c.remoteId!: c,
    };
    final upserts = <CaptureEvent>[];
    for (final data in remote) {
      final local = rows.remove(data['id']);
      if (local != null && local.syncState != SyncState.synced) continue;
      final source = data['payment_source'] as String?;
      upserts.add((local ?? CaptureEvent())
        ..remoteId = data['id']
        ..rawText = data['title']
        ..amount = (data['amount'] as num?)?.toDouble()
        ..currency = data['currency']
        ..category = data['category']
        ..merchant = data['merchant']
        ..paymentSource = source
        ..balanceAccount = local?.balanceAccount ?? _prefs.resolveAccount(source)
        ..transactionType = data['transaction_type'] == 'income'
            ? TransactionType.income
            : TransactionType.expense
        ..paidBy = data['paid_by']
        ..relatedExpenseNote = data['related_note']
        ..createdAt = DateTime.parse(data['created_at']).toLocal()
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
    await _isar.clear();
    await _prefs.clearProfile();
    await _refreshCount();
  }

  Future<int> manualSync() async {
    if (!await isOnline()) {
      _emit("You're offline", isError: true);
      return 0;
    }
    return syncPendingCaptures();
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
