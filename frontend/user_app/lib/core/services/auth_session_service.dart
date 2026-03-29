import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'token_service.dart';

class AuthSessionService {
  static Future<void> logoutAndRedirect(
    BuildContext context, {
    required String mode,
  }) async {
    if (!context.mounted) return;

    // Navigate first so logout always feels immediate in UI.
    context.go('/login?from=logout');
    unawaited(_finishLogout(mode));
  }

  static Future<void> _finishLogout(String mode) async {
    try {
      await TokenService.saveLastLogoutMode(mode);
    } catch (_) {}

    try {
      await FirebaseAuth.instance.signOut().timeout(
        const Duration(seconds: 3),
      );
    } catch (_) {}
  }
}

