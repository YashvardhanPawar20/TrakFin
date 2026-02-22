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
