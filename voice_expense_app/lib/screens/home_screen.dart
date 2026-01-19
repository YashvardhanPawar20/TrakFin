import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import '../repositories/capture_repository.dart';
import '../models/capture_event.dart';
import '../widgets/pulsing_mic_button.dart';
import '../widgets/capture_card.dart';
import '../services/api_service.dart';
import '../services/sync_service.dart';
import '../services/preferences_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final CaptureRepository _repository = CaptureRepository();
  final ApiService _apiService = ApiService();
  final ImagePicker _picker = ImagePicker();
  final AudioRecorder _audioRecorder = AudioRecorder();
  final SyncService _syncService = SyncService();
  
  List<CaptureEvent> _captures = [];
  bool _isLoading = true;
  bool _isRecording = false;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _loadCaptures();
    _syncService.init();
  }
  
  @override
  void dispose() {
    _audioRecorder.dispose();
    super.dispose();
  }

  Future<void> _loadCaptures() async {
    final captures = await _repository.getRecentCaptures();
    setState(() {
      _captures = captures;
      _isLoading = false;
    });
  }

  Future<bool> _isOnline() async {
    final results = await Connectivity().checkConnectivity();
    return results.isNotEmpty && results.first != ConnectivityResult.none;
  }

  Future<void> _handleMicPress() async {
    if (_isRecording) {
      await _stopRecording();
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final Directory appDocDir = await getApplicationDocumentsDirectory();
        final String filePath = '${appDocDir.path}/capture_${DateTime.now().millisecondsSinceEpoch}.m4a';
        
        await _audioRecorder.start(const RecordConfig(), path: filePath);
        
        setState(() {
          _isRecording = true;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error starting record: $e')),
      );
    }
  }

  Future<void> _stopRecording() async {
    try {
      final path = await _audioRecorder.stop();
      setState(() {
        _isRecording = false;
        _isProcessing = true;
      });

      if (path != null) {
        final currency = PreferencesService().currency;
        
        // Check if online
        final online = await _isOnline();
        print('📡 Network status: online=$online');
        
        if (online) {
          // Online: Process immediately with AI
          _showProcessingFeedback('Processing with AI... 🧠');
          
          try {
            print('🚀 Sending to backend: $path');
            final result = await _apiService.uploadVoice(path);
            print('✅ Backend response: $result');
            
            // Auto-save without confirmation
            print('💾 Saving capture...');
            final isSynced = result['synced'] == true;
            await _repository.saveCapture(
              result['title'] ?? result['raw_text'] ?? "Voice Capture",
              amount: result['amount'] != null ? (result['amount'] as num).toDouble() : null,
              category: result['category'],
              merchant: result['merchant'],
              audioPath: path,
              currency: currency,
              isSynced: isSynced,
            );
            print('✅ Capture saved! (synced: $isSynced)');
            
            print('🔄 Reloading captures...');
            await _loadCaptures();
            print('📋 Loaded ${_captures.length} captures');
            _showSuccessFeedback(result);
            
          } catch (e) {
            print('❌ API Error: $e');
            // Online but API failed - save locally for retry
            await _saveOffline(path, currency);
          }
        } else {
          // Offline: Save locally for later processing
          print('📴 Offline - saving locally');
          await _saveOffline(path, currency);
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error stopping record: $e')),
      );
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  Future<void> _saveOffline(String audioPath, String currency) async {
    await _repository.savePendingCapture(
      audioPath: audioPath,
      rawText: "Voice Capture (Pending Sync)",
    );
    _loadCaptures();
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.cloud_off, color: Colors.white),
              const SizedBox(width: 8),
              const Expanded(child: Text('Saved offline. Will sync when online.')),
            ],
          ),
          backgroundColor: Colors.orange.shade700,
        ),
      );
    }
  }

  void _showProcessingFeedback(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Text(message),
            ],
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  void _showSuccessFeedback(Map<String, dynamic> result) {
    if (!mounted) return;
    
    final amount = result['amount'];
    final category = result['category'] ?? 'Expense';
    final currency = PreferencesService.getSymbol(PreferencesService().currency);
    
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                amount != null 
                    ? '$category: $currency${(amount as num).toStringAsFixed(2)} saved!'
                    : 'Capture saved!',
              ),
            ),
          ],
        ),
        backgroundColor: Colors.green.shade700,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _attachBill(int captureId) async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      await _repository.attachBill(captureId, image.path);
      _loadCaptures();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bill attached!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Recent Captures
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _captures.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.mic_none,
                                size: 64,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Tap the mic to record an expense',
                                style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _captures.length,
                          itemBuilder: (context, index) {
                            final capture = _captures[index];
                            return CaptureCard(
                              capture: capture,
                              onAttachBill: () => _attachBill(capture.id),
                            );
                          },
                        ),
            ),
            
            // Mic Button
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: _isProcessing
                  ? const CircularProgressIndicator()
                  : PulsingMicButton(
                      isRecording: _isRecording,
                      onTap: _handleMicPress,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
