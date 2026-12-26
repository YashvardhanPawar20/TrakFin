import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:record_platform_interface/record_platform_interface.dart';
import 'package:voice_expense_app/services/capture_controller.dart';

/// A mic that starts and stops when the test says so.
class FakeMic extends RecordPlatform {
  final starting = Completer<void>();
  final stopping = Completer<void>();
  final calls = <String>[];
  bool cancelFails = false;
  String? path;

  @override
  Future<void> create(String recorderId) async {}
  @override
  Future<bool> hasPermission(String recorderId, {bool request = true}) async =>
      true;
  @override
  Stream<RecordState> onStateChanged(String recorderId) => const Stream.empty();
  @override
  Future<Amplitude> getAmplitude(String recorderId) async =>
      Amplitude(current: -20, max: -10);
  @override
  Future<bool> isRecording(String recorderId) async => true;
  @override
  Future<void> start(String recorderId, RecordConfig config,
      {required String path}) async {
    calls.add('start');
    await starting.future;
    File(this.path = path).writeAsStringSync('sound');
  }

  @override
  Future<String?> stop(String recorderId) async {
    calls.add('stop');
    await stopping.future;
    calls.add('stopped');
    return null;
  }

  @override
  Future<void> cancel(String recorderId) async {
    calls.add('cancel');
    if (cancelFails) throw PlatformException(code: 'gone');
  }

  @override
  Future<void> dispose(String recorderId) async => calls.add('dispose');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  late FakeMic mic;
  late CaptureController capture;

  Future<void> settle() => Future.delayed(const Duration(milliseconds: 60));

  setUp(() {
    folder = Directory.systemTemp.createTempSync('trakfin_mic');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => folder.path);
    RecordPlatform.instance = mic = FakeMic();
    capture = CaptureController();
  });
  tearDown(() => folder.deleteSync(recursive: true));

  test('cancelled while the mic is starting, nothing is kept', () async {
    capture.start();
    await settle();
    final cancelled = capture.cancel();
    mic.starting.complete();
    await cancelled;
    expect(capture.phase, CapturePhase.idle);
    expect(File(mic.path!).existsSync(), isFalse);
    capture.dispose();
    await settle();
    expect(mic.calls, containsAllInOrder(['start', 'cancel', 'dispose']));
  });

  test('closed while the mic is starting, nothing is kept', () async {
    capture.start();
    await settle();
    capture.dispose();
    mic.starting.complete();
    await settle();
    expect(File(mic.path!).existsSync(), isFalse);
    expect(mic.calls, containsAllInOrder(['start', 'cancel', 'dispose']));
  });

  test('a failing cancel still deletes the recording', () async {
    mic
      ..cancelFails = true
      ..starting.complete();
    await capture.start();
    expect(capture.phase, CapturePhase.recording);
    await capture.cancel();
    expect(capture.phase, CapturePhase.idle);
    expect(File(mic.path!).existsSync(), isFalse);
    capture.dispose();
  });

  test('closed while stopping, the recorder is kept until it is done',
      () async {
    mic.starting.complete();
    await capture.start();
    File(mic.path!).deleteSync(); // ends before the database is needed
    final stopped = capture.stop();
    await settle();
    capture.dispose();
    await settle();
    expect(mic.calls, isNot(contains('dispose')));
    mic.stopping.complete();
    await stopped;
    await settle();
    expect(mic.calls, containsAllInOrder(['stopped', 'dispose']));
  });
}
