import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../models/capture_event.dart';
import '../models/category_style.dart';
import '../models/spending.dart';
import '../repositories/capture_repository.dart';
import '../services/local_files.dart';
import '../services/notification_service.dart';
import '../services/preferences_service.dart';
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import 'ui.dart';

/// Add an entry by hand, or edit [entry].
Future<void> showEntryForm(BuildContext context, {CaptureEvent? entry}) =>
    showTfSheet(
      context,
      title: entry == null ? 'Add an expense' : 'Edit entry',
      builder: (_) => _EntryForm(entry: entry, host: context),
    );

class _EntryForm extends StatefulWidget {
  final CaptureEvent? entry;
  final BuildContext host;
  const _EntryForm({this.entry, required this.host});

  @override
  State<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<_EntryForm> {
  final _prefs = PreferencesService();
  late final _title = TextEditingController(
      text: widget.entry?.needsTranscription ?? false
          ? ''
          : widget.entry?.rawText);
  late final _amount = TextEditingController(text: _plain(widget.entry?.amount));
  late final _category = TextEditingController(text: widget.entry?.category);
  late String _source = _prefs.primaryPaymentSource;
  String? _error;

  static String _plain(double? v) =>
      v == null ? '' : (v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2));

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _category.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final amount = parseAmount(_amount.text);
    if (title.isEmpty || amount == null || amount <= 0) {
      setState(() => _error = title.isEmpty
          ? 'Add a short description'
          : 'Enter an amount above zero');
      return;
    }
    final repository = CaptureRepository();
    final category =
        _category.text.trim().isEmpty ? 'General' : _category.text.trim();
    Navigator.pop(context);
    if (widget.entry == null) {
      final saved = await repository.saveManual(
        title: title,
        amount: amount,
        category: category,
        paymentSource: _source,
      );
      await NotificationService().scheduleBillReminder(
          expenseTitle: title, amount: amount, captureId: saved.id);
    } else {
      await repository.updateCapture(widget.entry!.id,
          title: title, amount: amount, category: category);
    }
    SyncService().syncPendingCaptures();
    if (widget.host.mounted) {
      toast(widget.host,
          widget.entry == null ? '${money(amount)} added' : 'Entry updated');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.tf;
    final sources = {
      'Cash',
      ..._prefs.accounts.map((a) => a['name'] as String),
      _source,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _amount,
          autofocus: widget.entry == null,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: amountInput(),
          style: display(34, c.ink),
          decoration: InputDecoration(
            labelText: 'Amount',
            prefixText: '${PreferencesService.getSymbol(_prefs.currency)} ',
            prefixStyle: display(34, c.muted),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _title,
          inputFormatters: [LengthLimitingTextInputFormatter(200)],
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
              labelText: 'What was it for?', hintText: 'Coffee at Starbucks'),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _category,
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'Category'),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final name in CategoryStyle.suggestions)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TfChip(
                    label: name,
                    icon: CategoryStyle.of(name).icon,
                    selected: _category.text == name,
                    onTap: () => setState(() => _category.text = name),
                  ),
                ),
            ],
          ),
        ),
        if (widget.entry == null) ...[
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _source,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Paid from'),
            items: [
              for (final s in sources)
                DropdownMenuItem(
                    value: s, child: Text(s, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _source = v!),
          ),
        ],
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_error!, style: TextStyle(fontSize: 15, color: c.danger)),
          ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _save,
          child: Text(widget.entry == null ? 'Add expense' : 'Save changes'),
        ),
      ],
    );
  }
}

