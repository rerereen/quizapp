import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quizapp/screens/history/villasis_history_screen.dart';
import 'package:quizapp/screens/history/story_chat_widgets.dart';
import 'package:quizapp/screens/home/home_screen.dart';
import 'package:quizapp/screens/settings/settings_screen.dart';
import 'package:quizapp/services/settings_service.dart';
import 'package:quizapp/services/sound_service.dart';
import 'package:quizapp/widgets/common/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'story_test_assets.dart';

class _FakeAudioPlayer implements AudioPlayer {
  final List<String> assets = <String>[];
  final List<double> volumes = <double>[];
  final List<String> operations = <String>[];
  Object? setAssetError;

  @override
  Future<void> stop() async {
    operations.add('stop');
  }

  @override
  Future<Duration?> setAsset(
    String assetPath, {
    String? package,
    bool preload = true,
    Duration? initialPosition,
    dynamic tag,
  }) async {
    if (setAssetError case final Object error) throw error;
    assets.add(assetPath);
    operations.add('setAsset');
    return null;
  }

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
    operations.add('setVolume');
  }

  @override
  Future<void> play() async {
    operations.add('play');
  }

  @override
  Future<void> dispose() async {
    operations.add('dispose');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final List<MethodCall> calls = <MethodCall>[];
  List<MethodCall> systemSoundCalls() => calls
      .where((MethodCall call) => call.method == 'SystemSound.play')
      .toList();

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

  test(
    'plays the labeled asset for each effect at the configured volume',
    () async {
      final _FakeAudioPlayer player = _FakeAudioPlayer();
      final SoundService service = SoundService(player: player);
      await SettingsService.instance.setSoundVolume(0.35);

      for (final SoundEffect effect in SoundEffect.values) {
        await service.play(effect);
      }

      expect(player.assets, <String>[
        'assets/sfx/correct.mp3',
        'assets/sfx/incorrect.mp3',
        'assets/sfx/resultsopen.mp3',
        'assets/sfx/button_tap.mp3',
        'assets/sfx/out of lives.mp3',
      ]);
      expect(player.volumes, <double>[0.35, 0.35, 0.35, 0.35 * 0.35, 0.35]);
      expect(player.operations.where((String op) => op == 'play').length, 5);
      await service.dispose();
      expect(player.operations.last, 'dispose');
    },
  );

  test('sound setting disables playback', () async {
    final _FakeAudioPlayer player = _FakeAudioPlayer();
    final SoundService service = SoundService(player: player);
    await SettingsService.instance.setSoundEnabled(false);
    await service.play(SoundEffect.incorrectAnswer);
    expect(player.operations, isEmpty);
    await service.dispose();
  });

  test('asset playback failures do not interrupt the game', () async {
    final _FakeAudioPlayer player = _FakeAudioPlayer()
      ..setAssetError = PlatformException(code: 'unavailable');
    final SoundService service = SoundService(player: player);
    await service.play(SoundEffect.correctAnswer);
    expect(player.operations, <String>['stop']);
    await service.dispose();
  });

  testWidgets('story answers respect the sound-effects switch', (
    WidgetTester tester,
  ) async {
    installStoryAssetMocks();
    SharedPreferences.setMockInitialValues(<String, Object>{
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
    expect(systemSoundCalls(), isEmpty);
    await SettingsService.instance.setSoundEnabled(false);
    await waitForChoice('NEXT QUESTION');
    await waitForEnabledButton('NEXT QUESTION');
    await tester.tap(find.widgetWithText(StoryWoodButton, 'NEXT QUESTION'));
    await tester.pump();
    await waitForChoice('Land of gold');
    await tester.tap(find.text('Land of gold'));
    await tester.pump();
    expect(systemSoundCalls(), isEmpty);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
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
    await tester.tap(find.byTooltip('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Large'));
    await tester.pump();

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

    await tester.tap(soundSwitch);
    await tester.pump();
    expect(SettingsService.instance.soundEnabled, isTrue);

    await tester.scrollUntilVisible(
      find.text('Lives System'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    final Finder livesRow = find.ancestor(
      of: find.text('Lives System'),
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
    await tester.tap(find.text('Cancel'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byIcon(CupertinoIcons.chevron_back));
    await tester.pump(const Duration(milliseconds: 600));
    expect(systemSoundCalls(), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('shared controls trigger actions and ignore disabled controls', (
    WidgetTester tester,
  ) async {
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
    await tester.tap(find.text('Enabled'));
    await tester.pump();
    expect(actions, 1);
    await tester.tap(find.text('Disabled'), warnIfMissed: false);
    await tester.tap(find.text('Locked'), warnIfMissed: false);
    await tester.pump();
    expect(actions, 1);
    await tester.tap(find.text('Unlocked'));
    await tester.pump();
    expect(actions, 2);
    expect(systemSoundCalls(), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });
}
