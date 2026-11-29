import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/screens/home/home_screen.dart';
import 'package:quizapp/services/history_progress_service.dart';
import 'package:quizapp/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quizapp/screens/history/story_chat_widgets.dart';

import 'story_test_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
      'settings_narrationEnabled': false,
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
