import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../auth_service.dart';
import '../models/category_style.dart';
import '../models/spending.dart';
import '../services/preferences_service.dart';
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/account_sheets.dart';
import '../widgets/live_captures.dart';
import '../widgets/ui.dart';
import 'notifications_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with LiveCaptures {
  final _prefs = PreferencesService();
  bool _signingOut = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _prefs,
        builder: (context, _) => _page(context),
      );

  Widget _page(BuildContext context) {
    final c = context.tf;
    final user = FirebaseAuth.instance.currentUser;
    final accounts = _prefs.accounts;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          TfCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 27,
                  backgroundColor: TfColors.marigold,
                  child: Text(
                    (user?.displayName ?? user?.email ?? 'G')[0].toUpperCase(),
                    style: display(24, TfColors.indigo),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.displayName ?? 'Guest',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: c.ink)),
                      Text(user?.email ?? 'Entries stay on this phone',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, color: c.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SectionTitle('Appearance'),
          Wrap(
            spacing: 8,
            children: [
              for (final (mode, label, icon) in const [
                (AppThemeMode.system, 'Match phone', Icons.smartphone_rounded),
                (AppThemeMode.light, 'Light', Icons.light_mode_rounded),
                (AppThemeMode.dark, 'Dark', Icons.dark_mode_rounded),
              ])
                TfChip(
                  label: label,
                  icon: icon,
                  selected: _prefs.themeMode == mode,
                  onTap: () => _prefs.setThemeMode(mode),
                ),
            ],
          ),
          SectionTitle(
            'Accounts',
            trailing: IconButton.filled(
              onPressed: () => addAccount(context),
              tooltip: 'Add account',
              icon: const Icon(Icons.add_rounded),
            ),
          ),
          _group([
            for (final a in accounts)
              _row(
                accountIcon(a['type']),
                a['name'],
                money((captures ?? []).balanceOf(a)),
                trailing: IconButton(
                  onPressed: () => _removeAccount(a),
                  tooltip: 'Remove ${a['name']}',
                  icon: Icon(Icons.delete_outline_rounded, color: c.danger),
                ),
              ),
            _row(Icons.star_outline_rounded, 'Pay from by default',
                _prefs.primaryPaymentSource,
                onTap: _pickSource),
          ]),
          const SectionTitle('Preferences'),
          _group([
            _row(
              Icons.notifications_none_rounded,
              'Notifications',
              _prefs.notificationsEnabled ? 'On' : 'Off',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              ),
            ),
            _row(
              Icons.currency_exchange_rounded,
              'Currency',
              '${_prefs.currency} (${PreferencesService.getSymbol(_prefs.currency)})',
              onTap: _pickCurrency,
            ),
            _row(Icons.language_rounded, 'Main language',
                PreferencesService.getLanguageName(_prefs.primaryLanguage),
                onTap: () => _pickLanguage(primary: true)),
            _row(
              Icons.translate_rounded,
              'Mixed with',
              _prefs.secondaryLanguage.isEmpty
                  ? 'None'
                  : PreferencesService.getLanguageName(_prefs.secondaryLanguage),
              onTap: () => _pickLanguage(primary: false),
            ),
          ]),
          if (user != null) ...[
            const SizedBox(height: 28),
            OutlinedButton(
              onPressed: _signingOut ? null : _signOut,
              style: OutlinedButton.styleFrom(foregroundColor: c.danger),
              child: Text(_signingOut ? 'Signing out' : 'Sign out'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _group(List<Widget> rows) => TfCard(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (final (i, row) in rows.indexed) ...[
              if (i > 0) const Divider(indent: 58),
              row,
            ],
          ],
        ),
      );

  Widget _row(IconData icon, String title, String value,
          {VoidCallback? onTap, Widget? trailing}) =>
      ListTile(
        contentPadding: const EdgeInsets.only(left: 18, right: 12),
        leading: Icon(icon, color: context.tf.ink),
        title: Text(title,
            style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w500,
                color: context.tf.ink)),
        subtitle: Text(value,
            style: TextStyle(fontSize: 15, color: context.tf.muted)),
        trailing: trailing ??
            Icon(Icons.chevron_right_rounded, color: context.tf.muted),
        onTap: onTap,
      );

  Future<void> _removeAccount(Map<String, dynamic> account) async {
    final sure = await confirm(
      context,
      title: 'Remove ${account['name']}?',
      message: 'Its balance will be gone. Your entries stay.',
      action: 'Remove',
    );
    if (!sure) return;
    await _prefs.removeAccount(account['id']);
    if (_prefs.primaryPaymentSource == account['name']) {
      await _prefs.setPrimaryPaymentSource('Cash');
    }
  }

  Future<void> _pickSource() async {
    final names = {'Cash', ..._prefs.accounts.map((a) => a['name'] as String)};
    final picked = await showPicker(
      context,
      title: 'Pay from by default',
      current: _prefs.primaryPaymentSource,
      options: [for (final n in names) (value: n, label: n, detail: '')],
    );
    if (picked != null) await _prefs.setPrimaryPaymentSource(picked);
  }

  Future<void> _pickCurrency() async {
    final picked = await showPicker(
      context,
      title: 'Currency',
      current: _prefs.currency,
      options: [
        for (final o in PreferencesService.currencies)
          (value: o['code']!, label: o['name']!, detail: '${o['code']} ${o['symbol']}'),
      ],
    );
    if (picked != null) await _prefs.setCurrency(picked);
  }

  Future<void> _pickLanguage({required bool primary}) async {
    final picked = await showPicker(
      context,
      title: primary ? 'Main language' : 'Mixed with',
      current: primary ? _prefs.primaryLanguage : _prefs.secondaryLanguage,
      options: [
        if (!primary) (value: '', label: 'None', detail: 'I use one language'),
        for (final l in PreferencesService.languages)
          (value: l['code']!, label: l['name']!, detail: l['native']!),
      ],
    );
    if (picked == null) return;
    await (primary
        ? _prefs.setPrimaryLanguage(picked)
        : _prefs.setSecondaryLanguage(picked));
  }

  Future<void> _signOut() async {
    setState(() => _signingOut = true);
    final sync = SyncService();
    // Last chance to back up; whatever is left gets named in the question.
    await sync
        .syncPendingCaptures()
        .timeout(const Duration(seconds: 10), onTimeout: () {});
    await sync.countPending();
    if (!mounted) return;
    final left = sync.pendingCount;
    final unsaved = left > 0 || _prefs.isProfileDirty;
    final sure = await confirm(
      context,
      title: 'Sign out?',
      message: !unsaved
          ? 'Your entries are backed up and come back when you sign in again.'
          : left > 0
              ? "$left ${left == 1 ? 'entry has' : 'entries have'} not been "
                  'backed up and will be lost if you sign out now.'
              : 'Your latest account changes have not been backed up and will '
                  'be lost if you sign out now.',
      action: unsaved ? 'Sign out anyway' : 'Sign out',
    );
    if (sure) {
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      try {
        await AuthService().signOut();
      } finally {
        await sync.clearLocalData();
      }
      return;
    }
    if (mounted) setState(() => _signingOut = false);
  }
}
