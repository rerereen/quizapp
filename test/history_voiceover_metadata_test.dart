import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/models/history_quiz_models.dart';

void main() {
  test('available voiceovers are mapped in story order', () {
    final Map<String, dynamic> json =
        jsonDecode(File('assets/data/villasis_history.json').readAsStringSync())
            as Map<String, dynamic>;
    final VillasisHistoryData story = VillasisHistoryData.fromJson(json);
    final List<String?> audioAssets = <String?>[
      ...story.introduction.map((StoryPassage passage) => passage.audioAsset),
      for (final HistoryChapter chapter in story.chapters) ...<String?>[
        ...chapter.narration.map((StoryPassage passage) => passage.audioAsset),
        for (final HistoryQuestion question in chapter.questions) ...<String?>[
          question.promptAudioAsset,
          question.feedbackCorrectAudioAsset,
          question.feedbackIncorrectAudioAsset,
        ],
        ...chapter.transition.map((StoryPassage passage) => passage.audioAsset),
      ],
      ...story.completion.map((StoryPassage passage) => passage.audioAsset),
    ];

    final List<String> expected = <String>[
      'assets/voiceover/intro/intro_01.mp3',
      'assets/voiceover/intro/intro_02.mp3',
      'assets/voiceover/intro/intro_03.mp3',
      'assets/voiceover/intro/intro_04.mp3',
      'assets/voiceover/level_01/level_1_narration_01.mp3',
      'assets/voiceover/level_01/level_1_narration_02.mp3',
      'assets/voiceover/level_01/level_1_narration_03.mp3',
      'assets/voiceover/level_01/level1_q1_prompt.mp3',
      'assets/voiceover/level_01/level1_q1_correct.mp3',
      'assets/voiceover/level_01/level1_q1_incorrect.mp3',
      'assets/voiceover/level_01/level1_q2_prompt.mp3',
      'assets/voiceover/level_01/level1_q2_correct.mp3',
      'assets/voiceover/level_01/level1_q2_incorrect.mp3',
    ];
    expect(audioAssets.take(expected.length), expected);

    final List<String?> mapped = audioAssets.whereType<String>().toList();
    expect(audioAssets, hasLength(239));
    expect(mapped, hasLength(239));
    expect(mapped.toSet(), hasLength(239));
    for (final String? asset in mapped) {
      expect(File(asset!).existsSync(), isTrue, reason: 'Missing $asset');
    }
    expect(
      story.chapters[0].questions[2].feedbackIncorrectAudioAsset,
      'assets/voiceover/level_01/level1_q3_incorrect.mp3',
    );
    expect(
      story.chapters[0].questions[3].promptAudioAsset,
      'assets/voiceover/level_01/level1_q4_prompt.mp3',
    );
    expect(
      story.chapters[4].questions[4].promptAudioAsset,
      'assets/voiceover/level_05/level5_q5_prompt.mp3',
    );
    expect(
      story.chapters[4].questions[4].feedbackCorrectAudioAsset,
      'assets/voiceover/level_05/level5_q5_correct.mp3',
    );
    expect(
      story.chapters[11].questions[4].feedbackIncorrectAudioAsset,
      'assets/voiceover/level_12/level12_q5_incorrect.mp3',
    );
    expect(
      story.completion.last.audioAsset,
      'assets/voiceover/completion/completion_05.mp3',
    );
  });
}
