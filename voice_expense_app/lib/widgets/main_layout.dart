import 'package:flutter/material.dart';

import '../screens/budget_screen.dart';
import '../screens/calendar_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/home_screen.dart';
import '../services/preferences_service.dart';
import '../theme/app_theme.dart';
import 'record_screen.dart';
import 'welcome_tutorial.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.donut_large_outlined, Icons.donut_large_rounded, 'Insights'),
    (Icons.calendar_today_outlined, Icons.calendar_today_rounded, 'Calendar'),
    (Icons.wallet_outlined, Icons.wallet_rounded, 'Money'),
  ];

  int _index = 0;
  bool _recorderOpen = false;

  @override
  void initState() {
    super.initState();
    voiceRequested.addListener(_onVoiceRequested);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (voiceRequested.value) return _onVoiceRequested();
      if (!PreferencesService().isWelcomeTutorialShown && mounted) {
        await showWelcomeTutorial(context);
      }
    });
  }

  void _onVoiceRequested() {
    // An open recorder handles the request itself.
    if (!voiceRequested.value || _recorderOpen) return;
    voiceRequested.value = false;
    _record();
  }

  MicPress? _mic;
  double _pressedAt = 0;

  Future<void> _press(PointerDownEvent event) async {
    if (_recorderOpen) return;
    _recorderOpen = true;
    _pressedAt = event.position.dy;
    final mic = _mic = MicPress(context);
    await mic.finished;
    _mic = null;
    _recorderOpen = false;
    _onVoiceRequested();
  }

  Future<void> _record() async {
    if (_recorderOpen || !mounted) return;
    _recorderOpen = true;
    await openRecorder(context);
    _recorderOpen = false;
    _onVoiceRequested(); // asked for while the recorder was closing
  }

  @override
  void dispose() {
    voiceRequested.removeListener(_onVoiceRequested);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) setState(() => _index = 0);
        },
        child: Scaffold(
          body: IndexedStack(
            index: _index,
            children: [
              for (final (i, screen) in const [
                HomeScreen(),
                DashboardScreen(),
                CalendarScreen(),
                BudgetScreen(),
              ].indexed)
                TickerMode(enabled: i == _index, child: screen),
            ],
          ),
          bottomNavigationBar: _bar(context),
        ),
      );

  Widget _bar(BuildContext context) {
    final c = context.tf;
    return Material(
      color: c.card,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 78,
          child: Row(
            children: [
              _tab(0),
              _tab(1),
              Semantics(
                button: true,
                label: 'Record by voice',
                hint: 'Hold to talk, or tap to talk hands-free',
                child: Material(
                  color: TfColors.marigold,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _record, // for screen readers and keyboards
                    child: Listener(
                      onPointerDown: _press,
                      onPointerMove: (e) =>
                          _mic?.move(_pressedAt - e.position.dy),
                      onPointerUp: (_) => _mic?.release(),
                      onPointerCancel: (_) => _mic?.release(),
                      child: const SizedBox(
                        width: 64,
                        height: 64,
                        child: Icon(Icons.mic_rounded,
                            size: 32, color: TfColors.indigo),
                      ),
                    ),
                  ),
                ),
              ),
              _tab(2),
              _tab(3),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tab(int i) {
    final c = context.tf;
    final (icon, activeIcon, label) = _tabs[i];
    final active = i == _index;
    final color = active ? c.ink : c.muted;
    return Expanded(
      child: Semantics(
        selected: active,
        button: true,
        child: InkResponse(
          onTap: () => setState(() => _index = i),
          radius: 40,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(active ? activeIcon : icon, size: 25, color: color),
              const SizedBox(height: 3),
              Text(label,
                  maxLines: 1,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: color)),
            ],
          ),
        ),
      ),
    );
  }
}
