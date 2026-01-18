import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:home_widget/home_widget.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firebase_options.dart';
import 'widgets/main_layout.dart';
import 'screens/auth_screen.dart';
import 'services/widget_service.dart';
import 'screens/home_screen.dart'; // Keep for logic if needed, but MainLayout is home
import 'theme/app_theme.dart';

import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // Initialize Services
  await NotificationService().init();
  await NotificationService().scheduleDailyReminder();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  
  @override
  void initState() {
    super.initState();
    // Initialize widget listener
    HomeWidget.setAppGroupId('group.com.trakfin.app');
    HomeWidget.initiallyLaunchedFromHomeWidget().then(_handleWidgetLaunch);
    HomeWidget.widgetClicked.listen(_handleWidgetLaunch);
  }

  void _handleWidgetLaunch(Uri? uri) {
     if (uri != null && uri.host == 'capture') {
       navigatorKey.currentState?.popUntil((route) => route.isFirst);
     }
  }

  // Global Key to access navigator
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  // Dev Mode Bypass
  bool _isDevBypass = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'TrakFin',
      theme: TrakFinTheme.darkTheme,
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (_isDevBypass || snapshot.hasData) {
            return const MainLayout();
          }
          // Pass the bypass callback to AuthScreen
          return AuthScreen(onBypass: () => setState(() => _isDevBypass = true));
        },
      ),
    );
  }
}
