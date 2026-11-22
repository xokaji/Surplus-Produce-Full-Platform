// ignore_for_file: use_build_context_synchronously

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error_formatter.dart';
import '../../../core/services/auth_session_service.dart';
import '../../../core/ui/app_spacing.dart';
import '../application/auth_controller.dart';
import 'widgets/auth_layout.dart';
import 'widgets/auth_primary_button.dart';
import 'widgets/auth_text_field.dart';

enum _LoginToastTone { error, warning, success }

class _LoginToastData {
  const _LoginToastData({
    required this.tone,
    required this.title,
    required this.message,
  });

  final _LoginToastTone tone;
  final String title;
  final String message;
}

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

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
  _LoginToastData? _toast;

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
    _emailController.addListener(_clearToastOnTyping);
    _passwordController.addListener(_clearToastOnTyping);
  }

  void _clearToastOnTyping() {
    if (_toast != null && _toast!.tone != _LoginToastTone.success) {
      setState(() => _toast = null);
    }
  }

  @override
  void dispose() {
    _emailController.removeListener(_clearToastOnTyping);
    _passwordController.removeListener(_clearToastOnTyping);
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  String? _validateEmailRaw(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) return 'Enter your email address.';
    if (email.contains(' ') || !_emailRegex.hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? _validatePasswordRaw(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Enter your password.';
    if (password.trim().isEmpty) return 'Password cannot be only spaces.';
    if (password.length < 8) return 'Password must be at least 8 characters.';
    return null;
  }

  String? _emailValidator(String? value) {
    if (!_emailTouched) return null;
    return _validateEmailRaw(value);
  }

  String? _passwordValidator(String? value) {
    if (!_passwordTouched) return null;
    return _validatePasswordRaw(value);
  }

  Future<void> _navigateWithSuccessToast(String route) async {
    setState(() {
      _toast = const _LoginToastData(
        tone: _LoginToastTone.success,
        title: 'Signed In',
        message: 'Login successful. Redirecting...',
      );
    });
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    context.go(route);
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    _emailTouched = true;
    _passwordTouched = true;

    final emailError = _validateEmailRaw(_emailController.text);
    final passwordError = _validatePasswordRaw(_passwordController.text);
    final isValid = _formKey.currentState?.validate() ?? false;

    if (!isValid || emailError != null || passwordError != null) {
      final firstMessage =
          emailError ?? passwordError ?? 'Check your email and password.';
      setState(() {
        _toast = _LoginToastData(
          tone: _LoginToastTone.warning,
          title: 'Check Your Credentials',
          message: firstMessage,
        );
      });
      return;
    }

    setState(() => _toast = null);

    final email = _emailController.text.trim();
    // NEVER call .trim() on passwords — leading/trailing spaces may be part of
    // the user's actual password.
    final password = _passwordController.text;

    AuthSessionService.isAuthFlowInProgress = true;
    Map<String, dynamic>? user;
    try {
      user = await ref
          .read(authControllerProvider.notifier)
          .login(email, password);
    } finally {
      AuthSessionService.isAuthFlowInProgress = false;
    }

    if (!mounted) return;

    if (user == null) {
      final authState = ref.read(authControllerProvider);
      final errorMessage = ApiErrorFormatter.format(
        authState.error,
        fallback:
            'Incorrect email or password. Verify your credentials and try again.',
      );

      setState(() {
        _toast = _LoginToastData(
          tone: _LoginToastTone.error,
          title: 'Unable to Sign In',
          message: errorMessage,
        );
      });
      return;
    }

    final route = await AuthSessionService.resolvePostAuthRoute(user);
    if (!mounted) return;

    if (route.startsWith('/dashboard/') || route == '/driver') {
      await _navigateWithSuccessToast(route);
    } else {
      context.go(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final theme = Theme.of(context);
    final isBusy = authState.isLoading;

    return AuthLayout(
      logoAssetPath: 'assets/icons/app_icon1.png',
      title: 'Surplify',
      subtitle: 'A secure start for every community member.',
      child: AuthSurfaceCard(
        child: Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSpacing.xs),
                AuthTextField(
                  fieldKey: _emailFieldKey,
                  controller: _emailController,
                  focusNode: _emailFocusNode,
                  label: 'Email address',
                  prefixIcon: Icons.mail_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: _emailValidator,
                  onFieldSubmitted: (_) {
                    FocusScope.of(context).requestFocus(_passwordFocusNode);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                AuthTextField(
                  fieldKey: _passwordFieldKey,
                  controller: _passwordController,
                  focusNode: _passwordFocusNode,
                  label: 'Password',
                  prefixIcon: Icons.key_rounded,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  validator: _passwordValidator,
                  onFieldSubmitted: (_) => _handleLogin(),
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword
                        ? 'Show password'
                        : 'Hide password',
                    onPressed: isBusy
                        ? null
                        : () {
                            setState(
                              () => _obscurePassword = !_obscurePassword,
                            );
                          },
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: isBusy
                        ? null
                        : () {
                            final email = _emailController.text.trim();
                            final route = email.isEmpty
                                ? '/forgot-password'
                                : '/forgot-password?email=${Uri.encodeComponent(email)}';
                            context.push(route);
                          },
                    child: const Text('Forgot password?'),
                  ),
                ),
                // Anchored validation / auth / success toast directly on top of Login button
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: _toast == null
                        ? const SizedBox(
                            key: ValueKey('no-toast'),
                            height: AppSpacing.xs,
                          )
                        : Padding(
                            key: ValueKey(
                              '${_toast!.tone.name}-${_toast!.message}',
                            ),
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _LoginToastBanner(
                              toast: _toast!,
                              onDismiss: _toast!.tone == _LoginToastTone.success
                                  ? null
                                  : () => setState(() => _toast = null),
                            ),
                          ),
                  ),
                ),
                AuthPrimaryButton(
                  label: 'Login',
                  isLoading: isBusy,
                  onPressed: _handleLogin,
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Need an account?',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF64748B),
                      ),
                    ),
                    TextButton(
                      onPressed: isBusy
                          ? null
                          : () => context.go('/register-guide?from=login'),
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
      ),
    );
  }
}

class _LoginToastBanner extends StatelessWidget {
  const _LoginToastBanner({required this.toast, this.onDismiss});

  final _LoginToastData toast;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final Color bgColor;
    final Color borderColor;
    final Color accentColor;
    final Color titleColor;
    final Color bodyColor;
    final IconData icon;

    switch (toast.tone) {
      case _LoginToastTone.error:
        bgColor = const Color(0xFFFEF2F2);
        borderColor = const Color(0xFFFCA5A5);
        accentColor = const Color(0xFFDC2626);
        titleColor = const Color(0xFF991B1B);
        bodyColor = const Color(0xFF7F1D1D);
        icon = Icons.error_outline_rounded;
        break;
      case _LoginToastTone.warning:
        bgColor = const Color(0xFFFFFBEB);
        borderColor = const Color(0xFFFCD34D);
        accentColor = const Color(0xFFD97706);
        titleColor = const Color(0xFF92400E);
        bodyColor = const Color(0xFF78350F);
        icon = Icons.warning_amber_rounded;
        break;
      case _LoginToastTone.success:
        bgColor = const Color(0xFFECFDF5);
        borderColor = const Color(0xFF86EFAC);
        accentColor = const Color(0xFF16A34A);
        titleColor = const Color(0xFF14532D);
        bodyColor = const Color(0xFF166534);
        icon = Icons.check_circle_outline_rounded;
        break;
    }

    return Container(
      key: const Key('login-anchored-toast'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.10),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: accentColor, width: 3.5)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(icon, color: accentColor, size: 19),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      toast.title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      toast.message,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: bodyColor,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              if (onDismiss != null) ...[
                const SizedBox(width: 4),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onDismiss,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      Icons.close_rounded,
                      size: 17,
                      color: titleColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
