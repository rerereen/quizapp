import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/screens/stats/stats_screen.dart';
import 'package:quizapp/services/stats_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('stats service accumulates KP from all quiz modes', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final StatsService service = StatsService.instance;

    await service.recordStandardQuiz(
      survival: false,
      correct: 7,
      total: 10,
      bestStreak: 7,
      knowledgePoints: 70,
    );
    QuizStats stats = await service.load();
    expect(stats.totalKnowledgePoints, 70);

    await service.recordStandardQuiz(
      survival: true,
      correct: 15,
      total: 30,
      bestStreak: 10,
      knowledgePoints: 165,
    );
    stats = await service.load();
    expect(stats.totalKnowledgePoints, 235);

    await service.recordHistoryChapterKP(30);
    stats = await service.load();
    expect(stats.totalKnowledgePoints, 265);
  });

  testWidgets('stats screen displays total KP', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stats_totalKnowledgePoints': 450.0,
    });
    await tester.pumpWidget(const MaterialApp(home: StatsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Total Knowledge Points'), findsOneWidget);
    expect(find.text('450'), findsOneWidget);
  });
}
