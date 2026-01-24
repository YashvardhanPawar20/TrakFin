import 'package:isar/isar.dart';

part 'capture_event.g.dart';

@collection
class CaptureEvent {
  Id id = Isar.autoIncrement; // you can also use id = null to auto increment

  String? rawText; // For typed or transcribed text
  String? audioPath; // Path to local audio file
  String? imagePath; // Path to local bill image
  
  // Structured Data (AI Extracted)
  double? amount;
  String? currency;
  String? category;
  String? merchant;
  String? paymentSource; // Bank, Wallet, Cash, Credit, etc.

  late DateTime createdAt;

  @enumerated
  late CaptureStatus status;

  @enumerated
  late SyncState syncState;
}

enum CaptureStatus {
  captured, // Raw input saved
  parsed,   // AI has extracted structured data
  synced,   // Successfully sent to backend
  archived, // Done
}

enum SyncState {
  pending,
  synced,
  failed,
}
