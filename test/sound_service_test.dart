import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/screens/history/villasis_history_screen.dart';
import 'package:quizapp/screens/history/story_chat_widgets.dart';
import 'package:quizapp/screens/home/home_screen.dart';
import 'package:quizapp/screens/settings/settings_screen.dart';
import 'package:quizapp/services/settings_service.dart';
import 'package:quizapp/services/sound_service.dart';
import 'package:quizapp/services/story_narration_service.dart';
import 'package:quizapp/widgets/common/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'story_test_assets.dart';

class FakeNarration extends StoryNarrationController {
  bool playing = false;

  @override
  bool get isPlaying => playing;
  @override
  bool get isUnavailable => false;

  @override
  void play(String text) {
    playing = true;
    notifyListeners();
  }

  @override
  void stop() {
    playing = false;
    notifyListeners();
  }
}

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

  testWidgets('narration volume slider saves and restores its value', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.scrollUntilVisible(
      find.text('Narration Volume'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('50%'), findsOneWidget);
    final Rect slider = tester.getRect(find.byType(Slider));
    await tester.tapAt(Offset(slider.right - 2, slider.center.dy));
    await tester.pump();
    expect(find.text('100%'), findsOneWidget);
    expect(SettingsService.instance.soundVolume, 0.8);
    await SettingsService.instance.load();
    expect(SettingsService.instance.narrationVolume, 1.0);
    SettingsService.instance.resetToDefaults();
    expect(SettingsService.instance.narrationVolume, 0.5);
    await tester.pumpWidget(const SizedBox.shrink());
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
    installStoryAssetMocks();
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

    Future<void> waitForEnabledButton(String label) async {
      final Finder button = find.widgetWithText(StoryWoodButton, label);
      for (int index = 0; index < 300; index++) {
        if (button.evaluate().isNotEmpty &&
            tester.widget<StoryWoodButton>(button).onPressed != null) {
          return;
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      fail('$label did not become enabled.');
    }

    await waitForChoice('Pandoyocan');
    await tester.tap(find.text('Pandoyocan'));
    await tester.pump();
    expect(
      calls.where((MethodCall call) => call.method == 'SystemSound.play'),
      isEmpty,
    );
    await waitForChoice('CONTINUE');
    await waitForEnabledButton('CONTINUE');
    await tester.tap(find.widgetWithText(StoryWoodButton, 'CONTINUE'));
    await tester.pump();
    expect(
      calls
          .where((MethodCall call) => call.method == 'SystemSound.play')
          .single
          .arguments,
      'SystemSoundType.click',
    );
    await SettingsService.instance.setSoundEnabled(false);
    await waitForChoice('NEXT QUESTION');
    await waitForEnabledButton('NEXT QUESTION');
    await tester.tap(find.widgetWithText(StoryWoodButton, 'NEXT QUESTION'));
    await tester.pump();
    await waitForChoice('Land of gold');
    await tester.tap(find.text('Land of gold'));
    await tester.pump();
    expect(
      calls
          .where((MethodCall call) => call.method == 'SystemSound.play')
          .length,
      1,
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('narration controls use the sound-effects switch', (
    WidgetTester tester,
  ) async {
    installStoryAssetMocks();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final FakeNarration narration = FakeNarration();
    await tester.pumpWidget(
      MaterialApp(home: VillasisHistoryScreen(narrationController: narration)),
    );
    for (
      int i = 0;
      i < 100 && find.text('Stop narration').evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Stop narration'), findsOneWidget);
    await tester.tap(find.text('Stop narration'));
    await tester.pump();
    expect(narration.isPlaying, isFalse);
    expect(
      calls
          .where((MethodCall call) => call.method == 'SystemSound.play')
          .length,
      1,
    );
    await SettingsService.instance.setSoundEnabled(false);
    await tester.tap(find.text('Play narration'));
    await tester.pump();
    expect(narration.isPlaying, isTrue);
    expect(
      calls
          .where((MethodCall call) => call.method == 'SystemSound.play')
          .length,
      1,
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('navigation and settings use the sound switch', (
    WidgetTester tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await tester.pumpWidget(
      MaterialApp(
        home: const HomeScreen(),
        routes: <String, WidgetBuilder>{
          SettingsScreen.routeName: (_) => const SettingsScreen(),
        },
      ),
    );
    int soundCount() => calls
        .where((MethodCall call) => call.method == 'SystemSound.play')
        .length;

    await tester.tap(find.byTooltip('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(soundCount(), 1);
    await tester.tap(find.text('Large'));
    await tester.pump();
    expect(soundCount(), 2);

    await tester.scrollUntilVisible(
      find.text('Story Mode Narration'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    final Finder narrationSwitch = find.descendant(
      of: find.ancestor(
        of: find.text('Story Mode Narration'),
        matching: find.byType(ListRow),
      ),
      matching: find.byType(CupertinoSwitch),
    );
    await tester.tap(narrationSwitch);
    await tester.pump();
    expect(soundCount(), 3);

    await tester.scrollUntilVisible(
      find.text('Sound Effects'),
      200,
      scrollable: find.byType(Scrollable).last,
    );

    final Finder soundRow = find.ancestor(
      of: find.text('Sound Effects'),
      matching: find.byType(ListRow),
    );
    final Finder soundSwitch = find.descendant(
      of: soundRow,
      matching: find.byType(CupertinoSwitch),
    );
    await tester.ensureVisible(soundSwitch);
    await tester.pump();
    await tester.tap(soundSwitch);
    await tester.pump();
    expect(SettingsService.instance.soundEnabled, isFalse);
    expect(soundCount(), 3);

    await tester.tap(soundSwitch);
    await tester.pump();
    expect(SettingsService.instance.soundEnabled, isTrue);
    expect(soundCount(), 4);

    await tester.scrollUntilVisible(
      find.text('Lives System (Temporary)'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    final Finder livesRow = find.ancestor(
      of: find.text('Lives System (Temporary)'),
      matching: find.byType(ListRow),
    );
    final Finder livesSwitch = find.descendant(
      of: livesRow,
      matching: find.byType(CupertinoSwitch),
    );
    await tester.tap(livesSwitch);
    await tester.pump();
    expect(SettingsService.instance.livesEnabled, isFalse);
    await SettingsService.instance.load();
    expect(SettingsService.instance.livesEnabled, isFalse);

    await tester.scrollUntilVisible(
      find.text('Reset History Progress'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump();
    await tester.tap(find.text('Reset History Progress'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(soundCount(), 6);
    await tester.tap(find.text('Cancel'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(soundCount(), 7);
    await tester.tap(find.byIcon(CupertinoIcons.chevron_back));
    await tester.pump(const Duration(milliseconds: 600));
    expect(soundCount(), 8);
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
    'enabled shared controls sound once; disabled controls are silent',
    (WidgetTester tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      int actions = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                PrimaryButton(label: 'Enabled', onPressed: () => actions++),
                const OutlineButton(label: 'Disabled', onPressed: null),
                LevelCard(
                  icon: Icons.star,
                  title: 'Unlocked',
                  questionCount: 1,
                  stars: 0,
                  onTap: () => actions++,
                ),
                LevelCard(
                  icon: Icons.star,
                  title: 'Locked',
                  questionCount: 1,
                  stars: 0,
                  locked: true,
                  onTap: () => actions++,
                ),
              ],
            ),
          ),
        ),
      );
      int soundCount() => calls
          .where((MethodCall call) => call.method == 'SystemSound.play')
          .length;
      await tester.tap(find.text('Enabled'));
      await tester.pump();
      expect(actions, 1);
      expect(soundCount(), 1);
      await tester.tap(find.text('Disabled'), warnIfMissed: false);
      await tester.tap(find.text('Locked'), warnIfMissed: false);
      await tester.pump();
      expect(actions, 1);
      expect(soundCount(), 1);
      await tester.tap(find.text('Unlocked'));
      await tester.pump();
      expect(actions, 2);
      expect(soundCount(), 2);
      await tester.pumpWidget(const SizedBox.shrink());
      debugDefaultTargetPlatformOverride = null;
    },
  );
}
