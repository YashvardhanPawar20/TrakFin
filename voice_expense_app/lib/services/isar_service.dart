import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import '../models/capture_event.dart';

class IsarService {
  late Future<Isar> db;

  IsarService() {
    db = openDB();
  }

  Future<Isar> openDB() async {
    if (Isar.instanceNames.isEmpty) {
      final dir = await getApplicationDocumentsDirectory();
      return await Isar.open(
        [CaptureEventSchema],
        directory: dir.path,
        inspector: true,
      );
    }
    return Future.value(Isar.getInstance());
  }

  Future<void> saveCapture(CaptureEvent capture) async {
    final isar = await db;
    await isar.writeTxn(() async {
      await isar.captureEvents.put(capture);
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
}
