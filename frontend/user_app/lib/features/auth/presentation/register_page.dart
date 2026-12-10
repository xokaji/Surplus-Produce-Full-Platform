// ignore_for_file: use_build_context_synchronously

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error_formatter.dart';
import '../../../core/services/auth_session_service.dart';
import '../../../core/services/token_service.dart';
import '../../../core/ui/app_spacing.dart';
import '../data/auth_repository.dart';
import 'widgets/auth_layout.dart';
import 'widgets/auth_primary_button.dart';
import 'widgets/auth_text_field.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({
    super.key,
    this.authRepository,
  });

  final AuthRepository? authRepository;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _phoneRegex = RegExp(r'^(?:\+94|0)\d{9}$');

  final _formKey = GlobalKey<FormState>();
  final _nameFieldKey = GlobalKey<FormFieldState<String>>();
  final _phoneFieldKey = GlobalKey<FormFieldState<String>>();
  final _emailFieldKey = GlobalKey<FormFieldState<String>>();
  final _passwordFieldKey = GlobalKey<FormFieldState<String>>();
  final _confirmPasswordFieldKey = GlobalKey<FormFieldState<String>>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _nameFocusNode = FocusNode();
  final _phoneFocusNode = FocusNode();
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();
  final _confirmPasswordFocusNode = FocusNode();

  bool _nameTouched = false;
  bool _phoneTouched = false;
  bool _emailTouched = false;
  bool _passwordTouched = false;
  bool _confirmPasswordTouched = false;

  late final AuthRepository _authRepository =
      widget.authRepository ?? AuthRepository();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void initState() {
    super.initState();
    _nameFocusNode.addListener(() {
      if (!_nameFocusNode.hasFocus) {
        _nameTouched = true;
        _nameFieldKey.currentState?.validate();
      }
    });
    _phoneFocusNode.addListener(() {
      if (!_phoneFocusNode.hasFocus) {
        _phoneTouched = true;
        _phoneFieldKey.currentState?.validate();
      }
    });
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
    _confirmPasswordFocusNode.addListener(() {
      if (!_confirmPasswordFocusNode.hasFocus) {
        _confirmPasswordTouched = true;
        _confirmPasswordFieldKey.currentState?.validate();
      }
    });
    _passwordController.addListener(_handlePasswordChanged);
    _confirmPasswordController.addListener(_handleConfirmPasswordChanged);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameFocusNode.dispose();
    _phoneFocusNode.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    super.dispose();
  }

  void _handlePasswordChanged() {
    if (!mounted) return;
    setState(() {});
    if (_confirmPasswordTouched) {
      _confirmPasswordFieldKey.currentState?.validate();
    }
  }

  void _handleConfirmPasswordChanged() {
    if (!mounted) return;
    if (_confirmPasswordTouched) {
      _confirmPasswordFieldKey.currentState?.validate();
    }
  }

  String? _nameValidator(String? value) {
    if (!_nameTouched) return null;
    final name = (value ?? '').trim();
    if (name.isEmpty) return 'Enter your full name';
    if (name.length < 2) return 'Name must be at least 2 characters';
    if (name.length > 60) return 'Name must be 60 characters or less';
    return null;
  }

  String? _phoneValidator(String? value) {
    if (!_phoneTouched) return null;
    final phone = (value ?? '').trim();
    if (phone.isEmpty) return 'Enter your phone number';
    if (!_phoneRegex.hasMatch(phone)) {
      return 'Use Sri Lankan format (+94XXXXXXXXX or 0XXXXXXXXX)';
    }
    return null;
  }

  String? _emailValidator(String? value) {
    if (!_emailTouched) return null;
    final email = (value ?? '').trim();
    if (email.isEmpty) return 'Enter your email address';
    if (!_emailRegex.hasMatch(email)) return 'Enter a valid email address';
    return null;
  }

  String? _passwordValidator(String? value) {
    if (!_passwordTouched) return null;
    final password = value ?? '';
    if (password.isEmpty) return 'Enter your password';
    if (password.length < 8) return 'Password must be at least 8 characters';
    return null;
  }

  String? _confirmPasswordValidator(String? value) {
    if (!_confirmPasswordTouched) return null;
    final confirmPassword = value ?? '';
    if (confirmPassword.isEmpty) return 'Confirm your password';
    if (confirmPassword != _passwordController.text) {
      return 'Passwords do not match';
    }
    return null;
  }

  static String _normalizePhone(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('0') && trimmed.length == 10) {
      return '+94${trimmed.substring(1)}';
    }
    return trimmed;
  }

  double get _passwordStrength {
    final password = _passwordController.text;
    if (password.isEmpty) return 0;

    double strength = 0;
    if (password.length >= 8) strength += 0.4;
    if (password.length >= 12) strength += 0.15;
    if (RegExp(r'[A-Z]').hasMatch(password)) strength += 0.15;
    if (RegExp(r'[0-9]').hasMatch(password)) strength += 0.15;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) strength += 0.15;
    return strength.clamp(0, 1);
  }

  String get _passwordStrengthLabel {
    final strength = _passwordStrength;
    if (strength <= 0.2) return 'Weak';
    if (strength <= 0.5) return 'Fair';
    if (strength <= 0.8) return 'Good';
    return 'Strong';
  }

  Color get _passwordStrengthColor {
    final strength = _passwordStrength;
    if (strength <= 0.2) return const Color(0xFFDC2626);
    if (strength <= 0.5) return const Color(0xFFF59E0B);
    if (strength <= 0.8) return const Color(0xFF1F7A4D);
    return const Color(0xFF166534);
  }

  Future<void> _goToLogin() async {
    if (_isLoading) return;
    // Clear any stale/incomplete Firebase session so appRouter does not bounce
    // `/login` back to `/` -> `/register?from=login`.
    try {
      await TokenService.clearToken();
    } catch (_) {}
    try {
      if (Firebase.apps.isNotEmpty &&
          FirebaseAuth.instance.currentUser != null) {
        await FirebaseAuth.instance.signOut();
      }
    } catch (_) {}
    if (!mounted) return;
    context.go('/login?from=register');
  }

  Future<void> _register() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _nameTouched = true;
      _phoneTouched = true;
      _emailTouched = true;
      _passwordTouched = true;
      _confirmPasswordTouched = true;
    });
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    setState(() => _isLoading = true);
    AuthSessionService.isAuthFlowInProgress = true;

    try {
      await _authRepository.register(
        name: _nameController.text.trim(),
        phone: _normalizePhone(_phoneController.text),
        email: _emailController.text.trim(),
        // NEVER call .trim() on password inputs.
        password: _passwordController.text,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF16A34A),
            behavior: SnackBarBehavior.floating,
            margin: EdgeInsets.fromLTRB(16, 0, 16, 16),
            duration: Duration(milliseconds: 1100),
            content: Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Registration completed successfully.',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        );
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      context.go('/profile/buyer');
    } catch (e) {
      if (!mounted) return;
      final errorMessage = ApiErrorFormatter.format(
        e,
        fallback: 'Registration failed. Please try again.',
      );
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
                Flexible(
                  child: Text(
                    errorMessage,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        );
    } finally {
      AuthSessionService.isAuthFlowInProgress = false;
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final passwordStrength = _passwordStrength;

    return AuthLayout(
      logoAssetPath: 'assets/icons/app_icon1.png',
      title: 'Surplify',
      subtitle: 'A secure start for every community member.',
      child: AuthSurfaceCard(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Personal details',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AuthTextField(
                fieldKey: _nameFieldKey,
                controller: _nameController,
                focusNode: _nameFocusNode,
                label: 'Full name',
                prefixIcon: Icons.badge_outlined,
                textInputAction: TextInputAction.next,
                validator: _nameValidator,
                onFieldSubmitted: (_) {
                  FocusScope.of(context).requestFocus(_phoneFocusNode);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              AuthTextField(
                fieldKey: _phoneFieldKey,
                controller: _phoneController,
                focusNode: _phoneFocusNode,
                label: 'Phone number',
                prefixIcon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                validator: _phoneValidator,
                onFieldSubmitted: (_) {
                  FocusScope.of(context).requestFocus(_emailFocusNode);
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Account security',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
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
                textInputAction: TextInputAction.next,
                validator: _passwordValidator,
                helperText: 'Use at least 8 characters.',
                onFieldSubmitted: (_) {
                  FocusScope.of(
                    context,
                  ).requestFocus(_confirmPasswordFocusNode);
                },
                suffixIcon: IconButton(
                  tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                  onPressed: _isLoading
                      ? null
                      : () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              LinearProgressIndicator(
                value: passwordStrength,
                minHeight: 6,
                backgroundColor: const Color(0xFFE2E8F0),
                valueColor: AlwaysStoppedAnimation<Color>(
                  _passwordStrengthColor,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
              const SizedBox(height: 6),
              Text(
                'Password strength: $_passwordStrengthLabel',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: _passwordStrengthColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AuthTextField(
                fieldKey: _confirmPasswordFieldKey,
                controller: _confirmPasswordController,
                focusNode: _confirmPasswordFocusNode,
                label: 'Confirm password',
                prefixIcon: Icons.lock_outline_rounded,
                obscureText: _obscureConfirmPassword,
                textInputAction: TextInputAction.done,
                validator: _confirmPasswordValidator,
                helperText: 'Retype the same password to continue.',
                onFieldSubmitted: (_) => _register(),
                suffixIcon: IconButton(
                  key: const ValueKey('toggle_confirm_password_visibility'),
                  tooltip: _obscureConfirmPassword
                      ? 'Show confirm password'
                      : 'Hide confirm password',
                  onPressed: _isLoading
                      ? null
                      : () {
                          setState(
                            () => _obscureConfirmPassword =
                                !_obscureConfirmPassword,
                          );
                        },
                  icon: Icon(
                    _obscureConfirmPassword
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AuthPrimaryButton(
                label: 'Create account',
                isLoading: _isLoading,
                onPressed: _register,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Already have an account?',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  TextButton(
                    onPressed: _isLoading ? null : _goToLogin,
                    style: TextButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Login'),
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
