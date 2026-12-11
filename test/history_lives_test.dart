import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/screens/history/story_chat_widgets.dart';
import 'package:quizapp/screens/history/villasis_history_screen.dart';
import 'package:quizapp/services/history_progress_service.dart';
import 'package:quizapp/services/settings_service.dart';
import 'package:quizapp/services/story_voiceover_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'story_test_assets.dart';

const String _storyId = 'lives_test';
const String _storyPath = 'test-lives.json';

class _PendingVoiceover extends StoryVoiceoverService {
  final Completer<void> playback = Completer<void>();

  @override
  Future<void> play(String assetPath) => playback.future;

  @override
  Future<void> dispose() async {
    if (!playback.isCompleted) playback.complete();
  }
}

final Map<String, Object> _storyData = <String, Object>{
  'id': _storyId,
  'title': 'Lives test',
  'guideName': 'Female Librarian',
  'introduction': <Object>[],
  'chapters': <Object>[
    <String, Object>{
      'id': 'first',
      'title': 'First Level',
      'narration': <Object>[],
      'questions': <Object>[
        <String, Object>{
          'id': 'first',
          'prompt': 'First level question',
          'choices': <Object>[
            <String, Object>{'id': 'right', 'text': 'First answer'},
          ],
          'correctChoiceId': 'right',
          'feedbackCorrect': 'Correct.',
        },
      ],
    },
    <String, Object>{
      'id': 'second',
      'title': 'Second Level',
      'narration': <Object>['Second level narration.'],
      'questions': <Object>[
        for (int index = 1; index <= 3; index++)
          <String, Object>{
            'id': 'second-$index',
            'prompt': 'Level two question $index',
            'choices': <Object>[
              <String, Object>{'id': 'wrong', 'text': 'Wrong answer $index'},
              <String, Object>{'id': 'right', 'text': 'Right answer $index'},
            ],
            'correctChoiceId': 'right',
            'feedbackCorrect': 'Correct answer $index.',
            'feedbackIncorrect': 'Incorrect answer $index.',
          },
      ],
    },
  ],
};

Future<void> _pumpLivesScreen(
  WidgetTester tester, {
  required bool livesEnabled,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'settings_livesEnabled': livesEnabled,
    'history_progress_${_storyId}_chapter': 1,
    'history_progress_${_storyId}_question': 0,
    'history_progress_${_storyId}_narration': 0,
    'history_progress_${_storyId}_isNarration': true,
    'history_progress_${_storyId}_scores': <String>['0', '0'],
    'history_progress_${_storyId}_completed': 1,
  });
  await SettingsService.instance.load();
  installStoryAssetMocks(
    jsonPath: _storyPath,
    jsonBytes: Uint8List.fromList(utf8.encode(jsonEncode(_storyData))),
  );
  await tester.pumpWidget(
    const MaterialApp(home: VillasisHistoryScreen(assetPath: _storyPath)),
  );
}

