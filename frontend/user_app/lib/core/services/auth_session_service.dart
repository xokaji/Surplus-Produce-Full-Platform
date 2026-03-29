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

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 12),
              Text('Logging out...'),
            ],
          ),
        ),
      ),
    );

    await Future.wait([
      _finishLogout(mode),
      Future<void>.delayed(const Duration(seconds: 5)),
    ]);

    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    context.go('/login?from=logout');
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

