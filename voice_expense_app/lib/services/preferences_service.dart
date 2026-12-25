import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

enum AppThemeMode { system, dark, light }

class PreferencesService extends ChangeNotifier {
  static const String _currencyKey = 'user_currency';
  static const String _onboardingCompleteKey = 'onboarding_complete';
  static const String _themeModeKey = 'theme_mode';
  static const String _primaryLanguageKey = 'primary_language';
  static const String _secondaryLanguageKey = 'secondary_language';
  static const String _accountsKey = 'user_accounts';
  static const String _notificationsEnabledKey = 'notifications_enabled';
  static const String _billThresholdKey = 'bill_threshold_amount';
  static const String _billReminderDelayKey = 'bill_reminder_delay_minutes';
  static const String _monthlyBudgetKey = 'monthly_budget';
  static const String _weeklyBudgetKey = 'weekly_budget';
  static const String _primaryPaymentSourceKey = 'primary_payment_source';
  static const String _welcomeTutorialShownKey = 'welcome_tutorial_shown';
  
  static final PreferencesService _instance = PreferencesService._internal();
  factory PreferencesService() => _instance;
  PreferencesService._internal();

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // Currency
  String get currency => _prefs?.getString(_currencyKey) ?? 'INR';
  
  Future<void> setCurrency(String currency) async {
    await _prefs?.setString(_currencyKey, currency);
    notifyListeners();
  }

  // Primary Language (App + AI Language)
  String get primaryLanguage => _prefs?.getString(_primaryLanguageKey) ?? 'en';
  
  Future<void> setPrimaryLanguage(String language) async {
    await _prefs?.setString(_primaryLanguageKey, language);
    notifyListeners();
  }

  // Secondary Language (Mixed language support)
  String get secondaryLanguage => _prefs?.getString(_secondaryLanguageKey) ?? '';
  
  Future<void> setSecondaryLanguage(String language) async {
    await _prefs?.setString(_secondaryLanguageKey, language);
    notifyListeners();
  }

  // Onboarding
  bool get isOnboardingComplete => _prefs?.getBool(_onboardingCompleteKey) ?? false;
  
  Future<void> setOnboardingComplete(bool complete) async {
    await _prefs?.setBool(_onboardingCompleteKey, complete);
    notifyListeners();
  }

  // Welcome Tutorial
  bool get isWelcomeTutorialShown => _prefs?.getBool(_welcomeTutorialShownKey) ?? false;
  
  Future<void> setWelcomeTutorialShown(bool shown) async {
    await _prefs?.setBool(_welcomeTutorialShownKey, shown);
  }

  // Theme Mode
  AppThemeMode get themeMode {
    final value = _prefs?.getString(_themeModeKey) ?? 'system';
    switch (value) {
      case 'dark':
        return AppThemeMode.dark;
      case 'light':
        return AppThemeMode.light;
      default:
        return AppThemeMode.system;
    }
  }
  
  Future<void> setThemeMode(AppThemeMode mode) async {
    String value;
    switch (mode) {
      case AppThemeMode.dark:
        value = 'dark';
        break;
      case AppThemeMode.light:
        value = 'light';
        break;
      default:
        value = 'system';
    }
    await _prefs?.setString(_themeModeKey, value);
    notifyListeners();
  }
  
  ThemeMode get flutterThemeMode {
    switch (themeMode) {
      case AppThemeMode.dark:
        return ThemeMode.dark;
      case AppThemeMode.light:
        return ThemeMode.light;
      default:
        return ThemeMode.system;
    }
  }

