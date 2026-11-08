import 'dart:async';
import 'package:flutter/widgets.dart';

/// Lifecycle-aware periodic poller with overlap protection.
/// Automatically pauses when the app moves to background (`paused`, `inactive`,
/// `detached`, `hidden`) and triggers an immediate refresh + resumes polling
/// when the app returns to `resumed`.
class AppLifecyclePoller with WidgetsBindingObserver {
  AppLifecyclePoller({
    required this.interval,
    required this.onPoll,
    this.immediate = false,
  });

  final Duration interval;
  final Future<void> Function() onPoll;
  final bool immediate;

  Timer? _timer;
  bool _inFlight = false;
  bool _started = false;
  bool _disposed = false;

  bool get isRunning => _timer?.isActive ?? false;

  void start() {
    if (_disposed || _started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _startTimer();
    if (immediate) {
      unawaited(triggerNow());
    }
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    if (_started) {
      WidgetsBinding.instance.removeObserver(this);
      _started = false;
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    stop();
  }

  Future<void> triggerNow() async {
    if (_disposed || _inFlight) return;
    _inFlight = true;
    try {
      await onPoll();
    } catch (_) {
      // Callbacks handle their own error state.
    } finally {
      _inFlight = false;
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (_disposed) return;
    _timer = Timer.periodic(interval, (_) {
      unawaited(triggerNow());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_disposed || !_started) return;
    switch (state) {
      case AppLifecycleState.resumed:
        _startTimer();
        unawaited(triggerNow());
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        _timer?.cancel();
        _timer = null;
        break;
    }
  }
}
