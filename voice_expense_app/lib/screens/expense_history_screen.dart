import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/capture_event.dart';
import '../models/spending.dart';
import '../theme/app_theme.dart';
import '../widgets/entry_sheets.dart';
import '../widgets/live_captures.dart';
import '../widgets/ui.dart';

class ExpenseHistoryScreen extends StatefulWidget {
  const ExpenseHistoryScreen({super.key});

  @override
  State<ExpenseHistoryScreen> createState() => _ExpenseHistoryScreenState();
}

class _ExpenseHistoryScreenState extends State<ExpenseHistoryScreen>
    with LiveCaptures {
  String _label(DateTime day) {
    final today = dayOf(DateTime.now());
    if (day == today) return 'Today';
    if (day == addDays(today, -1)) return 'Yesterday';
    return DateFormat(day.year == today.year ? 'EEE d MMMM' : 'd MMMM yyyy')
        .format(day);
  }

  @override
  Widget build(BuildContext context) {
    final days = <DateTime, List<CaptureEvent>>{};
    for (final c in captures ?? const <CaptureEvent>[]) {
      days.putIfAbsent(dayOf(c.createdAt), () => []).add(c);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('All entries')),
      body: captures == null
          ? const Center(child: CircularProgressIndicator())
          : days.isEmpty
              ? const Center(
                  child: EmptyState(
                    icon: Icons.receipt_long_rounded,
                    title: 'No entries yet',
                    message: 'Everything you log will be listed here.',
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: days.length,
                  itemBuilder: (context, i) {
                    final day = days.keys.elementAt(i);
                    final entries = days[day]!;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SectionTitle(
                          _label(day),
                          trailing: entries.spent > 0
                              ? Text(money(entries.spent),
                                  style: TextStyle(
                                      fontSize: 16, color: context.tf.muted))
                              : null,
                        ),
                        for (final entry in entries)
                          EntryTile(entry,
                              onTap: () => showEntryDetails(context, entry)),
                      ],
                    );
                  },
                ),
    );
  }
}
