class QuestionChoice {
  const QuestionChoice({required this.id, required this.text});

  final String id;
  final String text;

  factory QuestionChoice.fromJson(Map<String, dynamic> json) => QuestionChoice(
    id: (json['id'] ?? '').toString(),
    text: (json['text'] ?? '').toString(),
  );
}

class HistoryQuestion {
  const HistoryQuestion({
    required this.id,
    required this.prompt,
    required this.choices,
    required this.correctChoiceId,
    required this.feedbackCorrect,
    required this.feedbackIncorrect,
    this.promptAudioAsset,
    this.feedbackCorrectAudioAsset,
    this.feedbackIncorrectAudioAsset,
  });

  final String id;
  final String prompt;
  final List<QuestionChoice> choices;
  final String correctChoiceId;
  final String feedbackCorrect;
  final String feedbackIncorrect;
  final String? promptAudioAsset;
  final String? feedbackCorrectAudioAsset;
  final String? feedbackIncorrectAudioAsset;

  factory HistoryQuestion.fromJson(Map<String, dynamic> json) =>
      HistoryQuestion(
        id: (json['id'] ?? '').toString(),
        prompt: (json['prompt'] ?? '').toString(),
        choices: (json['choices'] as List<dynamic>? ?? <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(QuestionChoice.fromJson)
            .toList(growable: false),
        correctChoiceId: (json['correctChoiceId'] ?? '').toString(),
        feedbackCorrect: (json['feedbackCorrect'] ?? '').toString(),
        feedbackIncorrect: (json['feedbackIncorrect'] ?? '').toString(),
        promptAudioAsset: json['promptAudioAsset'] as String?,
        feedbackCorrectAudioAsset: json['feedbackCorrectAudioAsset'] as String?,
        feedbackIncorrectAudioAsset:
            json['feedbackIncorrectAudioAsset'] as String?,
      );
}

class StoryPassage {
  const StoryPassage({required this.text, this.audioAsset});

  final String text;
  final String? audioAsset;

  factory StoryPassage.fromJson(dynamic value) {
    if (value is String) return StoryPassage(text: value);
    if (value is Map<String, dynamic> && value['text'] is String) {
      return StoryPassage(
        text: value['text'] as String,
        audioAsset: value['audioAsset'] as String?,
      );
    }
    throw const FormatException('Invalid story passage.');
  }
}

class HistoryChapter {
  const HistoryChapter({
    required this.id,
    required this.title,
    required this.narration,
    required this.questions,
    this.transition = const <StoryPassage>[],
  });

  final String id;
  final String title;
  final List<StoryPassage> narration;
  final List<HistoryQuestion> questions;
  final List<StoryPassage> transition;

  factory HistoryChapter.fromJson(Map<String, dynamic> json) {
    final dynamic transitionJson = json['transition'];
    final List<StoryPassage> transition;
    if (transitionJson == null ||
        (transitionJson is Map<String, dynamic> && transitionJson.isEmpty)) {
      transition = const <StoryPassage>[];
    } else if (transitionJson is List<dynamic>) {
      transition = transitionJson
          .map(StoryPassage.fromJson)
          .toList(growable: false);
    } else if (transitionJson is Map<String, dynamic>) {
      transition = <StoryPassage>[StoryPassage.fromJson(transitionJson)];
    } else {
      throw const FormatException('Invalid level transition.');
    }

    return HistoryChapter(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      narration: (json['narration'] as List<dynamic>? ?? <dynamic>[])
          .map(StoryPassage.fromJson)
          .toList(growable: false),
      questions: (json['questions'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(HistoryQuestion.fromJson)
          .toList(growable: false),
      transition: transition,
    );
  }
}

class VillasisHistoryData {
  const VillasisHistoryData({
    required this.id,
    required this.title,
    required this.guideName,
    required this.introduction,
    required this.chapters,
    this.completion = const <StoryPassage>[],
    this.completionQuote = '',
    this.completionThankYou = 'Thank you for remembering.',
  });

  final String id;
  final String title;
  final String guideName;
  final List<StoryPassage> introduction;
  final List<HistoryChapter> chapters;
  final List<StoryPassage> completion;
  final String completionQuote;
  final String completionThankYou;

  factory VillasisHistoryData.fromJson(Map<String, dynamic> json) =>
      VillasisHistoryData(
        id: (json['id'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        guideName: (json['guideName'] ?? '').toString(),
        introduction: (json['introduction'] as List<dynamic>? ?? <dynamic>[])
            .map(StoryPassage.fromJson)
            .toList(growable: false),
        chapters: (json['chapters'] as List<dynamic>? ?? <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(HistoryChapter.fromJson)
            .toList(growable: false),
        completion: (json['completion'] as List<dynamic>? ?? <dynamic>[])
            .map(StoryPassage.fromJson)
            .toList(growable: false),
        completionQuote: (json['completionQuote'] ?? '').toString(),
        completionThankYou:
            (json['completionThankYou'] ?? 'Thank you for remembering.')
                .toString(),
      );
}
