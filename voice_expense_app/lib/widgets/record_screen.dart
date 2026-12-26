import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/category_style.dart';
import '../models/spending.dart';
import '../services/capture_controller.dart';
import '../theme/app_theme.dart';
import 'entry_sheets.dart';

/// Set when the home-screen widget's mic is tapped. Whoever starts the recorder
/// clears it.
final ValueNotifier<bool> voiceRequested = ValueNotifier(false);

const recorderRoute = 'recorder';

/// Open the recorder, growing out of the mic button.
///
/// With a [controller] that is already recording it carries on from there.
Future<void> openRecorder(BuildContext context, {CaptureController? controller}) {
  if (controller == null) HapticFeedback.mediumImpact();
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder(
      settings: const RouteSettings(name: recorderRoute),
      transitionDuration: context.reduceMotion || controller != null
          ? Duration.zero
          : const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => RecordScreen(controller: controller),
      transitionsBuilder: (_, animation, _, child) => AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (_, child) => ClipPath(
          clipper: _FromMic(Curves.easeInOutCubic.transform(animation.value)),
          child: child,
        ),
      ),
    ),
  );
}

/// One press of the mic button. It listens from the moment the finger lands, so
/// no words are lost. Held, it finishes on release, and sliding up cancels.
/// After a quick tap it goes on hands-free.
class MicPress {
  /// With less heard than this it was a tap, or the mic was slow to start.
  /// Either way there is nothing to save yet, so it goes on hands-free.
  static const minHeard = Duration(milliseconds: 500);
  static const cancelDistance = 120.0;

  MicPress(this._context, {CaptureController? controller})
      : _capture = controller ?? CaptureController() {
    HapticFeedback.mediumImpact();
    // An overlay, because opening a page would cancel the touch.
    _overlay = OverlayEntry(
      builder: (context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: context.reduceMotion ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOutCubic,
        builder: (_, t, child) =>
            ClipPath(clipper: _FromMic(t), child: child),
        child: RecordScreen(controller: _capture, letGo: _letGo),
      ),
    );
    Overlay.of(_context, rootOverlay: true).insert(_overlay);
    _capture.addListener(_onChange);
    _capture.start();
  }

  final BuildContext _context;
  final CaptureController _capture;
  final _letGo = ValueNotifier(LetGo.finishes);
  final _finished = Completer<void>();
  late final OverlayEntry _overlay;
  bool _released = false;
  bool _covering = true;

  /// Completes when the recorder has closed.
  Future<void> get finished => _finished.future;

  void move(double upwards) => _letGo.value =
      upwards > cancelDistance ? LetGo.cancels : LetGo.finishes;

  /// The recording ended by itself, or the mic isn't allowed.
  void _onChange() {
    if (_capture.phase != CapturePhase.idle &&
        _capture.phase != CapturePhase.recording) {
      _end(LetGo.finishes); // nobody let go, so never a cancel
    }
  }

  Future<void> release() => _end(_letGo.value);

  Future<void> _end(LetGo action) async {
    if (_released) return;
    _released = true;
    _capture.removeListener(_onChange);
    try {
      if (action == LetGo.cancels) {
        _removeOverlay();
        await _capture.cancel();
        return;
      }
      if (_capture.phase == CapturePhase.recording &&
          (_capture.recorded >= minHeard || !_context.mounted)) {
        unawaited(_capture.stop());
      }
      if (!_context.mounted) return;
      final closed = openRecorder(_context, controller: _capture);
      // The page has to be drawn before what covers it goes away.
      WidgetsBinding.instance.addPostFrameCallback((_) => _removeOverlay());
      await closed;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    } finally {
      // Not while the controller is still telling its listeners.
      await Future<void>.value();
      _removeOverlay();
      _capture.dispose();
      _finished.complete();
    }
  }

  void _removeOverlay() {
    // `mounted` only changes with the next frame.
    if (_covering) _overlay.remove();
    _covering = false;
  }
}

enum LetGo { finishes, cancels }

class _FromMic extends CustomClipper<Path> {
  final double t;
  const _FromMic(this.t);

  @override
  Path getClip(Size size) {
    final center = Offset(size.width / 2, size.height - 56);
    final reach = math.sqrt(size.width * size.width + size.height * size.height);
    return Path()
      ..addOval(Rect.fromCircle(center: center, radius: 34 + reach * t));
  }

