import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

class AuthLayout extends StatefulWidget {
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
      duration: const Duration(seconds: 9),
    )..repeat(reverse: true);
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
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final progress = Curves.easeInOut.transform(_controller.value);
          final progressAlt = Curves.easeInOutSine.transform(
            (_controller.value + 0.35) % 1,
          );
          final progressSlow = Curves.easeInOutCubic.transform(
            (_controller.value + 0.7) % 1,
          );
          final topDx = lerpDouble(-14, 14, progress)!;
          final topDy = lerpDouble(-8, 8, progress)!;
          final bottomDx = lerpDouble(16, -16, progress)!;
          final bottomDy = lerpDouble(10, -10, progress)!;
          final middleDx = lerpDouble(8, -10, progressAlt)!;
          final middleDy = lerpDouble(-6, 10, progressAlt)!;
          final contentFloatY = lerpDouble(5, -5, progressSlow)!;
          final pulseScale = lerpDouble(1.0, 1.18, progressAlt)!;
          final pulseOpacity = lerpDouble(0.16, 0.05, progress)!;

          return DecoratedBox(
            decoration: const BoxDecoration(
              color: Color(0xFFF6F8F7),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: -82 + topDy,
                  left: -44 + topDx,
                  child: const IgnorePointer(
                    child: _AmbientBlob(
                      size: 210,
                      color: Color(0x141F7A4D),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -98 + bottomDy,
                  right: -36 + bottomDx,
                  child: const IgnorePointer(
                    child: _AmbientBlob(
                      size: 230,
                      color: Color(0x12165A39),
                    ),
                  ),
                ),
                Positioned(
                  top: 32 + middleDy,
                  right: -60 + middleDx,
                  child: const IgnorePointer(
                    child: _AmbientBlob(
                      size: 150,
                      color: Color(0x101F7A4D),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 64 - middleDy,
                  left: -72 - middleDx,
                  child: const IgnorePointer(
                    child: _AmbientBlob(
                      size: 128,
                      color: Color(0x0F165A39),
                    ),
                  ),
                ),
                SafeArea(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 380;
                      final horizontalPadding = compact ? 14.0 : 18.0;
                      const maxContentWidth = 420.0;

                      return Align(
                        alignment: Alignment.center,
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding,
                            18,
                            horizontalPadding,
                            18,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: maxContentWidth,
                            ),
                            child: Transform.translate(
                              offset: Offset(0, contentFloatY),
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
                                      pulseScale: pulseScale,
                                      pulseOpacity: pulseOpacity,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  widget.child,
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AmbientBlob extends StatelessWidget {
  const _AmbientBlob({
    required this.size,
    required this.color,
  });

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
    required this.pulseScale,
    required this.pulseOpacity,
  });

  final IconData? icon;
  final String? logoAssetPath;
  final String title;
  final String subtitle;
  final ThemeData theme;
  final double pulseScale;
  final double pulseOpacity;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 84,
          height: 84,
          alignment: Alignment.center,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: pulseScale,
                child: Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF1F7A4D).withValues(alpha: pulseOpacity),
                  ),
                ),
              ),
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
                    : Icon(
                        icon ?? Icons.eco_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
              ),
            ],
          ),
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
