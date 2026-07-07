import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_spacing.dart';
import 'widgets/auth_layout.dart';
import 'widgets/auth_primary_button.dart';

class RegisterGuidePage extends StatelessWidget {
  const RegisterGuidePage({super.key});

  void _goToRegister(BuildContext context) {
    context.go('/register');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AuthLayout(
      logoAssetPath: 'assets/icons/app_icon1.png',
      title: 'Surplify',
      subtitle: 'A secure start for every community member.',
      child: AuthSurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Before you register',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      
                    ],
                  ),
                ),
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF5EE),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.verified_user_rounded,
                    color: Color(0xFF1F7A4D),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            const LinearProgressIndicator(
              value: 0.25,
              minHeight: 6,
              borderRadius: BorderRadius.all(Radius.circular(999)),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Step 1 of 4',
              style: theme.textTheme.labelLarge?.copyWith(
                color: const Color(0xFF166534),
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            _GuideStepCard(
              index: '01',
              icon: Icons.person_add_alt_rounded,
              title: 'Create your account securely',
              description:
                  'Share basic details so your community profile can be created safely.',
            ),
            const SizedBox(height: AppSpacing.sm),
            _GuideStepCard(
              index: '02',
              icon: Icons.badge_rounded,
              title: 'Complete your personal profile',
              description:
                  'Add the details needed for buying, selling, and community trust.',
            ),
            const SizedBox(height: AppSpacing.sm),
            _GuideStepCard(
              index: '03',
              icon: Icons.storefront_rounded,
              title: 'Start trading surplus produce',
              description:
                  'Browse fresh opportunities or list items that would otherwise go to waste.',
            ),
            const SizedBox(height: AppSpacing.lg),
            AuthPrimaryButton(
              label: 'Continue to registration',
              onPressed: () => _goToRegister(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuideStepCard extends StatelessWidget {
  const _GuideStepCard({
    required this.index,
    required this.icon,
    required this.title,
    required this.description,
  });

  final String index;
  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FBF9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDCE7DF)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF5EE),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              index,
              style: theme.textTheme.labelLarge?.copyWith(
                color: const Color(0xFF166534),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 20, color: const Color(0xFF1F7A4D)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF64748B),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
