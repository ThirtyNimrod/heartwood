// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/screens/home_screen.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/theme/heartwood_theme.dart';
import 'package:heartwood/widgets/missing_days_dialog.dart';
import 'package:heartwood/widgets/slip_sheet.dart';

Future<void> _pumpSheetTransition(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  testWidgets('slip sheet logs hookah as downpour and shows support copy',
      (tester) async {
    final controller = HomeController(
      snapshot: TreeSnapshot.demo(daysClean: 60, daysSinceQuit: 60),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: HeartwoodTheme.light(),
        home: HomeScreen(
          controller: controller,
          clock: () => DateTime(2026, 6, 15, 12, 0),
        ),
      ),
    );

    // Tap the top pull-down handle to open the slip sheet.
    await tester.tap(find.text('Pull down if you slipped'));
    await _pumpSheetTransition(tester);

    expect(find.byType(SlipSheet), findsOneWidget);
    expect(find.text("It's okay. Let's get back up."), findsOneWidget);

    await tester.tap(find.text('Hookah'));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'After dinner');
    await tester.ensureVisible(find.text('Log it and keep going'));
    await tester.tap(find.text('Log it and keep going'));
    await _pumpSheetTransition(tester);

    expect(controller.snapshot.slips, equals(2));
    expect(controller.snapshot.weather, equals(TreeWeather.downpour));
    expect(controller.loggedSlips.single.kind, equals(SlipKind.hookah));
    expect(controller.loggedSlips.single.note, equals('After dinner'));

    expect(find.text('A DOWNPOUR'), findsOneWidget);
    expect(find.text('Back to my tree'), findsOneWidget);

    await tester.ensureVisible(find.text('Back to my tree'));
    await tester.tap(find.text('Back to my tree'));
    await _pumpSheetTransition(tester);

    expect(find.byType(SlipSheet), findsNothing);
  });

  testWidgets('cancelling slip sheet does not log a slip', (tester) async {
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

    await tester.tap(find.text('Pull down if you slipped'));
    await _pumpSheetTransition(tester);

    await tester.ensureVisible(find.text('Not now, back to my tree'));
    await tester.tap(find.text('Not now, back to my tree'));
    await _pumpSheetTransition(tester);

    expect(controller.snapshot.slips, equals(1));
    expect(controller.loggedSlips, isEmpty);
  });

  testWidgets('missing days dialog confirms all smoke-free', (tester) async {
    final controller = HomeController(
      snapshot: TreeSnapshot.demo(
        daysClean: 64,
        pendingGapDays: [
          DateTime(2026, 12, 19),
          DateTime(2026, 12, 20),
          DateTime(2026, 12, 21),
        ],
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: HeartwoodTheme.light(),
        home: HomeScreen(
          controller: controller,
          clock: () => DateTime(2026, 12, 22, 12, 0),
        ),
      ),
    );

    expect(find.byType(MissingDaysDialog), findsOneWidget);
    expect(find.text('Saturday 19 Dec'), findsOneWidget);
    expect(find.text('Yes, all smoke-free'), findsOneWidget);

    await tester.ensureVisible(find.text('Yes, all smoke-free'));
    await tester.tap(find.text('Yes, all smoke-free'));
    await tester.pump();

    expect(controller.snapshot.pendingGapDays, isEmpty);
    expect(controller.snapshot.daysClean, equals(64));
    expect(find.byType(MissingDaysDialog), findsNothing);
  });

  testWidgets('marking a gap day as slip opens SlipSheet for that date',
      (tester) async {
    final controller = HomeController(
      snapshot: TreeSnapshot.demo(
        daysClean: 64,
        pendingGapDays: [
          DateTime(2026, 12, 19),
          DateTime(2026, 12, 20),
        ],
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: HeartwoodTheme.light(),
        home: HomeScreen(
          controller: controller,
          clock: () => DateTime(2026, 12, 21, 12, 0),
        ),
      ),
    );

    await tester.tap(find.text('I slipped').first);
    await tester.pump();

    expect(find.text('Save, then tell me what happened'), findsOneWidget);

    await tester.ensureVisible(find.text('Save, then tell me what happened'));
    await tester.tap(find.text('Save, then tell me what happened'));
    await _pumpSheetTransition(tester);

    expect(controller.snapshot.daysClean, equals(63));
    expect(controller.snapshot.pendingGapDays, isEmpty);
    expect(find.byType(MissingDaysDialog), findsNothing);
    expect(find.byType(SlipSheet), findsOneWidget);
    expect(find.text('Saturday 19 Dec'), findsOneWidget);
  });
}
