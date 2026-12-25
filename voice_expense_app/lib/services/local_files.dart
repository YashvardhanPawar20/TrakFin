import 'dart:io';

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
    } on FileSystemException {
      // Already gone.
    }
  }
}
