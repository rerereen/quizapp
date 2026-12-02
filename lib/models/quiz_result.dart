import 'dart:math' as math;

enum QuizMode { story, casual, survival }

class QuizResult {
  const QuizResult({
    required this.mode,
    required this.correct,
    required this.total,
  }) : assert(correct >= 0),
       assert(total > 0),
       assert(correct <= total);

  final QuizMode mode;
  final int correct;
  final int total;

  int get accuracyPercent => (correct * 100 / total).round();

  double get knowledgePoints {
    if (mode == QuizMode.story) {
      final double points = correct * 10.0 * (correct == total ? 1.5 : 1);
      return math.min(points, 100);
    }
    if (mode == QuizMode.casual) return correct * 10.0;

    double points = 0;
    double multiplier = 1;
    for (int index = 0; index < correct; index++) {
      if (index > 0 && index % 10 == 0) multiplier *= 1.5;
      points += 10 * multiplier;
    }
    return points;
  }

  String get knowledgePointsLabel {
    final double points = knowledgePoints;
    return points == points.roundToDouble()
        ? points.toStringAsFixed(0)
        : points.toStringAsFixed(1);
  }
}
