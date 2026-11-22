import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'settings_service.dart';

/// Sound effect hooks used across the quiz screens.
enum SoundEffect {
  correctAnswer,
  incorrectAnswer,
  chapterComplete,
  buttonTap,
  gameOver,
}

/// Plays a generic system sound until dedicated effect assets are available.
class SoundService {
  SoundService._();

  static final SoundService instance = SoundService._();

  void runTap(VoidCallback action) {
    action();
    unawaited(play(SoundEffect.buttonTap));
  }

  VoidCallback? wrapTap(VoidCallback? action) =>
      action == null ? null : () => runTap(action);

  Future<void> play(SoundEffect effect) async {
    if (!SettingsService.instance.soundEnabled) return;
    final bool desktop =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.linux);
    try {
      await SystemSound.play(
        desktop ? SystemSoundType.alert : SystemSoundType.click,
      );
    } on PlatformException catch (error) {
      debugPrint('Sound effect unavailable: $error');
    } on MissingPluginException catch (error) {
      debugPrint('Sound effect unavailable: $error');
    }
  }
}
