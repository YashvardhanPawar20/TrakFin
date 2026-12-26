import 'package:flutter/material.dart';

import '../models/spending.dart';
import '../services/notification_service.dart';
import '../services/preferences_service.dart';
import '../theme/app_theme.dart';
import '../widgets/entry_sheets.dart';
import '../widgets/ui.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  static const _delays = [
    (1, '1 min'),
    (5, '5 min'),
    (10, '10 min'),
    (30, '30 min'),
    (60, '1 hour'),
  ];

  @override
  Widget build(BuildContext context) {
    final prefs = PreferencesService();
    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) {
        final c = context.tf;
        final on = prefs.notificationsEnabled;
        final delay = prefs.billReminderDelayMinutes;
        return Scaffold(
          appBar: AppBar(title: const Text('Notifications')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              TfCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: SwitchListTile(
                  value: on,
                  onChanged: (v) async {
                    await prefs.setNotificationsEnabled(v);
                    await NotificationService().refreshSchedule();
                  },
                  activeTrackColor: c.accent,
                  activeThumbColor: c.onAccent,
                  title: Text('Reminders',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: c.ink)),
                  subtitle: Text(
                    'A nudge at 8 PM, and one to keep the bill for bigger '
                    'expenses',
                    style: TextStyle(fontSize: 15, color: c.muted),
                  ),
                ),
              ),
              if (on) ...[
                const SectionTitle('Ask for a bill above'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final v in const [100, 200, 500, 1000, 2000, 5000])
                      TfChip(
                        label: money(v),
                        selected: prefs.billThresholdAmount == v,
                        onTap: () => prefs.setBillThresholdAmount(v.toDouble()),
                      ),
                  ],
                ),
                const SectionTitle('Remind me after'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (minutes, label) in _delays)
                      TfChip(
                        label: label,
                        selected: delay == minutes,
                        onTap: () => prefs.setBillReminderDelayMinutes(minutes),
                      ),
                  ],
                ),
                const SizedBox(height: 28),
                OutlinedButton(
                  onPressed: () async {
                    await NotificationService().showTestNotification();
                    if (context.mounted) toast(context, 'Test sent');
                  },
                  child: const Text('Send a test notification'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () async {
                    final add = await confirm(
                      context,
                      title: 'Keep the bill?',
                      message: 'You logged ${money(500)}. Add a photo of the '
                          'bill while you still have it.',
                      action: 'Add bill',
                    );
                    if (add && context.mounted) showAddBill(context, null);
                  },
                  child: const Text('Preview a bill reminder'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
