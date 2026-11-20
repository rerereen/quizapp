import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/screens/history/villasis_history_screen.dart';
import 'package:quizapp/services/settings_service.dart';
import 'package:quizapp/services/sound_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final List<MethodCall> calls = <MethodCall>[];

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SettingsService.instance.resetToDefaults();
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (
          MethodCall call,
        ) async {
          calls.add(call);
          return null;
        });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('uses available system sounds for existing events', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await SettingsService.instance.setNarrationEnabled(false);
    await SoundService.instance.play(SoundEffect.correctAnswer);
    await SoundService.instance.play(SoundEffect.incorrectAnswer);
    await SoundService.instance.play(SoundEffect.chapterComplete);
    expect(
      calls.map((MethodCall call) => call.method),
      everyElement('SystemSound.play'),
    );
    expect(
      calls.map((MethodCall call) => call.arguments),
      everyElement('SystemSoundType.click'),
    );
    expect(calls.length, 3);

    calls.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    await SoundService.instance.play(SoundEffect.correctAnswer);
    expect(calls.single.arguments, 'SystemSoundType.alert');
  });

  test('sound setting disables playback independently of narration', () async {
    await SettingsService.instance.setNarrationEnabled(true);
    await SettingsService.instance.setSoundEnabled(false);
    await SoundService.instance.play(SoundEffect.incorrectAnswer);
    expect(calls, isEmpty);
    expect(SettingsService.instance.narrationEnabled, isTrue);
  });

  test('platform sound failures do not interrupt the game', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (
          MethodCall call,
        ) async {
          throw PlatformException(code: 'unavailable');
        });
    await SoundService.instance.play(SoundEffect.correctAnswer);
  });

  testWidgets('story answers respect the sound-effects switch', (
    WidgetTester tester,
  ) async {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings_narrationEnabled': false,
      'history_progress_villasis_history_chapter': 0,
      'history_progress_villasis_history_question': 0,
      'history_progress_villasis_history_narration': 0,
      'history_progress_villasis_history_isNarration': false,
      'history_progress_villasis_history_scores': <String>['0'],
    });
    await SettingsService.instance.load();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await tester.pumpWidget(const MaterialApp(home: VillasisHistoryScreen()));

    Future<void> waitForChoice(String text) async {
      for (int i = 0; i < 300 && find.text(text).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text(text), findsOneWidget);
    }

    await waitForChoice('Pandoyocan');
    await tester.tap(find.text('Pandoyocan'));
    await tester.pump();
    expect(
      calls
          .where((MethodCall call) => call.method == 'SystemSound.play')
          .single
          .arguments,
      'SystemSoundType.click',
    );
    await SettingsService.instance.setSoundEnabled(false);
    await waitForChoice('Colony of ants');
    await tester.tap(find.text('Colony of ants'));
    await tester.pump();
    expect(
      calls
          .where((MethodCall call) => call.method == 'SystemSound.play')
          .length,
      1,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    debugDefaultTargetPlatformOverride = null;
  });
}