  @override
  bool shouldReclip(_FromMic old) => old.t != t;
}

class RecordScreen extends StatefulWidget {
  /// Supplied in tests; otherwise the screen makes one and starts it.
  final CaptureController? controller;

  /// Set while the mic button is held: what letting go will do.
  final ValueListenable<LetGo>? letGo;
  const RecordScreen({super.key, this.controller, this.letGo});

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen>
    with WidgetsBindingObserver {
  late final CaptureController _capture =
      widget.controller ?? CaptureController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _capture.addListener(_changed);
    voiceRequested.addListener(_onVoiceRequested);
    if (widget.controller == null) _capture.start();
  }

  void _onVoiceRequested() {
    // While the last note is being understood, this waits for _changed.
    if (!voiceRequested.value || _capture.phase == CapturePhase.thinking) return;
    voiceRequested.value = false;
    _capture.start(); // does nothing if it is already listening
  }

  void _changed() {
    if (_capture.phase == CapturePhase.done) HapticFeedback.lightImpact();
    setState(() {});
    if (voiceRequested.value) scheduleMicrotask(_afterChange);
  }

  void _afterChange() {
    if (mounted) _onVoiceRequested();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Keep what was said if the phone locks or a call comes in.
    if (state == AppLifecycleState.paused) _capture.stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _capture.removeListener(_changed);
    voiceRequested.removeListener(_onVoiceRequested);
    if (widget.controller == null) _capture.dispose();
    super.dispose();
  }

  void _close() => Navigator.pop(context);

  @override
  Widget build(BuildContext context) {
    final phase = _capture.phase;
    // Marigold in both themes: this screen is always the same moment.
    const ink = TfColors.indigo;
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.dark,
      child: PopScope(
        canPop: phase != CapturePhase.thinking,
        onPopInvokedWithResult: (_, _) => _capture.cancel(),
        child: Scaffold(
          backgroundColor: TfColors.marigold,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: ink),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: KeyedSubtree(
                    key: ValueKey(phase),
                    child: switch (phase) {
                      CapturePhase.idle => _starting(),
                      CapturePhase.recording => _recording(),
                      CapturePhase.thinking => _thinking(),
                      CapturePhase.done => _done(),
                      CapturePhase.savedForLater => _message(
                          'Saved for later',
                          _capture.needsSignIn
                              ? 'Your recording is safe on this phone. Sign in '
                                  "and we'll fill in the details."
                              : "Your recording is safe on this phone. We'll "
                                  'fill in the details as soon as the server '
                                  'can be reached.',
                          'Done',
                          _close,
                        ),
                      CapturePhase.denied => _message(
                          'TrakFin needs the mic',
                          'Allow microphone access to log spending by voice. '
                              'You can still add entries by hand.',
                          'Open settings',
                          () {
                            openAppSettings();
                            _close();
                          },
                        ),
                      CapturePhase.failed => _message(
                          "That didn't record",
                          'Another app may be using the microphone.',
                          'Try again',
                          _capture.start,
                        ),
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Never the listening screen: words said now would be lost.
  Widget _starting() => Center(
        child: Text('Turning on the mic', style: display(26, TfColors.indigo)),
      );

  Widget _recording() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 28),
          Text(
              _capture.paused
                  ? 'Hold on a\nmoment'
                  : 'What did\nyou spend?',
              style: display(46, TfColors.indigo)),
          const SizedBox(height: 14),
          Text(
            _capture.paused
                ? 'Another app is using the sound.\nRepeat the last part after this.'
                : '"Coffee 250 from HDFC"\n"Got 500 from Rahul in cash"',
            style: const TextStyle(fontSize: 18, height: 1.5),
          ),
          Expanded(
            child: Center(
              child: SizedBox(
                height: 150,
                width: double.infinity,
                child: Semantics(
                  label: _capture.paused ? 'Paused' : 'Listening',
                  child: CustomPaint(painter: _Waveform(_capture.levels)),
                ),
              ),
            ),
          ),
          if (widget.letGo case final letGo?)
            ValueListenableBuilder(
              valueListenable: letGo,
              builder: (_, action, _) => _held(action),
            )
          else ...[
            _InkButton(label: "That's it", onPressed: _capture.stop),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () async {
                await _capture.cancel();
                if (mounted) _close();
              },
              style: TextButton.styleFrom(foregroundColor: TfColors.indigo),
              child: const Text('Cancel'),
            ),
          ],
        ],
      );

