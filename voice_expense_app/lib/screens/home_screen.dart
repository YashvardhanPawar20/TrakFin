import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:intl/intl.dart';

import '../repositories/capture_repository.dart';
import '../models/capture_event.dart';
import '../widgets/pulsing_mic_button.dart';
import '../services/api_service.dart';
import '../services/sync_service.dart';
import '../services/preferences_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../main.dart';
import '../widgets/welcome_tutorial.dart';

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
  final NotificationService _notificationService = NotificationService();
  
  List<CaptureEvent> _captures = [];
  bool _isLoading = true;
  bool _isRecording = false;
  bool _isProcessing = false;
  String _listeningText = '';
  
  // Sync status
  int _pendingSyncCount = 0;
  bool _isSyncing = false;
  String _syncMessage = '';
  StreamSubscription<SyncStatus>? _syncSubscription;

  @override
  void initState() {
    super.initState();
    _loadCaptures();
    _syncService.init();
    
    // Listen for sync status updates
    _syncSubscription = _syncService.syncStatusStream.listen((status) {
      if (mounted) {
        setState(() {
          _pendingSyncCount = status.pendingCount;
          _isSyncing = status.isSyncing;
          _syncMessage = status.message;
        });
        // Reload captures when sync completes
        if (!status.isSyncing && status.pendingCount == 0) {
          _loadCaptures();
        }
      }
    });
    
    // Initial pending count
    _pendingSyncCount = _syncService.pendingCount;
    
    // Check if coming from widget - auto trigger voice capture
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkWidgetTrigger();
      _checkWelcomeTutorial();
    });
  }

  void _checkWidgetTrigger() async {
    // Check if app was opened from widget mic button
    if (WidgetTrigger.shouldTriggerVoice && !_isRecording && !_isProcessing) {
      WidgetTrigger.shouldTriggerVoice = false;
      // Small delay to let UI settle
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted) {
        _handleMicPress();
      }
    }
  }

  void _checkWelcomeTutorial() async {
    final prefs = PreferencesService();
    if (!prefs.isWelcomeTutorialShown) {
      // Small delay to let UI settle
      await Future.delayed(const Duration(milliseconds: 300));
      if (mounted) {
        showWelcomeTutorial(context);
      }
    }
  }
  
  @override
  void dispose() {
    _audioRecorder.dispose();
    _syncSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadCaptures() async {
    final captures = await _repository.getRecentCaptures();
    
    // Filter to show only today's expenses
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    
    final todayCaptures = captures.where((capture) {
      return capture.createdAt.isAfter(todayStart.subtract(const Duration(seconds: 1))) &&
             capture.createdAt.isBefore(todayEnd.add(const Duration(seconds: 1)));
    }).toList();
    
    setState(() {
      _captures = todayCaptures;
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
          _listeningText = 'Listening...';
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
        _listeningText = 'Processing...';
      });

      if (path != null) {
        final prefs = PreferencesService();
        final currency = prefs.currency;
        final primaryPaymentSource = prefs.primaryPaymentSource;
        final online = await _isOnline();
        
        if (online) {
          try {
            print('📤 Uploading audio to backend: $path');
            final result = await _apiService.uploadVoice(path);
            print('✅ Backend response: $result');
            
            setState(() {
              _listeningText = '"${result['raw_text'] ?? 'Voice captured'}"';
            });
            
            final isSynced = result['synced'] == true;
            // Use AI-extracted payment source if mentioned, otherwise fallback to primary
            final aiPaymentSource = result['payment_source'] as String?;
            final effectivePaymentSource = (aiPaymentSource != null && aiPaymentSource.isNotEmpty) 
                ? aiPaymentSource 
                : primaryPaymentSource;
            
            // Parse transaction type from AI
            final transactionTypeStr = result['transaction_type'] ?? 'expense';
            final isIncome = transactionTypeStr == 'income';
            final transactionType = isIncome ? TransactionType.income : TransactionType.expense;
            
            print('💳 Payment source: AI said "$aiPaymentSource", using "$effectivePaymentSource"');
            print('📊 Transaction type: $transactionTypeStr (${isIncome ? "INCOME" : "EXPENSE"})');
            
            await _repository.saveCapture(
              result['title'] ?? result['raw_text'] ?? "Voice Capture",
              amount: result['amount'] != null ? (result['amount'] as num).toDouble() : null,
              category: result['category'],
              merchant: result['merchant'],
              audioPath: path,
              currency: currency,
              paymentSource: effectivePaymentSource,
              transactionType: transactionType,
              paidBy: result['paid_by'],
              relatedExpenseNote: result['related_note'],
              isSynced: isSynced,
            );
            
            await _loadCaptures();
            _showSuccessFeedback(result, isIncome: isIncome);
            
            // Trigger notification for high-value transactions
            final amount = result['amount'] != null ? (result['amount'] as num).toDouble() : null;
            if (amount != null && amount > 0) {
              await _notificationService.showExpenseNotification(
                title: result['title'] ?? result['raw_text'] ?? (isIncome ? 'Income' : 'Expense'),
                amount: amount,
                category: result['category'] ?? 'General',
                merchant: result['merchant'],
              );
            }
            
          } catch (e) {
            print('❌ API Error: $e');
            setState(() {
              _listeningText = 'Error: $e';
            });
            await _saveOffline(path, currency, primaryPaymentSource);
          }
        } else {
          print('📴 Offline - saving locally');
          await _saveOffline(path, currency, primaryPaymentSource);
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      setState(() {
        _isProcessing = false;
      });
      
      // Clear listening text after delay
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() {
            _listeningText = '';
          });
        }
      });
    }
  }

  Future<void> _saveOffline(String audioPath, String currency, String paymentSource) async {
    await _repository.savePendingCapture(
      audioPath: audioPath,
      rawText: "Voice Capture (Pending Sync)",
      paymentSource: paymentSource,
    );
    _loadCaptures();
    
    setState(() {
      _listeningText = 'Saved offline';
    });
  }

  void _showSuccessFeedback(Map<String, dynamic> result, {bool isIncome = false}) {
    if (!mounted) return;
    
    final amount = result['amount'];
    final category = result['category'] ?? (isIncome ? 'Income' : 'Expense');
    final currency = PreferencesService.getSymbol(PreferencesService().currency);
    final paidBy = result['paid_by'];
    
    String message;
    if (amount != null) {
      if (isIncome) {
        message = paidBy != null 
            ? '+$currency${(amount as num).toStringAsFixed(0)} from $paidBy received!'
            : '+$currency${(amount as num).toStringAsFixed(0)} received!';
      } else {
        message = '$category: $currency${(amount as num).toStringAsFixed(0)} saved!';
      }
    } else {
      message = 'Capture saved!';
    }
    
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isIncome ? Icons.arrow_downward : Icons.check_circle, 
              color: Colors.white,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isIncome ? Colors.teal.shade700 : Colors.green.shade700,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  IconData _getCategoryIcon(String? category) {
    switch (category?.toLowerCase()) {
      case 'food':
        return Icons.local_cafe;
      case 'transport':
      case 'transportation':
        return Icons.local_gas_station;
      case 'shopping':
        return Icons.shopping_bag;
      case 'entertainment':
        return Icons.movie;
      case 'utilities':
        return Icons.bolt;
      case 'health':
        return Icons.medical_services;
      case 'stationery':
        return Icons.edit_note;
      // Income categories
      case 'salary':
        return Icons.payments;
      case 'refund':
        return Icons.replay;
      case 'contribution':
        return Icons.group;
      case 'cashback':
        return Icons.currency_exchange;
      default:
        return Icons.receipt_long;
    }
  }

  String _formatTime(DateTime dateTime) {
    return DateFormat('hh:mm a').format(dateTime);
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = PreferencesService.getSymbol(PreferencesService().currency);
    
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Listening Text
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: _listeningText.isNotEmpty ? 50 : 20,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Center(
                child: Text(
                  _listeningText.isNotEmpty 
                      ? (_isRecording ? 'Listening: $_listeningText' : _listeningText)
                      : '',
                  style: TextStyle(
                    color: TrakFinTheme.getTextSecondary(context),
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            
            // Mic Button Section
            Container(
              padding: const EdgeInsets.symmetric(vertical: 30),
              child: _isProcessing
                  ? Column(
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(
                          'Processing with AI...',
                          style: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
                        ),
                      ],
                    )
                  : PulsingMicButton(
                      isRecording: _isRecording,
                      onTap: _handleMicPress,
                    ),
            ),
            
            // Sync Status Banner
            if (_pendingSyncCount > 0 || _isSyncing)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: _isSyncing 
                      ? TrakFinTheme.primary.withOpacity(0.15)
                      : Colors.orange.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _isSyncing 
                        ? TrakFinTheme.primary.withOpacity(0.3)
                        : Colors.orange.withOpacity(0.3),
                  ),
                ),
                child: Row(
                  children: [
                    if (_isSyncing)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Icon(
                        Icons.cloud_upload_outlined,
                        color: Colors.orange,
                        size: 20,
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isSyncing 
                                ? _syncMessage
                                : '$_pendingSyncCount pending sync',
                            style: TextStyle(
                              color: TrakFinTheme.getTextPrimary(context),
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                          if (!_isSyncing)
                            Text(
                              'Tap to sync when online',
                              style: TextStyle(
                                color: TrakFinTheme.getTextSecondary(context),
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!_isSyncing)
                      TextButton.icon(
                        onPressed: () async {
                          final synced = await _syncService.manualSync();
                          if (synced > 0) {
                            _loadCaptures();
                          }
                        },
                        icon: const Icon(Icons.sync, size: 18),
                        label: const Text('Sync'),
                        style: TextButton.styleFrom(
                          foregroundColor: TrakFinTheme.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                      ),
                  ],
                ),
              ),
            
            const SizedBox(height: 16),
            
            // Today's Expenses Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Text(
                    "Today's Expenses",
                    style: TextStyle(
                      color: TrakFinTheme.getTextPrimary(context),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  if (_captures.isNotEmpty)
                    Text(
                      '${_captures.length} items',
                      style: TextStyle(
                        color: TrakFinTheme.getTextSecondary(context),
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            
            const SizedBox(height: 12),
            
            // Expenses List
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
                                size: 48,
                                color: Colors.grey.shade600,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Tap the mic to record an expense',
                                style: TextStyle(
                                  color: TrakFinTheme.getTextSecondary(context),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _captures.length,
                          itemBuilder: (context, index) {
                            final capture = _captures[index];
                            return _buildExpenseCard(capture, currencySymbol);
                          },
                        ),
            ),
          ],
        ),
      ),
      // Manual expense button at bottom left
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddExpenseDialog,
        backgroundColor: TrakFinTheme.getSurface(context),
        child: Icon(
          Icons.add,
          color: TrakFinTheme.primary,
          size: 28,
        ),
        tooltip: 'Add manually',
      ),
    );
  }

  void _showAddExpenseDialog() {
    final titleController = TextEditingController();
    final amountController = TextEditingController();
    final categoryController = TextEditingController();
    
    // Get accounts from preferences and use primary source as default
    final prefs = PreferencesService();
    final accounts = prefs.accounts;
    final sources = ['Cash', ...accounts.map((a) => a['name'] as String)];
    String selectedSource = prefs.primaryPaymentSource;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: TrakFinTheme.getSurface(context),
          title: Row(
            children: [
              Icon(Icons.add_circle, color: TrakFinTheme.primary),
              const SizedBox(width: 10),
              Text(
                'Add Expense',
                style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                  decoration: InputDecoration(
                    labelText: 'Description',
                    hintText: 'e.g., Coffee at Starbucks',
                    labelStyle: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
                    hintStyle: TextStyle(color: Colors.grey.shade600),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey.shade600),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: TrakFinTheme.primary),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                  decoration: InputDecoration(
                    labelText: 'Amount',
                    hintText: 'e.g., 150',
                    prefixText: '${PreferencesService.getSymbol(PreferencesService().currency)} ',
                    prefixStyle: TextStyle(color: TrakFinTheme.primary),
                    labelStyle: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
                    hintStyle: TextStyle(color: Colors.grey.shade600),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey.shade600),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: TrakFinTheme.primary),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: categoryController,
                  style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                  decoration: InputDecoration(
                    labelText: 'Category',
                    hintText: 'e.g., Food, Transport, Shopping',
                    labelStyle: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
                    hintStyle: TextStyle(color: Colors.grey.shade600),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey.shade600),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: TrakFinTheme.primary),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Payment Source Dropdown
                DropdownButtonFormField<String>(
                  value: selectedSource,
                  dropdownColor: TrakFinTheme.getSurface(context),
                  decoration: InputDecoration(
                    labelText: 'Payment Source',
                    labelStyle: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
                    prefixIcon: Icon(Icons.account_balance_wallet, color: TrakFinTheme.primary),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey.shade600),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: TrakFinTheme.primary),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  items: sources.map((source) {
                    return DropdownMenuItem(
                      value: source,
                      child: Text(
                        source,
                        style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) => setDialogState(() => selectedSource = val!),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
              ),
            ),
            FilledButton(
              onPressed: () async {
                if (titleController.text.isEmpty || amountController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please fill description and amount')),
                  );
                  return;
                }
                
                Navigator.pop(context);
                
                final currency = PreferencesService().currency;
                await _repository.saveCapture(
                  titleController.text,
                  amount: double.tryParse(amountController.text),
                  category: categoryController.text.isNotEmpty ? categoryController.text : 'General',
                  currency: currency,
                  paymentSource: selectedSource,
                  isSynced: false, // Manually added, not synced yet
                );
                
                _loadCaptures();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Icon(Icons.check_circle, color: Colors.white),
                          const SizedBox(width: 8),
                          Text('${titleController.text} added!'),
                        ],
                      ),
                      backgroundColor: Colors.green.shade700,
                    ),
                  );
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: TrakFinTheme.primary,
                foregroundColor: Colors.black,
              ),
              child: const Text('Add Expense'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpenseCard(CaptureEvent capture, String currencySymbol) {
    final isSynced = capture.syncState == SyncState.synced;
    final isIncome = capture.isIncome;
    
    // Different colors for income vs expense
    final accentColor = isIncome ? Colors.green : TrakFinTheme.primary;
    
    return GestureDetector(
      onTap: () => _showExpenseActions(capture),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: TrakFinTheme.getSurface(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            // Category Icon
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isIncome ? Icons.arrow_downward : _getCategoryIcon(capture.category),
                color: accentColor,
                size: 22,
              ),
            ),
            
            const SizedBox(width: 14),
            
            // Title and Time
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title with optional "from X" for income
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          capture.rawText ?? 'Voice Capture',
                          style: TextStyle(
                            color: TrakFinTheme.getTextPrimary(context),
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      // Show "from X" for income
                      if (isIncome && capture.paidBy != null) ...[
                        Icon(Icons.person_outline, size: 12, color: Colors.green.shade400),
                        const SizedBox(width: 2),
                        Text(
                          capture.paidBy!,
                          style: TextStyle(
                            color: Colors.green.shade400,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        _formatTime(capture.createdAt),
                        style: TextStyle(
                          color: TrakFinTheme.getTextSecondary(context),
                          fontSize: 12,
                        ),
                      ),
                      if (!isSynced) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'Pending',
                            style: TextStyle(
                              color: Colors.orange,
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            
            // Amount with + for income, - for expense
            if (capture.amount != null)
              Text(
                '${isIncome ? '+' : '-'}$currencySymbol${capture.amount!.toStringAsFixed(0)}',
                style: TextStyle(
                  color: isIncome ? Colors.green : TrakFinTheme.primary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showExpenseActions(CaptureEvent capture) {
    final currencySymbol = PreferencesService.getSymbol(PreferencesService().currency);
    
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: TrakFinTheme.getSurface(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade600,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            
            // Expense Summary
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: TrakFinTheme.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      _getCategoryIcon(capture.category),
                      color: TrakFinTheme.primary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          capture.rawText ?? 'Voice Capture',
                          style: TextStyle(
                            color: TrakFinTheme.getTextPrimary(context),
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          capture.category ?? 'General',
                          style: TextStyle(
                            color: TrakFinTheme.getTextSecondary(context),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (capture.amount != null)
                    Text(
                      '$currencySymbol${capture.amount!.toStringAsFixed(0)}',
                      style: TextStyle(
                        color: TrakFinTheme.primary,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ),
            
            const Divider(height: 1, color: Colors.grey),
            
            // Action Buttons
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  // Edit Button
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        Navigator.pop(context);
                        _showEditDialog(capture);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: TrakFinTheme.primary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: TrakFinTheme.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.edit_outlined,
                              color: TrakFinTheme.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Edit Expense',
                              style: TextStyle(
                                color: TrakFinTheme.primary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  
                  const SizedBox(width: 12),
                  
                  // Delete Button
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        Navigator.pop(context);
                        _confirmDelete(capture);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.red.withValues(alpha: 0.3),
                          ),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.delete_outline,
                              color: Colors.redAccent,
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Delete',
                              style: TextStyle(
                                color: Colors.redAccent,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _showEditDialog(CaptureEvent capture) {
    final titleController = TextEditingController(text: capture.rawText);
    final amountController = TextEditingController(
      text: capture.amount?.toStringAsFixed(0) ?? '',
    );
    final categoryController = TextEditingController(text: capture.category ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: TrakFinTheme.getSurface(context),
        title: Text(
          'Edit Expense',
          style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                decoration: InputDecoration(
                  labelText: 'Description',
                  labelStyle: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.grey.shade600),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: TrakFinTheme.primary),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                decoration: InputDecoration(
                  labelText: 'Amount',
                  labelStyle: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.grey.shade600),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: TrakFinTheme.primary),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: categoryController,
                style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                decoration: InputDecoration(
                  labelText: 'Category',
                  labelStyle: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.grey.shade600),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: TrakFinTheme.primary),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
            ),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(context);
              await _repository.updateCapture(
                capture.id,
                title: titleController.text,
                amount: double.tryParse(amountController.text),
                category: categoryController.text,
              );
              _loadCaptures();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Expense updated!')),
                );
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: TrakFinTheme.primary,
              foregroundColor: Colors.black,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(CaptureEvent capture) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: TrakFinTheme.getSurface(context),
        title: Text(
          'Delete Expense?',
          style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
        ),
        content: Text(
          'Are you sure you want to delete "${capture.rawText}"?',
          style: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
            ),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(context);
              
              // Delete from local database and reverse balance change
              await _repository.deleteCapture(
                capture.id,
                amount: capture.amount,
                paymentSource: capture.paymentSource,
                transactionType: capture.transactionType,
              );
              
              // Also delete from MongoDB (if synced)
              if (capture.syncState == SyncState.synced && capture.rawText != null) {
                await _apiService.deleteExpense(capture.rawText!);
              }
              
              _loadCaptures();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(capture.isIncome ? 'Income deleted' : 'Expense deleted'),
                    backgroundColor: Colors.redAccent,
                  ),
                );
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: Colors.redAccent,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
