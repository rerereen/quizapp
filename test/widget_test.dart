import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/main.dart';
import 'package:quizapp/models/history_quiz_models.dart';
import 'package:quizapp/screens/history/villasis_history_screen.dart';
import 'package:quizapp/screens/history/story_chat_widgets.dart';
import 'package:quizapp/services/history_quiz_data_service.dart';
import 'package:quizapp/services/history_progress_service.dart';
import 'package:quizapp/services/settings_service.dart';
import 'package:quizapp/widgets/common/answer_option_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'story_test_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('home back asks before exiting', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.instance.load();
    installStoryAssetMocks();
    int exits = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (
          MethodCall call,
        ) async {
          if (call.method == 'SystemNavigator.pop') exits++;
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });
    await tester.pumpWidget(const MyApp());
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Exit VillaQuiz?'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(exits, 0);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Exit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(exits, 1);
  });

  testWidgets('story back saves a consistent question checkpoint', (
    WidgetTester tester,
  ) async {
    installStoryAssetMocks();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'history_progress_villasis_history_chapter': 0,
      'history_progress_villasis_history_question': 0,
      'history_progress_villasis_history_narration': 0,
      'history_progress_villasis_history_isNarration': false,
      'history_progress_villasis_history_scores': <String>['0'],
    });
    await SettingsService.instance.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const VillasisHistoryScreen(),
              ),
            ),
            child: const Text('OPEN'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('OPEN'));
    for (
      int i = 0;
      i < 300 && find.text('Pandoyocan').evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.text('Pandoyocan'));
    await tester.pump();
    final Finder submit = find.widgetWithText(StoryWoodButton, 'CONTINUE');
    for (int i = 0; i < 300; i++) {
      if (submit.evaluate().isNotEmpty &&
          tester.widget<StoryWoodButton>(submit).onPressed != null) {
        break;
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(submit);
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Leave story quiz?'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byTooltip('Back to library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Leave'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('OPEN'), findsOneWidget);
    final HistoryProgress progress = (await HistoryProgress.load(
      kVillasisHistoryStoryId,
    ))!;
    expect(progress.questionIndex, 0);
    expect(progress.scores, <int>[0]);
    expect(progress.isNarrationStage, isFalse);
  });

  testWidgets('story introduction leaves without a confirmation', (
    WidgetTester tester,
  ) async {
    installStoryAssetMocks();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.instance.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const VillasisHistoryScreen(),
              ),
            ),
            child: const Text('OPEN'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('OPEN'));
    for (
      int i = 0;
      i < 300 && find.byTooltip('Back to library').evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.byTooltip('Back to library'));
    await tester.pumpAndSettle();
    expect(find.text('OPEN'), findsOneWidget);
    expect(find.text('Leave story quiz?'), findsNothing);
  });

  test(
    'story data preserves all twelve levels and sixty four-choice questions',
    () async {
      final VillasisHistoryData data = await const HistoryQuizDataService()
          .load('assets/data/villasis_history.json');

      expect(data.chapters, hasLength(12));
      expect(
        data.chapters.fold<int>(
          0,
          (int total, HistoryChapter chapter) =>
              total + chapter.questions.length,
        ),
        60,
      );
      for (final HistoryChapter chapter in data.chapters) {
        expect(chapter.questions, hasLength(5));
        for (final HistoryQuestion question in chapter.questions) {
          expect(question.choices, hasLength(4));
          expect(
            question.choices.any(
              (QuestionChoice choice) => choice.id == question.correctChoiceId,
            ),
            isTrue,
          );
        }
      }
    },
  );

  testWidgets('library start screen shows the declared image assets', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    installStoryAssetMocks();
    expect(
      (await rootBundle.load('assets/images/librar_bg.jpg')).lengthInBytes,
      isPositive,
    );
    expect(
      (await rootBundle.load('assets/images/librarian_icon.png')).lengthInBytes,
      isPositive,
    );
    await tester.pumpWidget(const MyApp());

    expect(find.text('VILLAQUIZ'), findsOneWidget);
    expect(
      find.text('Discover the Story of the Colony of Bees'),
      findsOneWidget,
    );
    expect(find.text('START HISTORY'), findsOneWidget);
  });

  testWidgets('home backdrop follows the dark mode setting', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SettingsService.instance.resetToDefaults();
    await SettingsService.instance.load();
    installStoryAssetMocks();
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(milliseconds: 100));

    StoryBackdrop backdrop() =>
        tester.widget<StoryBackdrop>(find.byType(StoryBackdrop));
    LinearGradient gradient() {
      final DecoratedBox overlay = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(StoryBackdrop),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      return (overlay.decoration as BoxDecoration).gradient! as LinearGradient;
    }

    expect(backdrop().dark, isFalse);
    final List<Color> lightColors = gradient().colors;
    await SettingsService.instance.setDarkMode(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(backdrop().dark, isTrue);
    final List<Color> darkColors = gradient().colors;
    for (int i = 0; i < lightColors.length; i++) {
      expect(darkColors[i].a, greaterThan(lightColors[i].a));
    }
    expect(find.text('0 KP'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('0 KP')).style?.color,
      const Color(0xFFFFE6A6),
    );

    await SettingsService.instance.setDarkMode(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(backdrop().dark, isFalse);
    expect(gradient().colors, lightColors);
  });

  testWidgets('answers can change until continue reveals feedback', (
    WidgetTester tester,
  ) async {
    installStoryAssetMocks();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'history_progress_villasis_history_chapter': 0,
      'history_progress_villasis_history_question': 0,
      'history_progress_villasis_history_narration': 0,
      'history_progress_villasis_history_isNarration': false,
      'history_progress_villasis_history_scores': <String>['0'],
    });
    await SettingsService.instance.load();
    await tester.pumpWidget(const MaterialApp(home: VillasisHistoryScreen()));

    Future<void> waitFor(String text) async {
      for (
        int index = 0;
        index < 300 && find.text(text, findRichText: true).evaluate().isEmpty;
        index++
      ) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text(text, findRichText: true), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 50));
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

    await waitFor('Agno');
    await tester.tap(find.text('Agno'));
    await tester.pump();

    AnswerOptionButton selected = tester.widget<AnswerOptionButton>(
      find.widgetWithText(AnswerOptionButton, 'Agno'),
    );
    AnswerOptionButton correct = tester.widget<AnswerOptionButton>(
      find.widgetWithText(AnswerOptionButton, 'Pandoyocan'),
    );
    expect(selected.state, AnswerOptionState.selected);
    expect(correct.state, AnswerOptionState.defaultState);
    expect(
      tester
          .widgetList<AnswerOptionButton>(find.byType(AnswerOptionButton))
          .every((AnswerOptionButton button) => button.onTap != null),
      isTrue,
    );
    await tester.tap(find.text('Pandoyocan'));
    await tester.pump();
    selected = tester.widget<AnswerOptionButton>(
      find.widgetWithText(AnswerOptionButton, 'Pandoyocan'),
    );
    correct = tester.widget<AnswerOptionButton>(
      find.widgetWithText(AnswerOptionButton, 'Agno'),
    );
    expect(selected.state, AnswerOptionState.selected);
    expect(correct.state, AnswerOptionState.defaultState);
    await tester.tap(find.text('Agno'));
    await tester.pump();

    await waitFor('CONTINUE');
    await waitForEnabledButton('CONTINUE');
    await tester.tap(find.widgetWithText(StoryWoodButton, 'CONTINUE'));
    await tester.pump();
    expect(find.byType(AnswerOptionButton), findsNothing);
    expect(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is StoryMessageBubble &&
            widget.kind == StoryMessageKind.player &&
            widget.text == 'Agno',
      ),
      findsOneWidget,
    );
    await waitFor(
      'Not quite. The correct answer is Pandoyocan. Keep going; the next page is waiting.',
    );
    expect(
      find.text('What does “Pandoyocan” mean?', findRichText: true),
      findsNothing,
    );

    await waitFor('NEXT QUESTION');
    await waitForEnabledButton('NEXT QUESTION');
    await tester.tap(find.widgetWithText(StoryWoodButton, 'NEXT QUESTION'));
    await tester.pump();
    await waitFor('Colony of bees');
    expect(find.byType(AnswerOptionButton), findsNWidgets(4));
    expect(find.text('QUESTION 2 OF 5'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('chat bubbles pop into view', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: StoryMessageBubble(
            text: 'A new message',
            kind: StoryMessageKind.player,
          ),
        ),
      ),
    );
    final Finder message = find.text('A new message');
    await tester.pump(const Duration(milliseconds: 80));
    final double earlyWidth = tester.getRect(message).width;
    await tester.pump(const Duration(milliseconds: 180));
    expect(tester.getRect(message).width, greaterThan(earlyWidth));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('librarian portrait moves gently and respects reduced motion', (
    WidgetTester tester,
  ) async {
    installStoryAssetMocks();
    final Finder portrait = find.byKey(
      const ValueKey<String>('librarian-portrait'),
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: LibrarianPortrait(size: 80))),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    final Rect before = tester.getRect(portrait);
    await tester.pump(const Duration(milliseconds: 160));
    expect(tester.getRect(portrait), isNot(before));

    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: Center(child: LibrarianPortrait(size: 80))),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    final Rect staticBefore = tester.getRect(portrait);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getRect(portrait), staticBefore);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
