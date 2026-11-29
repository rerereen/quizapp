import 'package:flutter/material.dart';

/// Raw design tokens from the mockup — colors and radii that don't map
/// cleanly onto [ColorScheme]/[ThemeData] fields (gold accent, paper
/// surface, ink text, border, success/danger, and the radius scale).
class AppRadius {
  const AppRadius._();

  static const double control = 14; // buttons, inputs, controls
  static const double card = 18; // cards, sheets
  static const double pill = 999; // chips, progress bars
}

@immutable
class AppThemeTokens extends ThemeExtension<AppThemeTokens> {
  const AppThemeTokens({
    required this.primary,
    required this.gold,
    required this.success,
    required this.danger,
    required this.paper,
    required this.appBackground,
    required this.ink,
    required this.border,
  });

  final Color primary;
  final Color gold;
  final Color success;
  final Color danger;
  final Color paper;
  final Color appBackground;
  final Color ink;
  final Color border;

  static const AppThemeTokens light = AppThemeTokens(
    primary: Color(0xFF5C3824),
    gold: Color(0xFFC29A59),
    success: Color(0xFF47794E),
    danger: Color(0xFFB55245),
    paper: Color(0xFFFFF8E9),
    appBackground: Color(0xFFF2E8D6),
    ink: Color(0xFF302317),
    border: Color(0xFFE0CFB1),
  );

  static const AppThemeTokens dark = AppThemeTokens(
    primary: Color(0xFFD3A46B),
    gold: Color(0xFFE0BC78),
    success: Color(0xFF78A87B),
    danger: Color(0xFFE0806B),
    paper: Color(0xFF2B231A),
    appBackground: Color(0xFF1D1813),
    ink: Color(0xFFF2E6D0),
    border: Color(0xFF4A3C2B),
  );

  @override
  AppThemeTokens copyWith({
    Color? primary,
    Color? gold,
    Color? success,
    Color? danger,
    Color? paper,
    Color? appBackground,
    Color? ink,
    Color? border,
  }) {
    return AppThemeTokens(
      primary: primary ?? this.primary,
      gold: gold ?? this.gold,
      success: success ?? this.success,
      danger: danger ?? this.danger,
      paper: paper ?? this.paper,
      appBackground: appBackground ?? this.appBackground,
      ink: ink ?? this.ink,
      border: border ?? this.border,
    );
  }

  @override
  AppThemeTokens lerp(ThemeExtension<AppThemeTokens>? other, double t) {
    if (other is! AppThemeTokens) return this;
    return AppThemeTokens(
      primary: Color.lerp(primary, other.primary, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      success: Color.lerp(success, other.success, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      paper: Color.lerp(paper, other.paper, t)!,
      appBackground: Color.lerp(appBackground, other.appBackground, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      border: Color.lerp(border, other.border, t)!,
    );
  }
}

/// Convenience accessor: `context.tokens.gold`, etc.
extension AppThemeTokensContext on BuildContext {
  AppThemeTokens get tokens =>
      Theme.of(this).extension<AppThemeTokens>() ?? AppThemeTokens.light;
}
