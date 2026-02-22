import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:home_widget/home_widget.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firebase_options.dart';
import 'widgets/main_layout.dart';
import 'screens/auth_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/widget_service.dart';
import 'services/preferences_service.dart';
import 'services/sync_service.dart';
import 'theme/app_theme.dart';
import 'services/notification_service.dart';

/// Global class to trigger voice capture from widget
class WidgetTrigger {
  static bool shouldTriggerVoice = false;
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // Initialize Services
  await PreferencesService().init();
  await NotificationService().init();
  await NotificationService().scheduleDailyReminder();
  SyncService().init();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final PreferencesService _prefs = PreferencesService();
  
  @override
  void initState() {
    super.initState();
    // Initialize widget listener
    HomeWidget.setAppGroupId('group.com.trakfin.app');
    HomeWidget.initiallyLaunchedFromHomeWidget().then(_handleWidgetLaunch);
    HomeWidget.widgetClicked.listen(_handleWidgetLaunch);
    
    // Listen to theme changes
    _prefs.addListener(_onThemeChanged);
  }

  @override
  void dispose() {
    _prefs.removeListener(_onThemeChanged);
    super.dispose();
  }

  void _onThemeChanged() {
    setState(() {});
  }

  void _handleWidgetLaunch(Uri? uri) {
    if (uri != null) {
      print('🔗 Widget deep link: $uri');
      if (uri.scheme == 'trakfin' && uri.host == 'voice') {
        // Trigger voice capture - need to navigate and trigger mic
        WidgetTrigger.shouldTriggerVoice = true;
        // Navigate to home first
        navigatorKey.currentState?.popUntil((route) => route.isFirst);
      }
    }
  }

  // Global Key to access navigator
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  // Dev Mode Bypass
  bool _isDevBypass = false;
  
  // Onboarding complete (checked once)
  bool? _onboardingComplete;

  void _checkOnboarding() {
    _onboardingComplete = PreferencesService().isOnboardingComplete;
  }

  @override
  Widget build(BuildContext context) {
    // Check onboarding status
    if (_onboardingComplete == null) {
      _checkOnboarding();
    }

    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'TrakFin',
      theme: TrakFinTheme.lightTheme,
      darkTheme: TrakFinTheme.darkTheme,
      themeMode: _prefs.flutterThemeMode,
      home: _buildHome(),
    );
  }

  Widget _buildHome() {
    // First: Check if user is authenticated
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // If not logged in and not bypassed, show auth screen
        if (!_isDevBypass && !snapshot.hasData) {
          return AuthScreen(onBypass: () => setState(() => _isDevBypass = true));
        }
        
        // User is logged in (or bypassed), check onboarding
        if (_onboardingComplete == false) {
          return OnboardingScreen(
            onComplete: () {
              setState(() {
                _onboardingComplete = true;
              });
            },
          );
        }
        
        // All complete, show main app
        return const MainLayout();
      },
    );
  }
}
