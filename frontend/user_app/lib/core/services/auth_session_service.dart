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

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1F7A4D),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          margin: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            MediaQuery.of(context).size.height * 0.42,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          content: const Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Signing you out securely...',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );

    await Future.wait([
      _finishLogout(mode),
      Future<void>.delayed(const Duration(seconds: 3)),
    ]);

    if (!context.mounted) return;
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
