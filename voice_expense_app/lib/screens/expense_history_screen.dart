import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import '../services/preferences_service.dart';
import '../services/api_service.dart';
import '../repositories/capture_repository.dart';
import '../models/capture_event.dart';

class ExpenseHistoryScreen extends StatefulWidget {
  const ExpenseHistoryScreen({super.key});

  @override
  State<ExpenseHistoryScreen> createState() => _ExpenseHistoryScreenState();
}

class _ExpenseHistoryScreenState extends State<ExpenseHistoryScreen> {
  final CaptureRepository _repository = CaptureRepository();
  final ApiService _apiService = ApiService();
  final ImagePicker _picker = ImagePicker();
  final PreferencesService _prefs = PreferencesService();
  
  List<CaptureEvent> _expenses = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadExpenses();
  }

  Future<void> _loadExpenses() async {
    setState(() => _isLoading = true);
    final expenses = await _repository.getRecentCaptures();
    expenses.sort((a, b) => b.createdAt.compareTo(a.createdAt)); // Newest first
    setState(() {
      _expenses = expenses;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = PreferencesService.getSymbol(_prefs.currency);
    
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Expense History'),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _expenses.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: _loadExpenses,
                  color: TrakFinTheme.primary,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _expenses.length,
                    itemBuilder: (context, index) {
                      final expense = _expenses[index];
                      return _buildExpenseCard(expense, currencySymbol);
                    },
                  ),
                ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.receipt_long, size: 64, color: Colors.grey.shade600),
          const SizedBox(height: 16),
          Text(
            'No expenses yet',
            style: TextStyle(
              color: TrakFinTheme.getTextSecondary(context),
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseCard(CaptureEvent expense, String currencySymbol) {
    final hasBill = expense.imagePath != null && expense.imagePath!.isNotEmpty;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: TrakFinTheme.getSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasBill ? Colors.green.withValues(alpha: 0.3) : Colors.grey.shade800,
        ),
      ),
      child: Column(
        children: [
          // Main Row
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category Icon
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: TrakFinTheme.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _getCategoryIcon(expense.category),
                    color: TrakFinTheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                
                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        expense.rawText ?? 'Expense',
                        style: TextStyle(
                          color: TrakFinTheme.getTextPrimary(context),
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            expense.category ?? 'General',
                            style: TextStyle(
                              color: TrakFinTheme.getTextSecondary(context),
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            width: 4,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade600,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            DateFormat('MMM d, hh:mm a').format(expense.createdAt),
                            style: TextStyle(
                              color: TrakFinTheme.getTextSecondary(context),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      if (hasBill)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            children: [
                              Icon(Icons.receipt, color: Colors.green, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                'Bill attached',
                                style: TextStyle(
                                  color: Colors.green,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                
                // Amount
                if (expense.amount != null)
                  Text(
                    '$currencySymbol${expense.amount!.toStringAsFixed(0)}',
                    style: TextStyle(
                      color: TrakFinTheme.primary,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ),
          
          // Action Buttons
          Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade900,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
            ),
            child: Row(
              children: [
                // View Bill / Add Bill
                Expanded(
                  child: _buildActionButton(
                    icon: hasBill ? Icons.visibility : Icons.add_photo_alternate,
                    label: hasBill ? 'View Bill' : 'Add Bill',
                    color: Colors.blue,
                    onTap: () => hasBill ? _viewBill(expense) : _addBill(expense),
                  ),
                ),
                Container(width: 1, height: 40, color: Colors.grey.shade800),
                // Edit
                Expanded(
                  child: _buildActionButton(
                    icon: Icons.edit_outlined,
                    label: 'Edit',
                    color: TrakFinTheme.primary,
                    onTap: () => _editExpense(expense),
                  ),
                ),
                Container(width: 1, height: 40, color: Colors.grey.shade800),
                // Delete
                Expanded(
                  child: _buildActionButton(
                    icon: Icons.delete_outline,
                    label: 'Delete',
                    color: Colors.redAccent,
                    onTap: () => _confirmDelete(expense),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _viewBill(CaptureEvent expense) {
    if (expense.imagePath == null) return;
    
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.file(
                File(expense.imagePath!),
                fit: BoxFit.contain,
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _addBill(CaptureEvent expense) {
    showModalBottomSheet(
      context: context,
      backgroundColor: TrakFinTheme.getSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade600,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Add Bill',
                style: TextStyle(
                  color: TrakFinTheme.getTextPrimary(context),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _buildUploadOption(
                      icon: Icons.camera_alt,
                      label: 'Camera',
                      color: TrakFinTheme.primary,
                      onTap: () async {
                        Navigator.pop(context);
                        final XFile? photo = await _picker.pickImage(source: ImageSource.camera);
                        if (photo != null) {
                          await _repository.attachBill(expense.id, photo.path);
                          _loadExpenses();
                          _showSuccess('Bill attached successfully!');
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildUploadOption(
                      icon: Icons.photo_library,
                      label: 'Gallery',
                      color: Colors.purple,
                      onTap: () async {
                        Navigator.pop(context);
                        final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
                        if (image != null) {
                          await _repository.attachBill(expense.id, image.path);
                          _loadExpenses();
                          _showSuccess('Bill attached successfully!');
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUploadOption({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 24),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 40),
            const SizedBox(height: 12),
            Text(
              label,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  void _editExpense(CaptureEvent expense) {
    final titleController = TextEditingController(text: expense.rawText);
    final amountController = TextEditingController(
      text: expense.amount?.toStringAsFixed(0) ?? '',
    );
    final categoryController = TextEditingController(text: expense.category ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: TrakFinTheme.getSurface(context),
        title: Text('Edit Expense', style: TextStyle(color: TrakFinTheme.getTextPrimary(context))),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildTextField(titleController, 'Description'),
              const SizedBox(height: 16),
              _buildTextField(amountController, 'Amount', isNumber: true),
              const SizedBox(height: 16),
              _buildTextField(categoryController, 'Category'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: TrakFinTheme.getTextSecondary(context))),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(context);
              await _repository.updateCapture(
                expense.id,
                title: titleController.text,
                amount: double.tryParse(amountController.text),
                category: categoryController.text,
              );
              _loadExpenses();
              _showSuccess('Expense updated!');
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

  Widget _buildTextField(TextEditingController controller, String label, {bool isNumber = false}) {
    return TextField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
      decoration: InputDecoration(
        labelText: label,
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
    );
  }

  void _confirmDelete(CaptureEvent expense) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: TrakFinTheme.getSurface(context),
        title: Row(
          children: [
            const Icon(Icons.delete, color: Colors.redAccent),
            const SizedBox(width: 10),
            Text('Delete Expense?', style: TextStyle(color: TrakFinTheme.getTextPrimary(context))),
          ],
        ),
        content: Text(
          'Are you sure you want to delete "${expense.rawText}"?',
          style: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: TrakFinTheme.getTextSecondary(context))),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(context);
              await _repository.deleteCapture(
                expense.id,
                amount: expense.amount,
                paymentSource: expense.paymentSource,
              );
              if (expense.syncState == SyncState.synced && expense.rawText != null) {
                await _apiService.deleteExpense(expense.rawText!);
              }
              _loadExpenses();
              _showSuccess('Expense deleted');
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 8),
            Text(message),
          ],
        ),
        backgroundColor: Colors.green.shade700,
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
      default:
        return Icons.receipt_long;
    }
  }
}
