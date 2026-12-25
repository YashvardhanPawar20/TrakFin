import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/spending.dart';
import '../theme/app_theme.dart';
import '../widgets/entry_sheets.dart';
import '../widgets/live_captures.dart';
import '../widgets/ui.dart';

/// A month of spending; the heavier the day, the deeper the colour.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> with LiveCaptures {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selected = dayOf(DateTime.now());

  void _show(DateTime month) => setState(() {
        final now = DateTime.now();
        _month = month;
        _selected = month.year == now.year && month.month == now.month
            ? dayOf(now)
            : month;
      });

  Future<void> _pickMonth() async {
    var year = _month.year;
    final picked = await showTfSheet<DateTime>(
      context,
      title: 'Go to month',
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () => setSheet(() => year--),
                  tooltip: 'Previous year',
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Text('$year', style: display(22, context.tf.ink)),
                IconButton(
                  onPressed: () => setSheet(() => year++),
                  tooltip: 'Next year',
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 2.1,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              children: [
                for (var m = 1; m <= 12; m++)
                  Center(
                    child: TfChip(
                      label: DateFormat('MMM').format(DateTime(year, m)),
                      selected: year == _month.year && m == _month.month,
                      onTap: () => Navigator.pop(context, DateTime(year, m)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (picked != null) _show(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tf;
    final all = captures ?? [];
    final monthEntries =
        all.between(_month, DateTime(_month.year, _month.month + 1)).toList();
    final dayEntries = all.on(_selected).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Calendar')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          TfCard(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 14),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () =>
                          _show(DateTime(_month.year, _month.month - 1)),
                      tooltip: 'Previous month',
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: _pickMonth,
                        child: Column(
                          children: [
                            Text(DateFormat('MMMM yyyy').format(_month),
                                style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: c.ink)),
                            Text('${money(monthEntries.spent)} spent',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: c.muted)),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () =>
                          _show(DateTime(_month.year, _month.month + 1)),
                      tooltip: 'Next month',
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (final d in const ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                      Expanded(
                        child: Center(
                          child: Text(d,
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: c.muted)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                _grid(monthEntries.spentByDay()),
              ],
            ),
          ),
          SectionTitle(
            DateFormat('EEEE d MMMM').format(_selected),
            trailing: Text(money(dayEntries.spent), style: display(18, c.ink)),
          ),
          if (dayEntries.isEmpty)
            const EmptyState(
              icon: Icons.event_available_rounded,
              title: 'Nothing on this day',
              message: 'Tap another day to see its entries.',
            )
          else
            for (final entry in dayEntries)
              EntryTile(entry, onTap: () => showEntryDetails(context, entry)),
        ],
      ),
    );
  }

  Widget _grid(Map<DateTime, double> spent) {
    final c = context.tf;
    final today = dayOf(DateTime.now());
    final blanks = _month.weekday % 7; // weeks start on Sunday
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final most = spent.values.fold(0.0, (a, b) => a > b ? a : b);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisExtent: 54,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: blanks + days,
      itemBuilder: (_, i) {
        if (i < blanks) return const SizedBox.shrink();
        final day = DateTime(_month.year, _month.month, i - blanks + 1);
        final amount = spent[day] ?? 0;
        final selected = day == _selected;
        final fill = amount == 0
            ? Colors.transparent
            : TfColors.marigold.withValues(alpha: 0.2 + 0.8 * amount / most);
        // Marigold is light, so a deep fill needs dark text in either theme.
        final onFill = amount > 0 && amount / most > 0.35 ? TfColors.indigo : c.ink;
        return Semantics(
          button: true,
          selected: selected,
          label: '${DateFormat('d MMMM').format(day)}, ${money(amount)}',
          excludeSemantics: true,
          child: Material(
            color: fill,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: selected ? BorderSide(color: c.ink, width: 2) : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => setState(() => _selected = day),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('${day.day}',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight:
                              day == today ? FontWeight.w700 : FontWeight.w500,
                          decoration:
                              day == today ? TextDecoration.underline : null,
                          decorationColor: onFill,
                          color: onFill)),
                  if (amount > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: FittedBox(
                        child: Text(money(amount, compact: true),
                            style: TextStyle(fontSize: 12, color: onFill)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
