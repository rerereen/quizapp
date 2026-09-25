import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../theme/app_tokens.dart';
import 'app_buttons.dart';

/// iOS-style sheet (rounded top corners, drag handle, explicit close action)
/// for modals like the "Chapter Complete" star-rating popup — used instead
/// of a Material [AlertDialog].
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    isDismissible: isDismissible,
    enableDrag: true,
    builder: (BuildContext context) => _AppSheetShell(child: builder(context)),
  );
}

class _AppSheetShell extends StatelessWidget {
  const _AppSheetShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.only(top: 40),
        decoration: BoxDecoration(
          color: tokens.paper,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.card),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: tokens.border,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

/// "Chapter Complete" content: title, star rating, and a primary CTA.
class ChapterCompleteSheet extends StatelessWidget {
  const ChapterCompleteSheet({
    super.key,
    required this.chapterTitle,
    required this.stars,
    required this.onContinue,
    this.maxStars = 3,
  });

  final String chapterTitle;
  final int stars;
  final int maxStars;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text('Chapter Complete!', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          chapterTitle,
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List<Widget>.generate(maxStars, (int i) {
            return Icon(
              i < stars ? CupertinoIcons.star_fill : CupertinoIcons.star,
              color: tokens.gold,
              size: 32,
            );
          }),
        ),
        const SizedBox(height: 20),
        PrimaryButton(label: 'Continue', onPressed: onContinue),
      ],
    );
  }
}
