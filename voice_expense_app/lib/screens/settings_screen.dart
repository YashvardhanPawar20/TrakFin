import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../services/preferences_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final PreferencesService _prefs = PreferencesService();

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final userName = user?.displayName ?? user?.email ?? 'Guest User';
    
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                // Language Section
                _buildSectionHeader('Language'),
                _buildSettingsTile(
                  icon: Icons.language,
                  title: 'Primary Language',
                  subtitle: 'App & AI language: ${PreferencesService.getLanguageName(_prefs.primaryLanguage)}',
                  onTap: () => _showLanguageSelector(isPrimary: true),
                ),
                _buildSettingsTile(
                  icon: Icons.translate,
                  title: 'Secondary Language',
                  subtitle: _prefs.secondaryLanguage.isEmpty 
                      ? 'Tap to enable mixed language (e.g., Hinglish)'
                      : 'Mixed with: ${PreferencesService.getLanguageName(_prefs.secondaryLanguage)}',
                  onTap: () => _showLanguageSelector(isPrimary: false),
                ),
                
                const Divider(height: 32),
                
                // Currency Section
                _buildSectionHeader('Currency'),
                _buildSettingsTile(
                  icon: Icons.currency_exchange,
                  title: 'Currency',
                  subtitle: '${_prefs.currency} (${PreferencesService.getSymbol(_prefs.currency)})',
                  onTap: _showCurrencySelector,
                ),
                
                const Divider(height: 32),
                
                // Accounts Section
                _buildSectionHeader('Accounts & Wallets'),
                _buildSettingsTile(
                  icon: Icons.account_balance_wallet,
                  title: 'Manage Accounts',
                  subtitle: '${_prefs.accounts.length} accounts added',
                  trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                  onTap: _showAccountsManager,
                ),
                _buildSettingsTile(
                  icon: Icons.star,
                  title: 'Primary Payment Source',
                  subtitle: 'Default: ${_prefs.primaryPaymentSource}',
                  onTap: _showPrimarySourceSelector,
                ),
              ],
            ),
          ),
          
          // Footer - User Info & Sign Out
          _buildFooter(userName),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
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

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: TrakFinTheme.primary.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: TrakFinTheme.primary, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: TrakFinTheme.getTextPrimary(context),
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: TrakFinTheme.getTextSecondary(context),
          fontSize: 12,
        ),
      ),
      trailing: trailing ?? const Icon(Icons.chevron_right, color: Colors.grey),
      onTap: onTap,
    );
  }

  Widget _buildFooter(String userName) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: TrakFinTheme.getSurface(context),
        border: Border(
          top: BorderSide(color: Colors.grey.shade800),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // User Avatar
            CircleAvatar(
              radius: 22,
              backgroundColor: TrakFinTheme.primary.withValues(alpha: 0.2),
              child: Text(
                userName.isNotEmpty ? userName[0].toUpperCase() : 'G',
                style: TextStyle(
                  color: TrakFinTheme.primary,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
            const SizedBox(width: 12),
            // User Name
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    userName,
                    style: TextStyle(
                      color: TrakFinTheme.getTextPrimary(context),
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Tap to sign out',
                    style: TextStyle(
                      color: TrakFinTheme.getTextSecondary(context),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            // Sign Out Button
            IconButton(
              onPressed: _confirmSignOut,
              icon: const Icon(
                Icons.logout,
                color: Colors.redAccent,
              ),
              tooltip: 'Sign Out',
            ),
          ],
        ),
      ),
    );
  }

  void _showLanguageSelector({required bool isPrimary}) {
    final currentValue = isPrimary ? _prefs.primaryLanguage : _prefs.secondaryLanguage;
    
    showModalBottomSheet(
      context: context,
      backgroundColor: TrakFinTheme.getSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade600,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              isPrimary ? 'Select Primary Language' : 'Select Secondary Language',
              style: TextStyle(
                color: TrakFinTheme.getTextPrimary(context),
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (!isPrimary)
            ListTile(
              leading: Icon(Icons.cancel, color: Colors.grey.shade600),
              title: Text('None', style: TextStyle(color: TrakFinTheme.getTextPrimary(context))),
              subtitle: Text('Disable mixed language', style: TextStyle(color: TrakFinTheme.getTextSecondary(context), fontSize: 12)),
              trailing: currentValue.isEmpty ? Icon(Icons.check_circle, color: TrakFinTheme.primary) : null,
              onTap: () {
                _prefs.setSecondaryLanguage('');
                Navigator.pop(context);
                setState(() {});
              },
            ),
          Expanded(
            child: ListView.builder(
              itemCount: PreferencesService.languages.length,
              itemBuilder: (context, index) {
                final lang = PreferencesService.languages[index];
                final isSelected = lang['code'] == currentValue;
                
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: TrakFinTheme.primary.withValues(alpha: 0.15),
                    child: Text(
                      lang['code']!.toUpperCase(),
                      style: TextStyle(
                        color: TrakFinTheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    lang['name']!,
                    style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                  ),
                  subtitle: Text(
                    lang['native']!,
                    style: TextStyle(color: TrakFinTheme.getTextSecondary(context), fontSize: 12),
                  ),
                  trailing: isSelected ? Icon(Icons.check_circle, color: TrakFinTheme.primary) : null,
                  onTap: () {
                    if (isPrimary) {
                      _prefs.setPrimaryLanguage(lang['code']!);
                    } else {
                      _prefs.setSecondaryLanguage(lang['code']!);
                    }
                    Navigator.pop(context);
                    setState(() {});
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showCurrencySelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: TrakFinTheme.getSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade600,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              'Select Currency',
              style: TextStyle(
                color: TrakFinTheme.getTextPrimary(context),
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: PreferencesService.currencies.length,
              itemBuilder: (context, index) {
                final curr = PreferencesService.currencies[index];
                final isSelected = curr['code'] == _prefs.currency;
                
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: TrakFinTheme.primary.withValues(alpha: 0.15),
                    child: Text(
                      curr['symbol']!,
                      style: TextStyle(
                        color: TrakFinTheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    curr['name']!,
                    style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                  ),
                  subtitle: Text(
                    curr['code']!,
                    style: TextStyle(color: TrakFinTheme.getTextSecondary(context), fontSize: 12),
                  ),
                  trailing: isSelected ? Icon(Icons.check_circle, color: TrakFinTheme.primary) : null,
                  onTap: () {
                    _prefs.setCurrency(curr['code']!);
                    Navigator.pop(context);
                    setState(() {});
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showAccountsManager() {
    showModalBottomSheet(
      context: context,
      backgroundColor: TrakFinTheme.getSurface(context),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) => Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade600,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Text(
                      'Manage Accounts',
                      style: TextStyle(
                        color: TrakFinTheme.getTextPrimary(context),
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => _showAddAccountDialog(setModalState),
                      icon: Icon(Icons.add_circle, color: TrakFinTheme.primary),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _prefs.accounts.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 60,
                              color: Colors.grey.shade600,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No accounts added',
                              style: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
                            ),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: () => _showAddAccountDialog(setModalState),
                              icon: const Icon(Icons.add),
                              label: const Text('Add Account'),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: _prefs.accounts.length,
                        itemBuilder: (context, index) {
                          final account = _prefs.accounts[index];
                          return _buildAccountTile(account, setModalState);
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccountTile(Map<String, dynamic> account, StateSetter setModalState) {
    final currencySymbol = PreferencesService.getSymbol(_prefs.currency);
    final iconData = _getAccountIcon(account['type']);
    
    return ListTile(
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: TrakFinTheme.primary.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(iconData, color: TrakFinTheme.primary),
      ),
      title: Text(
        account['name'],
        style: TextStyle(
          color: TrakFinTheme.getTextPrimary(context),
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        account['type'].toString().toUpperCase(),
        style: TextStyle(
          color: TrakFinTheme.getTextSecondary(context),
          fontSize: 12,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$currencySymbol${(account['balance'] as num).toStringAsFixed(0)}',
            style: TextStyle(
              color: TrakFinTheme.primary,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: () {
              _prefs.removeAccount(account['id']);
              setModalState(() {});
              setState(() {});
            },
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
          ),
        ],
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

  void _showAddAccountDialog(StateSetter setModalState) {
    final nameController = TextEditingController();
    final balanceController = TextEditingController();
    String selectedType = 'bank';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: TrakFinTheme.getSurface(context),
          title: Text(
            'Add Account',
            style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                  decoration: InputDecoration(
                    labelText: 'Account Name',
                    hintText: 'e.g., HDFC Savings',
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
                DropdownButtonFormField<String>(
                  value: selectedType,
                  dropdownColor: TrakFinTheme.getSurface(context),
                  decoration: InputDecoration(
                    labelText: 'Account Type',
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
                  items: ['bank', 'wallet', 'cash', 'credit'].map((type) {
                    return DropdownMenuItem(
                      value: type,
                      child: Text(
                        type.toUpperCase(),
                        style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) => setDialogState(() => selectedType = val!),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: balanceController,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
                  decoration: InputDecoration(
                    labelText: 'Current Balance',
                    prefixText: '${PreferencesService.getSymbol(_prefs.currency)} ',
                    prefixStyle: TextStyle(color: TrakFinTheme.primary),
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
              child: Text('Cancel', style: TextStyle(color: TrakFinTheme.getTextSecondary(context))),
            ),
            FilledButton(
              onPressed: () {
                if (nameController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please enter account name')),
                  );
                  return;
                }
                
                _prefs.addAccount(
                  nameController.text,
                  selectedType,
                  double.tryParse(balanceController.text) ?? 0,
                );
                
                Navigator.pop(context);
                setModalState(() {});
                setState(() {});
              },
              style: FilledButton.styleFrom(
                backgroundColor: TrakFinTheme.primary,
                foregroundColor: Colors.black,
              ),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmSignOut() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: TrakFinTheme.getSurface(context),
        title: Row(
          children: [
            const Icon(Icons.logout, color: Colors.redAccent),
            const SizedBox(width: 10),
            Text(
              'Sign Out',
              style: TextStyle(color: TrakFinTheme.getTextPrimary(context)),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to sign out? You will need to sign in again to access your account.',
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
              await FirebaseAuth.instance.signOut();
              await GoogleSignIn().signOut();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Signed Out Successfully'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: Colors.redAccent,
            ),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  void _showPrimarySourceSelector() {
    final accounts = _prefs.accounts;
    final sources = ['Cash', ...accounts.map((a) => a['name'] as String)];
    final currentSource = _prefs.primaryPaymentSource;

    showModalBottomSheet(
      context: context,
      backgroundColor: TrakFinTheme.getSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade600,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  'Select Primary Payment Source',
                  style: TextStyle(
                    color: TrakFinTheme.getTextPrimary(context),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'This will be the default source when adding expenses',
                  style: TextStyle(
                    color: TrakFinTheme.getTextSecondary(context),
                    fontSize: 13,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (sources.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Icon(Icons.account_balance_wallet_outlined, size: 48, color: Colors.grey.shade600),
                  const SizedBox(height: 12),
                  Text(
                    'Add accounts first',
                    style: TextStyle(color: TrakFinTheme.getTextSecondary(context)),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: sources.length,
                itemBuilder: (context, index) {
                  final source = sources[index];
                  final isSelected = source == currentSource;
                  
                  return ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isSelected 
                            ? TrakFinTheme.primary.withValues(alpha: 0.2)
                            : TrakFinTheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        source == 'Cash' ? Icons.money : Icons.account_balance,
                        color: TrakFinTheme.primary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      source,
                      style: TextStyle(
                        color: TrakFinTheme.getTextPrimary(context),
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    trailing: isSelected
                        ? Icon(Icons.check_circle, color: TrakFinTheme.primary)
                        : null,
                    onTap: () {
                      _prefs.setPrimaryPaymentSource(source);
                      Navigator.pop(context);
                      setState(() {});
                    },
                  );
                },
              ),
            ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
