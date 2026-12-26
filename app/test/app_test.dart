// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/main.dart';
import 'package:heartwood/screens/home_screen.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/theme/heartwood_theme.dart';
import 'package:heartwood/widgets/breathing_overlay.dart';

void main() {
  testWidgets('home screen renders tree with hints and no numbers', (tester) async {
    final controller = HomeController.demo();
    await tester.pumpWidget(HeartwoodApp(controller: controller));

    expect(find.text('Tap the tree when today is smoke-free'), findsOneWidget);
    expect(find.text('Press and hold to breathe through a craving'), findsOneWidget);
    expect(find.text('Pull down if you slipped'), findsOneWidget);
    expect(find.text('Roots'), findsOneWidget);
    expect(find.text('60'), findsNothing);
  });

  testWidgets('tapping tree logs clean day once and hides tap hint', (tester) async {
    final controller = HomeController.demo();
    await tester.pumpWidget(
      MaterialApp(
        theme: HeartwoodTheme.light(),
        home: HomeScreen(
          controller: controller,
          clock: () => DateTime(2026, 6, 15, 12, 0),
        ),
      ),
    );

    final center = tester.getCenter(find.byType(HomeScreen));
    await tester.tapAt(center);
    await tester.pump();

    expect(controller.snapshot.daysClean, equals(61));
    expect(controller.snapshot.loggedToday, isTrue);
    expect(controller.hints.showTapHint, isFalse);
    expect(find.text('Tap the tree when today is smoke-free'), findsNothing);

    // Second tap the same day glows without double-counting.
    await tester.tapAt(center);
    await tester.pump();
    expect(controller.snapshot.daysClean, equals(61));
  });

  testWidgets('600ms press-and-hold opens breathing overlay and logs blossom',
      (tester) async {
    final controller = HomeController.demo();
    await tester.pumpWidget(
      MaterialApp(
        theme: HeartwoodTheme.light(),
        home: HomeScreen(
          controller: controller,
          clock: () => DateTime(2026, 6, 15, 12, 0),
        ),
      ),
    );

    final center = tester.getCenter(find.byType(HomeScreen));
    final gesture = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 650));
    await gesture.up();
    await tester.pump();

    expect(find.byType(BreathingOverlay), findsOneWidget);
    expect(find.text('It passed'), findsOneWidget);
    expect(find.text('I used nicotine gum instead'), findsOneWidget);

    await tester.ensureVisible(find.text('I used nicotine gum instead'));
    await tester.tap(find.text('I used nicotine gum instead'));
    await tester.pump();

    expect(find.byType(BreathingOverlay), findsNothing);
    expect(controller.snapshot.blossoms, equals(4));
    expect(controller.hints.showHoldHint, isFalse);
  });

  testWidgets('registers TalkBack custom semantic actions', (tester) async {
    final handle = tester.ensureSemantics();
    final controller = HomeController.demo();
    await tester.pumpWidget(HeartwoodApp(controller: controller));

    final node = tester.getSemantics(
      find.bySemanticsLabel(
        'Smoke-free today. Press and hold to breathe through a craving.',
      ),
    );
    final data = node.getSemanticsData();
    expect(data.customSemanticsActionIds, isNotNull);
    expect(data.customSemanticsActionIds!.length, equals(4));
    handle.dispose();
  });

  testWidgets('builds cleanly with reduced motion enabled', (tester) async {
    final controller = HomeController(
      snapshot: TreeSnapshot.demo(weather: TreeWeather.downpour),
    );
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          theme: HeartwoodTheme.light(),
          home: HomeScreen(
            controller: controller,
            clock: () => DateTime(2026, 6, 15, 12, 0),
          ),
        ),
      ),
    );
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
