import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/main.dart';
import 'package:heartwood/screens/home_screen.dart';
import 'package:heartwood/state/onboarding_state.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';

void main() {
  group('OnboardingDraft', () {
    test('computes daily vs weekly cigsPerDay and unitNoun', () {
      final daily = OnboardingDraft(
        mainProduct: SlipKind.cigarette,
        amount: 10,
        period: SmokingPeriod.day,
      );
      expect(daily.cigsPerDay, equals(10.0));
      expect(daily.unitNoun, equals('cigarettes a day'));

      final weekly = OnboardingDraft(
        mainProduct: SlipKind.vape,
        amount: 14,
        period: SmokingPeriod.week,
      );
      expect(weekly.cigsPerDay, equals(2.0));
      expect(weekly.unitNoun, equals('vaping sessions a week'));
    });
  });

  group('HomeController.applyOnboarding', () {
    test('applies past quit date, species, age, and air settings', () {
      final controller = HomeController.demo();
      final draft = OnboardingDraft(
        mainProduct: SlipKind.bidi,
        amount: 5,
        period: SmokingPeriod.day,
        yearsSmoked: 6,
        dailyCostText: '100',
        quitDate: DateTime(2026, 12, 1),
        age: 34,
        species: TreeSpecies.bonsai,
        cityAirEnabled: true,
        cityName: 'Delhi',
        fetchAirOnline: false,
      );

      controller.applyOnboarding(draft, now: DateTime(2026, 12, 25, 10, 0));

      expect(controller.snapshot.daysSinceQuit, equals(24));
      expect(controller.snapshot.daysClean, equals(25)); // days 0..24 inclusive
      expect(controller.snapshot.species, equals(TreeSpecies.bonsai));
      expect(controller.snapshot.ageAtQuit, equals(34));
      expect(controller.snapshot.defaultSlipKind, equals(SlipKind.bidi));
      expect(controller.snapshot.pricePerCig, equals(20.0));
      expect(controller.snapshot.haze, equals(AirHaze.heavy));
      expect(controller.settings.cityAirEnabled, isTrue);
      expect(controller.settings.cityName, equals('Delhi'));
      expect(controller.settings.fetchAirOnline, isFalse);
    });
  });

  testWidgets('5-step onboarding flow configures tree and lands on HomeScreen',
      (tester) async {
    final controller = HomeController.demo();
    await tester.pumpWidget(
      HeartwoodApp(
        controller: controller,
        showOnboarding: true,
        clock: () => DateTime(2026, 12, 25, 12, 0),
      ),
    );

    // Step 1: Welcome
    expect(find.text('Heartwood'), findsOneWidget);
    expect(find.text("Let's begin"), findsOneWidget);
    await tester.tap(find.text("Let's begin"));
    await tester.pump();

    // Step 2: Your smoking
    expect(find.text('Your smoking'), findsOneWidget);
    await tester.tap(find.text('Vape'));
    await tester.pump();
    await tester.tap(find.text('A week'));
    await tester.pump();
    await tester.tap(find.text('+').first);
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pump();

    // Step 3: Your quit
    expect(find.text('Your quit'), findsOneWidget);
    await tester.tap(find.text('+'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pump();

    // Step 4: Choose your tree
    expect(find.text('Choose your tree'), findsOneWidget);
    expect(find.text('Continue with neem'), findsOneWidget);
    await tester.ensureVisible(find.text('Bamboo'));
    await tester.tap(find.text('Bamboo'));
    await tester.pump();
    expect(find.text('Continue with bamboo'), findsOneWidget);
    await tester.tap(find.text('Continue with bamboo'));
    await tester.pump();

    // Step 5: City air (off by default)
    expect(find.textContaining('Off for now.'), findsOneWidget);
    await tester.tap(find.text('Show city air'));
    await tester.pump();
    expect(find.text('Your city'), findsOneWidget);

    await tester.tap(find.text('Gurugram'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Delhi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('Plant my tree'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(controller.snapshot.species, equals(TreeSpecies.bamboo));
    expect(controller.snapshot.defaultSlipKind, equals(SlipKind.vape));
    expect(controller.snapshot.ageAtQuit, equals(27));
    expect(controller.settings.cityAirEnabled, isTrue);
    expect(controller.settings.cityName, equals('Delhi'));
  });
}
