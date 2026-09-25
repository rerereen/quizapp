import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_tokens.dart';

/// Central theme definitions implementing the "History of Villasis" design
/// system: Fraunces for headings/prompts, Inter for body/UI chrome, and the
/// forest-green/gold/paper palette from the mockup. [lightTheme]/[darkTheme]
/// drive Material widgets; [cupertinoTheme] keeps Cupertino widgets (used
/// where iOS conventions apply — switches, segmented controls, activity
/// indicators) visually consistent with the same tokens.
class AppTheme {
  const AppTheme._();

  static TextTheme _textTheme(AppThemeTokens tokens) {
    final TextTheme base = GoogleFonts.interTextTheme();
    final TextTheme fraunces = GoogleFonts.frauncesTextTheme();
    return base.copyWith(
      displaySmall: fraunces.displaySmall?.copyWith(
        color: tokens.ink,
        fontWeight: FontWeight.w600,
      ),
      headlineMedium: fraunces.headlineMedium?.copyWith(
        color: tokens.ink,
        fontWeight: FontWeight.w600,
      ),
      headlineSmall: fraunces.headlineSmall?.copyWith(
        color: tokens.ink,
        fontWeight: FontWeight.w600,
      ),
      titleLarge: fraunces.titleLarge?.copyWith(
        color: tokens.ink,
        fontWeight: FontWeight.w600,
      ),
      titleMedium: fraunces.titleMedium?.copyWith(
        color: tokens.ink,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: base.titleSmall?.copyWith(
        color: tokens.ink,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: base.bodyLarge?.copyWith(color: tokens.ink, height: 1.4),
      bodyMedium: base.bodyMedium?.copyWith(color: tokens.ink, height: 1.4),
      bodySmall: base.bodySmall?.copyWith(
        color: tokens.ink.withValues(alpha: 0.7),
      ),
      labelLarge: base.labelLarge?.copyWith(
        color: tokens.ink,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  static ThemeData _buildTheme(AppThemeTokens tokens, Brightness brightness) {
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: tokens.primary,
      brightness: brightness,
    ).copyWith(
      primary: tokens.primary,
      onPrimary: Colors.white,
      secondary: tokens.gold,
      onSecondary: Colors.white,
      error: tokens.danger,
      onError: Colors.white,
      surface: tokens.paper,
      onSurface: tokens.ink,
    );
    final TextTheme textTheme = _textTheme(tokens);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.appBackground,
      extensions: <ThemeExtension<dynamic>>[tokens],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
        },
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: tokens.ink,
        elevation: 0,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: tokens.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: tokens.border),
        ),
        margin: EdgeInsets.zero,
      ),
      iconTheme: IconThemeData(color: tokens.primary),
      dividerTheme: DividerThemeData(color: tokens.border, thickness: 1),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith<Color?>((
            Set<WidgetState> states,
          ) {
            if (states.contains(WidgetState.disabled)) {
              return tokens.primary.withValues(alpha: 0.35);
            }
            return tokens.primary;
          }),
          foregroundColor: const WidgetStatePropertyAll<Color>(Colors.white),
          elevation: const WidgetStatePropertyAll<double>(0),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
          ),
          minimumSize: const WidgetStatePropertyAll<Size>(Size(44, 48)),
          padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
            EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          ),
          textStyle: WidgetStatePropertyAll<TextStyle>(
            textTheme.labelLarge!.copyWith(fontSize: 16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll<Color>(tokens.primary),
          side: WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: tokens.border, width: 1.5),
          ),
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
          ),
          minimumSize: const WidgetStatePropertyAll<Size>(Size(44, 48)),
          padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
            EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          ),
          textStyle: WidgetStatePropertyAll<TextStyle>(
            textTheme.labelLarge!.copyWith(fontSize: 16),
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll<Color>(Colors.white),
        trackColor: WidgetStateProperty.resolveWith<Color?>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.selected)) return tokens.success;
          return tokens.border;
        }),
        trackOutlineColor: const WidgetStatePropertyAll<Color?>(
          Colors.transparent,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.paper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
      ),
    );
  }

  /// Cupertino counterpart so Cupertino widgets (switches, segmented
  /// controls, activity indicators, sheets) match the Material tree.
  static CupertinoThemeData cupertinoTheme(Brightness brightness) {
    final AppThemeTokens tokens = brightness == Brightness.dark
        ? AppThemeTokens.dark
        : AppThemeTokens.light;
    final TextTheme material = _textTheme(tokens);
    return CupertinoThemeData(
      brightness: brightness,
      primaryColor: tokens.primary,
      scaffoldBackgroundColor: tokens.appBackground,
      barBackgroundColor: tokens.paper,
      textTheme: CupertinoTextThemeData(
        primaryColor: tokens.primary,
        textStyle: material.bodyLarge!,
        actionTextStyle: material.labelLarge!.copyWith(color: tokens.primary),
        navTitleTextStyle: material.titleMedium!,
        navLargeTitleTextStyle: material.headlineMedium ?? material.titleLarge!,
        pickerTextStyle: material.bodyLarge!,
        dateTimePickerTextStyle: material.bodyLarge!,
      ),
    );
  }

  static ThemeData get lightTheme =>
      _buildTheme(AppThemeTokens.light, Brightness.light);

  static ThemeData get darkTheme =>
      _buildTheme(AppThemeTokens.dark, Brightness.dark);
}
