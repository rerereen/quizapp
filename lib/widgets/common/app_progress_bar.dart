import 'package:flutter/material.dart';

import '../../theme/app_tokens.dart';

/// Pill-shaped track + fill, used for chapter/question progress.
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({
    super.key,
    required this.value,
    this.height = 8,
    this.color,
    this.semanticLabel,
  });

  /// 0.0–1.0
  final double value;
  final double height;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    final double clamped = value.clamp(0.0, 1.0);
    return Semantics(
      value: '${(clamped * 100).round()}%',
      label: semanticLabel ?? 'Progress',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: SizedBox(
          height: height,
          child: Stack(
            children: <Widget>[
              Container(color: tokens.border),
              FractionallySizedBox(
                widthFactor: clamped,
                child: Container(color: color ?? tokens.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
