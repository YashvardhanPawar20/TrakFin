import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../repositories/capture_repository.dart';
import '../models/capture_event.dart';
import 'api_service.dart';
import 'isar_service.dart';
import 'preferences_service.dart';
import 'notification_service.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  final CaptureRepository _repository = CaptureRepository();
  final ApiService _apiService = ApiService();
  final Connectivity _connectivity = Connectivity();
  final IsarService _isarService = IsarService();
  final PreferencesService _prefs = PreferencesService();
  final NotificationService _notificationService = NotificationService();
  
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isSyncing = false;
  bool _isInitialized = false;
  
  // Stream controller for sync status updates
  final StreamController<SyncStatus> _syncStatusController = StreamController<SyncStatus>.broadcast();
  Stream<SyncStatus> get syncStatusStream => _syncStatusController.stream;
  
  int _pendingCount = 0;
  int get pendingCount => _pendingCount;

  void init() {
    if (_isInitialized) return;
    _isInitialized = true;
    
    // Listen for connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((results) async {
      if (results.isNotEmpty && results.first != ConnectivityResult.none) {
        // Network available, try to sync pending captures
        print('📶 Network restored, checking for pending syncs...');
        await _updatePendingCount();
        if (_pendingCount > 0) {
          await syncPendingCaptures();
        }
      }
    });
    
    // Check initial pending count
    _updatePendingCount();
  }

  void dispose() {
    _connectivitySubscription?.cancel();
    _syncStatusController.close();
  }

  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return results.isNotEmpty && results.first != ConnectivityResult.none;
  }
  
  Future<void> _updatePendingCount() async {
    final pending = await _isarService.getPendingSyncCaptures();
    // Also get failed ones that can be retried
    final failed = await _isarService.getCapturesByStatus(CaptureStatus.captured);
    final failedPending = failed.where((c) => c.syncState == SyncState.failed).toList();
    
    _pendingCount = pending.length + failedPending.length;
    _syncStatusController.add(SyncStatus(
      isSyncing: _isSyncing,
      pendingCount: _pendingCount,
      message: _pendingCount > 0 ? '$_pendingCount pending sync' : 'All synced',
    ));
  }

  Future<int> syncPendingCaptures() async {
    if (_isSyncing) return 0;
    _isSyncing = true;
    int syncedCount = 0;

    _syncStatusController.add(SyncStatus(
      isSyncing: true,
      pendingCount: _pendingCount,
      message: 'Syncing...',
    ));

    try {
      // Get pending captures (SyncState.pending)
      final pendingCaptures = await _repository.getPendingCaptures();
      
      // Also retry failed captures
      final allCaptures = await _isarService.getAllCaptures();
      final failedCaptures = allCaptures.where((c) => 
        c.syncState == SyncState.failed && c.audioPath != null
      ).toList();
      
      final toSync = [...pendingCaptures, ...failedCaptures];
      
      print('🔄 Found ${toSync.length} captures to sync');
      
      for (final capture in toSync) {
        if (capture.audioPath != null) {
          try {
            _syncStatusController.add(SyncStatus(
              isSyncing: true,
              pendingCount: _pendingCount - syncedCount,
              message: 'Syncing ${syncedCount + 1}/${toSync.length}...',
            ));
            
            // Try to process with AI
            final result = await _apiService.uploadVoice(capture.audioPath!);
            
            final amount = result['amount'] != null ? (result['amount'] as num).toDouble() : null;
            final paymentSource = capture.paymentSource ?? _prefs.primaryPaymentSource;
            
            // Parse transaction type from API
            final transactionTypeStr = result['transaction_type'] ?? 'expense';
            final isIncome = transactionTypeStr == 'income';
            final transactionType = isIncome ? TransactionType.income : TransactionType.expense;
            
            // Update capture with AI results
            await _repository.updateCaptureWithAiResults(
              capture.id,
              title: result['title'] ?? capture.rawText,
              amount: amount,
              category: result['category'],
              merchant: result['merchant'],
              transactionType: transactionType,
              paidBy: result['paid_by'],
              relatedNote: result['related_note'],
            );
            
            // Handle balance based on transaction type
            if (amount != null && amount > 0 && paymentSource != null && paymentSource.isNotEmpty) {
              if (isIncome) {
                await _prefs.addToAccount(paymentSource, amount);
                print('💵 Income added: $amount to $paymentSource');
              } else {
                await _prefs.deductFromAccount(paymentSource, amount);
                print('💸 Expense deducted: $amount from $paymentSource');
              }
            }
            
            syncedCount++;
            print('✅ Synced capture ${capture.id} (${isIncome ? "income" : "expense"})');
            
            // Trigger notification for synced transaction
            if (amount != null && amount > 0) {
              await _notificationService.showExpenseNotification(
                title: result['title'] ?? capture.rawText ?? (isIncome ? 'Income' : 'Expense'),
                amount: amount,
                category: result['category'] ?? 'General',
                merchant: result['merchant'],
              );
            }
          } catch (e) {
            print('❌ Failed to sync capture ${capture.id}: $e');
            // Mark as failed for retry later
            await _repository.markCaptureSyncFailed(capture.id);
          }
        }
      }
      
      await _updatePendingCount();
      
    } finally {
      _isSyncing = false;
      _syncStatusController.add(SyncStatus(
        isSyncing: false,
        pendingCount: _pendingCount,
        message: syncedCount > 0 ? 'Synced $syncedCount items' : 'Sync complete',
      ));
    }
    
    return syncedCount;
  }

  /// Save a capture for offline processing
  Future<int> saveOfflineCapture({
    required String audioPath,
    String? rawText,
    String? paymentSource,
  }) async {
    final id = await _repository.savePendingCapture(
      audioPath: audioPath,
      rawText: rawText ?? "Voice Capture (Pending)",
      paymentSource: paymentSource,
    );
    await _updatePendingCount();
    return id;
  }

  /// Process a capture - either immediately if online, or queue for later
  Future<Map<String, dynamic>?> processCapture(String audioPath) async {
    if (await isOnline()) {
      try {
        return await _apiService.uploadVoice(audioPath);
      } catch (e) {
        print('Online processing failed, saving for later: $e');
        return null;
      }
    }
    return null;
  }

  /// Sync expenses from server (fetch remote expenses to local)
  Future<int> syncFromServer() async {
    if (!await isOnline()) return 0;

    try {
      final remoteExpenses = await _apiService.fetchExpenses();
      int importedCount = 0;

      for (final expense in remoteExpenses) {
        // Check if expense already exists locally (by title and amount match)
        // For now, just import all - you can add deduplication logic later
        await _repository.saveCapture(
          expense['title'] ?? expense['raw_text'] ?? 'Expense',
          amount: expense['amount'] != null ? (expense['amount'] as num).toDouble() : null,
          category: expense['category'],
          merchant: expense['merchant'],
          isSynced: true,
        );
        importedCount++;
      }

      print('✅ Imported $importedCount expenses from server');
      return importedCount;
    } catch (e) {
      print('❌ Failed to sync from server: $e');
      return 0;
    }
  }
  
  /// Force a manual sync
  Future<int> manualSync() async {
    if (!await isOnline()) {
      _syncStatusController.add(SyncStatus(
        isSyncing: false,
        pendingCount: _pendingCount,
        message: 'No network connection',
        isError: true,
      ));
      return 0;
    }
    return await syncPendingCaptures();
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
