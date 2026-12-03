import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import 'settings_service.dart';

/// Sound effect hooks used across the quiz screens.
enum SoundEffect {
  correctAnswer,
  incorrectAnswer,
  chapterComplete,
  buttonTap,
  gameOver,
}

class SoundService {
  SoundService({AudioPlayer? player}) : _player = player;

  static SoundService _instance = SoundService();

  static SoundService get instance => _instance;

  @visibleForTesting
  static set instance(SoundService service) => _instance = service;

  AudioPlayer? _player;
  int _generation = 0;

  void runTap(VoidCallback action) {
    action();
    unawaited(play(SoundEffect.buttonTap));
  }

  VoidCallback? wrapTap(VoidCallback? action) =>
      action == null ? null : () => runTap(action);

  Future<void> play(SoundEffect effect) async {
    if (!SettingsService.instance.soundEnabled) return;
    final String assetPath = switch (effect) {
      SoundEffect.correctAnswer => 'assets/sfx/correct.mp3',
      SoundEffect.incorrectAnswer => 'assets/sfx/incorrect.mp3',
      SoundEffect.chapterComplete => 'assets/sfx/resultsopen.mp3',
      SoundEffect.buttonTap => 'assets/sfx/button_tap.mp3',
      SoundEffect.gameOver => 'assets/sfx/out of lives.mp3',
    };
    final AudioPlayer player = _player ??= AudioPlayer();
    final int generation = ++_generation;
    try {
      await player.stop();
      if (generation != _generation) return;
      await player.setAsset(assetPath);
      if (generation != _generation) return;
      final double volume = SettingsService.instance.soundVolume;
      await player.setVolume(
        effect == SoundEffect.buttonTap ? volume * 0.35 : volume,
      );
      if (generation != _generation) return;
      unawaited(
        player.play().catchError((Object error, StackTrace stackTrace) {
          if (generation == _generation) {
            debugPrint('Sound effect unavailable: $error');
          }
        }),
      );
    } on PlayerException catch (error) {
      debugPrint('Sound effect unavailable: ${error.message}');
    } on PlayerInterruptedException catch (error) {
      if (generation == _generation) {
        debugPrint('Sound effect interrupted: $error');
      }
    } on PlatformException catch (error) {
      debugPrint('Sound effect unavailable: $error');
    } on MissingPluginException catch (error) {
      debugPrint('Sound effect unavailable: $error');
    }
  }

  Future<void> dispose() async {
    _generation++;
    final AudioPlayer? player = _player;
    _player = null;
    await player?.dispose();
  }
}