/// Details of one entry, with its bill, edit and delete actions.
Future<void> showEntryDetails(BuildContext context, CaptureEvent entry) {
  final bill = entry.imagePath;
  return showTfSheet(
    context,
    title: entry.needsTranscription ? 'Voice note' : entry.rawText ?? 'Entry',
    builder: (sheet) {
      final c = sheet.tf;
      Widget row(String label, String value) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                    width: 104,
                    child: Text(label,
                        style: TextStyle(fontSize: 16, color: c.muted))),
                Expanded(
                    child: Text(value,
                        style: TextStyle(fontSize: 16, color: c.ink))),
              ],
            ),
          );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (entry.amount != null)
            Text(
              '${entry.isIncome ? '+' : ''}${money(entry.amount!)}',
              style: display(40, entry.isIncome ? c.income : c.ink),
            ),
          if (entry.needsTranscription)
            Text(
              "Your recording is safe on this phone. It'll be filled in when "
              'the server can be reached, or you can type it in now.',
              style: TextStyle(fontSize: 16, height: 1.4, color: c.muted),
            ),
          const SizedBox(height: 10),
          if (!entry.needsTranscription) ...[
            row('Category', entry.category ?? 'General'),
            if (entry.merchant?.isNotEmpty ?? false)
              row(entry.isIncome ? 'Source' : 'Merchant', entry.merchant!),
            if (entry.paidBy != null) row('From', entry.paidBy!),
            if (entry.relatedExpenseNote != null)
              row('Note', entry.relatedExpenseNote!),
            if (entry.paymentSource != null)
              row(entry.isIncome ? 'Paid into' : 'Paid from',
                  entry.paymentSource!),
          ],
          row('When', DateFormat('EEE d MMM, h:mm a').format(entry.createdAt)),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(sheet);
              bill == null
                  ? showAddBill(context, entry)
                  : _viewBill(context, bill);
            },
            icon: Icon(bill == null
                ? Icons.add_a_photo_outlined
                : Icons.receipt_long_rounded),
            label: Text(bill == null ? 'Add bill' : 'View bill'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(sheet);
                    _delete(context, entry);
                  },
                  style: OutlinedButton.styleFrom(foregroundColor: c.danger),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Delete'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(sheet);
                    showEntryForm(context, entry: entry);
                  },
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('Edit'),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}

Future<void> _delete(BuildContext context, CaptureEvent entry) async {
  final account = PreferencesService()
      .accounts
      .where((a) => a['id'] == entry.balanceAccount)
      .firstOrNull;
  final sure = await confirm(
    context,
    title: 'Delete this entry?',
    message: account == null
        ? '"${entry.rawText}" will be removed.'
        : '"${entry.rawText}" will be removed and your '
            '${account['name']} balance corrected.',
    action: 'Delete',
  );
  if (!sure) return;
  await CaptureRepository().deleteCapture(entry.id);
  await NotificationService().cancelBillReminder(entry.id);
  SyncService().syncPendingCaptures();
  if (context.mounted) toast(context, 'Entry deleted');
}

Future<void> _viewBill(BuildContext context, String saved) async {
  final path = await localFile(saved);
  if (!context.mounted) return;
  await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: InteractiveViewer(
                child: Image.file(
                  File(path),
                  errorBuilder: (_, _, _) => const EmptyState(
                    icon: Icons.broken_image_outlined,
                    title: "Can't open this bill",
                    message: 'The photo is no longer on this phone.',
                  ),
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
}

/// Take or choose a photo of the bill. With no [entry] this only previews it.
Future<void> showAddBill(BuildContext context, CaptureEvent? entry) async {
  final source = await showTfSheet<ImageSource>(
    context,
    title: 'Add bill',
    builder: (context) => Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => Navigator.pop(context, ImageSource.camera),
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Camera'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => Navigator.pop(context, ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Gallery'),
          ),
        ),
      ],
    ),
  );
  if (source == null) return;
  try {
    final photo = await ImagePicker()
        .pickImage(source: source, maxWidth: 2000, imageQuality: 85);
    if (photo == null) return;
    if (entry != null) {
      // The picker's copy lives in a cache the system may empty.
      final dir = await getApplicationDocumentsDirectory();
      final path = '${dir.path}/bill_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await File(photo.path).copy(path);
      await CaptureRepository().attachBill(entry.id, path);
      await NotificationService().cancelBillReminder(entry.id);
    }
    if (context.mounted) toast(context, 'Bill attached');
  } on PlatformException {
    if (context.mounted) {
      toast(context, 'Allow camera and photo access in Settings to add bills');
    }
  }
}
