import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/models/general_question_model.dart';
import 'package:quizapp/models/history_quiz_models.dart';
import 'package:quizapp/screens/modes/standard_quiz_screens.dart';
import 'package:quizapp/services/general_question_data_service.dart';
import 'package:quizapp/services/history_quiz_data_service.dart';
import 'package:quizapp/widgets/common/app_buttons.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'question banks contain enough valid questions for all casual levels',
    () async {
      final List<GeneralQuestion> general =
          await const GeneralQuestionDataService().load();
      final VillasisHistoryData history = await const HistoryQuizDataService()
          .load('assets/data/villasis_history.json');
      final List<HistoryQuestion> story = history.chapters
          .expand((HistoryChapter chapter) => chapter.questions)
          .toList();
      expect(general.length, 100);
      expect(story.length, greaterThanOrEqualTo(10));
      for (final HistoryQuestion question in story.take(10)) {
        expect(question.prompt, isNotEmpty);
        expect(question.choices.length, greaterThanOrEqualTo(2));
        expect(
          question.choices.where(
            (QuestionChoice choice) => choice.id == question.correctChoiceId,
          ),
          hasLength(1),
        );
      }
    },
  );

  group('standard modes', () {
    void mockQuestionAssets({bool longQuestions = false}) {
      rootBundle.clear();
      Map<String, Object> question(String id) => <String, Object>{
        'id': id,
        'difficulty': 'easy',
        'prompt': longQuestions
            ? 'Question $id: ${'A longer question that needs more room. ' * 4}'
            : 'Question $id',
        'choices': <Object>[
          <String, Object>{'id': 'right', 'text': 'Right'},
          <String, Object>{'id': 'wrong', 'text': 'Wrong'},
          if (longQuestions) ...<Object>[
            <String, Object>{'id': 'other', 'text': 'Another long answer ' * 4},
            <String, Object>{'id': 'last', 'text': 'Last answer ' * 4},
          ],
        ],
        'correctChoiceId': 'right',
      };
      final Map<String, String> assets = <String, String>{
        'assets/data/general_questions.json': jsonEncode(<String, Object>{
          'questions': <Object>[
            for (int i = 0; i < 100; i++) question('general $i'),
          ],
        }),
        'assets/data/villasis_history.json': jsonEncode(<String, Object>{
          'chapters': <Object>[
            <String, Object>{
              'questions': <Object>[
                for (int i = 0; i < 60; i++) question('story $i'),
              ],
            },
          ],
        }),
      };
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', (ByteData? message) async {
            final String key = utf8.decode(Uint8List.sublistView(message!));
            final String? data = assets[key];
            return data == null
                ? null
                : ByteData.sublistView(Uint8List.fromList(utf8.encode(data)));
          });
    }

    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      mockQuestionAssets();
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', null);
      rootBundle.clear();
    });

    testWidgets('casual levels display all barangay names', (tester) async {
      const List<String> names = <String>[
        'Amamperez',
        'Bacag',
        'Barangobong',
        'Barraca',
        'Capulaan',
        'Caramutan',
        'La Paz',
        'Labit',
        'Lipay',
        'Lomboy',
        'Piaz (Plaza)',
        'Puelay',
        'San Blas',
        'San Nicolas',
        'Tombod',
        'Unzad',
        'Zone I (Poblacion)',
        'Zone II (Poblacion)',
        'Zone III (Poblacion)',
        'Zone IV (Poblacion)',
        'Zone V (Poblacion)',
      ];
      await tester.pumpWidget(const MaterialApp(home: CasualModeScreen()));
      for (final String name in names) {
        await tester.scrollUntilVisible(find.text(name), 300);
        expect(find.text(name), findsOneWidget);
      }
    });

    testWidgets('new casual levels use the correct question sets', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: CasualModeScreen()));
      for (final (String, String) level in <(String, String)>[
        ('La Paz', 'general 60'),
        ('Lomboy', 'general 90'),
        ('Piaz (Plaza)', 'story 0'),
        ('Unzad', 'story 50'),
        ('Zone I (Poblacion)', 'story 0'),
        ('Zone V (Poblacion)', 'story 40'),
      ]) {
        final Finder card = find.text(level.$1);
        await tester.scrollUntilVisible(card, 300);
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(find.text('Question ${level.$2}'), findsOneWidget);
        expect(find.text('1 / 10'), findsOneWidget);
        Navigator.of(tester.element(find.text('1 / 10'))).pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('rapid next taps advance only one question', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: CasualModeScreen()));
      await tester.tap(find.text('Amamperez'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Right'));
      await tester.pump(const Duration(milliseconds: 300));
      final VoidCallback onNext = tester
          .widget<PrimaryButton>(
            find.widgetWithText(PrimaryButton, 'NEXT QUESTION'),
          )
          .onPressed!;
      onNext();
      onNext();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('2 / 10'), findsOneWidget);
      expect(find.text('Question general 1'), findsOneWidget);
    });

    testWidgets('player can leave before starting survival', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SurvivalModeScreen(),
                ),
              ),
              child: const Text('OPEN'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();
      expect(find.text('Ready for Survival?'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.text('OPEN'), findsOneWidget);
    });

    testWidgets('casual back confirms before discarding the attempt', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: CasualModeScreen()));
      await tester.tap(find.text('Amamperez'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Leave casual level?'), findsOneWidget);
      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 10'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(find.text('Casual Mode'), findsOneWidget);
    });

    testWidgets('survival confirmation pauses and resumes the timer', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SurvivalModeScreen(),
                ),
              ),
              child: const Text('OPEN'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();
      await tester.tap(find.text("I'M READY"));
      await tester.pump();
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('13s'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Leave survival run?'), findsOneWidget);
      await tester.pump(const Duration(seconds: 20));
      expect(find.text('13s'), findsOneWidget);
      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('12s'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(find.text('OPEN'), findsOneWidget);
    });

    testWidgets('survival countdown pauses while confirming back', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: SurvivalModeScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.text("I'M READY"));
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Leave survival run?'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('SURVIVAL STARTS IN'), findsOneWidget);
      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pump();
      expect(find.text('15s'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('leaving during the survival countdown returns home', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SurvivalModeScreen(),
                ),
              ),
              child: const Text('OPEN'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();
      await tester.tap(find.text("I'M READY"));
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(find.text('OPEN'), findsOneWidget);
      expect(find.text('SURVIVAL STARTS IN'), findsNothing);
    });

    for (final bool survival in <bool>[false, true]) {
      testWidgets(
        '${survival ? 'survival' : 'casual'} scrolls long questions on a small screen',
        (tester) async {
          mockQuestionAssets(longQuestions: true);
          tester.view.physicalSize = const Size(320, 480);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              builder: (BuildContext context, Widget? child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.3),
                  padding: const EdgeInsets.only(bottom: 24),
                ),
                child: child!,
              ),
              home: survival
                  ? const SurvivalModeScreen()
                  : const CasualModeScreen(),
            ),
          );
          await tester.pumpAndSettle();
          if (survival) {
            await tester.ensureVisible(find.text("I'M READY"));
            await tester.tap(find.text("I'M READY"));
            await tester.pump();
            for (int i = 0; i < 3; i++) {
              await tester.pump(const Duration(seconds: 1));
            }
            await tester.pump(const Duration(milliseconds: 300));
          } else {
            await tester.tap(find.text('Amamperez'));
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull);

          final Finder lastAnswer = find.text('Last answer ' * 4);
          await tester.ensureVisible(lastAnswer);
          await tester.pumpAndSettle();
          expect(tester.getBottomLeft(lastAnswer).dy, lessThanOrEqualTo(456));
          await tester.tap(lastAnswer);
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('NEXT QUESTION'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.text(survival ? '2 / 30' : '2 / 10'), findsOneWidget);
          expect(
            tester.getTopLeft(find.text(survival ? '2 / 30' : '2 / 10')).dy,
            greaterThanOrEqualTo(0),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('readiness gates countdown and streak restores capped lives', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: SurvivalModeScreen()));
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      expect(find.text('Ready for Survival?'), findsOneWidget);
      expect(
        find.text(
          'You have 5 lives and 15 seconds per question. '
          'Earn a life back for every 5 correct answers in a row, '
          'up to 5 lives.',
        ),
        findsOneWidget,
      );
      expect(find.text('Right'), findsNothing);
      await tester.tap(find.text("I'M READY"));
      await tester.pump();
      expect(find.text('SURVIVAL STARTS IN'), findsOneWidget);
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('15s'), findsOneWidget);

      int lives() => int.parse(
        tester
            .widgetList<StatChip>(find.byType(StatChip))
            .firstWhere((StatChip chip) => chip.icon == Icons.favorite_rounded)
            .label,
      );
      Future<void> answer(String choice) async {
        await tester.tap(find.text(choice));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('NEXT QUESTION'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      }

      expect(lives(), 5);
      await answer('Wrong');
      expect(lives(), 4);
      for (int i = 0; i < 4; i++) {
        await answer('Right');
      }
      expect(lives(), 4);
      await answer('Right');
      expect(lives(), 5);
      for (int i = 0; i < 5; i++) {
        await answer('Right');
      }
      expect(lives(), 5);
      await answer('Wrong');
      for (int i = 0; i < 4; i++) {
        await answer('Right');
      }
      expect(lives(), 4);
      for (int i = 0; i < 15; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(lives(), 3);
      await tester.tap(find.text('NEXT QUESTION'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await answer('Right');
      expect(lives(), 3);
      for (int i = 0; i < 4; i++) {
        await answer('Right');
      }
      expect(lives(), 4);
    });
  });
}
