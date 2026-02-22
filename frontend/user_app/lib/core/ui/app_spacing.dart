import 'package:flutter/widgets.dart';

class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

EdgeInsets pagePadding(BuildContext context) {
  final width = MediaQuery.of(context).size.width;
  final horizontal = width < 380 ? AppSpacing.md : AppSpacing.lg;
  return EdgeInsets.fromLTRB(
    horizontal,
    AppSpacing.md,
    horizontal,
    AppSpacing.md,
  );
}
