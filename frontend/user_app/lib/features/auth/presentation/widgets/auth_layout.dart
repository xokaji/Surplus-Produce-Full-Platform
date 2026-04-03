import 'package:flutter/material.dart';

class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    this.icon,
    this.logoAssetPath,
    required this.title,
    required this.subtitle,
    required this.child,
  }) : assert(
         icon != null || logoAssetPath != null,
         'Provide either icon or logoAssetPath.',
       );

  final IconData? icon;
  final String? logoAssetPath;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          color: Color(0xFFF6F8F7),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 380;
              final horizontalPadding = compact ? 14.0 : 18.0;
              final maxContentWidth = 420.0;

              return Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    18,
                    horizontalPadding,
                    18,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxContentWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: _BrandMark(
                            icon: icon,
                            logoAssetPath: logoAssetPath,
                            title: title,
                            subtitle: subtitle,
                            theme: theme,
                          ),
                        ),
                        const SizedBox(height: 18),
                        child,
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class AuthSurfaceCard extends StatelessWidget {
  const AuthSurfaceCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD7E0DA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120F172A),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({
    required this.icon,
    required this.logoAssetPath,
    required this.title,
    required this.subtitle,
    required this.theme,
  });

  final IconData? icon;
  final String? logoAssetPath;
  final String title;
  final String subtitle;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              colors: [Color(0xFF1F7A4D), Color(0xFF165A39)],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x2A166534),
                blurRadius: 12,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: logoAssetPath != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    logoAssetPath!,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Icon(
                        icon ?? Icons.eco_rounded,
                        color: Colors.white,
                        size: 28,
                      );
                    },
                  ),
                )
              : Icon(icon ?? Icons.eco_rounded, color: Colors.white, size: 28),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: const Color(0xFF64748B),
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}
