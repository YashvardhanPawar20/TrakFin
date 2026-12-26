import 'package:isar_community/isar.dart';

part 'capture_event.g.dart';

@collection
class CaptureEvent {
  Id id = Isar.autoIncrement; // you can also use id = null to auto increment

  /// Id shared with the server. Generated here so retries never duplicate.
  @Index()
  String? remoteId;

  /// Deleted locally, but the server has not been told yet.
  bool isDeleted = false;

  /// Id of the account this entry counts towards, if any.
  String? balanceAccount;

  String? rawText; // For typed or transcribed text
  String? audioPath; // Path to local audio file
  String? imagePath; // Path to local bill image
  
  // Structured Data (AI Extracted)
  double? amount;
  String? currency;
  String? category;
  String? merchant;
  String? paymentSource; // Bank, Wallet, Cash, Credit, etc.
  
  // Transaction direction
  @enumerated
  TransactionType transactionType = TransactionType.expense;
  
  // For income: who paid you
  String? paidBy; // "Rahul", "Office", "Refund", etc.
  
  // For split/contribution tracking
  String? relatedExpenseNote; // "contribution for restaurant dinner"

  late DateTime createdAt;

  @enumerated
  late CaptureStatus status;

  @enumerated
  late SyncState syncState;
  
  // Helper to check if this is income
  bool get isIncome => transactionType == TransactionType.income;
  bool get isExpense => transactionType == TransactionType.expense;

  /// What this entry does to a balance.
  @ignore
  double get signedAmount => isIncome ? (amount ?? 0) : -(amount ?? 0);

  /// Recorded, but not yet understood by the AI.
  bool get needsTranscription =>
      status == CaptureStatus.captured && audioPath != null;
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

enum TransactionType {
  expense,  // Money going out (default)
  income,   // Money coming in (salary, refunds, received from friends)
}