  /// Sits above the finger, which covers the bottom of the screen.
  Widget _held(LetGo action) => Padding(
        padding: const EdgeInsets.only(bottom: 96),
        child: Column(
          children: [
            Text(
              action == LetGo.cancels ? 'Let go to cancel' : "Let go when you're done",
              textAlign: TextAlign.center,
              style: display(24, TfColors.indigo),
            ),
            const SizedBox(height: 8),
            Text(
              action == LetGo.cancels
                  ? 'Slide back down to keep it'
                  : 'Slide up to cancel',
              style: const TextStyle(fontSize: 17),
            ),
          ],
        ),
      );

  Widget _thinking() => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 44,
              height: 44,
              child: CircularProgressIndicator(
                  strokeWidth: 5, color: TfColors.indigo),
            ),
            const SizedBox(height: 26),
            Text('Writing it down', style: display(28, TfColors.indigo)),
          ],
        ),
      );

  Widget _done() {
    final entry = _capture.entry!;
    final amount = entry.amount ?? 0;
    final style = CategoryStyle.of(entry.category);
    final fixing = amount == 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: context.reduceMotion ? 1 : 0.86, end: 1),
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutBack,
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                      color: style.color,
                      borderRadius: BorderRadius.circular(18)),
                  child: Icon(style.icon, color: Colors.white, size: 26),
                ),
                const SizedBox(height: 22),
                Text(
                  fixing
                      ? "Didn't catch the amount"
                      : '${entry.isIncome ? '+' : ''}${money(amount)}',
                  style: display(
                      fixing ? 28 : 48,
                      entry.isIncome
                          ? TfColors.light.income
                          : TfColors.indigo),
                ),
                const SizedBox(height: 8),
                Text(entry.rawText ?? '',
                    style: const TextStyle(
                        fontSize: 21, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(
                  [
                    entry.category ?? 'General',
                    if (entry.isIncome && entry.paidBy != null)
                      'from ${entry.paidBy}',
                    ?entry.paymentSource,
                  ].join('  ·  '),
                  style: TextStyle(fontSize: 17, color: TfColors.light.muted),
                ),
              ],
            ),
          ),
        ),
        const Spacer(),
        _InkButton(
          label: fixing ? 'Add the amount' : 'Done',
          onPressed: () {
            final host = Navigator.of(context).context;
            _close();
            if (fixing) showEntryForm(host, entry: entry);
          },
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: _capture.start,
          style: TextButton.styleFrom(foregroundColor: TfColors.indigo),
          child: const Text('Add another'),
        ),
      ],
    );
  }

  Widget _message(
          String title, String body, String action, VoidCallback onPressed) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          Text(title, style: display(36, TfColors.indigo)),
          const SizedBox(height: 12),
          Text(body, style: const TextStyle(fontSize: 18, height: 1.4)),
          const Spacer(),
          _InkButton(label: action, onPressed: onPressed),
          if (action != 'Done')
            TextButton(
              onPressed: _close,
              style: TextButton.styleFrom(foregroundColor: TfColors.indigo),
              child: const Text('Not now'),
            ),
        ],
      );
}

class _InkButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  const _InkButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: TfColors.indigo,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(64),
          textStyle: const TextStyle(
              fontFamily: 'Anek', fontSize: 20, fontWeight: FontWeight.w600),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        ),
        child: Text(label),
      );
}

class _Waveform extends CustomPainter {
  final ValueNotifier<List<double>> levels;
  _Waveform(this.levels) : super(repaint: levels);

  @override
  void paint(Canvas canvas, Size size) {
    final values = levels.value;
    final step = size.width / values.length;
    final paint = Paint()
      ..color = TfColors.indigo
      ..strokeCap = StrokeCap.round
      ..strokeWidth = step * 0.52;
    for (var i = 0; i < values.length; i++) {
      final half = 2 + values[i] * (size.height / 2 - step);
      final x = step * (i + 0.5);
      canvas.drawLine(Offset(x, size.height / 2 - half),
          Offset(x, size.height / 2 + half), paint);
    }
  }

  @override
  bool shouldRepaint(_Waveform old) => old.levels != levels;
}
