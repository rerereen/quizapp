import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../theme/app_tokens.dart';

/// Correct/incorrect confirmation banner shown after an answer reveal.
class FeedbackBanner extends StatelessWidget {
  const FeedbackBanner({super.key, required this.correct, required this.message});

  final bool correct;
  final String message;

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    final Color color = correct ? tokens.success : tokens.danger;
    return Semantics(
      liveRegion: true,
      label: '${correct ? 'Correct' : 'Incorrect'}. $message',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppRadius.control),
          border: Border.all(color: color),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              correct
                  ? CupertinoIcons.check_mark_circled_solid
                  : CupertinoIcons.xmark_circle_fill,
              color: color,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
