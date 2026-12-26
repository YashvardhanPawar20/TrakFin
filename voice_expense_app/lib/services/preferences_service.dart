import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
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

  /// [balance] is where the account starts. What it holds now is that plus the
  /// entries that count towards it, so it can never drift from them.
  Future<void> addAccount(String name, String type, double balance) async {
    final currentAccounts = accounts;
    currentAccounts.add({
      'id': const Uuid().v4(),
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

  /// The account a spoken or typed name refers to: an exact match first, then
  /// any cash account or physical wallet for "cash", then a single match on whole words ("HDFC"
  /// for "HDFC Savings"). Scripts written without spaces match on any part.
  Map<String, dynamic>? resolveAccount(String? name) {
    List<String> words(String s) => s
        .toLowerCase()
        .split(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true))
        .where((w) => w.isNotEmpty)
        .toList();
    final wanted = words(name ?? '');
    if (wanted.isEmpty) return null;
    final spoken = wanted.join(' ');
    final all = [for (final a in accounts) (a, words(a['name']))];

    for (final (a, w) in all) {
      if (w.join(' ') == spoken) return a;
    }
    if (spoken == 'cash') {
      for (final (a, _) in all) {
        if ((a['type'] as String).toLowerCase() == 'cash') return a;
      }
      // A real wallet is easily added as "Wallet", which means Paytm and such.
      for (final (a, w) in all) {
        if ((a['type'] as String).toLowerCase() == 'wallet' &&
            (w.contains('physical') ||
                w.every(const {'cash', 'wallet', 'my'}.contains))) {
          return a;
        }
      }
      return null;
    }
    final unspaced = RegExp(
      r'[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Thai}\p{Script=Hangul}]',
      unicode: true,
    ).hasMatch(spoken);
    for (final matches in <bool Function(List<String>)>[
      (w) => wanted.every(w.contains) || w.every(wanted.contains),
      // "ICICI" for "ICICIBank"
      if (spoken.length >= 4) (w) => w.join(' ').startsWith(spoken),
      if (unspaced)
        (w) => w.join(' ').contains(spoken) || spoken.contains(w.join(' ')),
    ]) {
      final found = all.where((e) => e.$2.isNotEmpty && matches(e.$2)).toList();
      if (found.length == 1) return found.single.$1;
      if (found.length > 1) return null;
    }
    return null;
  }

  // What the server keeps so a new phone can be restored.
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

  // The settings as the server last had them. Comparing against this is what
  // tells a change made here from one made on another phone.
  static const String _profileBaseKey = 'profile_base';

  Map<String, dynamic>? get profileBase {
    final value = _prefs?.getString(_profileBaseKey);
    return value == null ? null : json.decode(value);
  }

  Future<void> setProfileBase(Map<String, dynamic> profile) async {
    await _prefs?.setString(_profileBaseKey, json.encode(tidyProfile(profile)));
  }

  bool get isProfileDirty {
    final current = exportProfile();
    return current.isNotEmpty &&
        json.encode(current) != _prefs?.getString(_profileBaseKey);
  }

  /// Known settings only, in a fixed order, so two copies can be compared.
  static Map<String, dynamic> tidyProfile(Map<String, dynamic> profile) => {
        for (final key in _profileKeys)
          if (profile[key] != null)
            key: profile[key] is num
                ? (profile[key] as num).toDouble()
                : profile[key],
      };

  Map<String, dynamic> exportProfile() => tidyProfile({
        for (final key in _profileKeys) key: _prefs?.get(key),
      });

  static List<Map<String, dynamic>> accountsIn(Map<String, dynamic> profile) =>
      (json.decode(profile[_accountsKey] ?? '[]') as List)
          .map((a) => Map<String, dynamic>.from(a))
          .toList();

  /// Combine changes made here since [base] with the server's copy. With no
  /// base this phone never had the server's copy: its settings win, but
  /// accounts that exist only here are kept.
  static Map<String, dynamic> mergeProfiles({
    required Map<String, dynamic>? base,
    required Map<String, dynamic> local,
    required Map<String, dynamic> remote,
  }) {
    Object? pick(Object? old, Object? here, Object? there) =>
        here != old ? here : there;
    final merged = {
      for (final key in _profileKeys)
        key: base == null
            ? remote[key] ?? local[key]
            : pick(base[key], local[key], remote[key]),
    };
    Map<String, Map<String, dynamic>> byId(Map<String, dynamic>? profile) => {
          for (final a in accountsIn(profile ?? const {})) a['id'] as String: a,
        };
    final was = byId(base), mine = byId(local), theirs = byId(remote);
    final accounts = <Map<String, dynamic>>[];
    for (final id in {...theirs.keys, ...mine.keys}) {
      final old = was[id], here = mine[id], there = theirs[id];
      // Known before and missing now means it was removed on that side.
      if (old != null && (here == null || there == null)) continue;
      accounts.add(here == null || there == null
          ? (here ?? there)!
          : {
              for (final field in {...there.keys, ...here.keys})
                field: old == null
                    ? there[field] ?? here[field]
                    : pick(old[field], here[field], there[field]),
            });
    }
    if (accounts.isNotEmpty || merged[_accountsKey] != null) {
      merged[_accountsKey] = json.encode(accounts);
    }
    return tidyProfile(merged);
  }

  Future<void> importProfile(Map<String, dynamic> profile) async {
    // Started together, so the values change at once and a setting changed
    // meanwhile isn't overwritten.
    final writes = <Future<Object?>?>[];
    for (final key in _profileKeys) {
      final value = profile[key];
      writes.add(switch (value) {
        String() => _prefs?.setString(key, value),
        bool() => _prefs?.setBool(key, value),
        num() => key == _billReminderDelayKey
            ? _prefs?.setInt(key, value.toInt())
            : _prefs?.setDouble(key, value.toDouble()),
        _ => _prefs?.remove(key),
      });
    }
    await Future.wait(writes.nonNulls);
    notifyListeners();
  }

  /// Forget this person's setup on sign-out. Appearance stays with the phone.
  Future<void> clearProfile() async {
    for (final key in [
      ..._profileKeys,
      _profileBaseKey,
      _restoredForKey,
    ]) {
      await _prefs?.remove(key);
    }
    notifyListeners();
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
