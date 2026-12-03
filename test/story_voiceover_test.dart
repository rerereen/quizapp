import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quizapp/screens/history/story_chat_widgets.dart';
import 'package:quizapp/screens/history/villasis_history_screen.dart';
import 'package:quizapp/services/settings_service.dart';
import 'package:quizapp/services/sound_service.dart';
import 'package:quizapp/services/story_voiceover_service.dart';
import 'package:quizapp/widgets/common/answer_option_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'story_test_assets.dart';

class _FakeAudioPlayer implements AudioPlayer {
  final StreamController<ProcessingState> states =
      StreamController<ProcessingState>.broadcast(sync: true);
  final List<String> operations = <String>[];
  Completer<Duration?>? assetGate;
  bool _playing = false;

  @override
  bool get playing => _playing;

  @override
  Stream<ProcessingState> get processingStateStream => states.stream;

  @override
  Future<Duration?> setAsset(
    String assetPath, {
    String? package,
    bool preload = true,
    Duration? initialPosition,
    dynamic tag,
  }) async {
    operations.add('load:$assetPath');
    return assetGate?.future;
  }

  @override
  Future<void> play() async {
    operations.add('play');
    _playing = true;
  }

  @override
  Future<void> pause() async {
    operations.add('pause');
    _playing = false;
  }

  @override
  Future<void> stop() async {
    operations.add('stop');
    _playing = false;
  }

