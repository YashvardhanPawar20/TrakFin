import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/preferences_service.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  final PreferencesService _prefs = PreferencesService();

  @override
  Widget build(BuildContext context) {
    final currencySymbol = PreferencesService.getSymbol(_prefs.currency);
    final accounts = _prefs.accounts;
    final totalBalance = accounts.fold<double>(
      0, (sum, acc) => sum + (acc['balance'] as num).toDouble()
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Sources/Accounts Card
          _buildSourcesCard(accounts, currencySymbol, totalBalance),
          
          const SizedBox(height: 24),
          
          // Budget Section Header
          _buildSectionHeader('Budget Settings'),
          
          const SizedBox(height: 12),
          
          // Monthly Budget Card
          _buildBudgetCard(
            icon: Icons.calendar_month,
            title: 'Monthly Budget',
            subtitle: 'Set your spending limit for the month',
            currentAmount: _prefs.monthlyBudget,
            currencySymbol: currencySymbol,
            onEdit: () => _showBudgetEditor(
              title: 'Monthly Budget',
              currentAmount: _prefs.monthlyBudget,
              onSave: (amount) => _prefs.setMonthlyBudget(amount),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Weekly Budget Card
          _buildBudgetCard(
            icon: Icons.view_week,
            title: 'Weekly Budget',
            subtitle: 'Set your spending limit for the week',
            currentAmount: _prefs.weeklyBudget,
            currencySymbol: currencySymbol,
            onEdit: () => _showBudgetEditor(
              title: 'Weekly Budget',
              currentAmount: _prefs.weeklyBudget,
              onSave: (amount) => _prefs.setWeeklyBudget(amount),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          color: TrakFinTheme.primary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildSourcesCard(List<Map<String, dynamic>> accounts, String currencySymbol, double totalBalance) {
    return Container(
      decoration: BoxDecoration(
        color: TrakFinTheme.getSurface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade800),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: TrakFinTheme.primary.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: TrakFinTheme.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.account_balance_wallet, color: Colors.black, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Balance',
                        style: TextStyle(
                          color: TrakFinTheme.getTextSecondary(context),
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        '$currencySymbol${_formatAmount(totalBalance)}',
                        style: TextStyle(
                          color: TrakFinTheme.getTextPrimary(context),
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () {
                    // Navigate to settings to add accounts
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Go to Settings → Manage Accounts to add sources')),
                    );
                  },
                  icon: Icon(Icons.add_circle_outline, color: TrakFinTheme.primary),
                  tooltip: 'Add Account',
                ),
              ],
            ),
          ),
          
          // Divider
          Divider(height: 1, color: Colors.grey.shade800),
          
          // Accounts List
          if (accounts.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 48,
                    color: Colors.grey.shade600,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No accounts added',
                    style: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Add accounts in Settings → Manage Accounts',
                    style: TextStyle(
                      color: TrakFinTheme.getTextSecondary(context),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            )
          else
            ...accounts.asMap().entries.map((entry) {
              final index = entry.key;
              final account = entry.value;
              final isLast = index == accounts.length - 1;
              
              return _buildAccountRow(account, currencySymbol, isLast);
            }),
        ],
      ),
    );
  }

  Widget _buildAccountRow(Map<String, dynamic> account, String currencySymbol, bool isLast) {
    final iconData = _getAccountIcon(account['type']);
    final balance = (account['balance'] as num).toDouble();
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        border: !isLast 
            ? Border(bottom: BorderSide(color: Colors.grey.shade800.withValues(alpha: 0.5)))
            : null,
      ),
      child: Row(
        children: [
          // Account Icon
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: TrakFinTheme.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(iconData, color: TrakFinTheme.primary, size: 18),
          ),
          const SizedBox(width: 12),
          
          // Account Name & Type
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account['name'],
                  style: TextStyle(
                    color: TrakFinTheme.getTextPrimary(context),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  account['type'].toString().toUpperCase(),
                  style: TextStyle(
                    color: TrakFinTheme.getTextSecondary(context),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          
          // Balance
          Text(
            '$currencySymbol${_formatAmount(balance)}',
            style: TextStyle(
              color: balance >= 0 ? TrakFinTheme.primary : Colors.redAccent,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required double currentAmount,
    required String currencySymbol,
    required VoidCallback onEdit,
  }) {
    final isSet = currentAmount > 0;
    
    return GestureDetector(
      onTap: onEdit,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: TrakFinTheme.getSurface(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSet ? TrakFinTheme.primary.withValues(alpha: 0.5) : Colors.grey.shade800,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: isSet 
                    ? TrakFinTheme.primary.withValues(alpha: 0.2)
                    : Colors.grey.shade800,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                icon,
                color: isSet ? TrakFinTheme.primary : Colors.grey.shade500,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: TrakFinTheme.getTextPrimary(context),
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isSet 
                        ? 'Limit: $currencySymbol${_formatAmount(currentAmount)}'
                        : subtitle,
                    style: TextStyle(
                      color: isSet ? TrakFinTheme.primary : TrakFinTheme.getTextSecondary(context),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isSet 
                    ? TrakFinTheme.primary.withValues(alpha: 0.15)
                    : Colors.grey.shade800,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                isSet ? 'Edit' : 'Set',
                style: TextStyle(
                  color: isSet ? TrakFinTheme.primary : Colors.grey.shade400,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showBudgetEditor({
    required String title,
    required double currentAmount,
    required Future<void> Function(double) onSave,
  }) {
    final controller = TextEditingController(
      text: currentAmount > 0 ? currentAmount.toInt().toString() : '',
    );
    final currencySymbol = PreferencesService.getSymbol(_prefs.currency);

    showModalBottomSheet(
      context: context,
      backgroundColor: TrakFinTheme.getSurface(context),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade600,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: TextStyle(
                color: TrakFinTheme.getTextPrimary(context),
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Set your spending limit',
              style: TextStyle(
                color: TrakFinTheme.getTextSecondary(context),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              style: TextStyle(
                color: TrakFinTheme.getTextPrimary(context),
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
              decoration: InputDecoration(
                prefixText: '$currencySymbol ',
                prefixStyle: TextStyle(
                  color: TrakFinTheme.primary,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
                hintText: '0',
                hintStyle: TextStyle(color: Colors.grey.shade600),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.grey.shade600),
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: TrakFinTheme.primary, width: 2),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Quick Amount Buttons
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [1000, 5000, 10000, 20000, 50000].map((amount) {
                return GestureDetector(
                  onTap: () {
                    controller.text = amount.toString();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: TrakFinTheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: TrakFinTheme.primary.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      '$currencySymbol${_formatAmount(amount.toDouble())}',
                      style: TextStyle(
                        color: TrakFinTheme.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                if (currentAmount > 0)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        await onSave(0);
                        Navigator.pop(context);
                        setState(() {});
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        side: const BorderSide(color: Colors.redAccent),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('Remove'),
                    ),
                  ),
                if (currentAmount > 0) const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () async {
                      final amount = double.tryParse(controller.text) ?? 0;
                      await onSave(amount);
                      Navigator.pop(context);
                      setState(() {});
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: TrakFinTheme.primary,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Save Budget'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  IconData _getAccountIcon(String type) {
    switch (type.toLowerCase()) {
      case 'bank':
        return Icons.account_balance;
      case 'wallet':
        return Icons.account_balance_wallet;
      case 'cash':
        return Icons.money;
      case 'credit':
        return Icons.credit_card;
      default:
        return Icons.account_balance_wallet;
    }
  }

  String _formatAmount(double amount) {
    if (amount >= 100000) {
      return '${(amount / 100000).toStringAsFixed(1)}L';
    } else if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(amount % 1000 == 0 ? 0 : 1)}K';
    }
    return amount.toStringAsFixed(0);
  }
}
