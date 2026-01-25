import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import '../models/capture_event.dart';

class IsarService {
  static IsarService? _instance;
  static Isar? _db;
  
  IsarService._();
  
  factory IsarService() {
    _instance ??= IsarService._();
    return _instance!;
  }

  Future<Isar> get db async {
    if (_db != null && _db!.isOpen) {
      return _db!;
    }
    _db = await _openDB();
    return _db!;
  }

  Future<Isar> _openDB() async {
    // Check if already open
    if (Isar.instanceNames.isNotEmpty) {
      final existingInstance = Isar.getInstance();
      if (existingInstance != null) {
        return existingInstance;
      }
    }
    
    final dir = await getApplicationDocumentsDirectory();
    return await Isar.open(
      [CaptureEventSchema],
      directory: dir.path,
      inspector: true,
    );
  }

  Future<int> saveCapture(CaptureEvent capture) async {
    final isar = await db;
    return await isar.writeTxn(() async {
      return await isar.captureEvents.put(capture);
    });
  }

  Future<List<CaptureEvent>> getAllCaptures() async {
    final isar = await db;
    return await isar.captureEvents.where().sortByCreatedAtDesc().findAll();
  }

  Future<List<CaptureEvent>> getPendingSyncCaptures() async {
    final isar = await db;
    return await isar.captureEvents
        .filter()
        .syncStateEqualTo(SyncState.pending)
        .findAll();
  }

  Future<List<CaptureEvent>> getCapturesByStatus(CaptureStatus status) async {
    final isar = await db;
    return await isar.captureEvents
        .filter()
        .statusEqualTo(status)
        .findAll();
  }

  Future<void> updateCapture(int id, void Function(CaptureEvent) update) async {
    final isar = await db;
    await isar.writeTxn(() async {
      final capture = await isar.captureEvents.get(id);
      if (capture != null) {
        update(capture);
        await isar.captureEvents.put(capture);
      }
    });
  }

  Future<CaptureEvent?> getCapture(int id) async {
    final isar = await db;
    return await isar.captureEvents.get(id);
  }

  Future<void> attachBill(int id, String imagePath) async {
    final isar = await db;
    await isar.writeTxn(() async {
      final capture = await isar.captureEvents.get(id);
      if (capture != null) {
        capture.imagePath = imagePath;
        await isar.captureEvents.put(capture);
      }
    });
  }

  Future<void> deleteCapture(int id) async {
    final isar = await db;
    await isar.writeTxn(() async {
      await isar.captureEvents.delete(id);
    });
  }
}
