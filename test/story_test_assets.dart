import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const String _storyFixture = '''
{
  "id": "villasis_history",
  "title": "VillaQuiz",
  "guideName": "Female Librarian",
  "introduction": [
    {"text": "Hello? Ah, there you are. Welcome to the Villasis History Library.", "speak": true},
    {"text": "I have a story for you: the story of a forest, a town, and the people who made it their home.", "speak": true},
    {"text": "We will travel from Villasis’s beginnings to its church, its wartime history, and its harvests. Along the way, I will ask you a few questions.", "speak": true},
    {"text": "Ready? Let us begin with a forest full of bees.", "speak": true}
  ],
  "chapters": [
    {
      "id": "level_1",
      "title": "The Colony of Bees",
      "narration": [
        {"text": "In the early 17th century, the place we now call Villasis was a barrio of Malasiqui. It was known as Pandoyocan, meaning “colony of bees.”", "speak": true},
        {"text": "The thick forest was a nesting ground for bees called oyocan. They produced honey called allid, while beeswax was used in cloth weaving.", "speak": true},
        {"text": "The forest also supplied timber, and the banks of the Agno River yielded gold dust called mocmoc.", "speak": true}
      ],
      "questions": [
        {
          "id": "level1_q1",
          "prompt": "What was Villasis originally called?",
          "choices": [
            {"id": "a", "text": "Malasiqui"},
            {"id": "b", "text": "Pandoyocan"},
            {"id": "c", "text": "Asingan"},
            {"id": "d", "text": "Agno"}
          ],
          "correctChoiceId": "b",
          "feedbackCorrect": "That's right! Pandoyocan is correct. Well remembered.",
          "feedbackIncorrect": "Not quite. The correct answer is Pandoyocan. Keep going; the next page is waiting."
        },
        {
          "id": "level1_q2",
          "prompt": "What does “Pandoyocan” mean?",
          "choices": [
            {"id": "a", "text": "Colony of bees"},
            {"id": "b", "text": "Land of gold"},
            {"id": "c", "text": "River settlement"},
            {"id": "d", "text": "Forest clearing"}
          ],
          "correctChoiceId": "a",
          "feedbackCorrect": "That's right! Colony of bees is correct. Well remembered.",
          "feedbackIncorrect": "Not quite. The correct answer is Colony of bees. Keep going; the next page is waiting."
        },
        {
          "id": "level1_q3",
          "prompt": "In the early 17th century, Villasis was a barrio of which town?",
          "choices": [
            {"id": "a", "text": "Urdaneta"},
            {"id": "b", "text": "Rosales"},
            {"id": "c", "text": "Malasiqui"},
            {"id": "d", "text": "Asingan"}
          ],
          "correctChoiceId": "c",
          "feedbackCorrect": "That's right! Malasiqui is correct. Well remembered.",
          "feedbackIncorrect": "Not quite. The correct answer is Malasiqui. Keep going; the next page is waiting."
        },
        {
          "id": "level1_q4",
          "prompt": "What was the honey produced in Pandoyocan called?",
          "choices": [
            {"id": "a", "text": "Mocmoc"},
            {"id": "b", "text": "Allid"},
            {"id": "c", "text": "Oyocan"},
            {"id": "d", "text": "Talong"}
          ],
          "correctChoiceId": "b",
          "feedbackCorrect": "That's right! Allid is correct. Well remembered.",
          "feedbackIncorrect": "Not quite. The correct answer is Allid. Keep going; the next page is waiting."
        },
        {
          "id": "level1_q5",
          "prompt": "What was the gold dust from the Agno River banks called?",
          "choices": [
            {"id": "a", "text": "Allid"},
            {"id": "b", "text": "Oyocan"},
            {"id": "c", "text": "Mocmoc"},
            {"id": "d", "text": "Pandoyocan"}
          ],
          "correctChoiceId": "c",
          "feedbackCorrect": "That's right! Mocmoc is correct. Well remembered.",
          "feedbackIncorrect": "Not quite. The correct answer is Mocmoc. Keep going; the next page is waiting."
        }
      ],
      "transition": {
        "text": "Well done. Now let us discover how Pandoyocan became a town.",
        "speak": true
      }
    }
  ],
  "completion": [
    {"text": "You have completed the Villasis History Quiz.", "speak": true}
  ],
  "completionQuote": "The colony of bees.",
  "completionThankYou": "Thank you for remembering."
}
''';

void installStoryAssetMocks({String? jsonPath, Uint8List? jsonBytes}) {
  const List<String> assetPaths = <String>[
    'assets/data/villasis_history.json',
    'assets/images/librar_bg.jpg',
    'assets/images/librarian_icon.png',
  ];
  final Map<String, Object> manifest = <String, Object>{
    for (final String path in assetPaths)
      path: <Map<String, Object?>>[
        <String, Object?>{'asset': path, 'dpr': null},
      ],
  };
  final String resolvedJsonPath =
      jsonPath ?? 'assets/data/villasis_history.json';
  final Uint8List resolvedJsonBytes =
      jsonBytes ?? Uint8List.fromList(utf8.encode(_storyFixture));
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  messenger.setMockMessageHandler('flutter/assets', (ByteData? message) async {
    final String key = utf8.decode(Uint8List.sublistView(message!));
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage(manifest);
    }
    if (key == resolvedJsonPath) {
      return ByteData.sublistView(resolvedJsonBytes);
    }
    if (assetPaths.contains(key)) {
      final Uint8List bytes = File(key).readAsBytesSync();
      return ByteData.sublistView(bytes);
    }
    return null;
  });

  addTearDown(() {
    messenger.setMockMessageHandler('flutter/assets', null);
    rootBundle.clear();
  });
}
