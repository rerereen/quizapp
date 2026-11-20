import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

abstract class StoryNarrationController extends ChangeNotifier {
  bool get isPlaying;
  bool get isUnavailable;
  void play(String text);
  void stop();
}

class StoryNarrationService extends StoryNarrationController {
  StoryNarrationService() {
    _tts.setCompletionHandler(_finished);
    _tts.setErrorHandler((dynamic error) {
      debugPrint('Story narration error: $error');
      _unavailable = true;
      _finished();
    });
  }

  final FlutterTts _tts = FlutterTts();
  Future<void> _queue = Future<void>.value();
  int _generation = 0;
  bool _playing = false;
  bool _unavailable = false;
  bool _disposed = false;

  @override
  bool get isPlaying => _playing;
  @override
  bool get isUnavailable => _unavailable;

  @override
  void play(String text) {
    final int generation = ++_generation;
    _playing = true;
    _unavailable = false;
    notifyListeners();
    _enqueue(() async {
      if (generation != _generation) return;
      final dynamic stopResult = await _tts.stop();
      if (kIsWeb && stopResult == null) {
        throw PlatformException(
          code: 'tts_unavailable',
          message: 'Speech synthesis is not supported.',
        );
      }
      if (generation != _generation) return;
      final dynamic result = await _tts.speak(text);
      if (generation == _generation &&
          result != 1 &&
          !(kIsWeb && result == null)) {
        throw PlatformException(
          code: 'tts_unavailable',
          message: 'Speech could not be started.',
        );
      }
    });
  }

  @override
  void stop() {
    ++_generation;
    if (_playing) {
      _playing = false;
      if (!_disposed) notifyListeners();
    }
    _enqueue(() async {
      await _tts.stop();
    });
  }

  void _enqueue(Future<void> Function() action) {
    _queue = _queue.then((_) async {
      try {
        await action();
      } on MissingPluginException catch (error) {
        _reportError(error);
      } on PlatformException catch (error) {
        _reportError(error);
      }
    });
  }

  void _reportError(Object error) {
    debugPrint('Story narration unavailable: $error');
    _unavailable = true;
    _finished();
  }

  void _finished() {
    _playing = false;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    stop();
    _disposed = true;
    super.dispose();
  }
}
