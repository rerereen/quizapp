import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/models/quiz_result.dart';

void main() {
  test('story awards base points, perfect bonus and per-level cap', () {
    QuizResult result(int correct, int total) =>
        QuizResult(mode: QuizMode.story, correct: correct, total: total);
    expect(result(3, 5).knowledgePoints, 30);
    expect(result(4, 5).accuracyPercent, 80);
    expect(result(5, 5).knowledgePoints, 75);
    expect(result(10, 10).knowledgePoints, 100);
    expect(result(0, 5).knowledgePoints, 0);
  });

  test('casual points are based on correct answers', () {
    const QuizResult result = QuizResult(
      mode: QuizMode.casual,
      correct: 7,
      total: 10,
    );
    expect(result.knowledgePoints, 70);
    expect(result.accuracyPercent, 70);
  });

  test('survival multiplier changes after each ten correct answers', () {
    QuizResult result(int correct) =>
        QuizResult(mode: QuizMode.survival, correct: correct, total: 30);
    expect(result(10).knowledgePoints, 100);
    expect(result(11).knowledgePoints, 115);
    expect(result(20).knowledgePoints, 250);
    expect(result(21).knowledgePointsLabel, '272.5');
    expect(result(30).knowledgePoints, 475);
  });
}
