import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class RequestAlertService {
  RequestAlertService._();

  static AudioPlayer? _player;
  static DateTime? _lastPlayedTime;

  /// Plays a distinct, ringing chime tone and provides haptic feedback
  /// when a new order arrives for a seller or a delivery request arrives for a driver.
  static Future<void> playIncomingRequestTone() async {
    final now = DateTime.now();
    // Debounce rapid triggers within 2.5 seconds
    if (_lastPlayedTime != null &&
        now.difference(_lastPlayedTime!).inMilliseconds < 2500) {
      return;
    }
    _lastPlayedTime = now;

    // 1. Dual haptic pulses for physical tactile awareness
    try {
      await HapticFeedback.heavyImpact();
      Future.delayed(const Duration(milliseconds: 180), () {
        HapticFeedback.mediumImpact();
      });
    } catch (_) {}

    // 2. Audible ringing chime sound
    try {
      _player ??= AudioPlayer();
      await _player!.stop();
      await _player!.setVolume(1.0);
      await _player!.play(AssetSource('sounds/order_alert.wav'));
    } catch (e) {
      debugPrint('Order alert audio error, falling back to system chime: $e');
      try {
        await SystemSound.play(SystemSoundType.alert);
      } catch (_) {}
    }
  }
}
