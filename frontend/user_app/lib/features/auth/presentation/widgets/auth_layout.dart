import 'package:flutter/material.dart';

import '../../../../core/ui/app_spacing.dart';

class AuthLayout extends StatefulWidget {
  const AuthLayout({
    super.key,
    this.icon,
    this.logoAssetPath,
    this.title = '',
    this.subtitle = '',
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
  State<AuthLayout> createState() => _AuthLayoutState();
}

class _AuthLayoutState extends State<AuthLayout>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: FadeTransition(
        opacity: CurvedAnimation(parent: _controller, curve: Curves.easeOut),
        child: DecoratedBox(
          decoration: const BoxDecoration(color: Color(0xFFF6F8F7)),
          child: Stack(
            children: [
              Positioned(
                top: -82,
                left: -44,
                child: const IgnorePointer(
                  child: _AmbientBlob(size: 210, color: Color(0x141F7A4D)),
                ),
              ),
              Positioned(
                bottom: -98,
                right: -36,
                child: const IgnorePointer(
                  child: _AmbientBlob(size: 230, color: Color(0x12165A39)),
                ),
              ),
              Positioned(
                top: 32,
                right: -60,
                child: const IgnorePointer(
                  child: _AmbientBlob(size: 150, color: Color(0x101F7A4D)),
                ),
              ),
              Positioned(
                bottom: 64,
                left: -72,
                child: const IgnorePointer(
                  child: _AmbientBlob(size: 128, color: Color(0x0F165A39)),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 380;
                    final horizontalPadding = compact ? 14.0 : 18.0;
                    const maxContentWidth = 420.0;
                    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

                    return Align(
                      alignment: Alignment.center,
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          AppSpacing.lg,
                          horizontalPadding,
                          AppSpacing.lg + bottomInset,
                        ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: maxContentWidth,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Center(
                                child: _BrandMark(
                                  icon: widget.icon,
                                  logoAssetPath: widget.logoAssetPath,
                                  title: widget.title,
                                  subtitle: widget.subtitle,
                                  theme: theme,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              widget.child,
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AmbientBlob extends StatelessWidget {
  const _AmbientBlob({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size),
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
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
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
          width: 88,
          height: 88,
          alignment: Alignment.center,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF1F7A4D).withValues(alpha: 0.08),
                ),
              ),
              Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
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
                    : Icon(
                        icon ?? Icons.eco_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (title.isNotEmpty || subtitle.isNotEmpty) ...[
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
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
      ],
    );
  }
}
