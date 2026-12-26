import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../models/capture_event.dart';
import '../repositories/capture_repository.dart';
import 'api_service.dart';
import 'sync_service.dart';

enum CapturePhase {
  idle,
  recording,
  thinking,
  done,
  savedForLater,
  denied,
  failed,
}

/// One voice capture from tap to saved entry.
class CaptureController extends ChangeNotifier {
  static const barCount = 27;
  static const maxLength = Duration(minutes: 2);

  final AudioRecorder _recorder = AudioRecorder();
  final CaptureRepository _repository = CaptureRepository();
  final SyncService _sync = SyncService();

  CapturePhase phase = CapturePhase.idle;
  CaptureEvent? entry;

  /// Another app has the sound for a moment, so nothing is being heard.
  bool paused = false;

  /// Saved for later because nobody is signed in.
  bool needsSignIn = false;
  String? _path;

  /// Recent loudness, 0 to 1, newest last. Drives the waveform.
  final ValueNotifier<List<double>> levels = ValueNotifier(
    List.filled(barCount, 0),
  );

  StreamSubscription<Amplitude>? _amplitude;
  StreamSubscription<RecordState>? _state;
  Timer? _limit;
  Timer? _paused;
  bool _disposed = false;

  void _set(CapturePhase value) {
    if (_disposed) return;
    phase = value;
    notifyListeners();
  }

  Future<void> start() async {
    if (phase == CapturePhase.recording || phase == CapturePhase.thinking)
      return;
    _set(CapturePhase.idle); // before the finished entry on screen goes away
    entry = null;
    paused = needsSignIn = false;
    _path = null;
    levels.value = List.filled(barCount, 0);
    try {
      if (!await _recorder.hasPermission()) return _set(CapturePhase.denied);
      final dir = await getApplicationDocumentsDirectory();
      if (_disposed) return;
      await _recorder.start(
        const RecordConfig(
          numChannels: 1,
          // Music stops while recording; after a notification sound we go on.
          audioInterruption: AudioInterruptionMode.pauseResume,
        ),
        path: _path =
            '${dir.path}/capture_${DateTime.now().millisecondsSinceEpoch}.m4a',
      );
      _amplitude = _recorder
          .onAmplitudeChanged(const Duration(milliseconds: 80))
          .listen((a) => _addLevel(a.current));
      _state = _recorder.onStateChanged().listen((s) {
        _paused?.cancel();
        paused = s == RecordState.pause;
        // Another app kept the sound, so nothing more would be heard.
        if (paused) _paused = Timer(const Duration(seconds: 4), stop);
        // The system ended it: keep what was said up to then.
        if (s == RecordState.stop) unawaited(stop());
        if (!_disposed) notifyListeners();
      }, onError: (Object e) => debugPrint('Recorder: $e'));
      _limit = Timer(maxLength, stop);
      _set(CapturePhase.recording);
    } catch (e) {
      debugPrint('Recording failed to start: $e');
      _set(CapturePhase.failed);
    }
  }

  void _addLevel(double decibels) {
    if (_disposed) return;
    // Speech sits roughly between -45 and -5 dBFS.
    final level = decibels.isFinite
        ? ((decibels + 45) / 40).clamp(0.0, 1.0)
        : 0.0;
    levels.value = [...levels.value.skip(1), math.sqrt(level)];
  }

  Future<void> _stopListening() async {
    _limit?.cancel();
    _paused?.cancel();
    await _state?.cancel();
    await _amplitude?.cancel();
    _amplitude = null;
  }

  Future<void> stop() async {
    if (phase != CapturePhase.recording) return;
    _set(CapturePhase.thinking);
    await _stopListening();
    try {
      // If the system already stopped it, the recorder has forgotten the path.
      final path = await _recorder.stop() ?? _path;
      if (path == null || !await File(path).exists()) {
        return _set(CapturePhase.failed);
      }
      // Stored before any network call, so the recording is safe either way.
      entry = await _repository.saveRecording(path);
    } catch (e) {
      debugPrint('Recording failed to save: $e');
      return _set(CapturePhase.failed);
    }
    try {
      if (!await _sync.isOnline()) return _set(CapturePhase.savedForLater);
      entry = await _sync.transcribe(entry!) ?? entry;
      _set(CapturePhase.done);
    } catch (e) {
      debugPrint('Transcription failed: $e');
      needsSignIn = e is ApiException && e.statusCode == 401;
      _set(CapturePhase.savedForLater);
    } finally {
      unawaited(_sync.syncPendingCaptures());
    }
  }

  Future<void> cancel() async {
    if (phase != CapturePhase.recording) return;
    _set(CapturePhase.idle);
    await _stopListening();
    await _recorder.cancel();
  }

  @override
  void dispose() {
    _disposed = true;
    _limit?.cancel();
    _paused?.cancel();
    _state?.cancel();
    _amplitude?.cancel();
    _recorder.dispose();
    levels.dispose();
    super.dispose();
  }
}
