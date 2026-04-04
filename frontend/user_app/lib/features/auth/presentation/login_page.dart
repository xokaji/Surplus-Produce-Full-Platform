// ignore_for_file: use_build_context_synchronously

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/token_service.dart';
import '../../marketplace/application/marketplace_store.dart';
import '../../seller/data/seller_repository.dart';
import '../application/auth_controller.dart';
import 'widgets/auth_layout.dart';
import 'widgets/auth_primary_button.dart';
import 'widgets/auth_text_field.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _emailFieldKey = GlobalKey<FormFieldState<String>>();
  final _passwordFieldKey = GlobalKey<FormFieldState<String>>();
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();

  bool _emailTouched = false;
  bool _passwordTouched = false;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _emailFocusNode.addListener(() {
      if (!_emailFocusNode.hasFocus) {
        _emailTouched = true;
        _emailFieldKey.currentState?.validate();
      }
    });
    _passwordFocusNode.addListener(() {
      if (!_passwordFocusNode.hasFocus) {
        _passwordTouched = true;
        _passwordFieldKey.currentState?.validate();
      }
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  String? _emailValidator(String? value) {
    if (!_emailTouched) return null;
    final email = (value ?? '').trim();
    if (email.isEmpty) return 'Please enter your email';
    if (!_emailRegex.hasMatch(email)) return 'Enter a valid email address';
    return null;
  }

  String? _passwordValidator(String? value) {
    if (!_passwordTouched) return null;
    final password = value ?? '';
    if (password.isEmpty) return 'Please enter your password';
    if (password.length < 8) return 'Password must be at least 8 characters';
    return null;
  }

  String _mapAuthError(Object? error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Invalid email or password';
        case 'invalid-email':
          return 'Invalid email address';
        case 'too-many-requests':
          return 'Too many attempts. Try again later';
        default:
          return error.message ?? 'Login failed. Please try again.';
      }
    }

    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] is String) {
        final message = (data['message'] as String).trim();
        if (message.isNotEmpty) return message;
      }
      if (data is String && data.trim().isNotEmpty) {
        return data.trim();
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Request timed out. Please try again.';
      }
      if (error.type == DioExceptionType.connectionError) {
        return 'Cannot reach server at ${DioClient.serverAddress}. Check backend and Wi-Fi.';
      }
    }

    return 'Login failed. Please try again.';
  }

  Future<void> _navigateWithSuccessToast(String route) async {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF16A34A),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(16, 0, 16, 16),
          duration: Duration(milliseconds: 900),
          content: Row(
            children: [
              Icon(
                Icons.check_circle_outline_rounded,
                color: Colors.white,
                size: 18,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Login successful. Redirecting...',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (!mounted) return;
    context.go(route);
  }

  Future<void> _handleLogin() async {
    _emailTouched = true;
    _passwordTouched = true;
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    final user = await ref
        .read(authControllerProvider.notifier)
        .login(email, password);

    if (!mounted) return;

    if (user == null) {
      final authState = ref.read(authControllerProvider);
      final errorMessage = _mapAuthError(authState.error);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            content: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    errorMessage,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        );
      return;
    }

    final requiresRegistration = user['requiresRegistration'] == true;
    final profileCompleted = user['profileCompleted'] == true;
    final lastModeRaw = user['lastActiveMode'];
    final backendSellerMode =
        lastModeRaw == 1 ||
        (lastModeRaw is String && lastModeRaw.toLowerCase() == 'seller');
    final lastLogoutMode = await TokenService.getLastLogoutMode();
    final isSellerMode =
        (lastLogoutMode == 'seller') ||
        (lastLogoutMode == null && backendSellerMode);

    if (requiresRegistration) {
      context.go('/register?from=login');
      return;
    }

    if (!profileCompleted) {
      context.go('/profile/buyer');
      return;
    }

    if (isSellerMode) {
      try {
        final store = await SellerRepository().getMyStore();
        final isApproved = SellerRepository.extractIsApproved(store);
        if (!mounted) return;
        final route = isApproved
            ? '/dashboard/seller'
            : '/seller/pending-approval';
        if (route.startsWith('/dashboard/')) {
          await _navigateWithSuccessToast(route);
        } else {
          context.go(route);
        }
      } catch (e) {
        if (!mounted) return;
        if (e is DioException && e.response?.statusCode == 404) {
          context.go('/seller/create-store');
        } else {
          context.go('/seller/pending-approval');
        }
      }
    } else {
      unawaited(MarketplaceStore.instance.refreshForShopOpen());
      await _navigateWithSuccessToast('/dashboard/buyer');
    }
  }

  void _handleGoogleSignIn() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF0284C7),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(16, 0, 16, 16),
          content: Row(
            children: [
              Icon(Icons.info_outline_rounded, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Google sign-in UI is ready. Provider setup will be connected next.',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final theme = Theme.of(context);

    return AuthLayout(
      icon: Icons.login_rounded,
      title: 'Surplify',
      subtitle: 'Connect. Trade. Sustain.',
      child: AuthSurfaceCard(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome back',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Sign in to continue.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 18),
              AuthTextField(
                fieldKey: _emailFieldKey,
                controller: _emailController,
                focusNode: _emailFocusNode,
                label: 'Email address',
                prefixIcon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                validator: _emailValidator,
              ),
              const SizedBox(height: 22),
              AuthTextField(
                fieldKey: _passwordFieldKey,
                controller: _passwordController,
                focusNode: _passwordFocusNode,
                label: 'Password',
                prefixIcon: Icons.key_rounded,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                validator: _passwordValidator,
                suffixIcon: IconButton(
                  onPressed: () {
                    setState(() => _obscurePassword = !_obscurePassword);
                  },
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    final email = _emailController.text.trim();
                    final route = email.isEmpty
                        ? '/forgot-password'
                        : '/forgot-password?email=${Uri.encodeComponent(email)}';
                    context.push(route);
                  },
                  child: const Text('Forgot password?'),
                ),
              ),
              const SizedBox(height: 12),
              AuthPrimaryButton(
                label: 'Login',
                isLoading: authState.isLoading,
                onPressed: _handleLogin,
              ),
              const SizedBox(height: 10),
              Row(
                children: const [
                  Expanded(child: Divider(height: 1)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'or',
                      style: TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(child: Divider(height: 1)),
                ],
              ),
              const SizedBox(height: 10),
              AuthGoogleButton(
                isLoading: authState.isLoading,
                onPressed: _handleGoogleSignIn,
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Don\'t have an account?',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.go('/register?from=login'),
                    style: TextButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Register'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
