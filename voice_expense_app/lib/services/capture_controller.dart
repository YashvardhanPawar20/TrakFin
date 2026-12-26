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
  bool _starting = false;
  bool _cancelled = false;
  final _clock = Stopwatch();

  /// The latest start, stop or cancel. The recorder is needed until it ends.
  Future<void> _work = Future.value();

  /// How long the mic has really been listening.
  Duration get recorded => _clock.elapsed;

  void _set(CapturePhase value) {
    if (_disposed) return;
    phase = value;
    notifyListeners();
  }

  Future<void> start() async {
    if (_starting ||
        phase == CapturePhase.recording ||
        phase == CapturePhase.thinking) {
      return;
    }
    _starting = true;
    await (_work = _start());
  }

  Future<void> _start() async {
    _set(CapturePhase.idle); // before the finished entry on screen goes away
    entry = null;
    paused = needsSignIn = false;
    _path = null;
    _cancelled = false;
    _clock
      ..stop()
      ..reset();
    levels.value = List.filled(barCount, 0);
    try {
      if (!await _recorder.hasPermission()) return _set(CapturePhase.denied);
      final dir = await getApplicationDocumentsDirectory();
      if (_disposed || _cancelled) return;
      await _recorder.start(
        const RecordConfig(
          numChannels: 1,
          // Music stops while recording; after a notification sound we go on.
          audioInterruption: AudioInterruptionMode.pauseResume,
        ),
        path: _path =
            '${dir.path}/capture_${DateTime.now().millisecondsSinceEpoch}.m4a',
      );
      // Given up on while the mic was starting.
      if (_disposed || _cancelled) return await _discard();
      _clock.start();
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
    } finally {
      _starting = false;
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
    await (_work = _stop());
  }

  Future<void> _stop() async {
    _set(CapturePhase.thinking);
    try {
      await _stopListening();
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

  /// Throws the recording away, also while the mic is still starting.
  Future<void> cancel() async {
    if (_starting) {
      _cancelled = true;
      return _work;
    }
    if (phase != CapturePhase.recording) return;
    await (_work = _cancel());
  }

  Future<void> _cancel() async {
    _set(CapturePhase.idle);
    try {
      await _stopListening();
    } catch (e) {
      debugPrint('Recorder: $e');
    }
    await _discard();
  }

  Future<void> _discard() async {
    try {
      await _recorder.cancel();
    } catch (e) {
      debugPrint('Recording failed to cancel: $e');
    }
    try {
      final file = File(_path!);
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('Recording failed to delete: $e');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _limit?.cancel();
    _paused?.cancel();
    _state?.cancel();
    _amplitude?.cancel();
    // A recording that is still being saved must not lose its recorder.
    _work.whenComplete(_recorder.dispose);
    levels.dispose();
    super.dispose();
  }
}
