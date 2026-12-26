import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/category_style.dart';
import '../services/preferences_service.dart';
import '../theme/app_theme.dart';
import 'ui.dart';

/// Ask for an account's details. Returns null if closed.
Future<({String name, String type, double balance})?> showAccountForm(
  BuildContext context, {
  required String currency,
}) =>
    showTfSheet(
      context,
      title: 'Add an account',
      builder: (_) => _AccountForm(currency: currency),
    );

class _AccountForm extends StatefulWidget {
  final String currency;
  const _AccountForm({required this.currency});

  @override
  State<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<_AccountForm> {
  final _name = TextEditingController();
  final _balance = TextEditingController();
  String _type = 'bank';
  String? _error;
  String? _balanceError;

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      return setState(() => _error = 'Give the account a name');
    }
    final balance = _balance.text.isEmpty ? 0.0 : parseAmount(_balance.text);
    if (balance == null) {
      return setState(() => _balanceError = 'Check this number');
    }
    Navigator.pop(context, (
      name: name,
      type: _type,
      balance: balance,
    ));
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (type, label) in const [
                ('bank', 'Bank'),
                ('wallet', 'Wallet app'),
                ('cash', 'Cash'),
                ('credit', 'Credit card'),
              ])
                TfChip(
                  label: label,
                  icon: accountIcon(type),
                  selected: _type == type,
                  onTap: () => setState(() => _type = type),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            inputFormatters: [LengthLimitingTextInputFormatter(60)],
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Name',
              hintText: 'HDFC Savings',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _balance,
            keyboardType: const TextInputType.numberWithOptions(
                decimal: true, signed: true),
            inputFormatters: amountInput(signed: true),
            decoration: InputDecoration(
              labelText: 'Balance right now',
              errorText: _balanceError,
              prefixText: '${PreferencesService.getSymbol(widget.currency)} ',
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(onPressed: _save, child: const Text('Add account')),
        ],
      );
}

Future<void> addAccount(BuildContext context) async {
  final prefs = PreferencesService();
  final account = await showAccountForm(context, currency: prefs.currency);
  if (account == null) return;
  await prefs.addAccount(account.name, account.type, account.balance);
}

/// Pick one item from a list, such as a currency or language.
Future<String?> showPicker(
  BuildContext context, {
  required String title,
  required String current,
  required List<({String value, String label, String detail})> options,
}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (context, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text(title, style: display(24, context.tf.ink)),
            ),
            for (final o in options)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                selected: o.value == current,
                selectedColor: context.tf.ink,
                title: Text(o.label,
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: o.value == current
                            ? FontWeight.w700
                            : FontWeight.w500)),
                subtitle: o.detail.isEmpty
                    ? null
                    : Text(o.detail,
                        style:
                            TextStyle(fontSize: 15, color: context.tf.muted)),
                trailing: o.value == current
                    ? Icon(Icons.check_rounded, color: context.tf.ink)
                    : null,
                onTap: () => Navigator.pop(context, o.value),
              ),
          ],
        ),
      ),
    );
