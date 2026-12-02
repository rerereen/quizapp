import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../services/sound_service.dart';
import '../../theme/app_tokens.dart';

/// Level-select tile: icon, title, question count, and star rating.
class LevelCard extends StatelessWidget {
  const LevelCard({
    super.key,
    required this.icon,
    required this.title,
    required this.questionCount,
    required this.stars,
    this.maxStars = 3,
    this.onTap,
    this.locked = false,
  });

  final IconData icon;
  final String title;
  final int questionCount;
  final int stars;
  final int maxStars;
  final VoidCallback? onTap;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: '$title, $questionCount questions, $stars of $maxStars stars'
          '${locked ? ', locked' : ''}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          enableFeedback: false,
          onTap: locked ? null : SoundService.instance.wrapTap(onTap),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: locked
                    ? tokens.paper.withValues(alpha: 0.6)
                    : tokens.paper,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: tokens.border),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  // Fixed reference width so FittedBox only kicks in when
                  // Dynamic Type actually makes content taller than the tile.
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        locked ? CupertinoIcons.lock_fill : icon,
                        color: tokens.gold,
                        size: 26,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        title,
                        style: textTheme.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$questionCount questions',
                        style: textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List<Widget>.generate(maxStars, (int i) {
                          return Icon(
                            i < stars
                                ? CupertinoIcons.star_fill
                                : CupertinoIcons.star,
                            size: 16,
                            color: tokens.gold,
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
