import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../repositories/capture_repository.dart';
import '../models/capture_event.dart';
import '../widgets/pulsing_mic_button.dart';
import '../widgets/capture_card.dart';
import '../services/api_service.dart';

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
  
  List<CaptureEvent> _captures = [];
  bool _isLoading = true;
  bool _isRecording = false;

  @override
  void initState() {
    super.initState();
    _loadCaptures();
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
      });

      if (path != null) {
        // AI Processing
        ScaffoldMessenger.of(context).showSnackBar(
           const SnackBar(content: Text('Processing with Gemini AI... 🧠')),
        );
        
        try {
          final result = await _apiService.uploadVoice(path);
          
          // Show Edit/Confirm Dialog
          if (mounted) {
             _showEditDialog(
               title: result['title'] ?? result['raw_text'] ?? "Voice Capture",
               amount: result['amount'] != null ? (result['amount'] as num).toDouble() : null,
               category: result['category'],
               merchant: result['merchant'],
               audioPath: path,
             );
          }
        } catch (e) {
           ScaffoldMessenger.of(context).showSnackBar(
             SnackBar(content: Text('Upload Failed: $e')),
           );
           // Save local fallback
           await _repository.saveCapture("Voice Capture (Sync Failed)");
           _loadCaptures();
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error stopping record: $e')),
      );
    }
  }

  Future<void> _attachBill(int captureId) async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      await _repository.attachBill(captureId, image.path);
      _loadCaptures();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bill attached offline!')),
      );
    }
  }

  Future<void> _showEditDialog({
    required String title,
    double? amount,
    String? category,
    String? merchant,
    required String audioPath,
  }) async {
    final titleController = TextEditingController(text: title);
    final amountController = TextEditingController(text: amount?.toString() ?? '');
    final categoryController = TextEditingController(text: category ?? '');
    
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Confirm Capture"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: "Description"),
              ),
              TextField(
                controller: amountController,
                decoration: const InputDecoration(labelText: "Amount"),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: categoryController,
                decoration: const InputDecoration(labelText: "Category"),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context), // Cancel
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(context);
              
              final double? newAmount = double.tryParse(amountController.text);
              
              await _repository.saveCapture(
                titleController.text,
                amount: newAmount,
                category: categoryController.text,
                merchant: merchant,
                audioPath: audioPath
              );
              
              _loadCaptures();
              
              if (mounted) {
                 ScaffoldMessenger.of(context).showSnackBar(
                   const SnackBar(content: Text('Saved!')),
                 );
              }
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // AppBar handled by MainLayout
      body: Column(
        children: [
          Expanded(
            flex: 4,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  PulsingMicButton(
                    onTap: _handleMicPress,
                    isRecording: _isRecording,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _isRecording ? "Listening..." : "Tap to Capture",
                    style: TextStyle(
                      color: _isRecording ? Colors.redAccent : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                      letterSpacing: 1.5,
                      fontWeight: _isRecording ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 6,
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor.withValues(alpha: 0.5),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(30),
                  topRight: Radius.circular(30),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Text(
                      "Recent Captures",
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Theme.of(context).primaryColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Expanded(
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 20),
                            itemCount: _captures.length,
                            itemBuilder: (context, index) {
                              return CaptureCard(
                                capture: _captures[index],
                                onAttach: () => _attachBill(_captures[index].id),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
