import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../repositories/capture_repository.dart';
import '../models/capture_event.dart';
import 'api_service.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  final CaptureRepository _repository = CaptureRepository();
  final ApiService _apiService = ApiService();
  final Connectivity _connectivity = Connectivity();
  
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isSyncing = false;

  void init() {
    // Listen for connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((results) {
      if (results.isNotEmpty && results.first != ConnectivityResult.none) {
        // Network available, try to sync pending captures
        syncPendingCaptures();
      }
    });
  }

  void dispose() {
    _connectivitySubscription?.cancel();
  }

  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return results.isNotEmpty && results.first != ConnectivityResult.none;
  }

  Future<void> syncPendingCaptures() async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      final pendingCaptures = await _repository.getPendingCaptures();
      
      for (final capture in pendingCaptures) {
        if (capture.audioPath != null && capture.status == CaptureStatus.captured) {
          try {
            // Try to process with AI
            final result = await _apiService.uploadVoice(capture.audioPath!);
            
            // Update capture with AI results
            await _repository.updateCaptureWithAiResults(
              capture.id,
              title: result['title'] ?? capture.rawText,
              amount: result['amount'] != null ? (result['amount'] as num).toDouble() : null,
              category: result['category'],
              merchant: result['merchant'],
            );
          } catch (e) {
            print('Failed to sync capture ${capture.id}: $e');
            // Mark as failed for retry later
            await _repository.markCaptureSyncFailed(capture.id);
          }
        }
      }
    } finally {
      _isSyncing = false;
    }
  }

  /// Save a capture for offline processing
  Future<int> saveOfflineCapture({
    required String audioPath,
    String? rawText,
  }) async {
    return await _repository.savePendingCapture(
      audioPath: audioPath,
      rawText: rawText ?? "Voice Capture (Pending)",
    );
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
}
