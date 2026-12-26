import 'package:flutter/material.dart';

import '../models/category_style.dart';
import '../services/preferences_service.dart';
import '../theme/app_theme.dart';
import '../widgets/account_sheets.dart';
import '../widgets/ui.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onComplete;
  const OnboardingScreen({super.key, required this.onComplete});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _prefs = PreferencesService();
  final _accounts = <({String name, String type, double balance})>[];
  String _currency = 'INR';
  int _step = 0;
  bool _saving = false;

  Future<void> _finish() async {
    if (_saving) return;
    _saving = true;
    await _prefs.setCurrency(_currency);
    for (final a in _accounts) {
      await _prefs.addAccount(a.name, a.type, a.balance);
    }
    if (_accounts.isNotEmpty) {
      await _prefs.setPrimaryPaymentSource(_accounts.first.name);
    }
    await _prefs.setOnboardingComplete(true);
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _step == 0,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) setState(() => _step = 0);
        },
        child: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: KeyedSubtree(
                  key: ValueKey(_step),
                  child: _step == 0 ? _currencyStep() : _accountsStep(),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _heading(String title, String body) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: display(36, context.tf.ink)),
          const SizedBox(height: 10),
          Text(body,
              style: TextStyle(
                  fontSize: 17, height: 1.4, color: context.tf.muted)),
          const SizedBox(height: 22),
        ],
      );

  Widget _currencyStep() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('Which currency\ndo you spend in?',
              'You can change this later in Settings.'),
          Expanded(
            child: TfCard(
              padding: EdgeInsets.zero,
              child: ListView.separated(
                itemCount: PreferencesService.currencies.length,
                separatorBuilder: (_, _) => const Divider(indent: 76),
                itemBuilder: (context, i) {
                  final o = PreferencesService.currencies[i];
                  final selected = o['code'] == _currency;
                  final c = context.tf;
                  return ListTile(
                    selected: selected,
                    selectedColor: c.ink,
                    onTap: () => setState(() => _currency = o['code']!),
                    leading: CircleAvatar(
                      backgroundColor: selected ? TfColors.marigold : c.canvas,
                      child: Text(o['symbol']!,
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: selected ? TfColors.indigo : c.ink)),
                    ),
                    title: Text(o['name']!,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500)),
                    subtitle: Text(o['code']!,
                        style: TextStyle(fontSize: 15, color: c.muted)),
                    trailing: selected ? const Icon(Icons.check_rounded) : null,
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => setState(() => _step = 1),
            child: const Text('Continue'),
          ),
        ],
      );

  Widget _accountsStep() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(
              'Where does your\nmoney live?',
              'Add a bank, wallet or cash. Say its name when you log something '
                  'and its balance follows. No passwords, ever.'),
          Expanded(
            child: ListView(
              children: [
                for (final a in _accounts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TfCard(
                      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                      child: Row(
                        children: [
                          IconTile(accountIcon(a.type), accountColor(a.type)),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(a.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: context.tf.ink)),
                          ),
                          Text(
                            '${PreferencesService.getSymbol(_currency)}'
                            '${a.balance.toStringAsFixed(0)}',
                            style: display(18, context.tf.ink),
                          ),
                          IconButton(
                            onPressed: () => setState(() => _accounts.remove(a)),
                            tooltip: 'Remove ${a.name}',
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final account =
                        await showAccountForm(context, currency: _currency);
                    if (account != null) setState(() => _accounts.add(account));
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: Text(
                      _accounts.isEmpty ? 'Add an account' : 'Add another'),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: _finish,
            child: Text(_accounts.isEmpty ? 'Skip for now' : 'Start tracking'),
          ),
        ],
      );
}