Future<void> _waitForText(WidgetTester tester, String text) async {
  final Finder textFinder = find.text(text, findRichText: true);
  for (int index = 0; index < 300 && textFinder.evaluate().isEmpty; index++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(textFinder, findsOneWidget);
}

Future<void> _tapEnabledButton(WidgetTester tester, String label) async {
  final Finder button = find.widgetWithText(StoryWoodButton, label);
  for (int index = 0; index < 300; index++) {
    if (button.evaluate().isNotEmpty &&
        tester.widget<StoryWoodButton>(button).onPressed != null) {
      await tester.tap(button);
      await tester.pump();
      return;
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
  fail('$label did not become enabled.');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'story narration exits immediately and a quiz exit restores lives',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'settings_livesEnabled': true,
        'history_progress_${_storyId}_chapter': 1,
        'history_progress_${_storyId}_question': 0,
        'history_progress_${_storyId}_narration': 0,
        'history_progress_${_storyId}_isNarration': true,
        'history_progress_${_storyId}_scores': <String>['0', '0'],
        'history_progress_${_storyId}_completed': 1,
      });
      await SettingsService.instance.load();
      installStoryAssetMocks(
        jsonPath: _storyPath,
        jsonBytes: Uint8List.fromList(utf8.encode(jsonEncode(_storyData))),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const VillasisHistoryScreen(assetPath: _storyPath),
                ),
              ),
              child: const Text('OPEN'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('OPEN'));
      await _waitForText(tester, 'A NOTE FROM THE LIBRARIAN');
      await _tapEnabledButton(tester, 'I UNDERSTAND');
      await _waitForText(tester, 'Second level narration.');
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('OPEN'), findsOneWidget);
      expect(find.text('Leave story quiz?'), findsNothing);

      await tester.tap(find.text('OPEN'));
      await _waitForText(tester, 'A NOTE FROM THE LIBRARIAN');
      await _tapEnabledButton(tester, 'I UNDERSTAND');
      await _waitForText(tester, 'Second level narration.');
      await _tapEnabledButton(tester, 'START LEVEL QUIZ');
      await _waitForText(tester, 'Wrong answer 1');
      await tester.tap(find.text('Wrong answer 1'));
      await tester.pump();
      await _tapEnabledButton(tester, 'CONTINUE');
      await tester.tap(find.byTooltip('Back to library'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Leave'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final HistoryProgress progress = (await HistoryProgress.load(_storyId))!;
      expect(progress.questionIndex, 0);
      expect(progress.livesRemaining, 3);
      expect(progress.scores, <int>[0, 0]);
    },
  );

  testWidgets(
    'last-life feedback waits for leave confirmation before showing restart',
    (WidgetTester tester) async {
      final Map<String, dynamic> data =
          jsonDecode(jsonEncode(_storyData)) as Map<String, dynamic>;
      final List<dynamic> chapters = data['chapters'] as List<dynamic>;
      final Map<String, dynamic> second = chapters[1] as Map<String, dynamic>;
      final List<dynamic> questions = second['questions'] as List<dynamic>;
      final Map<String, dynamic> question =
          questions[0] as Map<String, dynamic>;
      question['feedbackIncorrectAudioAsset'] = 'feedback.mp3';
      SharedPreferences.setMockInitialValues(<String, Object>{
        'settings_livesEnabled': true,
        'history_progress_${_storyId}_chapter': 1,
        'history_progress_${_storyId}_question': 0,
        'history_progress_${_storyId}_narration': 0,
        'history_progress_${_storyId}_isNarration': false,
        'history_progress_${_storyId}_scores': <String>['0', '0'],
        'history_progress_${_storyId}_lives': 1,
        'history_progress_${_storyId}_completed': 1,
      });
      await SettingsService.instance.load();
      installStoryAssetMocks(
        jsonPath: _storyPath,
        jsonBytes: Uint8List.fromList(utf8.encode(jsonEncode(data))),
      );
      final _PendingVoiceover voiceover = _PendingVoiceover();
      await tester.pumpWidget(
        MaterialApp(
          home: VillasisHistoryScreen(
            assetPath: _storyPath,
            voiceoverService: voiceover,
          ),
        ),
      );
      await _waitForText(tester, 'A NOTE FROM THE LIBRARIAN');
      await _tapEnabledButton(tester, 'I UNDERSTAND');
      await _waitForText(tester, 'Wrong answer 1');
      await tester.tap(find.text('Wrong answer 1'));
      await tester.pump();
      await _tapEnabledButton(tester, 'CONTINUE');
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Leave story quiz?'), findsOneWidget);
      voiceover.playback.complete();
      await tester.pump();
      expect(find.text('OUT OF HEARTS'), findsNothing);
      await tester.tap(find.text('Stay'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await _waitForText(tester, 'OUT OF HEARTS');
    },
  );

  testWidgets(
    'level narration hides during quiz and three misses restart that level',
    (WidgetTester tester) async {
      await _pumpLivesScreen(tester, livesEnabled: true);

      await _waitForText(tester, 'A NOTE FROM THE LIBRARIAN');
      expect(
        find.byKey(const ValueKey<String>('librarian-portrait')),
        findsWidgets,
      );
      await _tapEnabledButton(tester, 'I UNDERSTAND');
      await _waitForText(tester, 'Second level narration.');
      expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(3));

      await _tapEnabledButton(tester, 'START LEVEL QUIZ');
      await _waitForText(tester, 'Level two question 1');
      expect(find.text('Second level narration.'), findsNothing);
      expect(find.text('SCORE 0'), findsOneWidget);

      for (int index = 1; index <= 3; index++) {
        await tester.tap(find.text('Wrong answer $index'));
        await tester.pump();
        await _tapEnabledButton(tester, 'CONTINUE');

        if (index < 3) {
          expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(3 - index));
          await _tapEnabledButton(tester, 'NEXT QUESTION');
          await _waitForText(tester, 'Level two question ${index + 1}');
          final HistoryProgress? progress = await HistoryProgress.load(
            _storyId,
          );
          expect(progress?.livesRemaining, 3 - index);
        }
      }

      await _waitForText(tester, 'OUT OF HEARTS');
      expect(
        find.byKey(const ValueKey<String>('librarian-portrait')),
        findsWidgets,
      );
      await _tapEnabledButton(tester, 'RESTART LEVEL');
      await _waitForText(tester, 'Level two question 1');
      expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(3));
      expect(find.text('A NOTE FROM THE LIBRARIAN'), findsNothing);

      final HistoryProgress? progress = await HistoryProgress.load(_storyId);
      expect(progress?.chapterIndex, 1);
      expect(progress?.questionIndex, 0);
      expect(progress?.scores[1], 0);
      expect(progress?.livesRemaining, 3);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('disabling lives hides the warning and hearts', (
    WidgetTester tester,
  ) async {
    await _pumpLivesScreen(tester, livesEnabled: false);
    await _waitForText(tester, 'Second level narration.');

    expect(find.text('A NOTE FROM THE LIBRARIAN'), findsNothing);
    expect(find.byIcon(Icons.favorite_rounded), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('story results must be acknowledged before the next level', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings_livesEnabled': false,
    });
    await SettingsService.instance.load();
    installStoryAssetMocks(
      jsonPath: _storyPath,
      jsonBytes: Uint8List.fromList(utf8.encode(jsonEncode(_storyData))),
    );
    await tester.pumpWidget(
      const MaterialApp(home: VillasisHistoryScreen(assetPath: _storyPath)),
    );
    await _waitForText(tester, 'First answer');
    await tester.tap(find.text('First answer'));
    await tester.pump();
    await _tapEnabledButton(tester, 'CONTINUE');
    expect(find.text('SCORE 1'), findsOneWidget);
    await _tapEnabledButton(tester, 'COMPLETE LEVEL');
    await _waitForText(tester, 'Level 1 results');
    expect(find.text('Score: 1 / 1'), findsOneWidget);
    expect(find.text('Accuracy: 100%'), findsOneWidget);
    expect(find.text('15 KP'), findsOneWidget);
    final Text knowledgePoints = tester.widget<Text>(find.text('15 KP'));
    expect(knowledgePoints.style?.fontSize, greaterThanOrEqualTo(24));
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(LibrarianPortrait),
      ),
      findsOneWidget,
    );
    expect(find.text('Second level narration.'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Level 1 results'), findsOneWidget);
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pump();
    expect(tester.takeException(), isNull);
    final Finder continueButton = find.widgetWithText(
      StoryWoodButton,
      'CONTINUE',
    );
    await tester.ensureVisible(continueButton);
    await tester.pump();
    await tester.tap(continueButton);
    await tester.pump();
    await _tapEnabledButton(tester, 'NEXT LEVEL');
    await _waitForText(tester, 'Second level narration.');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
