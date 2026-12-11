import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/models/history_quiz_models.dart';
import 'package:quizapp/screens/history/villasis_history_screen.dart';
import 'package:quizapp/screens/home/home_screen.dart';
import 'package:quizapp/screens/settings/settings_screen.dart';
import 'package:quizapp/services/history_progress_service.dart';
import 'package:quizapp/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quizapp/screens/history/story_chat_widgets.dart';

import 'story_test_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('obsolete unlock setting cannot bypass story level locks', (
    WidgetTester tester,
  ) async {
    final Map<String, Object> data = <String, Object>{
      'id': kVillasisHistoryStoryId,
      'title': 'Test history',
      'chapters': <Object>[
        for (int i = 0; i < 2; i++)
          <String, Object>{
            'id': 'level$i',
            'title': 'Level $i',
            'questions': <Object>[
              <String, Object>{
                'id': 'question$i',
                'prompt': 'Question $i',
                'choices': <Object>[
                  <String, Object>{'id': 'a', 'text': 'Answer'},
                ],
                'correctChoiceId': 'a',
              },
            ],
          },
      ],
    };
    installStoryAssetMocks(
      jsonPath: 'assets/data/villasis_history.json',
      jsonBytes: Uint8List.fromList(utf8.encode(jsonEncode(data))),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings_unlockAllLevels': true,
    });
    await SettingsService.instance.load();
    await tester.pumpWidget(
      MaterialApp(
        home: const HomeScreen(),
        routes: <String, WidgetBuilder>{
          '/settings': (_) => const SettingsScreen(),
        },
      ),
    );
    for (int i = 0; i < 100 && find.text('LEVEL 2').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'LEVEL 2'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Unlock All Levels'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      const MaterialApp(home: VillasisHistoryScreen(chapterIndex: 1)),
    );
    for (
      int i = 0;
      i < 100 &&
          find.text('This level is not unlocked yet.').evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('This level is not unlocked yet.'), findsOneWidget);
  });

  test('unlocks survive clearing resume and reset clears unlocks', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'history_progress_villasis_history_chapter': 2,
      'history_progress_villasis_history_scores': <String>['1', '1', '0'],
    });
    expect(await HistoryProgress.completedChapters(kVillasisHistoryStoryId), 2);
    await HistoryProgress.completeChapter(kVillasisHistoryStoryId, 2);
    await HistoryProgress.clearResume(kVillasisHistoryStoryId);
    expect(await HistoryProgress.completedChapters(kVillasisHistoryStoryId), 3);
    await HistoryProgress.completeChapter(kVillasisHistoryStoryId, 0);
    expect(await HistoryProgress.completedChapters(kVillasisHistoryStoryId), 3);
    await HistoryProgress.clear(kVillasisHistoryStoryId);
    expect(await HistoryProgress.completedChapters(kVillasisHistoryStoryId), 0);
  });

  test('legacy unlocks survive replaying an earlier chapter', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'history_progress_villasis_history_chapter': 2,
      'history_progress_villasis_history_scores': <String>['1', '1', '0'],
    });
    await HistoryProgress.save(
      kVillasisHistoryStoryId,
      const HistoryProgress(
        chapterIndex: 0,
        questionIndex: 0,
        narrationIndex: 0,
        isNarrationStage: false,
        scores: <int>[0, 0, 0],
      ),
    );
    expect(await HistoryProgress.completedChapters(kVillasisHistoryStoryId), 2);
    await HistoryProgress.clearResume(kVillasisHistoryStoryId);
    expect(await HistoryProgress.completedChapters(kVillasisHistoryStoryId), 2);
  });

  test('invalidated resume data does not clear completed chapters', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'history_progress_villasis_history_chapter': 2,
      'history_progress_villasis_history_scores': <String>['1', '1', '0'],
    });
    await HistoryProgress.clearIfScoreCountDiffers(kVillasisHistoryStoryId, 4);
    expect(await HistoryProgress.load(kVillasisHistoryStoryId), isNull);
    expect(await HistoryProgress.completedChapters(kVillasisHistoryStoryId), 2);
    await HistoryProgress.clear(kVillasisHistoryStoryId);
    expect(await HistoryProgress.completedChapters(kVillasisHistoryStoryId), 0);
  });

  testWidgets('summary returns home without resetting levels', (
    WidgetTester tester,
  ) async {
    final Map<String, dynamic> data = <String, dynamic>{
      'id': kVillasisHistoryStoryId,
      'title': 'Test history',
      'guideName': 'Guide',
      'chapters': <Object>[
        <String, Object>{'id': 'one', 'title': 'First'},
        <String, Object>{'id': 'two', 'title': 'Second'},
      ],
    };
    installStoryAssetMocks(
      jsonPath: 'assets/data/villasis_history.json',
      jsonBytes: Uint8List.fromList(utf8.encode(jsonEncode(data))),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      'history_progress_villasis_history_completed': 2,
    });
    SettingsService.instance.resetToDefaults();
    await SettingsService.instance.load();
    await tester.pumpWidget(
      MaterialApp(
        home: HistorySummaryScreen(
          data: VillasisHistoryData.fromJson(data),
          chapterScores: const <int>[0, 0],
        ),
        routes: <String, WidgetBuilder>{
          '/home': (_) => const HomeScreen(),
          '/settings': (_) => const SettingsScreen(),
        },
      ),
    );
    expect(find.text('PLAY AGAIN'), findsNothing);
    await tester.ensureVisible(find.text('RETURN HOME'));
    await tester.tap(find.text('RETURN HOME'));
    for (int i = 0; i < 100 && find.text('LEVEL 2').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(await HistoryProgress.completedChapters(kVillasisHistoryStoryId), 2);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'LEVEL 2'),
          )
          .onPressed,
      isNotNull,
    );

    await tester.tap(find.byTooltip('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(
      find.text('Reset History Progress'),
      200,
      scrollable: find.descendant(
        of: find.byType(SettingsScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.ensureVisible(find.text('Reset History Progress'));
    await tester.pump();
    await tester.tap(find.text('Reset History Progress'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Confirm'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    for (int i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final Finder level = find.widgetWithText(OutlinedButton, 'LEVEL 2');
      if (level.evaluate().isNotEmpty &&
          tester.widget<OutlinedButton>(level).onPressed == null) {
        break;
      }
    }
    expect(await HistoryProgress.completedChapters(kVillasisHistoryStoryId), 0);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'LEVEL 2'),
          )
          .onPressed,
      isNull,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('chapter selection unlocks next and keeps saved story position', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 440);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final String longPrompt = List<String>.filled(
      30,
      'Next question',
    ).join(' ');
    final Map<String, Object> data = <String, Object>{
      'id': kVillasisHistoryStoryId,
      'title': 'Test history',
      'guideName': 'Guide',
      'introduction': <Object>[],
      'chapters': <Object>[
        <String, Object>{
          'id': 'one',
          'title': 'First',
          'narration': <Object>[],
          'questions': <Object>[
            <String, Object>{
              'id': 'one',
              'prompt': 'First question',
              'choices': <Object>[
                <String, Object>{'id': 'a', 'text': 'First answer'},
              ],
              'correctChoiceId': 'a',
              'feedbackCorrect': 'Correct',
            },
            <String, Object>{
              'id': 'two',
              'prompt': longPrompt,
              'choices': <Object>[
                <String, Object>{'id': 'a', 'text': 'Second answer'},
              ],
              'correctChoiceId': 'a',
              'feedbackCorrect': 'Correct',
            },
          ],
        },
        <String, Object>{
          'id': 'two',
          'title': 'Second',
          'narration': <Object>[],
          'questions': <Object>[
            <String, Object>{
              'id': 'three',
              'prompt': 'Another question',
              'choices': <Object>[
                <String, Object>{'id': 'a', 'text': 'Answer'},
              ],
              'correctChoiceId': 'a',
            },
          ],
        },
      ],
    };
    final Uint8List bytes = Uint8List.fromList(utf8.encode(jsonEncode(data)));
    installStoryAssetMocks(
      jsonPath: 'assets/data/villasis_history.json',
      jsonBytes: bytes,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      'history_progress_villasis_history_chapter': 0,
      'history_progress_villasis_history_question': 1,
      'history_progress_villasis_history_narration': 0,
      'history_progress_villasis_history_isNarration': false,
      'history_progress_villasis_history_scores': <String>['1', '0'],
    });
    SettingsService.instance.resetToDefaults();
    await SettingsService.instance.load();
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    Future<void> waitFor(String text) async {
      for (int i = 0; i < 400 && find.text(text).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text(text), findsOneWidget);
    }

    Future<void> waitForEnabledButton(String label) async {
      final Finder button = find.widgetWithText(StoryWoodButton, label);
      for (int index = 0; index < 300; index++) {
        if (button.evaluate().isNotEmpty &&
            tester.widget<StoryWoodButton>(button).onPressed != null) {
          return;
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      fail('$label did not become enabled.');
    }

    await waitFor('LEVEL 1');
    await waitFor('0 KP');
    final Text homeKnowledgePoints = tester.widget<Text>(find.text('0 KP'));
    expect(homeKnowledgePoints.style?.fontSize, greaterThanOrEqualTo(18));
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'LEVEL 2'),
          )
          .onPressed,
      isNull,
    );
    await tester.ensureVisible(find.text('LEVEL 1'));
    await tester.pump();
    await tester.tap(find.text('LEVEL 1'));
    await tester.pump();
    await waitFor('First answer');
    await tester.tap(find.byTooltip('Back to library'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('This replay will not be saved.'), findsOneWidget);
    await tester.tap(find.text('Leave'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final HistoryProgress replayExit = (await HistoryProgress.load(
      kVillasisHistoryStoryId,
    ))!;
    expect(replayExit.questionIndex, 1);
    expect(replayExit.scores, <int>[1, 0]);
    await waitFor('LEVEL 1');
    await tester.ensureVisible(find.text('LEVEL 1'));
    await tester.pump();
    await tester.tap(find.text('LEVEL 1'));
    await tester.pump();
    await waitFor('First answer');
    await tester.tap(find.text('First answer'));
    await tester.pump();
    await waitFor('CONTINUE');
    await waitForEnabledButton('CONTINUE');
    await tester.tap(find.widgetWithText(StoryWoodButton, 'CONTINUE'));
    await tester.pump();
    await waitFor('NEXT QUESTION');
    await waitForEnabledButton('NEXT QUESTION');
    await tester.tap(find.widgetWithText(StoryWoodButton, 'NEXT QUESTION'));
    await tester.pump();
    await waitFor('Second answer');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));

    final Rect viewport = tester.getRect(find.byType(ListView));
    final Finder promptFinder = find.textContaining(
      'Next question',
      findRichText: true,
    );
    expect(promptFinder, findsOneWidget);
    final Rect prompt = tester.getRect(promptFinder);
    expect(prompt.bottom, greaterThan(viewport.top));
    expect(prompt.bottom, lessThanOrEqualTo(viewport.bottom));

    await tester.tap(find.text('Second answer'));
    await tester.pump();
    await waitFor('CONTINUE');
    await waitForEnabledButton('CONTINUE');
    await tester.tap(find.widgetWithText(StoryWoodButton, 'CONTINUE'));
    await tester.pump();
    await waitFor('COMPLETE LEVEL');
    await waitForEnabledButton('COMPLETE LEVEL');
    await tester.tap(find.widgetWithText(StoryWoodButton, 'COMPLETE LEVEL'));
    await tester.pump();
    await waitFor('Level 1 results');
    expect(find.text('Score: 2 / 2'), findsOneWidget);
    expect(find.text('Accuracy: 100%'), findsOneWidget);
    expect(find.text('30 KP'), findsOneWidget);
    final Text knowledgePoints = tester.widget<Text>(find.text('30 KP'));
    expect(knowledgePoints.style?.fontSize, greaterThanOrEqualTo(24));
    expect(find.text('LEVEL 1 COMPLETE'), findsNothing);
    final Finder resultsContinue = find.descendant(
      of: find.byType(Dialog),
      matching: find.widgetWithText(StoryWoodButton, 'CONTINUE'),
    );
    await tester.ensureVisible(resultsContinue);
    await tester.pump();
    await tester.tap(resultsContinue);
    await tester.pump();
    await waitFor('LEVEL 1 COMPLETE');
    expect(await HistoryProgress.completedChapters(kVillasisHistoryStoryId), 1);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('FINISH LEVEL'));
    await tester.pump(const Duration(milliseconds: 500));
    await waitFor('LEVEL 2');
    final Finder chapterTwo = find.widgetWithText(OutlinedButton, 'LEVEL 2');
    for (int i = 0; i < 30; i++) {
      if (tester.widget<OutlinedButton>(chapterTwo).onPressed != null) break;
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.widget<OutlinedButton>(chapterTwo).onPressed, isNotNull);
    final HistoryProgress saved = (await HistoryProgress.load(
      kVillasisHistoryStoryId,
    ))!;
    expect(saved.chapterIndex, 0);
    expect(saved.questionIndex, 1);
    expect(saved.scores, <int>[1, 0]);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
