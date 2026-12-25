import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/notification_service.dart';
import 'services/preferences_service.dart';
import 'services/sync_service.dart';
import 'theme/app_theme.dart';
import 'widgets/main_layout.dart';

/// Set when the home-screen widget's mic is tapped; the main screen opens the
/// recorder and clears it.
final ValueNotifier<bool> voiceRequested = ValueNotifier(false);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await PreferencesService().init();
  await NotificationService().init();
  await NotificationService().scheduleDailyReminder();
  SyncService().init();
  runApp(const TrakFinApp());
}

class TrakFinApp extends StatefulWidget {
  const TrakFinApp({super.key});

  @override
  State<TrakFinApp> createState() => _TrakFinAppState();
}

class _TrakFinAppState extends State<TrakFinApp> {
  final _prefs = PreferencesService();
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    HomeWidget.setAppGroupId('group.com.trakfin.app');
    HomeWidget.initiallyLaunchedFromHomeWidget().then(_openFromWidget);
    HomeWidget.widgetClicked.listen(_openFromWidget);
  }

  void _openFromWidget(Uri? uri) {
    if (uri?.scheme != 'trakfin' || uri?.host != 'voice') return;
    _navigator.currentState?.popUntil((route) => route.isFirst);
    voiceRequested.value = true;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _prefs,
        builder: (_, _) => MaterialApp(
          navigatorKey: _navigator,
          title: 'TrakFin',
          debugShowCheckedModeBanner: false,
          theme: TrakFinTheme.lightTheme,
          darkTheme: TrakFinTheme.darkTheme,
          themeMode: _prefs.flutterThemeMode,
          home: const _Gate(),
        ),
      );
}

/// Sign in, then bring back saved data, then set up, then the app.
class _Gate extends StatefulWidget {
  const _Gate();

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  final _prefs = PreferencesService();
  bool _skippedLogin = false;
  String? _restoringFor;
  Future<void>? _restore;

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        initialData: FirebaseAuth.instance.currentUser,
        builder: (context, snapshot) {
          final uid = snapshot.data?.uid;
          if (uid == null) {
            _restore = _restoringFor = null;
            if (!_skippedLogin) {
              return AuthScreen(
                // For trying the app without an account during development.
                onSkip: kDebugMode
                    ? () => setState(() => _skippedLogin = true)
                    : null,
              );
            }
            return _home();
          }
          if (_restoringFor != uid) {
            _restoringFor = uid;
            _restore = SyncService().syncPendingCaptures();
          }
          if (_prefs.isOnboardingComplete) return _home();
          return FutureBuilder(
            future: _restore,
            builder: (_, restore) =>
                restore.connectionState != ConnectionState.done
                    ? const _Restoring()
                    : _home(),
          );
        },
      );

  Widget _home() => _prefs.isOnboardingComplete
      ? const MainLayout()
      : OnboardingScreen(onComplete: () => setState(() {}));
}

class _Restoring extends StatelessWidget {
  const _Restoring();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 20),
              Text('Looking for your saved entries',
                  style: TextStyle(fontSize: 17, color: context.tf.muted)),
            ],
          ),
        ),
      );
}
