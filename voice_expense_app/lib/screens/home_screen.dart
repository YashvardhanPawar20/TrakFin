import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/capture_event.dart';
import '../models/spending.dart';
import '../services/preferences_service.dart';
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/entry_sheets.dart';
import '../widgets/live_captures.dart';
import '../widgets/ui.dart';
import 'expense_history_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with LiveCaptures {
  final _sync = SyncService();
  StreamSubscription<SyncStatus>? _status;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _status = _sync.syncStatusStream
        .listen((s) => setState(() => _isSyncing = s.isSyncing));
  }

  @override
  void dispose() {
    _status?.cancel();
    super.dispose();
  }

  Future<void> _syncNow() async {
    if (!_sync.isSignedIn) {
      return toast(context, 'Sign in to sync. Your entries are safe here');
    }
    if (!await _sync.isOnline()) {
      if (mounted) toast(context, "You're offline. Entries will sync later");
      return;
    }
    await _sync.refresh();
    if (!mounted) return;
    final left = _sync.pendingCount;
    toast(context,
        left == 0 && !_sync.lastSyncFailed
            ? 'Everything is synced'
            : "Couldn't reach the server. Your entries are safe here");
  }

  @override
  Widget build(BuildContext context) {
    final all = captures;
    final now = DateTime.now();
    final today = all?.on(now).toList() ?? const <CaptureEvent>[];
    final waiting =
        all?.where((c) => c.syncState != SyncState.synced).length ?? 0;

    return AnnotatedRegion(
      value: Theme.of(context).brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: RefreshIndicator(
        onRefresh: _syncNow,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _Hero(all: all ?? const [], now: now, prefs: prefs),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (waiting > 0) _syncCard(waiting),
                  SectionTitle(
                    'Today',
                    trailing: Row(
                      children: [
                        TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const ExpenseHistoryScreen()),
                          ),
                          child: const Text('See all'),
                        ),
                        IconButton.filled(
                          onPressed: () => showEntryForm(context),
                          tooltip: 'Add by hand',
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                  ),
                  if (all == null)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (today.isEmpty)
                    const EmptyState(
                      icon: Icons.mic_none_rounded,
                      title: 'Nothing logged today',
                      message:
                          'Hold the mic and say it like you would to a friend: '
                          '"Auto to work, 80 rupees"',
                    )
                  else
                    for (final entry in today)
                      EntryTile(entry,
                          onTap: () => showEntryDetails(context, entry)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _syncCard(int waiting) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: TfCard(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Icon(Icons.cloud_upload_outlined, color: context.tf.warning),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  waiting == 1
                      ? '1 entry waiting to sync'
                      : '$waiting entries waiting to sync',
                  style: TextStyle(fontSize: 16, color: context.tf.ink),
                ),
              ),
              if (_isSyncing)
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.5)),
                )
              else
                TextButton(onPressed: _syncNow, child: const Text('Sync now')),
            ],
          ),
        ),
      );
}

class _Hero extends StatelessWidget {
  final List<CaptureEvent> all;
  final DateTime now;
  final PreferencesService prefs;
  const _Hero({required this.all, required this.now, required this.prefs});

  String get _greeting {
    final part = now.hour < 12
        ? 'Good morning'
        : now.hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    String? name;
    try {
      name = FirebaseAuth.instance.currentUser?.displayName?.split(' ').first;
    } on FirebaseException {
      name = null; // no Firebase in widget tests
    }
    return name == null || name.isEmpty ? part : '$part, $name';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tf;
    final received = all.on(now).received;
    return Container(
      decoration: BoxDecoration(
        color: c.hero,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      padding: EdgeInsets.fromLTRB(
          22, MediaQuery.paddingOf(context).top + 10, 12, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(_greeting,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: c.onHero)),
              ),
              IconButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
                tooltip: 'Settings',
                icon: Icon(Icons.settings_outlined, color: c.onHero),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CountingMoney(all.on(now).spent, style: display(62, c.onHero)),
                Text(
                  received > 0
                      ? 'spent today, ${money(received)} received'
                      : 'spent today',
                  style: TextStyle(fontSize: 17, color: c.heroMuted),
                ),
                const SizedBox(height: 26),
                WeekBars(all: all, now: now),
                const SizedBox(height: 20),
                Text(
                  encouragement(
                    all,
                    now,
                    weeklyBudget: prefs.weeklyBudget,
                    monthlyBudget: prefs.monthlyBudget,
                  ),
                  style: TextStyle(
                      fontSize: 18,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      color: c.onHero),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// This week, Monday to Sunday, one bar a day.
class WeekBars extends StatelessWidget {
  final List<CaptureEvent> all;
  final DateTime now;
  const WeekBars({super.key, required this.all, required this.now});

  @override
  Widget build(BuildContext context) {
    final c = context.tf;
    final start = weekStart(now);
    final days = [for (var i = 0; i < 7; i++) addDays(start, i)];
    final spent = [for (final d in days) all.on(d).spent];
    final most = spent.reduce((a, b) => a > b ? a : b);
    const height = 74.0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Semantics(
              label: '${DateFormat('EEEE').format(days[i])}, ${money(spent[i])}',
              excludeSemantics: true,
              child: Column(
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(
                        begin: 0, end: most == 0 ? 0 : spent[i] / most),
                    duration: context.reduceMotion
                        ? Duration.zero
                        : Duration(milliseconds: 380 + i * 60),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => Container(
                      height: 8 + v * (height - 8),
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: spent[i] == 0
                            ? c.heroTrack
                            : days[i].isAtSameMomentAs(dayOf(now))
                                ? c.onHero
                                : c.heroBar,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    DateFormat('EEEEE').format(days[i]),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: days[i].isAtSameMomentAs(dayOf(now))
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: days[i].isAtSameMomentAs(dayOf(now))
                          ? c.onHero
                          : c.heroMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
