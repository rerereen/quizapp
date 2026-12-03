import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

class StoryVoiceoverService {
  StoryVoiceoverService({AudioPlayer? player}) : _player = player;

  AudioPlayer? _player;
  Completer<void>? _pendingPlayback;
  int _generation = 0;

  Future<void> play(String assetPath) async {
    final AudioPlayer player = _player ??= AudioPlayer();
    final int generation = ++_generation;
    final Completer<void> completion = Completer<void>();
    _pendingPlayback = completion;
    try {
      // Releasing the platform player prevents its web playlist cache from
      // reusing the previous clip when the next asset is loaded.
      await Future.any<void>(<Future<void>>[player.stop(), completion.future]);
      if (generation != _generation) return;
      await Future.any<void>(<Future<void>>[
        player.setAsset(assetPath).then((_) {}),
        completion.future,
      ]);
      if (generation != _generation) return;

      final StreamSubscription<ProcessingState> subscription = player
          .processingStateStream
          .listen(
            (ProcessingState state) {
              if (state == ProcessingState.completed &&
                  !completion.isCompleted) {
                completion.complete();
              }
            },
            onError: (Object error, StackTrace stackTrace) {
              if (!completion.isCompleted) {
                completion.completeError(error, stackTrace);
              }
            },
          );
      try {
        unawaited(
          player.play().catchError((Object error, StackTrace stackTrace) {
            if (!completion.isCompleted) {
              completion.completeError(error, stackTrace);
            }
          }),
        );
        await completion.future;
      } finally {
        unawaited(subscription.cancel());
      }
    } on PlayerException catch (error) {
      debugPrint('Story voiceover unavailable: ${error.message}');
    } on PlayerInterruptedException catch (error) {
      if (generation == _generation) {
        debugPrint('Story voiceover interrupted: $error');
      }
    } on PlatformException catch (error) {
      debugPrint('Story voiceover unavailable: $error');
    } on MissingPluginException catch (error) {
      debugPrint('Story voiceover unavailable: $error');
    } finally {
      if (identical(_pendingPlayback, completion)) _pendingPlayback = null;
    }
  }

  Future<void> stop() async {
    _generation++;
    final Completer<void>? pending = _pendingPlayback;
    if (pending != null && !pending.isCompleted) pending.complete();
    final AudioPlayer? player = _player;
    if (player == null) return;
    try {
      await player.stop();
    } on PlayerException catch (error) {
      debugPrint('Story voiceover could not stop: ${error.message}');
    } on PlatformException catch (error) {
      debugPrint('Story voiceover could not stop: $error');
    } on MissingPluginException catch (error) {
      debugPrint('Story voiceover could not stop: $error');
    }
  }

  Future<void> dispose() async {
    await stop();
    final AudioPlayer? player = _player;
    _player = null;
    await player?.dispose();
  }
}