  // Accounts/Wallets
  List<Map<String, dynamic>> get accounts {
    final String? data = _prefs?.getString(_accountsKey);
    if (data == null || data.isEmpty) {
      return [];
    }
    try {
      final List<dynamic> decoded = json.decode(data);
      return decoded.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> saveAccounts(List<Map<String, dynamic>> accounts) async {
    await _prefs?.setString(_accountsKey, json.encode(accounts));
    notifyListeners();
  }

  Future<void> addAccount(String name, String type, double balance) async {
    final currentAccounts = accounts;
    currentAccounts.add({
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'name': name,
      'type': type, // bank, wallet, cash, credit
      'balance': balance,
    });
    await saveAccounts(currentAccounts);
  }

  Future<void> removeAccount(String id) async {
    final currentAccounts = accounts;
    currentAccounts.removeWhere((acc) => acc['id'] == id);
    await saveAccounts(currentAccounts);
  }

  Future<void> updateAccountBalance(String id, double newBalance) async {
    final currentAccounts = accounts;
    final index = currentAccounts.indexWhere((acc) => acc['id'] == id);
    if (index != -1) {
      currentAccounts[index]['balance'] = newBalance;
      await saveAccounts(currentAccounts);
    }
  }

  /// The account a spoken or typed name refers to: an exact match first, then
  /// a single partial one ("HDFC" for "HDFC Savings"), then any cash account.
  String? resolveAccount(String? name) {
    final wanted = name?.trim().toLowerCase() ?? '';
    if (wanted.isEmpty) return null;
    final names = accounts.map((a) => a['name'] as String).toList();

    for (final n in names) {
      if (n.trim().toLowerCase() == wanted) return n;
    }
    final partial = names.where((n) {
      final candidate = n.trim().toLowerCase();
      return candidate.isNotEmpty &&
          (candidate.contains(wanted) || wanted.contains(candidate));
    }).toList();
    if (partial.length == 1) return partial.single;

    if (wanted == 'cash') {
      for (final a in accounts) {
        if ((a['type'] as String).toLowerCase() == 'cash') {
          return a['name'] as String;
        }
      }
    }
    return null;
  }

  /// Add [delta] (negative to spend) to the account called exactly [name].
  Future<void> adjustBalance(String name, double delta) async {
    final current = accounts;
    final index = current.indexWhere((a) => a['name'] == name);
    if (index == -1 || delta == 0) return;
    current[index]['balance'] =
        (current[index]['balance'] as num).toDouble() + delta;
    await saveAccounts(current);
  }

  // What the server keeps so a new phone can be restored.
  static const String _profileDirtyKey = 'profile_dirty';
  static const List<String> _profileKeys = [
    _currencyKey, _primaryLanguageKey, _secondaryLanguageKey, _accountsKey,
    _monthlyBudgetKey, _weeklyBudgetKey, _primaryPaymentSourceKey,
    _notificationsEnabledKey, _billThresholdKey, _billReminderDelayKey,
    _onboardingCompleteKey,
  ];

  /// Whose settings are on this phone. Until this matches the signed-in user,
  /// uploading would overwrite their saved accounts with a blank setup.
  static const String _restoredForKey = 'restored_for';
  String? get restoredFor => _prefs?.getString(_restoredForKey);

  Future<void> setRestoredFor(String uid) async {
    await _prefs?.setString(_restoredForKey, uid);
  }

  bool get isProfileDirty => _prefs?.getBool(_profileDirtyKey) ?? false;

  Future<void> setProfileDirty(bool dirty) async {
    await _prefs?.setBool(_profileDirtyKey, dirty);
  }

  Map<String, dynamic> exportProfile() => {
        for (final key in _profileKeys)
          if (_prefs?.get(key) != null) key: _prefs!.get(key),
      };

  Future<void> importProfile(Map<String, dynamic> profile) async {
    for (final key in _profileKeys) {
      final value = profile[key];
      if (value is String) await _prefs?.setString(key, value);
      if (value is bool) await _prefs?.setBool(key, value);
      if (value is num) {
        key == _billReminderDelayKey
            ? await _prefs?.setInt(key, value.toInt())
            : await _prefs?.setDouble(key, value.toDouble());
      }
    }
    await setProfileDirty(false);
    super.notifyListeners();
  }

  /// Forget the signed-in person. Theme and tutorial belong to the phone.
  Future<void> clearProfile() async {
    for (final key in _profileKeys) {
      await _prefs?.remove(key);
    }
    await _prefs?.remove(_restoredForKey);
    await setProfileDirty(false);
    super.notifyListeners();
  }

  @override
  void notifyListeners() {
    // Every setter ends here, so this is where a change becomes "to upload".
    _prefs?.setBool(_profileDirtyKey, true);
    super.notifyListeners();
  }

  // Notification Settings
  bool get notificationsEnabled => _prefs?.getBool(_notificationsEnabledKey) ?? false;
  
  Future<void> setNotificationsEnabled(bool enabled) async {
    await _prefs?.setBool(_notificationsEnabledKey, enabled);
    notifyListeners();
  }

  // Bill Threshold Amount (show notification if expense > this amount)
  double get billThresholdAmount => _prefs?.getDouble(_billThresholdKey) ?? 500.0;
  
  Future<void> setBillThresholdAmount(double amount) async {
    await _prefs?.setDouble(_billThresholdKey, amount);
    notifyListeners();
  }

  // Bill Reminder Delay (minutes after expense to show notification)
  int get billReminderDelayMinutes => _prefs?.getInt(_billReminderDelayKey) ?? 5;
  
  Future<void> setBillReminderDelayMinutes(int minutes) async {
    await _prefs?.setInt(_billReminderDelayKey, minutes);
    notifyListeners();
  }

  // Monthly Budget
  double get monthlyBudget => _prefs?.getDouble(_monthlyBudgetKey) ?? 0;
  
  Future<void> setMonthlyBudget(double amount) async {
    await _prefs?.setDouble(_monthlyBudgetKey, amount);
    notifyListeners();
  }

  // Weekly Budget
  double get weeklyBudget => _prefs?.getDouble(_weeklyBudgetKey) ?? 0;
  
  Future<void> setWeeklyBudget(double amount) async {
    await _prefs?.setDouble(_weeklyBudgetKey, amount);
    notifyListeners();
  }

  // Primary Payment Source (default source for expenses)
  String get primaryPaymentSource => _prefs?.getString(_primaryPaymentSourceKey) ?? 'Cash';
  
  Future<void> setPrimaryPaymentSource(String source) async {
    await _prefs?.setString(_primaryPaymentSourceKey, source);
    notifyListeners();
  }

  // Common currencies
  static const List<Map<String, String>> currencies = [
    {'code': 'INR', 'symbol': '₹', 'name': 'Indian Rupee'},
    {'code': 'USD', 'symbol': '\$', 'name': 'US Dollar'},
    {'code': 'EUR', 'symbol': '€', 'name': 'Euro'},
    {'code': 'GBP', 'symbol': '£', 'name': 'British Pound'},
    {'code': 'JPY', 'symbol': '¥', 'name': 'Japanese Yen'},
    {'code': 'CNY', 'symbol': '¥', 'name': 'Chinese Yuan'},
    {'code': 'AUD', 'symbol': 'A\$', 'name': 'Australian Dollar'},
    {'code': 'CAD', 'symbol': 'C\$', 'name': 'Canadian Dollar'},
    {'code': 'CHF', 'symbol': 'Fr', 'name': 'Swiss Franc'},
    {'code': 'SGD', 'symbol': 'S\$', 'name': 'Singapore Dollar'},
    {'code': 'AED', 'symbol': 'د.إ', 'name': 'UAE Dirham'},
  ];

  // Available Languages
  static const List<Map<String, String>> languages = [
    {'code': 'en', 'name': 'English', 'native': 'English'},
    {'code': 'hi', 'name': 'Hindi', 'native': 'हिन्दी'},
    {'code': 'es', 'name': 'Spanish', 'native': 'Español'},
    {'code': 'fr', 'name': 'French', 'native': 'Français'},
    {'code': 'de', 'name': 'German', 'native': 'Deutsch'},
    {'code': 'zh', 'name': 'Chinese', 'native': '中文'},
    {'code': 'ja', 'name': 'Japanese', 'native': '日本語'},
    {'code': 'ar', 'name': 'Arabic', 'native': 'العربية'},
    {'code': 'pt', 'name': 'Portuguese', 'native': 'Português'},
    {'code': 'ru', 'name': 'Russian', 'native': 'Русский'},
    {'code': 'ko', 'name': 'Korean', 'native': '한국어'},
    {'code': 'ta', 'name': 'Tamil', 'native': 'தமிழ்'},
    {'code': 'te', 'name': 'Telugu', 'native': 'తెలుగు'},
    {'code': 'mr', 'name': 'Marathi', 'native': 'मराठी'},
    {'code': 'bn', 'name': 'Bengali', 'native': 'বাংলা'},
  ];
  
  static String getSymbol(String code) {
    return currencies.firstWhere(
      (c) => c['code'] == code,
      orElse: () => {'symbol': code},
    )['symbol']!;
  }

  static String getLanguageName(String code) {
    if (code.isEmpty) return 'None';
    return languages.firstWhere(
      (l) => l['code'] == code,
      orElse: () => {'name': code},
    )['name']!;
  }
}
