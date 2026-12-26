import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';
import '../models/capture_event.dart';

class IsarService {
  static IsarService? _instance;
  static Isar? _db;
  static Completer<Isar>? _dbCompleter;
  
  IsarService._();
  
  factory IsarService() {
    _instance ??= IsarService._();
    return _instance!;
  }

  Future<Isar> get db async {
    // Check if existing instance is available and open
    if (Isar.instanceNames.isNotEmpty) {
      final existingInstance = Isar.getInstance();
      if (existingInstance != null && existingInstance.isOpen) {
        _db = existingInstance;
        return _db!;
      }
    }
    
    // If we have a cached reference and it's open, use it
    if (_db != null && _db!.isOpen) {
      return _db!;
    }
    
    // If initialization is in progress, wait for it
    if (_dbCompleter != null && !_dbCompleter!.isCompleted) {
      return _dbCompleter!.future;
    }
    
    // Start initialization
    _dbCompleter = Completer<Isar>();
    
    try {
      _db = await _openDB();
      _dbCompleter!.complete(_db!);
      return _db!;
    } catch (e) {
      _dbCompleter!.completeError(e);
      _dbCompleter = null;
      rethrow;
    }
  }

  Future<Isar> _openDB() async {
    // Check if already open
    if (Isar.instanceNames.isNotEmpty) {
      final existingInstance = Isar.getInstance();
      if (existingInstance != null && existingInstance.isOpen) {
        return existingInstance;
      }
    }
    
    final dir = await getApplicationDocumentsDirectory();
    return await Isar.open(
      [CaptureEventSchema],
      directory: dir.path,
      inspector: kDebugMode,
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
    return await isar.captureEvents
        .filter()
        .isDeletedEqualTo(false)
        .sortByCreatedAtDesc()
        .findAll();
  }

  Stream<List<CaptureEvent>> watchCaptures() async* {
    final isar = await db;
    yield* isar.captureEvents
        .filter()
        .isDeletedEqualTo(false)
        .sortByCreatedAtDesc()
        .watch(fireImmediately: true);
  }

  /// Everything the server has not confirmed, including deletions.
  Future<List<CaptureEvent>> getUnsynced() async {
    final isar = await db;
    return await isar.captureEvents
        .filter()
        .not()
        .syncStateEqualTo(SyncState.synced)
        .findAll();
  }

  /// Every row, including ones waiting to be deleted on the server.
  Future<List<CaptureEvent>> getAllRows() async {
    final isar = await db;
    return await isar.captureEvents.where().findAll();
  }

  Future<void> applyRemote(List<CaptureEvent> upserts, List<int> removals) async {
    final isar = await db;
    await isar.writeTxn(() async {
      await isar.captureEvents.putAll(upserts);
      await isar.captureEvents.deleteAll(removals);
    });
  }

  Future<void> clear() async {
    final isar = await db;
    await isar.writeTxn(() => isar.captureEvents.clear());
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
