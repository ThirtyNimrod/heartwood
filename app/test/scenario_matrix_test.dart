// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/screens/home_screen.dart';
import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/tree/heartwood_tree.dart';
import 'package:heartwood_engine/heartwood_engine.dart' as eng;

void main() {
  group('1. Times of day (dawn, day, dusk, night)', () {
    final phases = <String, DateTime>{
      'dawn': DateTime(2026, 11, 10, 6, 0),
      'day': DateTime(2026, 11, 10, 12, 30),
      'dusk': DateTime(2026, 11, 10, 18, 30),
      'night': DateTime(2026, 11, 10, 22, 30),
    };

    for (final entry in phases.entries) {
      testWidgets('HomeScreen renders cleanly at ${entry.key}', (tester) async {
        final now = entry.value;
        final controller = HomeController.engine(
          clock: () => now,
          profile: eng.UserProfile(
            quitAt: now.subtract(const Duration(days: 60)),
            ageAtQuit: 30,
            cigsPerDay: 10,
            yearsSmoked: 8,
            species: eng.Species.neem,
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: HomeScreen(
              controller: controller,
              clock: () => now,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(HeartwoodTreeView), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('2. Tree ages, species previews, and quit ages', () {
    test('Durable & health grow monotonically across 1d..730d', () {
      const ages = [1, 40, 180, 365, 730];
      double prevDurable = -1;
      for (final days in ages) {
        final now = DateTime(2026, 12, 25, 12, 0);
        final quitAt = now.subtract(Duration(days: days));
        final controller = HomeController.engine(
          clock: () => now,
          profile: eng.UserProfile(
            quitAt: quitAt,
            ageAtQuit: 30,
            cigsPerDay: 10,
            yearsSmoked: 8,
            species: eng.Species.neem,
          ),
        );
        expect(controller.snapshot.daysClean, days + 1);
        expect(controller.snapshot.durable, greaterThan(prevDurable));
        expect(controller.snapshot.health, inInclusiveRange(0.0, 1.0));
        prevDurable = controller.snapshot.durable;
      }
    });

    testWidgets('HeartwoodTreePreview renders all 4 species at day 365',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                for (final sp in TreeSpecies.values)
                  SizedBox(
                    width: 120,
                    height: 120,
                    child: HeartwoodTreePreview(
                      state: TreeRenderState(
                        days: 365,
                        species: sp,
                        seed: 7,
                        slips: 0,
                        blossoms: 3,
                        weather: TreeWeather.clear,
                        timeOfDay: TreeTimeOfDay.day,
                        haze: TreeHaze.clear,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(HeartwoodTreePreview), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    });

    test('Quit ages 26, 40, 55 map to distinct L12 study guidance', () {
      final young = lifeYearsCardForAge(26);
      final mid = lifeYearsCardForAge(40);
      final older = lifeYearsCardForAge(55);

      expect(young.body, contains('10 years'));
      expect(mid.body, contains('9 years'));
      expect(older.body, isNotEmpty);
      expect(young.source, contains('Jha'));
    });
  });

  group('3. Slips, all 5 weather states, and nicotine gum', () {
    HomeController makeController({required int daysSinceQuit}) {
      final now = DateTime(2026, 12, 25, 20, 0);
      final quitAt = now.subtract(Duration(days: daysSinceQuit));
      return HomeController.engine(
        clock: () => now,
        profile: eng.UserProfile(
          quitAt: quitAt,
          ageAtQuit: 30,
          cigsPerDay: 10,
          yearsSmoked: 8,
          species: eng.Species.banyan,
        ),
        events: [
          for (var d = 0; d < daysSinceQuit; d++)
            eng.CleanCheckInEvent(
              id: 'c-$d',
              at: quitAt.add(Duration(days: d, hours: 10)),
            ),
        ],
      );
    }

    test('Early slip (<14d) assigns earlyStorm', () {
      final c = makeController(daysSinceQuit: 5);
      final weather = c.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.one,
      );
      expect(weather, TreeWeather.earlyStorm);
    });

    test('Mature light slip (drag or one cig) assigns passingShower', () {
      final c = makeController(daysSinceQuit: 60);
      final weather = c.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.one,
      );
      expect(weather, TreeWeather.passingShower);
    });

    test('Mature heavy slip (few or hookah) assigns downpour', () {
      final c = makeController(daysSinceQuit: 60);
      final weather = c.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.few,
      );
      expect(weather, TreeWeather.downpour);
    });

    test('Second slip within 7 days triggers relapseWatch & buildingWind', () {
      final now = DateTime(2026, 12, 25, 20, 0);
      final c = makeController(daysSinceQuit: 60);
      c.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.one,
        at: now.subtract(const Duration(days: 2)),
      );
      final weather = c.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.one,
        at: now,
      );
      expect(c.snapshot.mode, RecoveryMode.relapseWatch);
      expect(weather, TreeWeather.buildingWind);
    });

    test('Sustained slips across 7 consecutive days trigger relapsed & longWinter',
        () {
      final now = DateTime(2026, 12, 25, 20, 0);
      final c = makeController(daysSinceQuit: 60);
      for (var d = 6; d >= 1; d--) {
        c.logSlip(
          kind: SlipKind.cigarette,
          amount: SlipAmount.one,
          at: now.subtract(Duration(days: d)),
        );
      }
      final weather = c.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.one,
        at: now,
      );
      expect(c.snapshot.mode, RecoveryMode.relapsed);
      expect(weather, TreeWeather.longWinter);
    });

    test('Nicotine gum adds blossom without slip or health penalty', () {
      final c = makeController(daysSinceQuit: 60);
      final beforeHealth = c.snapshot.health;
      c.logCravingWin(usedGum: true);
      expect(c.snapshot.blossoms, 1);
      expect(c.snapshot.slips, 0);
      expect(c.snapshot.weather, TreeWeather.clear);
      expect(c.snapshot.health, beforeHealth);
    });
  });

  group('4. Cities, AQI haze bands, and mitigations', () {
    test('Built-in cities & manual PM2.5 map to expected AirHaze bands', () {
      final now = DateTime(2026, 12, 25, 12, 0);
      final c = HomeController.engine(
        clock: () => now,
        profile: eng.UserProfile(
          quitAt: now.subtract(const Duration(days: 60)),
          ageAtQuit: 30,
          cigsPerDay: 10,
          yearsSmoked: 8,
          species: eng.Species.neem,
        ),
      );

      c.toggleCityAir();
      final baselineHealth = c.snapshot.health;
      final baselineDurable = c.snapshot.durable;

      final expectedCityHaze = <String, AirHaze>{
        'London': AirHaze.clear, // 12
        'Bengaluru': AirHaze.light, // 42
        'Mumbai': AirHaze.moderate, // 72
        'Gurugram': AirHaze.heavy, // 180
      };
      for (final entry in expectedCityHaze.entries) {
        c.setCity(entry.key);
        expect(c.settings.cityName, entry.key);
        expect(c.snapshot.haze, entry.value);
        expect(c.snapshot.health, baselineHealth);
        expect(c.snapshot.durable, baselineDurable);
      }

      final manualBands = <double, AirHaze>{
        10: AirHaze.clear,
        40: AirHaze.light,
        90: AirHaze.moderate,
        180: AirHaze.heavy,
        300: AirHaze.severe,
      };
      for (final entry in manualBands.entries) {
        c.setManualPm25(entry.key);
        expect(c.snapshot.haze, entry.value);
      }

      // Purifier (-50%) + N95 (-20%) reduces 300 -> 90 (moderate) without
      // touching physiological health or durable recovery.
      c.toggleAirPurifier();
      c.toggleN95Mask();
      expect(c.settings.effectiveCityPm25, 90);
      expect(c.snapshot.haze, AirHaze.moderate);
      expect(c.snapshot.health, baselineHealth);
      expect(c.snapshot.durable, baselineDurable);
    });
  });
}
