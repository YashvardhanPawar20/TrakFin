import 'package:flutter/material.dart';
import '../models/capture_event.dart';

class CaptureCard extends StatelessWidget {
  final CaptureEvent capture;
  final VoidCallback onAttachBill;

  const CaptureCard({
    super.key,
    required this.capture,
    required this.onAttachBill,
  });

  @override
  Widget build(BuildContext context) {
    final hasBill = capture.imagePath != null;
    final isSynced = capture.syncState == SyncState.synced;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(context).primaryColor.withValues(alpha: 0.2),
            ),
          ),
          child: Icon(
            hasBill ? Icons.receipt : Icons.mic_none,
            color: hasBill ? Colors.orange : Theme.of(context).primaryColor,
          ),
        ),
        title: Text(
          capture.rawText ?? "Audio Capture",
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4.0),
          child: Row(
            children: [
              Flexible(
                child: Text(
                  capture.createdAt.toLocal().toString().split('.')[0],
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                    fontSize: 12,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!isSynced) ...[
                const SizedBox(width: 8),
                const Icon(Icons.cloud_upload_outlined, size: 12, color: Colors.grey),
                const SizedBox(width: 4),
                const Text(
                  "Pending Sync",
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ]
            ],
          ),
        ),
        trailing: IconButton(
          icon: Icon(
            Icons.attach_file,
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
          ),
          onPressed: onAttachBill,
        ),
      ),
    );
  }
}
