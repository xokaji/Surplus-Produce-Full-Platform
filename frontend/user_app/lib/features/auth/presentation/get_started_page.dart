import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/auth_session_service.dart';
import '../../../core/services/token_service.dart';
import '../../user/data/user_repository.dart';

class GetStartedPage extends StatefulWidget {
  const GetStartedPage({super.key});

  @override
  State<GetStartedPage> createState() => _GetStartedPageState();
}

class _GetStartedPageState extends State<GetStartedPage>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _scaleAnimation = Tween<double>(begin: 0.86, end: 1).animate(_fadeAnimation);

    _controller.forward();
    _bootstrapSession();
  }

  Future<void> _bootstrapSession() async {
    final user = AuthSessionService.currentUser;
    if (user == null) {
      _timer = Timer(const Duration(milliseconds: 1400), () {
        if (!mounted) return;
        context.go('/login');
      });
      return;
    }

    // User already has a valid Firebase session — restore them directly into
    // their active role instead of forcing re-login on cold start.
    try {
      final me = await UserRepository().getCurrentUser();
      if (!mounted) return;
      if (me['requiresRegistration'] == true) {
        // Stale Firebase session with no matching backend user record: clear it
        // and send the user to the Login screen instead of trapping them on Register.
        try {
          await TokenService.clearToken();
        } catch (_) {}
        try {
          if (Firebase.apps.isNotEmpty) {
            await FirebaseAuth.instance.signOut();
          }
        } catch (_) {}
        if (!mounted) return;
        context.go('/login');
        return;
      }
      final destination = await AuthSessionService.resolvePostAuthRoute(me);
      if (!mounted) return;
      context.go(destination);
    } catch (e) {
      if (!mounted) return;
      if (e is DioException) {
        final status = e.response?.statusCode;
        final data = e.response?.data;
        final code = data is Map ? '${data['code'] ?? data['Code'] ?? ''}' : '';
        if (status == 401 ||
            (status == 403 && code.toUpperCase() == 'ACCOUNT_SUSPENDED')) {
          try {
            if (Firebase.apps.isNotEmpty) {
              await FirebaseAuth.instance.signOut();
            }
          } catch (_) {}
          if (!mounted) return;
          context.go('/login');
          return;
        }
      }
      // Network hiccup while signed in: fall back to buyer home so offline/slow
      // startup can retry gracefully rather than logging the user out.
      context.go('/dashboard/buyer');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logoRadius = BorderRadius.circular(32);

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFE8F5E9), Colors.white],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      height: 184,
                      width: 184,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: logoRadius,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: logoRadius,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Image.asset(
                            'assets/icons/app_icon1.png',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(
                                  Icons.eco_rounded,
                                  size: 72,
                                  color: Color(0xFF1F7A4D),
                                ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    const Text(
                      'Surplify',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Connect • Trade • Sustain',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 15,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 44),
                    const SizedBox(
                      height: 28,
                      width: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: Color(0xFF1B5E20),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
