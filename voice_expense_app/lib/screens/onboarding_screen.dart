import 'package:flutter/material.dart';
import '../services/preferences_service.dart';
import '../theme/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onComplete;
  
  const OnboardingScreen({super.key, required this.onComplete});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  
  // Currency Selection
  String? _selectedCurrency;
  
  // Payment Sources
  final List<Map<String, dynamic>> _paymentSources = [];
  final TextEditingController _sourceNameController = TextEditingController();
  final TextEditingController _sourceBalanceController = TextEditingController();
  String _selectedSourceType = 'bank';

  @override
  void dispose() {
    _pageController.dispose();
    _sourceNameController.dispose();
    _sourceBalanceController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _completeOnboarding();
    }
  }

  void _completeOnboarding() async {
    final prefs = PreferencesService();
    
    // Save currency
    if (_selectedCurrency != null) {
      await prefs.setCurrency(_selectedCurrency!);
    }
    
    // Save payment sources
    if (_paymentSources.isNotEmpty) {
      for (final source in _paymentSources) {
        await prefs.addAccount(
          source['name'],
          source['type'],
          source['balance'],
        );
      }
      // Set first source as primary
      await prefs.setPrimaryPaymentSource(_paymentSources.first['name']);
    }
    
    await prefs.setOnboardingComplete(true);
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Progress Indicator
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Row(
                children: List.generate(2, (index) {
                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: index < 1 ? 8 : 0),
                      decoration: BoxDecoration(
                        color: index <= _currentPage
                            ? TrakFinTheme.primary
                            : TrakFinTheme.primary.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
            ),
            
            // Pages
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (page) {
                  setState(() => _currentPage = page);
                },
                children: [
                  _buildCurrencyPage(),
                  _buildPaymentSourcesPage(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Page 1: Currency Selection
  Widget _buildCurrencyPage() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Center(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: TrakFinTheme.primaryGradient,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: TrakFinTheme.primary.withOpacity(0.4),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.currency_exchange,
                    size: 40,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Select Your Currency',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: TrakFinTheme.getTextPrimary(context),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'This will be used for all your expenses',
                  style: TextStyle(
                    color: TrakFinTheme.getTextSecondary(context),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Currency List
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: TrakFinTheme.getSurface(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TrakFinTheme.primary.withOpacity(0.2)),
              ),
              child: ListView.separated(
                padding: EdgeInsets.zero,
                itemCount: PreferencesService.currencies.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  color: Colors.grey.withOpacity(0.1),
                ),
                itemBuilder: (context, index) {
                  final currency = PreferencesService.currencies[index];
                  final isSelected = _selectedCurrency == currency['code'];
                  
                  return ListTile(
                    dense: true,
                    onTap: () {
                      setState(() {
                        _selectedCurrency = currency['code']!;
                      });
                    },
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: isSelected 
                            ? TrakFinTheme.primaryGradient 
                            : null,
                        color: isSelected ? null : Colors.grey.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          currency['symbol']!,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? Colors.white : Colors.grey,
                          ),
                        ),
                      ),
                    ),
                    title: Text(
                      currency['code']!,
                      style: TextStyle(
                        color: TrakFinTheme.getTextPrimary(context),
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: Text(
                      currency['name']!,
                      style: TextStyle(
                        color: TrakFinTheme.getTextSecondary(context),
                        fontSize: 12,
                      ),
                    ),
                    trailing: isSelected
                        ? Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: TrakFinTheme.primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.check, 
                              color: Colors.white, 
                              size: 16,
                            ),
                          )
                        : null,
                  );
                },
              ),
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Next Button (disabled until currency selected)
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _selectedCurrency != null ? _nextPage : null,
              style: FilledButton.styleFrom(
                backgroundColor: TrakFinTheme.primary,
                foregroundColor: Colors.black,
                disabledBackgroundColor: Colors.grey.shade700,
                disabledForegroundColor: Colors.grey.shade400,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Next',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Page 2: Payment Sources
  Widget _buildPaymentSourcesPage() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Center(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.green.shade400, Colors.teal.shade600],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.green.withOpacity(0.4),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet,
                    size: 40,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Add Payment Sources',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: TrakFinTheme.getTextPrimary(context),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Track balances across your accounts',
                  style: TextStyle(
                    color: TrakFinTheme.getTextSecondary(context),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Payment Sources List
          Expanded(
            child: _paymentSources.isEmpty
                ? _buildEmptySourcesState()
                : _buildSourcesList(),
          ),
          
          const SizedBox(height: 12),
          
          // Add Source Button
          OutlinedButton.icon(
            onPressed: _showAddSourceDialog,
            icon: const Icon(Icons.add_circle_outline),
            label: const Text('Add Payment Source'),
            style: OutlinedButton.styleFrom(
              foregroundColor: TrakFinTheme.primary,
              side: BorderSide(color: TrakFinTheme.primary),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Buttons Row
          Row(
            children: [
              // Skip Button
              Expanded(
                child: TextButton(
                  onPressed: _completeOnboarding,
                  child: Text(
                    'Skip for now',
                    style: TextStyle(
                      color: TrakFinTheme.getTextSecondary(context),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Continue Button
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _completeOnboarding,
                  style: FilledButton.styleFrom(
                    backgroundColor: TrakFinTheme.primary,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Get Started',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptySourcesState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.wallet_outlined,
            size: 80,
            color: Colors.grey.withOpacity(0.3),
          ),
          const SizedBox(height: 16),
          Text(
            'No payment sources added yet',
            style: TextStyle(
              color: TrakFinTheme.getTextSecondary(context),
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add your bank accounts, wallets,\nor cash to track balances',
            style: TextStyle(
              color: TrakFinTheme.getTextSecondary(context).withOpacity(0.7),
              fontSize: 13,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSourcesList() {
    final currencySymbol = _selectedCurrency != null
        ? PreferencesService.getSymbol(_selectedCurrency!)
        : '₹';
    
    return ListView.builder(
      itemCount: _paymentSources.length,
      itemBuilder: (context, index) {
        final source = _paymentSources[index];
        final typeIcon = _getTypeIcon(source['type']);
        final typeColor = _getTypeColor(source['type']);
        
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: TrakFinTheme.getSurface(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: typeColor.withOpacity(0.3)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: typeColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(typeIcon, color: typeColor, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      source['name'],
                      style: TextStyle(
                        color: TrakFinTheme.getTextPrimary(context),
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      source['type'].toString().toUpperCase(),
                      style: TextStyle(
                        color: typeColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '$currencySymbol${source['balance'].toStringAsFixed(0)}',
                style: TextStyle(
                  color: TrakFinTheme.primary,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () {
                  setState(() {
                    _paymentSources.removeAt(index);
                  });
                },
                icon: Icon(
                  Icons.close,
                  color: Colors.red.shade400,
                  size: 20,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  IconData _getTypeIcon(String type) {
    switch (type) {
      case 'bank':
        return Icons.account_balance;
      case 'wallet':
        return Icons.account_balance_wallet;
      case 'cash':
        return Icons.payments;
      case 'credit':
        return Icons.credit_card;
      default:
        return Icons.wallet;
    }
  }

  Color _getTypeColor(String type) {
    switch (type) {
      case 'bank':
        return Colors.blue;
      case 'wallet':
        return Colors.purple;
      case 'cash':
        return Colors.green;
      case 'credit':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  void _showAddSourceDialog() {
    _sourceNameController.clear();
    _sourceBalanceController.clear();
    _selectedSourceType = 'bank';
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: TrakFinTheme.getSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle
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
              const SizedBox(height: 24),
              
              // Title
              Text(
                'Add Payment Source',
                style: TextStyle(
                  color: TrakFinTheme.getTextPrimary(context),
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
              
              // Type Selection
              Text(
                'Type',
                style: TextStyle(
                  color: TrakFinTheme.getTextSecondary(context),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildTypeChip('bank', 'Bank', Icons.account_balance, setModalState),
                  const SizedBox(width: 8),
                  _buildTypeChip('wallet', 'Wallet', Icons.account_balance_wallet, setModalState),
                  const SizedBox(width: 8),
                  _buildTypeChip('cash', 'Cash', Icons.payments, setModalState),
                ],
              ),
              const SizedBox(height: 20),
              
              // Name Field
              TextField(
                controller: _sourceNameController,
                style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                decoration: InputDecoration(
                  labelText: 'Account Name',
                  hintText: 'e.g., HDFC Savings, Paytm',
                  labelStyle: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
                  hintStyle: TextStyle(color: TrakFinTheme.getTextSecondary(context).withOpacity(0.5)),
                  filled: true,
                  fillColor: TrakFinTheme.getBackground(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: TrakFinTheme.primary),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              
              // Balance Field
              TextField(
                controller: _sourceBalanceController,
                keyboardType: TextInputType.number,
                style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                decoration: InputDecoration(
                  labelText: 'Current Balance',
                  hintText: 'Enter amount',
                  labelStyle: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
                  hintStyle: TextStyle(color: TrakFinTheme.getTextSecondary(context).withOpacity(0.5)),
                  prefixText: _selectedCurrency != null 
                      ? '${PreferencesService.getSymbol(_selectedCurrency!)} '
                      : '₹ ',
                  prefixStyle: TextStyle(color: TrakFinTheme.primary, fontWeight: FontWeight.bold),
                  filled: true,
                  fillColor: TrakFinTheme.getBackground(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: TrakFinTheme.primary),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              
              // Add Button
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    if (_sourceNameController.text.isNotEmpty &&
                        _sourceBalanceController.text.isNotEmpty) {
                      setState(() {
                        _paymentSources.add({
                          'name': _sourceNameController.text,
                          'type': _selectedSourceType,
                          'balance': double.tryParse(_sourceBalanceController.text) ?? 0,
                        });
                      });
                      Navigator.pop(context);
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: TrakFinTheme.primary,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Add Account',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypeChip(String type, String label, IconData icon, StateSetter setModalState) {
    final isSelected = _selectedSourceType == type;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setModalState(() {
            _selectedSourceType = type;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? TrakFinTheme.primary : TrakFinTheme.getBackground(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? TrakFinTheme.primary : Colors.grey.shade600,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: isSelected ? Colors.black : TrakFinTheme.getTextSecondary(context),
                size: 24,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.black : TrakFinTheme.getTextSecondary(context),
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
