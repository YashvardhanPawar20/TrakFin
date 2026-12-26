import 'package:flutter/material.dart';

import '../services/preferences_service.dart';
import '../theme/app_theme.dart';

const _tips = [
  (
    Icons.mic_rounded,
    'Hold the mic and talk',
    'Say "Coffee at Starbucks, 250 rupees", then let go. Or tap once to talk '
        'hands-free.',
  ),
  (
    Icons.edit_note_rounded,
    'The details fill themselves in',
    'Amount, category and shop come from what you said. Tap an entry to fix '
        'anything.',
  ),
  (
    Icons.account_balance_wallet_rounded,
    'Balances keep up',
    'Name an account, like "from HDFC", and its balance changes with the entry.',
  ),
  (
    Icons.cloud_off_rounded,
    'No signal is fine',
    'Recordings wait on your phone and sync when you are back online.',
  ),
  (
    Icons.receipt_long_rounded,
    'Keep the bill',
    'Add a photo of the bill to any entry, and get a reminder for big ones.',
  ),
];

/// A short tour, shown once after setup.
Future<void> showWelcomeTutorial(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _Tour(),
  );
  await PreferencesService().setWelcomeTutorialShown(true);
}

class _Tour extends StatefulWidget {
  const _Tour();

  @override
  State<_Tour> createState() => _TourState();
}

class _TourState extends State<_Tour> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_page == _tips.length - 1) return Navigator.pop(context);
    context.reduceMotion
        ? _pages.jumpToPage(_page + 1)
        : _pages.nextPage(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tf;
    final last = _page == _tips.length - 1;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 264 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.6),
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final (icon, title, body) in _tips)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: const BoxDecoration(
                              color: TfColors.marigold, shape: BoxShape.circle),
                          child: Icon(icon, size: 36, color: TfColors.indigo),
                        ),
                        const SizedBox(height: 22),
                        Text(title, style: display(27, c.ink)),
                        const SizedBox(height: 10),
                        Text(body,
                            style: TextStyle(
                                fontSize: 18, height: 1.4, color: c.muted)),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Semantics(
              label: 'Tip ${_page + 1} of ${_tips.length}',
              child: Row(
                children: [
                  for (var i = 0; i < _tips.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.only(right: 6),
                      width: i == _page ? 26 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page ? c.ink : c.line,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
                onPressed: _next, child: Text(last ? 'Got it' : 'Next')),
            if (!last)
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Skip'),
              ),
          ],
        ),
      ),
    );
  }
}
