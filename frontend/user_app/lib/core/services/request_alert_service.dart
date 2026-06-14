import 'package:flutter/services.dart';

class RequestAlertService {
  RequestAlertService._();

  static void playIncomingRequestTone() {
    SystemSound.play(SystemSoundType.alert);
    HapticFeedback.mediumImpact();
  }
}
