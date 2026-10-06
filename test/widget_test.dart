import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizapp/main.dart';
import 'package:quizapp/screens/history/villasis_history_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('App shows the Villasis history entry point', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('HISTORY OF VILLASIS'), findsOneWidget);
    expect(find.text('START HISTORY'), findsOneWidget);
  });

  testWidgets('Story narrator icon pulses while guide text is typing', (
    WidgetTester tester,
  ) async {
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

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
