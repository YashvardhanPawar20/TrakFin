import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/capture_event.dart';
import '../repositories/capture_repository.dart';
import '../services/preferences_service.dart';

/// Keeps a screen showing the current entries and settings.
mixin LiveCaptures<T extends StatefulWidget> on State<T> {
  /// Replaced in widget tests, where the database is unavailable.
  @visibleForTesting
  static Stream<List<CaptureEvent>> Function() source =
      () => CaptureRepository().watch();

  final PreferencesService prefs = PreferencesService();
  StreamSubscription<List<CaptureEvent>>? _subscription;

  /// Null until the first load finishes.
  List<CaptureEvent>? captures;

  @override
  void initState() {
    super.initState();
    _subscription = source().listen((c) => setState(() => captures = c));
    prefs.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _subscription?.cancel();
    prefs.removeListener(_refresh);
    super.dispose();
  }
}
