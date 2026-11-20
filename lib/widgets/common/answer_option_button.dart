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
      state == AnswerOptionState.correct ||
      state == AnswerOptionState.incorrect;

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    final (
      Color bg,
      Color border,
      Color fg,
      IconData indicatorIcon,
    ) = switch (state) {
      AnswerOptionState.defaultState => (
        tokens.paper,
        tokens.border,
        tokens.ink,
        Icons.radio_button_unchecked_rounded,
      ),
      AnswerOptionState.selected => (
        tokens.gold.withValues(alpha: 0.12),
        tokens.gold,
        tokens.ink,
        Icons.radio_button_checked_rounded,
      ),
      AnswerOptionState.correct => (
        tokens.success.withValues(alpha: 0.14),
        tokens.success,
        tokens.success,
        Icons.check_circle_rounded,
      ),
      AnswerOptionState.incorrect => (
        tokens.danger.withValues(alpha: 0.14),
        tokens.danger,
        tokens.danger,
        Icons.cancel_rounded,
      ),
    };

    final Color indicatorColor = switch (state) {
      AnswerOptionState.defaultState => tokens.border,
      AnswerOptionState.selected => tokens.gold,
      AnswerOptionState.correct => tokens.success,
      AnswerOptionState.incorrect => tokens.danger,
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
            enableFeedback: false,
            onTap: _answered
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    onTap?.call();
                  },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(
                  color: border,
                  width: state == AnswerOptionState.defaultState ? 1 : 1.5,
                ),
                boxShadow: state == AnswerOptionState.selected
                    ? <BoxShadow>[
                        BoxShadow(
                          color: tokens.gold.withValues(alpha: 0.12),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: <Widget>[
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    transitionBuilder:
                        (Widget child, Animation<double> animation) =>
                            ScaleTransition(
                              scale: animation,
                              child: FadeTransition(
                                opacity: animation,
                                child: child,
                              ),
                            ),
                    child: Icon(
                      indicatorIcon,
                      key: ValueKey<AnswerOptionState>(state),
                      color: indicatorColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyLarge?.copyWith(color: fg),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
