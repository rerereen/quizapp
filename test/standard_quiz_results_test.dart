import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/screens/modes/standard_quiz_screens.dart';
import 'package:quizapp/services/sound_service.dart';
import 'package:quizapp/services/stats_service.dart';
import 'package:quizapp/widgets/common/app_buttons.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingSoundService extends SoundService {
  final List<SoundEffect> effects = <SoundEffect>[];

  @override
  Future<void> play(SoundEffect effect) async {
    effects.add(effect);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SoundService previousSoundService;
  late _RecordingSoundService sounds;

  setUp(() {
    previousSoundService = SoundService.instance;
    sounds = _RecordingSoundService();
    SoundService.instance = sounds;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final Uint8List data = Uint8List.fromList(
      utf8.encode(
        jsonEncode(<String, Object>{
          'questions': <Object>[
            for (int index = 0; index < 30; index++)
              <String, Object>{
                'id': '$index',
                'difficulty': 'easy',
                'prompt': 'Question $index',
                'choices': <Object>[
                  <String, Object>{'id': 'right', 'text': 'Right'},
                  <String, Object>{'id': 'wrong', 'text': 'Wrong'},
                ],
                'correctChoiceId': 'right',
              },
          ],
        }),
      ),
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (ByteData? message) async {
          final String key = utf8.decode(Uint8List.sublistView(message!));
          if (key == 'assets/data/general_questions.json') {
            return ByteData.sublistView(data);
          }
          return null;
        });
  });

  tearDown(() {
    SoundService.instance = previousSoundService;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', null);
    rootBundle.clear();
  });

  testWidgets('casual results show correct answers, accuracy and KP', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: CasualModeScreen()));
    await tester.tap(find.text('Amamperez'));
    await tester.pumpAndSettle();
    for (int index = 0; index < 10; index++) {
      await tester.tap(find.text(index < 7 ? 'Right' : 'Wrong'));
      await tester.pump(const Duration(milliseconds: 300));
      if (index == 9) {
        final VoidCallback onNext = tester
            .widget<PrimaryButton>(
              find.widgetWithText(PrimaryButton, 'NEXT QUESTION'),
            )
            .onPressed!;
        onNext();
        onNext();
      } else {
        await tester.tap(find.text('NEXT QUESTION'));
      }
      await tester.pumpAndSettle();
    }
    expect(find.text('7 / 10'), findsOneWidget);
    expect(find.text('Accuracy: 70%'), findsOneWidget);
    expect(find.text('70 KP'), findsOneWidget);
    expect(sounds.effects.last, SoundEffect.chapterComplete);
    expect(
      sounds.effects.where((effect) => effect == SoundEffect.chapterComplete),
      hasLength(1),
    );
    final Text knowledgePoints = tester.widget<Text>(find.text('70 KP'));
    expect(knowledgePoints.style?.fontSize, greaterThanOrEqualTo(24));
    final QuizStats stats = await StatsService.instance.load();
    expect(stats.casualQuizzesPlayed, 1);
    expect(stats.totalQuestionsAnswered, 10);
    expect(tester.takeException(), isNull);
  });

  testWidgets('survival counts only played questions, including timeouts', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SurvivalModeScreen()));
    await tester.pump();
    await tester.tap(find.text("I'M READY"));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Right'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('NEXT QUESTION'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    for (int second = 0; second < 15; second++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.tap(find.text('NEXT QUESTION'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    for (int index = 0; index < 4; index++) {
      await tester.tap(find.text('Wrong'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(index < 3 ? 'NEXT QUESTION' : 'END RUN'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.pumpAndSettle();
    expect(find.text('1 / 6'), findsOneWidget);
    expect(find.text('Accuracy: 17%'), findsOneWidget);
    expect(find.text('10 KP'), findsOneWidget);
    expect(sounds.effects.last, SoundEffect.chapterComplete);
    expect(
      sounds.effects.where((effect) => effect == SoundEffect.chapterComplete),
      hasLength(1),
    );
    final QuizStats stats = await StatsService.instance.load();
    expect(stats.totalQuestionsAnswered, 6);
    expect(stats.totalCorrectAnswers, 1);
  });
}
