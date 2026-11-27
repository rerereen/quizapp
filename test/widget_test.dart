import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/main.dart';
import 'package:quizapp/screens/history/villasis_history_screen.dart';
import 'package:quizapp/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('App shows the Villasis history entry point', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.runAsync(
      () => rootBundle.loadString('assets/data/villasis_history.json'),
    );
    await tester.pumpWidget(const MyApp());

    expect(find.text('HISTORY OF VILLASIS'), findsOneWidget);
    expect(find.text('START HISTORY'), findsOneWidget);
  });

  testWidgets('Story narrator icon pulses while guide text is typing', (
    WidgetTester tester,
  ) async {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(const MaterialApp(home: VillasisHistoryScreen()));

    final Finder narrator = find.byIcon(Icons.record_voice_over_rounded);
    for (
      int attempt = 0;
      attempt < 30 && narrator.evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(narrator, findsOneWidget);
    expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);
    final Rect before = tester.getRect(narrator);
    await tester.pump(const Duration(milliseconds: 100));
    final Rect after = tester.getRect(narrator);
    expect(after, isNot(before));

    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.byIcon(Icons.graphic_eq_rounded), findsNothing);
    final Rect idleBefore = tester.getRect(narrator);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getRect(narrator), isNot(idleBefore));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Story avatar reacts to correct and incorrect answers', (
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
    await tester.pumpWidget(const MaterialApp(home: VillasisHistoryScreen()));

    Future<void> waitForChoice(String text) async {
      for (
        int attempt = 0;
        attempt < 300 && find.text(text).evaluate().isEmpty;
        attempt++
      ) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text(text), findsOneWidget);
    }

    await waitForChoice('Pandoyocan');
    await tester.tap(find.text('Pandoyocan'));
    await tester.pump();
    expect(find.byIcon(Icons.sentiment_very_satisfied_rounded), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsNothing);
    final Finder avatar = find.byIcon(Icons.record_voice_over_rounded).last;
    final Rect beforeBounce = tester.getRect(avatar);
    await tester.pump(const Duration(milliseconds: 125));
    expect(tester.getRect(avatar), isNot(beforeBounce));
    await tester.pump(const Duration(milliseconds: 425));
    expect(find.byIcon(Icons.sentiment_very_satisfied_rounded), findsNothing);

    await waitForChoice('Colony of ants');
    await tester.tap(find.text('Colony of ants'));
    await tester.pump();
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(find.byIcon(Icons.sentiment_very_satisfied_rounded), findsNothing);
    final Rect beforeTilt = tester.getRect(avatar);
    await tester.pump(const Duration(milliseconds: 125));
    expect(tester.getRect(avatar), isNot(beforeTilt));
    await tester.pump(const Duration(milliseconds: 425));
    expect(find.byIcon(Icons.favorite_rounded), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('Story avatar respects reduced-motion preference', (
    WidgetTester tester,
  ) async {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: VillasisHistoryScreen(),
        ),
      ),
    );
    final Finder avatar = find.byIcon(Icons.record_voice_over_rounded);
    for (
      int attempt = 0;
      attempt < 30 && avatar.evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(avatar, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    final Rect before = tester.getRect(avatar);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getRect(avatar), before);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
