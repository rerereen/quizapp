import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/models/history_quiz_models.dart';
import 'package:quizapp/screens/history/villasis_history_screen.dart';
import 'package:quizapp/services/settings_service.dart';
import 'package:quizapp/services/story_narration_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeNarration extends StoryNarrationController {
  final List<String> spoken = <String>[];
  int stops = 0;
  bool playing = false;

  @override
  bool get isPlaying => playing;
  @override
  bool get isUnavailable => false;

  @override
  void play(String text) {
    spoken.add(text);
    playing = true;
    notifyListeners();
  }

  @override
  void stop() {
    stops++;
    playing = false;
    notifyListeners();
  }

  void finish() {
    playing = false;
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}

Future<void> waitForText(WidgetTester tester, String text) async {
  for (int i = 0; i < 250 && find.text(text).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(find.text(text), findsOneWidget);
}

Future<void> waitForSpoken(
  WidgetTester tester,
  FakeNarration narration,
  String prefix,
) async {
  for (int i = 0; i < 250; i++) {
    if (narration.spoken.isNotEmpty &&
        narration.spoken.last.startsWith(prefix)) {
      return;
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
  fail('Expected narration starting with $prefix; got ${narration.spoken}');
}

Future<void> advance(WidgetTester tester, String label) async {
  await waitForText(tester, label);
  // The button is disabled until the typewriter finishes.
  await tester.pump(const Duration(seconds: 5));
  await tester.tap(find.text(label));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SettingsService.instance.resetToDefaults();
    await SettingsService.instance.load();
  });

  test('only explicitly marked passages opt in', () {
    expect(StoryPassage.fromJson('Old text').speak, isFalse);
    expect(
      StoryPassage.fromJson(<String, dynamic>{'text': 'Silent'}).speak,
      isFalse,
    );
    expect(
      StoryPassage.fromJson(<String, dynamic>{
        'text': 'Story',
        'speak': true,
      }).speak,
      isTrue,
    );
  });

  testWidgets('speaks story, quiz questions and feedback but not choices', (
    WidgetTester tester,
  ) async {
    final FakeNarration narration = FakeNarration();
    await tester.pumpWidget(
      MaterialApp(home: VillasisHistoryScreen(narrationController: narration)),
    );
    await waitForSpoken(tester, narration, 'Maayo!');
    await waitForText(tester, 'Stop narration');
    expect(narration.spoken.single, startsWith("Maayo!"));

    await tester.tap(find.text('Stop narration'));
    await tester.pump();
    expect(narration.playing, isFalse);
    await tester.tap(find.text('Play narration'));
    await tester.pump();
    expect(narration.spoken.length, 2);

    final int beforeAdvance = narration.stops;
    await advance(tester, 'NEXT');
    await waitForText(tester, 'START CHAPTER 1');
    await tester.pump(const Duration(seconds: 5));
    expect(narration.stops, greaterThan(beforeAdvance));
    expect(narration.spoken.last, startsWith('Each chapter'));
    await advance(tester, 'START CHAPTER 1');
    await waitForSpoken(tester, narration, 'The present Municipality');
    expect(narration.spoken.last, startsWith('The present Municipality'));
    await advance(tester, 'NEXT');
    await waitForSpoken(tester, narration, 'Few people');
    expect(narration.spoken.last, startsWith('Few people'));
    await advance(tester, 'NEXT');
    await waitForSpoken(tester, narration, 'Its bees');
    expect(narration.spoken.last, startsWith('Its bees'));
    await advance(tester, 'START CHAPTER QUIZ');
    await waitForText(tester, 'Pandoyocan');
    expect(narration.playing, isTrue);
    expect(
      narration.spoken.last,
      'What was the former name of the present Municipality of Villasis?',
    );
    final int spokenBeforeAnswer = narration.spoken.length;
    await tester.tap(find.text('Pandoyocan'));
    await tester.pump();
    expect(narration.playing, isFalse);
    await waitForSpoken(tester, narration, 'Correct!');
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(narration.spoken.length, spokenBeforeAnswer + 1);
    expect(narration.spoken, isNot(contains('Pandoyocan')));
    expect(find.text('Colony of bees'), findsNothing);
    await tester.tap(find.text('Stop narration'));
    await tester.pump();
    await waitForSpoken(
      tester,
      narration,
      "What does the name 'Pandoyocan' mean?",
    );
    await waitForText(tester, 'Colony of bees');
    await tester.tap(find.text('Colony of ants'));
    await tester.pump();
    await waitForSpoken(tester, narration, 'Incorrect.');
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('Allid'), findsNothing);
    narration.finish();
    await tester.pump();
    await waitForSpoken(tester, narration, 'What is the honey');
    await waitForText(tester, 'Allid');
    expect(narration.spoken, isNot(contains('Colony of ants')));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('disabling narration and leaving stop current speech', (
    WidgetTester tester,
  ) async {
    final FakeNarration narration = FakeNarration();
    final GlobalKey<NavigatorState> navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        navigatorObservers: <NavigatorObserver>[historyRouteObserver],
        home: VillasisHistoryScreen(narrationController: narration),
      ),
    );
    await waitForSpoken(tester, narration, 'Maayo!');
    await waitForText(tester, 'Stop narration');
    await SettingsService.instance.setSoundEnabled(false);
    expect(narration.playing, isTrue);
    await SettingsService.instance.setNarrationEnabled(false);
    await tester.pump();
    expect(narration.playing, isFalse);
    await SettingsService.instance.load();
    expect(SettingsService.instance.narrationEnabled, isFalse);
    await SettingsService.instance.setNarrationEnabled(true);
    await tester.pump();
    await tester.tap(find.text('Play narration'));
    await tester.pump();
    expect(narration.playing, isTrue);
    unawaited(
      navigator.currentState!.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Other screen')),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(narration.playing, isFalse);
    navigator.currentState!.pop();
    await tester.pump(const Duration(milliseconds: 600));
    expect(narration.playing, isFalse);
    await tester.tap(find.text('Play narration'));
    await tester.pump();
    expect(narration.playing, isTrue);
    // The real controller stops when disposed.
    final int stops = narration.stops;
    await tester.pumpWidget(const SizedBox.shrink());
    expect(narration.stops, greaterThan(stops));
  });

  testWidgets('pending playback is cancelled and missing TTS is reported', (
    WidgetTester tester,
  ) async {
    const MethodChannel channel = MethodChannel('flutter_tts');
    final Completer<void> firstStop = Completer<void>();
    final List<String> calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          calls.add(call.method);
          if (calls.length == 1) await firstStop.future;
          return 1;
        });
    final StoryNarrationService service = StoryNarrationService();
    service.play('first');
    await tester.pump();
    service.stop();
    firstStop.complete();
    await tester.pump();
    await tester.pump();
    expect(calls, isNot(contains('speak')));
    service.dispose();
    await tester.pump();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          throw MissingPluginException('No speech engine');
        });

    final StoryNarrationService unavailable = StoryNarrationService();
    unavailable.play('story');
    await tester.pump();
    await tester.pump();
    expect(unavailable.isUnavailable, isTrue);
    expect(unavailable.isPlaying, isFalse);
    unavailable.dispose();
    await tester.pump();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('pronunciation substitutions are applied only to speech', (
    WidgetTester tester,
  ) async {
    const MethodChannel channel = MethodChannel('flutter_tts');
    final List<String> spoken = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'speak') spoken.add(call.arguments as String);
          return 1;
        });

    final StoryNarrationService service = StoryNarrationService();
    service.play(
      'VILLASIS, Pangasinan; Pandoyocan and oyocan. '
      'Juan dela Cruz visited Sta. Maria and Sto. Tomas. '
      'Villasisville and StaX Maria stay unchanged.',
    );
    await tester.pump();
    await tester.pump();
    expect(spoken, <String>[
      'vil-YAH-sis, pahng-ah-see-nan; pahn-doh-yoh-can and oh-yo-can. '
          'hwan deh-lah kroos visited Santa Maria and Santo Tomas. '
          'Villasisville and StaX Maria stay unchanged.',
    ]);

    service.dispose();
    await tester.pump();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('applies saved narration volume before each utterance', (
    WidgetTester tester,
  ) async {
    const MethodChannel channel = MethodChannel('flutter_tts');
    final List<MethodCall> calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          calls.add(call);
          return 1;
        });
    final StoryNarrationService service = StoryNarrationService();

    service.play('First');
    await tester.pump();
    await tester.pump();
    expect(
      calls
          .where((MethodCall call) => call.method == 'setVolume')
          .single
          .arguments,
      0.5,
    );
    expect(calls.map((MethodCall call) => call.method).toList(), <String>[
      'stop',
      'setVolume',
      'speak',
    ]);

    await SettingsService.instance.setNarrationVolume(0.8);
    service.play('Second');
    await tester.pump();
    await tester.pump();
    expect(
      calls
          .where((MethodCall call) => call.method == 'setVolume')
          .last
          .arguments,
      0.8,
    );
    service.dispose();
    await tester.pump();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('reports a failure to set narration volume', (
    WidgetTester tester,
  ) async {
    const MethodChannel channel = MethodChannel('flutter_tts');
    final List<String> calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          calls.add(call.method);
          return call.method == 'setVolume' ? 0 : 1;
        });
    final StoryNarrationService service = StoryNarrationService();
    service.play('Story');
    await tester.pump();
    await tester.pump();
    expect(service.isUnavailable, isTrue);
    expect(service.isPlaying, isFalse);
    expect(calls, isNot(contains('speak')));
    service.dispose();
    await tester.pump();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('unmarked story passages stay silent', (
    WidgetTester tester,
  ) async {
    const String data = '''
      {"id":"silent_test","title":"Story","guideName":"Guide",
       "introduction":[{"text":"Silent intro","speak":false},"Legacy text",{"text":"Spoken intro","speak":true}],
       "chapters":[{"id":"one","title":"One","narration":[],
       "questions":[{"id":"q","prompt":"Question","choices":[{"id":"a","text":"Choice"}],
       "correctChoiceId":"a","feedbackCorrect":"Correct","feedbackIncorrect":"Wrong"}]}]}
    ''';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (ByteData? message) async {
          final String path = utf8.decode(message!.buffer.asUint8List());
          if (path != 'test-story.json') return null;
          return ByteData.sublistView(Uint8List.fromList(utf8.encode(data)));
        });
    final FakeNarration narration = FakeNarration();
    await tester.pumpWidget(
      MaterialApp(
        home: VillasisHistoryScreen(
          assetPath: 'test-story.json',
          narrationController: narration,
        ),
      ),
    );
    await waitForText(tester, 'Silent intro');
    await advance(tester, 'NEXT');
    await waitForText(tester, 'Legacy text');
    await advance(tester, 'NEXT');
    expect(narration.spoken, isEmpty);
    await waitForSpoken(tester, narration, 'Spoken intro');
    await tester.pumpWidget(const SizedBox.shrink());
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', null);
  });
}
