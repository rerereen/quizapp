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
    primary: Color(0xFF25401D),
    gold: Color(0xFFB9822C),
    success: Color(0xFF3E7A3D),
    danger: Color(0xFFAB4635),
    paper: Color(0xFFFBF7EC),
    appBackground: Color(0xFFF3EEDE),
    ink: Color(0xFF2A2418),
    border: Color(0xFFDED5BC),
  );

  static const AppThemeTokens dark = AppThemeTokens(
    primary: Color(0xFF7FAE6E),
    gold: Color(0xFFD6A253),
    success: Color(0xFF63A862),
    danger: Color(0xFFE0806B),
    paper: Color(0xFF20261C),
    appBackground: Color(0xFF15190F),
    ink: Color(0xFFECE7D8),
    border: Color(0xFF3A4033),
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
