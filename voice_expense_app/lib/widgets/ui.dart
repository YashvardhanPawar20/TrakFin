import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/capture_event.dart';
import '../models/category_style.dart';
import '../models/spending.dart';
import '../theme/app_theme.dart';

/// An amount that counts to its new value when it changes.
class CountingMoney extends StatelessWidget {
  final double amount;
  final TextStyle style;
  const CountingMoney(this.amount, {super.key, required this.style});

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: amount),
          duration: context.reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, value, _) => Text(
            money(value == amount ? amount : value.roundToDouble()),
            style: style,
          ),
        ),
      );
}

class TfCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  const TfCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: context.tf.card,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 26, 4, 12),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: context.tf.ink,
                  ),
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      );
}

class IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconTile(this.icon, this.color, {super.key, this.size = 46});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.24 : 0.13),
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
      child: Icon(
        icon,
        size: size * 0.48,
        color: dark ? Color.lerp(color, Colors.white, 0.45) : color,
      ),
    );
  }
}

/// One entry in a list.
class EntryTile extends StatelessWidget {
  final CaptureEvent entry;
  final VoidCallback onTap;
  const EntryTile(this.entry, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.tf;
    final style = CategoryStyle.of(entry.category);
    final waiting = entry.needsTranscription;
    final details = [
      DateFormat('h:mm a').format(entry.createdAt),
      if (entry.isIncome && entry.paidBy != null)
        'from ${entry.paidBy}'
      else if (!waiting && entry.paymentSource != null)
        entry.paymentSource!,
    ].join('  ·  ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TfCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(14, 13, 16, 13),
        child: Row(
          children: [
            waiting
                ? IconTile(Icons.graphic_eq_rounded, c.warning)
                : IconTile(style.icon, style.color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.rawText ?? 'Entry',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w600, color: c.ink),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          details,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, color: c.muted),
                        ),
                      ),
                      if (entry.imagePath != null) ...[
                        const SizedBox(width: 6),
                        Icon(Icons.attach_file_rounded,
                            size: 14, color: c.muted, semanticLabel: 'Bill attached'),
                      ],
                      if (entry.syncState != SyncState.synced) ...[
                        const SizedBox(width: 6),
                        Icon(Icons.cloud_upload_outlined,
                            size: 15, color: c.warning, semanticLabel: 'Not synced yet'),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (waiting)
              Text('Waiting', style: TextStyle(fontSize: 14, color: c.warning))
            else if (entry.amount != null)
              Text(
                '${entry.isIncome ? '+' : ''}${money(entry.amount!)}',
                style: display(18, entry.isIncome ? c.income : c.ink),
              ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title, message;
  final Widget? action;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: context.tf.muted),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: context.tf.ink)),
            const SizedBox(height: 4),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 16, height: 1.35, color: context.tf.muted)),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      );
}

/// A choice in a row of choices.
class TfChip extends StatelessWidget {
  final String label;
  final bool selected;
  final IconData? icon;
  final VoidCallback onTap;
  const TfChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.tf;
    final color = selected ? c.onAccent : c.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.accent : c.card,
        shape: StadiumBorder(
            side: BorderSide(color: selected ? c.accent : c.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: 6),
                ],
                Text(label,
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w500, color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A bar that grows to [value], from 0 to 1.
class GrowBar extends StatelessWidget {
  final double value;
  final Color color;
  final Color? track;
  final double height;
  const GrowBar({
    super.key,
    required this.value,
    required this.color,
    this.track,
    this.height = 8,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Container(
          height: height,
          color: track ?? context.tf.canvas,
          alignment: AlignmentDirectional.centerStart,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
            duration: context.reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => FractionallySizedBox(
              widthFactor: v,
              child: Container(
                decoration: BoxDecoration(
                    color: color, borderRadius: BorderRadius.circular(height)),
              ),
            ),
          ),
        ),
      );
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// A bottom sheet with a title that stays above the keyboard.
Future<T?> showTfSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: display(24, context.tf.ink)),
                const SizedBox(height: 18),
                builder(context),
              ],
            ),
          ),
        ),
      ),
    );

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: context.tf.danger),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// Money typed by hand: commas may be grouping or, on some keyboards, the only
/// decimal key, so they stay in the field and [parseAmount] decides.
List<TextInputFormatter> amountInput({bool signed = false}) => [
      FilteringTextInputFormatter.allow(
          RegExp('^${signed ? '-?' : ''}[\\d.,]{0,16}')),
    ];

/// "1,250", "1,00,000" and "1250.50" as well as "12,50" and "1.250,50".
double? parseAmount(String text) {
  final clean = text.trim();
  final comma = clean.lastIndexOf(','), dot = clean.lastIndexOf('.');
  String number;
  if (comma != -1 && dot != -1) {
    // Whichever comes last is the decimal.
    number = comma > dot
        ? clean.replaceAll('.', '').replaceAll(',', '.')
        : clean.replaceAll(',', '');
  } else if (RegExp(r'^-?[1-9]\d*,\d{3}$').hasMatch(clean) ||
      RegExp(r'^-?[1-9]\d{0,2}([.,]\d{2,3})*[.,]\d{3}$')
          .hasMatch(clean)) {
    number = clean.replaceAll(RegExp('[.,]'), ''); // only thousands
  } else {
    number = clean.replaceAll(',', '.');
  }
  final value = double.tryParse(number);
  if (value == null || value.abs() >= 1e10) return null;
  return (value * 100).roundToDouble() / 100;
}
