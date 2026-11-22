import 'package:flutter/cupertino.dart';

import '../../services/sound_service.dart';
import '../../theme/app_tokens.dart';

/// iOS-style segmented control (e.g. Settings > Text Size), themed with the
/// app's paper/gold tokens instead of Cupertino's default blue.
class AppSegmentedControl<T extends Object> extends StatelessWidget {
  const AppSegmentedControl({
    super.key,
    required this.groupValue,
    required this.children,
    required this.onValueChanged,
  });

  final T groupValue;
  final Map<T, Widget> children;
  final ValueChanged<T> onValueChanged;

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens tokens = context.tokens;
    return CupertinoSlidingSegmentedControl<T>(
      groupValue: groupValue,
      backgroundColor: tokens.border,
      thumbColor: tokens.paper,
      children: children,
      onValueChanged: (T? value) {
        if (value != null) {
          SoundService.instance.runTap(() => onValueChanged(value));
        }
      },
    );
  }
}
