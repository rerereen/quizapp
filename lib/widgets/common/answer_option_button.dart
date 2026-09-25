import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_tokens.dart';

enum AnswerOptionState { defaultState, selected, correct, incorrect }

/// One answer choice in a quiz question. Exactly four visual states per the
/// mockup: default, selected (pre-reveal), correct (✓, revealed), incorrect
/// (✕, revealed) — the button is disabled (non-interactive) once answered.
class AnswerOptionButton extends StatelessWidget {
  const AnswerOptionButton({
    super.key,
    required this.label,
    required this.state,
    required this.onTap,
  });

  final String label;
  final AnswerOptionState state;
  final VoidCallback? onTap;

  bool get _answered =>
      state == AnswerOptionState.correct || state == AnswerOptionState.incorrect;

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    final (Color bg, Color border, Color fg, IconData? trailingIcon) =
        switch (state) {
          AnswerOptionState.defaultState => (
            tokens.paper,
            tokens.border,
            tokens.ink,
            null,
          ),
          AnswerOptionState.selected => (
            tokens.paper,
            tokens.gold,
            tokens.ink,
            null,
          ),
          AnswerOptionState.correct => (
            tokens.success.withValues(alpha: 0.14),
            tokens.success,
            tokens.success,
            CupertinoIcons.check_mark_circled_solid,
          ),
          AnswerOptionState.incorrect => (
            tokens.danger.withValues(alpha: 0.14),
            tokens.danger,
            tokens.danger,
            CupertinoIcons.xmark_circle_fill,
          ),
        };

    final String stateLabel = switch (state) {
      AnswerOptionState.defaultState => '',
      AnswerOptionState.selected => ', selected',
      AnswerOptionState.correct => ', correct answer',
      AnswerOptionState.incorrect => ', incorrect answer',
    };

    return Semantics(
      button: true,
      enabled: !_answered && onTap != null,
      label: '$label$stateLabel',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.control),
            onTap: _answered
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    onTap?.call();
                  },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(
                  color: border,
                  width: state == AnswerOptionState.defaultState ? 1 : 1.5,
                ),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      label,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyLarge?.copyWith(color: fg),
                    ),
                  ),
                  if (trailingIcon != null) ...<Widget>[
                    const SizedBox(width: 8),
                    Icon(trailingIcon, color: fg, size: 22),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
