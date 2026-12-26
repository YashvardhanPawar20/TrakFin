import 'dart:async';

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
import 'widgets/record_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await PreferencesService().init();
  try {
    await NotificationService().init();
    await NotificationService().scheduleDailyReminder();
  } catch (e) {
    debugPrint('Reminders unavailable: $e'); // never a reason not to open
  }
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
    _navigator.currentState?.popUntil(
        (route) => route.isFirst || route.settings.name == recorderRoute);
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
  bool _setUpOffline = false;
  String? _restoringFor;
  Future<void>? _restore;
  final _users = FirebaseAuth.instance.authStateChanges();

  /// Just after the phone restarts, Firebase can take a few seconds to say who
  /// is signed in. Someone who was here before waits for that instead of being
  /// shown the sign-in screen.
  Timer? _waitingForUser;

  @override
  void initState() {
    super.initState();
    if (FirebaseAuth.instance.currentUser == null &&
        _prefs.restoredFor != null) {
      _waitingForUser = Timer(const Duration(seconds: 5),
          () => setState(() => _waitingForUser = null));
    }
  }

  @override
  void dispose() {
    _waitingForUser?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: _users,
        initialData: FirebaseAuth.instance.currentUser,
        builder: (context, snapshot) {
          final uid = snapshot.data?.uid;
          if (uid == null) {
            if (_waitingForUser != null) return const _Restoring();
            _restore = null;
            _restoringFor = null;
            _setUpOffline = false;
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
          _waitingForUser?.cancel();
          _waitingForUser = null;
          if (_restoringFor != uid) {
            _restoringFor = uid;
            _restore = SyncService().refresh();
          }
          // Never show what a different account left on this phone.
          final mine =
              _prefs.restoredFor == null || _prefs.restoredFor == uid;
          if (mine && _prefs.isOnboardingComplete) return _home();
          return FutureBuilder(
            future: _restore,
            builder: (_, restore) {
              if (restore.connectionState != ConnectionState.done) {
                return const _Restoring();
              }
              // Restoring may have brought the finished setup back with it.
              if (_prefs.isOnboardingComplete ||
                  SyncService().isRestored ||
                  _setUpOffline) {
                return _home();
              }
              return _RestoreFailed(
                onRetry: () => setState(() {
                  _restore = SyncService().refresh();
                }),
                onContinue: () => setState(() => _setUpOffline = true),
              );
            },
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

class _RestoreFailed extends StatelessWidget {
  final VoidCallback onRetry;
  final VoidCallback onContinue;
  const _RestoreFailed({required this.onRetry, required this.onContinue});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                Text("Can't reach\nTrakFin", style: display(40, context.tf.ink)),
                const SizedBox(height: 14),
                Text(
                  'Used TrakFin before? Try again to bring your entries back. '
                  'If you are new, you can start now and sync later.',
                  style: TextStyle(
                      fontSize: 18, height: 1.4, color: context.tf.muted),
                ),
                const Spacer(),
                FilledButton(onPressed: onRetry, child: const Text('Try again')),
                TextButton(
                    onPressed: onContinue,
                    child: const Text('Start without syncing')),
              ],
            ),
          ),
        ),
      );
}
