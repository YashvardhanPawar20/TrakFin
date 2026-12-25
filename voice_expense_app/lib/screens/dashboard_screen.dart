import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/category_style.dart';
import '../models/spending.dart';
import '../theme/app_theme.dart';
import '../widgets/live_captures.dart';
import '../widgets/ui.dart';
import 'expense_history_screen.dart';

enum DateFilter {
  today('Today'),
  thisWeek('This week'),
  thisMonth('This month'),
  lastMonth('Last month'),
  all('All time');

  final String label;
  const DateFilter(this.label);
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with LiveCaptures {
  static const _sourceColors = [
    Color(0xFF4B47B8),
    Color(0xFFF0A400),
    Color(0xFF12925F),
    Color(0xFFD13C8A),
    Color(0xFF2F9BC4),
    Color(0xFF8D8FA8),
  ];

  DateFilter _filter = DateFilter.thisMonth;
  DateTimeRange? _custom;

  (DateTime, DateTime) _range() {
    if (_custom case final range?) {
      return (dayOf(range.start), addDays(dayOf(range.end), 1));
    }
    final now = DateTime.now();
    final tomorrow = addDays(dayOf(now), 1);
    return switch (_filter) {
      DateFilter.today => (dayOf(now), tomorrow),
      DateFilter.thisWeek => (weekStart(now), tomorrow),
      DateFilter.thisMonth => (DateTime(now.year, now.month), tomorrow),
      DateFilter.lastMonth => (
          DateTime(now.year, now.month - 1),
          DateTime(now.year, now.month)
        ),
      DateFilter.all => (DateTime(1970), DateTime(2200)),
    };
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: _custom ??
          DateTimeRange(start: addDays(dayOf(now), -30), end: dayOf(now)),
    );
    if (picked != null) setState(() => _custom = picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tf;
    final (from, until) = _range();
    final entries = captures?.between(from, until).toList() ?? [];
    final spent = entries.spent;
    final received = entries.received;
    final count =
        entries.where((e) => e.isExpense && (e.amount ?? 0) > 0).length;
    final categories = entries.spentBy((e) => e.category ?? 'General');

    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body: captures == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final f in DateFilter.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: TfChip(
                            label: f.label,
                            selected: _custom == null && _filter == f,
                            onTap: () => setState(() {
                              _filter = f;
                              _custom = null;
                            }),
                          ),
                        ),
                      TfChip(
                        label: _custom == null
                            ? 'Choose dates'
                            : '${DateFormat('d MMM').format(_custom!.start)} to '
                                '${DateFormat('d MMM').format(_custom!.end)}',
                        icon: Icons.date_range_rounded,
                        selected: _custom != null,
                        onTap: _pickRange,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 26, 22, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CountingMoney(spent, style: display(52, c.ink)),
                      Text(
                        entries.isEmpty
                            ? 'spent'
                            : 'spent across $count ${count == 1 ? 'entry' : 'entries'}',
                        style: TextStyle(fontSize: 17, color: c.muted),
                      ),
                      if (received > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '+${money(received)} received',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: c.income),
                          ),
                        ),
                    ],
                  ),
                ),
                if (spent == 0)
                  const EmptyState(
                    icon: Icons.donut_large_rounded,
                    title: 'No spending in this period',
                    message: 'Pick another period, or log something new.',
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionTitle('Where it went'),
                        TfCard(
                          child: Column(
                            children: [
                              for (final (i, e) in categories.indexed) ...[
                                if (i > 0) const SizedBox(height: 18),
                                _category(e, spent),
                              ],
                            ],
                          ),
                        ),
                        const SectionTitle('What you paid with'),
                        TfCard(child: _sources(entries.spentBy(
                            (e) => e.paymentSource ?? 'Cash'), spent)),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                  child: OutlinedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const ExpenseHistoryScreen()),
                    ),
                    child: const Text('See every entry'),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _category(MapEntry<String, double> e, double total) {
    final style = CategoryStyle.of(e.key);
    return Row(
      children: [
        IconTile(style.icon, style.color, size: 42),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(e.key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: context.tf.ink)),
                  ),
                  Text(money(e.value), style: display(17, context.tf.ink)),
                ],
              ),
              const SizedBox(height: 7),
              GrowBar(value: e.value / total, color: style.color),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sources(List<MapEntry<String, double>> sources, double total) {
    final c = context.tf;
    // Six slices at most; a donut with more can't be read.
    final shown = sources.length <= 6
        ? sources
        : [
            ...sources.take(5),
            MapEntry('Others',
                sources.skip(5).fold<double>(0, (sum, e) => sum + e.value)),
          ];
    return Row(
      children: [
        SizedBox(
          width: 124,
          height: 124,
          child: PieChart(
            PieChartData(
              startDegreeOffset: -90,
              sectionsSpace: shown.length > 1 ? 3 : 0,
              centerSpaceRadius: 38,
              sections: [
                for (final (i, e) in shown.indexed)
                  PieChartSectionData(
                    value: e.value,
                    color: _sourceColors[i],
                    radius: 23,
                    showTitle: false,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            children: [
              for (final (i, e) in shown.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                            color: _sourceColors[i],
                            borderRadius: BorderRadius.circular(4)),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(e.key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 16, color: c.ink)),
                      ),
                      const SizedBox(width: 6),
                      Text(money(e.value, compact: true),
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: c.ink)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