  @override
  Future<void> dispose() async {
    operations.add('dispose');
    await states.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingSoundService extends SoundService {
  final List<SoundEffect> effects = <SoundEffect>[];

  @override
  Future<void> play(SoundEffect effect) async {
    if (SettingsService.instance.soundEnabled) effects.add(effect);
  }
}

class _RecordingVoiceover extends StoryVoiceoverService {
  final List<String> played = <String>[];
  Completer<void>? current;
  Completer<void>? stopGate;
  int stops = 0;

  @override
  Future<void> play(String assetPath) {
    played.add(assetPath);
    current = Completer<void>();
    return current!.future;
  }

  void finish() => current!.complete();

  @override
  Future<void> stop() async {
    stops++;
    if (current != null && !current!.isCompleted) current!.complete();
    if (stopGate != null) await stopGate!.future;
  }

  @override
  Future<void> dispose() async {
    if (current != null && !current!.isCompleted) current!.complete();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('waits for completion and resets the player before each clip', () async {
    final _FakeAudioPlayer player = _FakeAudioPlayer();
    final StoryVoiceoverService service = StoryVoiceoverService(player: player);
    bool firstFinished = false;
    final Future<void> first = service.play('first.mp3').then((_) {
      firstFinished = true;
    });
    await Future<void>.delayed(Duration.zero);
    expect(player.operations, <String>['stop', 'load:first.mp3', 'play']);
    expect(firstFinished, isFalse);
    player.states.add(ProcessingState.completed);
    await first;
    expect(firstFinished, isTrue);

    final Future<void> second = service.play('second.mp3');
    await Future<void>.delayed(Duration.zero);
    expect(player.operations, <String>[
      'stop',
      'load:first.mp3',
      'play',
      'stop',
      'load:second.mp3',
      'play',
    ]);
    player.states.add(ProcessingState.completed);
    await second;
    await service.dispose();
  });

  test('stop releases a pending playback', () async {
    final _FakeAudioPlayer player = _FakeAudioPlayer();
    final StoryVoiceoverService service = StoryVoiceoverService(player: player);
    final Future<void> playback = service.play('first.mp3');
    await Future<void>.delayed(Duration.zero);
    await service.stop();
    await playback;
    await service.dispose();
  });

  test('stop releases a voiceover even while its asset is still loading', () async {
    final _FakeAudioPlayer player = _FakeAudioPlayer()
      ..assetGate = Completer<Duration?>();
    final StoryVoiceoverService service = StoryVoiceoverService(player: player);
    final Future<void> playback = service.play('first.mp3');
    await Future<void>.delayed(Duration.zero);
    expect(player.operations, contains('load:first.mp3'));

    await service.stop();
    await playback;
    expect(player.operations, isNot(contains('play')));

    final Completer<Duration?> oldLoad = player.assetGate!;
    player.assetGate = null;
    final Future<void> next = service.play('second.mp3');
    await Future<void>.delayed(Duration.zero);
    expect(player.operations.last, 'play');
    oldLoad.complete(null);
    player.states.add(ProcessingState.completed);
    await next;
    await service.dispose();
  });

  testWidgets('repeated Next presses advance after interrupting a loading clip', (
    WidgetTester tester,
  ) async {
    final Map<String, dynamic> data =
        jsonDecode(File('assets/data/villasis_history.json').readAsStringSync())
            as Map<String, dynamic>;
    data['chapters'] = <dynamic>[(data['chapters'] as List<dynamic>).first];
    installStoryAssetMocks(
      jsonBytes: Uint8List.fromList(utf8.encode(jsonEncode(data))),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SettingsService.instance.resetToDefaults();
    await SettingsService.instance.load();
    final _FakeAudioPlayer player = _FakeAudioPlayer()
      ..assetGate = Completer<Duration?>();
    final Completer<Duration?> firstLoad = player.assetGate!;
    final StoryVoiceoverService voiceover = StoryVoiceoverService(player: player);
    await tester.pumpWidget(
      MaterialApp(home: VillasisHistoryScreen(voiceoverService: voiceover)),
    );
    for (int i = 0; i < 100 && !player.operations.contains('load:assets/voiceover/intro/intro_01.mp3'); i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(player.operations, contains('load:assets/voiceover/intro/intro_01.mp3'));
    player.assetGate = null;
    await tester.pump();
    await tester.tap(find.widgetWithText(StoryWoodButton, 'NEXT'));
    for (int i = 0; i < 100 && !player.operations.contains('load:assets/voiceover/intro/intro_02.mp3'); i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(player.operations, contains('load:assets/voiceover/intro/intro_02.mp3'));
    await tester.pump();
    await tester.tap(find.widgetWithText(StoryWoodButton, 'NEXT'));
    for (int i = 0; i < 100 && !player.operations.contains('load:assets/voiceover/intro/intro_03.mp3'); i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
    expect(player.operations, contains('load:assets/voiceover/intro/intro_03.mp3'));
    firstLoad.complete(null);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('story displays each passage with its matching voiceover', (
    WidgetTester tester,
  ) async {
    final Map<String, dynamic> data =
        jsonDecode(File('assets/data/villasis_history.json').readAsStringSync())
            as Map<String, dynamic>;
    data['chapters'] = <dynamic>[(data['chapters'] as List<dynamic>).first];
    installStoryAssetMocks(
      jsonBytes: Uint8List.fromList(utf8.encode(jsonEncode(data))),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SettingsService.instance.resetToDefaults();
    await SettingsService.instance.load();
    final _RecordingVoiceover voiceover = _RecordingVoiceover();
    await tester.pumpWidget(
      MaterialApp(home: VillasisHistoryScreen(voiceoverService: voiceover)),
    );

    Future<void> waitForClip(String path) async {
      for (int i = 0; i < 100 && !voiceover.played.contains(path); i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(voiceover.played, isNotEmpty, reason: 'No clip played for $path');
      expect(voiceover.played.last, path);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> finishAndTap(String label) async {
      voiceover.finish();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final Finder button = find.widgetWithText(StoryWoodButton, label);
      expect(tester.widget<StoryWoodButton>(button).onPressed, isNotNull);
      await tester.tap(button);
      await tester.pump();
    }

    const List<(String, String, String)> passages = <(String, String, String)>[
      ('intro_01', 'Hello? Ah, there you are.', 'NEXT'),
      ('intro_02', 'I have a story for you:', 'NEXT'),
      ('intro_03', 'We will travel from Villasis', 'NEXT'),
      ('intro_04', 'Ready? Let us begin', 'START LEVEL 1'),
      ('level_1_narration_01', 'In the early 17th century', 'NEXT'),
      ('level_1_narration_02', 'The thick forest was a nesting ground', 'NEXT'),
      (
        'level_1_narration_03',
        'The forest also supplied timber',
        'START LEVEL QUIZ',
      ),
    ];
    for (int i = 0; i < passages.length; i++) {
      final (String clip, String text, String button) = passages[i];
      await waitForClip(
        'assets/voiceover/${clip.startsWith('intro') ? 'intro' : 'level_01'}/$clip.mp3',
      );
      expect(find.textContaining(text), findsOneWidget);
      expect(
        tester
            .widget<StoryWoodButton>(
              find.widgetWithText(StoryWoodButton, button),
            )
            .onPressed,
        isNotNull,
      );
      if (i == 0 || i == 3 || i == 6) {
        final int previousStops = voiceover.stops;
        final Finder next = find.widgetWithText(StoryWoodButton, button);
        if (i == 0) voiceover.stopGate = Completer<void>();
        await tester.tap(next);
        await tester.pump();
        expect(voiceover.stops, previousStops + 1);
        if (i == 0) {
          expect(tester.widget<StoryWoodButton>(next).onPressed, isNull);
          await tester.tap(next, warnIfMissed: false);
          await tester.pump();
          expect(voiceover.stops, previousStops + 1);
          voiceover.stopGate!.complete();
          voiceover.stopGate = null;
          await tester.pump();
        }
      } else {
        await finishAndTap(button);
      }
    }
    await waitForClip('assets/voiceover/level_01/level1_q1_prompt.mp3');
    expect(find.text('What was Villasis originally called?'), findsOneWidget);
    voiceover.finish();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Pandoyocan'));
    await tester.pump();
    await tester.tap(find.widgetWithText(StoryWoodButton, 'CONTINUE'));
    await tester.pump();
    await waitForClip('assets/voiceover/level_01/level1_q1_correct.mp3');
    expect(find.textContaining("That's right! Pandoyocan"), findsOneWidget);
    expect(find.byType(AnswerOptionButton), findsNothing);
    expect(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is StoryMessageBubble &&
            widget.kind == StoryMessageKind.player &&
            widget.text == 'Pandoyocan',
      ),
      findsOneWidget,
    );
    final int previousStops = voiceover.stops;
    await tester.tap(find.widgetWithText(StoryWoodButton, 'NEXT QUESTION'));
    await tester.pump();
    expect(voiceover.stops, previousStops + 1);
    await waitForClip('assets/voiceover/level_01/level1_q2_prompt.mp3');
    voiceover.finish();
    await tester.pump();
    for (
      int i = 0;
      i < 100 && find.text('Land of gold').evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Land of gold'), findsOneWidget);
    expect(find.byType(AnswerOptionButton), findsNWidgets(4));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('wrong answer plays the matching feedback clip', (
    WidgetTester tester,
  ) async {
    final Map<String, dynamic> data =
        jsonDecode(File('assets/data/villasis_history.json').readAsStringSync())
            as Map<String, dynamic>;
    data['chapters'] = <dynamic>[(data['chapters'] as List<dynamic>).first];
    installStoryAssetMocks(
      jsonBytes: Uint8List.fromList(utf8.encode(jsonEncode(data))),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      'history_progress_villasis_history_chapter': 0,
      'history_progress_villasis_history_question': 0,
      'history_progress_villasis_history_narration': 0,
      'history_progress_villasis_history_isNarration': false,
      'history_progress_villasis_history_scores': <String>['0'],
    });
    SettingsService.instance.resetToDefaults();
    await SettingsService.instance.load();
    final _RecordingVoiceover voiceover = _RecordingVoiceover();
    await tester.pumpWidget(
      MaterialApp(home: VillasisHistoryScreen(voiceoverService: voiceover)),
    );
    for (int i = 0; i < 100 && voiceover.played.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(voiceover.played, <String>['assets/voiceover/level_01/level1_q1_prompt.mp3']);
    voiceover.finish();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Malasiqui'));
    await tester.pump();
    await tester.tap(find.widgetWithText(StoryWoodButton, 'CONTINUE'));
    await tester.pump();
    expect(voiceover.played.last, 'assets/voiceover/level_01/level1_q1_incorrect.mp3');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.textContaining('Not quite. The correct answer'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('next level skips transition audio before starting its narration', (
    WidgetTester tester,
  ) async {
    final SoundService previousSoundService = SoundService.instance;
    final _RecordingSoundService sounds = _RecordingSoundService();
    SoundService.instance = sounds;
    addTearDown(() => SoundService.instance = previousSoundService);
    final Map<String, dynamic> data =
        jsonDecode(File('assets/data/villasis_history.json').readAsStringSync())
            as Map<String, dynamic>;
    data['introduction'] = <Object>[];
    final List<dynamic> chapters = data['chapters'] as List<dynamic>;
    data['chapters'] = chapters.take(2).toList();
    final Map<String, dynamic> first = chapters.first as Map<String, dynamic>;
    first['narration'] = <Object>[];
    first['questions'] = <dynamic>[(first['questions'] as List<dynamic>).first];
    first['transition'] = <Object>[
      first['transition'] as Object,
      <String, Object>{
        'text': 'A second transition passage.',
        'audioAsset': 'second_transition.mp3',
      },
    ];
    installStoryAssetMocks(
      jsonBytes: Uint8List.fromList(utf8.encode(jsonEncode(data))),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SettingsService.instance.resetToDefaults();
    await SettingsService.instance.load();
    await SettingsService.instance.setLivesEnabled(false);
    final _RecordingVoiceover voiceover = _RecordingVoiceover();
    await tester.pumpWidget(
      MaterialApp(home: VillasisHistoryScreen(voiceoverService: voiceover)),
    );

    Future<void> waitForClip(String path) async {
      for (int i = 0; i < 100 && !voiceover.played.contains(path); i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(voiceover.played.last, path);
      await tester.pump();
    }

    await waitForClip('assets/voiceover/level_01/level1_q1_prompt.mp3');
    voiceover.finish();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Pandoyocan'));
    await tester.pump();
    await tester.tap(find.widgetWithText(StoryWoodButton, 'CONTINUE'));
    await tester.pump();
    await waitForClip('assets/voiceover/level_01/level1_q1_correct.mp3');
    await tester.tap(find.widgetWithText(StoryWoodButton, 'COMPLETE LEVEL'));
    for (int i = 0; i < 100 && find.text('Level 1 results').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Level 1 results'), findsOneWidget);
    expect(
      sounds.effects.where((SoundEffect effect) => effect == SoundEffect.chapterComplete),
      hasLength(1),
    );
    final Finder resultsContinue = find.descendant(
      of: find.byType(Dialog),
      matching: find.widgetWithText(StoryWoodButton, 'CONTINUE'),
    );
    await tester.ensureVisible(resultsContinue);
    await tester.pump();
    await tester.tap(resultsContinue);
    await tester.pump();
    await waitForClip('assets/voiceover/level_01/level_1_transition_01.mp3');
    final int previousStops = voiceover.stops;
    voiceover.stopGate = Completer<void>();
    await tester.tap(find.widgetWithText(StoryWoodButton, 'NEXT LEVEL'));
    await tester.pump();
    expect(voiceover.stops, previousStops + 1);
    voiceover.stopGate!.complete();
    voiceover.stopGate = null;
    await waitForClip('assets/voiceover/level_02/level_2_narration_01.mp3');
    expect(voiceover.played, isNot(contains('second_transition.mp3')));
    expect(find.textContaining('The friars of Malasiqui'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
