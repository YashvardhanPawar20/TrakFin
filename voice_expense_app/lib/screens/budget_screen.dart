import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/category_style.dart';
import '../models/spending.dart';
import '../services/preferences_service.dart';
import '../theme/app_theme.dart';
import '../widgets/account_sheets.dart';
import '../widgets/live_captures.dart';
import '../widgets/ui.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> with LiveCaptures {
  @override
  Widget build(BuildContext context) {
    final c = context.tf;
    final accounts = prefs.accounts;
    final total = accounts.fold<double>(
        0, (sum, a) => sum + (a['balance'] as num).toDouble());
    final now = DateTime.now();
    final tomorrow = addDays(dayOf(now), 1);
    final all = captures ?? [];

    return Scaffold(
      appBar: AppBar(title: const Text('Money')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CountingMoney(total,
                    style: display(52, total < 0 ? c.danger : c.ink)),
                Text(
                  accounts.length == 1
                      ? 'in 1 account'
                      : 'across ${accounts.length} accounts',
                  style: TextStyle(fontSize: 17, color: c.muted),
                ),
              ],
            ),
          ),
          SectionTitle(
            'Accounts',
            trailing: IconButton.filled(
              onPressed: () => addAccount(context),
              tooltip: 'Add account',
              icon: const Icon(Icons.add_rounded),
            ),
          ),
          if (accounts.isEmpty)
            TfCard(
              child: EmptyState(
                icon: Icons.account_balance_wallet_outlined,
                title: 'No accounts yet',
                message: 'Add your bank, wallet or cash and the balance will '
                    'follow what you log.',
                action: FilledButton(
                  onPressed: () => addAccount(context),
                  child: const Text('Add account'),
                ),
              ),
            )
          else
            TfCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (final (i, a) in accounts.indexed) ...[
                    if (i > 0) const Divider(indent: 76),
                    _account(a),
                  ],
                ],
              ),
            ),
          const SectionTitle('Budgets'),
          _budget(
            title: 'This week',
            limit: prefs.weeklyBudget,
            spent: all.between(weekStart(now), tomorrow).spent,
            daysLeft: 8 - now.weekday,
            onSave: prefs.setWeeklyBudget,
          ),
          const SizedBox(height: 10),
          _budget(
            title: 'This month',
            limit: prefs.monthlyBudget,
            spent: all.between(DateTime(now.year, now.month), tomorrow).spent,
            daysLeft: DateTime(now.year, now.month + 1, 0).day - now.day + 1,
            onSave: prefs.setMonthlyBudget,
          ),
        ],
      ),
    );
  }

  Widget _account(Map<String, dynamic> a) {
    final c = context.tf;
    final type = a['type'] as String;
    final balance = (a['balance'] as num).toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        children: [
          IconTile(accountIcon(type), accountColor(type)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a['name'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: c.ink)),
                if (a['name'] == prefs.primaryPaymentSource)
                  Text('Used by default',
                      style: TextStyle(fontSize: 14, color: c.muted)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(money(balance),
              style: display(18, balance < 0 ? c.danger : c.ink)),
        ],
      ),
    );
  }

  Widget _budget({
    required String title,
    required double limit,
    required double spent,
    required int daysLeft,
    required Future<void> Function(double) onSave,
  }) {
    final c = context.tf;
    final left = limit - spent;
    final set = limit > 0;
    return TfCard(
      onTap: () => _editBudget(title, limit, onSave),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: c.ink)),
              ),
              Text(set ? 'Edit' : 'Set a budget',
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600, color: c.ink)),
            ],
          ),
          const SizedBox(height: 10),
          if (!set)
            Text('${money(spent)} spent so far. A limit shows what each day '
                'can take.',
                style: TextStyle(fontSize: 16, height: 1.35, color: c.muted))
          else ...[
            Text(
              left >= 0 ? '${money(left)} left' : '${money(-left)} over',
              style: display(28, left >= 0 ? c.ink : c.danger),
            ),
            const SizedBox(height: 12),
            GrowBar(
              value: spent / limit,
              height: 12,
              color: left < 0
                  ? c.danger
                  : spent / limit > 0.85
                      ? c.warning
                      : TfColors.marigold,
            ),
            const SizedBox(height: 10),
            Text(
              left > 0
                  ? '${money(spent)} of ${money(limit)} spent. '
                      'About ${money((left / daysLeft).floor())} a day from here'
                  : '${money(spent)} of ${money(limit)} spent',
              style: TextStyle(fontSize: 15, color: c.muted),
            ),
          ],
        ],
      ),
    );
  }

  void _editBudget(
      String title, double current, Future<void> Function(double) onSave) {
    final controller = TextEditingController(
        text: current > 0 ? current.toStringAsFixed(0) : '');
    showTfSheet(
      context,
      title: 'Budget: ${title.toLowerCase()}',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(9),
            ],
            style: display(34, sheet.tf.ink),
            decoration: InputDecoration(
              labelText: 'Spend no more than',
              prefixText: '${PreferencesService.getSymbol(prefs.currency)} ',
              prefixStyle: display(34, sheet.tf.muted),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final v in const [1000, 5000, 10000, 20000, 50000])
                TfChip(
                  label: money(v),
                  selected: false,
                  onTap: () => controller.text = '$v',
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              if (current > 0) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      onSave(0);
                      Navigator.pop(sheet);
                    },
                    style: OutlinedButton.styleFrom(
                        foregroundColor: sheet.tf.danger),
                    child: const Text('Remove'),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: () {
                    onSave(double.tryParse(controller.text) ?? 0);
                    Navigator.pop(sheet);
                  },
                  child: const Text('Save budget'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
