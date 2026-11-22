import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../services/sound_service.dart';
import '../../theme/app_tokens.dart';

/// Shared header: iOS-style leading chevron (+ optional previous-screen
/// label) and a centered title, matching [AppBar] height/safe-area handling
/// but rendered with the app's own paper/ink tokens.
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.previousScreenLabel,
    this.onBack,
    this.actions,
  });

  final String title;
  final String? previousScreenLabel;
  final VoidCallback? onBack;
  final List<Widget>? actions;

  static const double _toolbarHeight = 56;

  @override
  Size get preferredSize => const Size.fromHeight(_toolbarHeight);

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    final bool canPop = Navigator.of(context).canPop();
    final double topInset = MediaQuery.paddingOf(context).top;
    return Material(
      color: Colors.transparent,
      child: SizedBox(
        height: _toolbarHeight + topInset,
        child: Padding(
          padding: EdgeInsets.only(top: topInset),
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Center(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (canPop || onBack != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _BackButton(
                    label: previousScreenLabel,
                    color: tokens.primary,
                    onTap: onBack ?? () => Navigator.of(context).maybePop(),
                  ),
                ),
              if (actions != null)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Row(mainAxisSize: MainAxisSize.min, children: actions!),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.color, required this.onTap, this.label});

  final Color color;
  final VoidCallback onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label == null ? 'Back' : 'Back to $label',
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(44, 44),
        onPressed: SoundService.instance.wrapTap(onTap),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(CupertinoIcons.chevron_back, color: color, size: 22),
            if (label != null)
              Padding(
                padding: const EdgeInsets.only(left: 2),
                child: Text(
                  label!,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(color: color),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
