import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Where a saved recording or bill is now. iOS moves the app's folder on
/// updates, so a full path saved earlier may no longer be right.
Future<String> localFile(String saved) async {
  if (await File(saved).exists()) return saved;
  final folder = await getApplicationDocumentsDirectory();
  return '${folder.path}/${saved.split('/').last}';
}

Future<void> deleteLocalFiles(Iterable<String?> saved) async {
  for (final path in saved.nonNulls) {
    try {
      await File(await localFile(path)).delete();
    } catch (_) {
      // Already gone.
    }
  }
}

/// Every recording and bill, including any whose entry is already gone.
Future<void> deleteAllCaptureFiles() async {
  final ours = RegExp(r'^(capture_\d+\.m4a|bill_\d+\.jpg)$');
  try {
    final folder = await getApplicationDocumentsDirectory();
    await for (final file in folder.list()) {
      if (file is File && ours.hasMatch(file.path.split('/').last)) {
        await deleteLocalFiles([file.path]); // one failure can't stop the rest
      }
    }
  } catch (e) {
    debugPrint('Could not delete recordings and bills: $e');
  }
}
