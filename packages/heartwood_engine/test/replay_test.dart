import 'package:heartwood_engine/heartwood_engine.dart';
import 'package:test/test.dart';

void main() {
  final quitAt = DateTime(2026, 1, 1, 9, 0);

  UserProfile s01() => UserProfile(
        quitAt: quitAt,
        ageAtQuit: 26,
        cigsPerDay: 3.8,
        yearsSmoked: 3.1578947, // 0.6 pack-years
      );

  UserProfile s03() => UserProfile(
        quitAt: quitAt,
        ageAtQuit: 55,
        cigsPerDay: 17.5,
        yearsSmoked: 37.02857, // 32.4 pack-years
      );

  SlipEvent slipOnDay(
    int day, {
    String id = 's',
    SlipKind kind = SlipKind.cigarette,
    SlipAmount amount = SlipAmount.one,
  }) {
    final dt = DateTime(2026, 1, 1, 20, 0).add(Duration(days: day));
    return SlipEvent(id: '$id-$day', at: dt, kind: kind, amount: amount);
  }

  group('Spec §9 scenarios', () {
    test('S01 clean at days 7, 35, 90, 365', () {
      final snap = replay(s01(), const [], quitAt.add(const Duration(days: 365)));
      void check(int day, double v, double h, double d) {
        final r = snap.history[day];
        expect(r.vulnerability, closeTo(v, 0.8), reason: 'day $day V');
        expect(r.rawHealth * 100, closeTo(h, 0.8), reason: 'day $day health');
        expect(r.durable * 100, closeTo(d, 0.8), reason: 'day $day durable');
      }

      check(7, 38, 29, 8);
      check(35, 28, 53, 29);
      check(90, 18, 69, 50);
      check(365, 8, 90, 80);
    });

    test('S01 binge (12 cigs ~ many + 2) at day 60', () {
      final events = [
        slipOnDay(60, id: 'm', amount: SlipAmount.many),
        slipOnDay(60, id: 'a', amount: SlipAmount.one),
        slipOnDay(60, id: 'b', amount: SlipAmount.one),
      ];
      final snap = replay(s01(), events, quitAt.add(const Duration(days: 90)));

      expect(snap.history[59].vulnerability, closeTo(24, 0.8));
      expect(snap.history[60].vulnerability, closeTo(88, 0.8));
      expect(snap.history[60].rawHealth * 100, closeTo(35, 0.8));
      expect(snap.history[60].durable * 100, closeTo(34, 0.8));
      expect(snap.history[60].weather, equals(Weather.downpour));
      expect(snap.history[74].vulnerability, closeTo(39, 0.8));
      expect(snap.history[74].rawHealth * 100, closeTo(59, 0.8));
      expect(snap.history[90].vulnerability, closeTo(22, 0.8));
      expect(snap.history[90].rawHealth * 100, closeTo(65, 0.8));
    });

    test('S01 creeping relapse (1 cig on days 60, 62, 64)', () {
      final events = [slipOnDay(60), slipOnDay(62), slipOnDay(64)];
      final snap = replay(s01(), events, quitAt.add(const Duration(days: 90)));

      expect(snap.history[64].vulnerability, closeTo(99.7, 0.5));
      expect(snap.history[64].rawHealth * 100, closeTo(34, 0.8));
      expect(snap.history[64].durable * 100, closeTo(38, 0.8));
      expect(snap.history[64].clocks.receptor * 100, closeTo(32, 1.0));
      expect(snap.history[64].mode, equals(RecoveryMode.relapseWatch));
      expect(snap.history[64].weather, equals(Weather.buildingWind));
      expect(snap.history[74].vulnerability, closeTo(88, 0.8));
      expect(snap.history[90].vulnerability, closeTo(36, 0.8));
    });

    test('S01 one drag at day 60', () {
      final snap = replay(
        s01(),
        [slipOnDay(60, amount: SlipAmount.drag)],
        quitAt.add(const Duration(days: 74)),
      );
      expect(snap.history[60].vulnerability, closeTo(39, 0.8));
      expect(snap.history[60].rawHealth * 100, closeTo(57, 0.8));
      expect(snap.history[60].weather, equals(Weather.passingShower));
      expect(snap.history[74].vulnerability, closeTo(25, 0.8));
      expect(snap.history[74].rawHealth * 100, closeTo(64, 0.8));
    });

    test('S01 pure joint at day 60 leaves receptor untouched', () {
      final atDay60 = DateTime(2026, 1, 1, 23, 0).add(const Duration(days: 60));
      final clean = replay(s01(), const [], atDay60);
      final joint = replay(
        s01(),
        [slipOnDay(60, kind: SlipKind.joint)],
        atDay60,
      );
      expect(joint.vulnerability, closeTo(38, 0.8));
      expect(joint.rawHealth * 100, closeTo(46, 0.8));
      expect(joint.clocks.receptor, equals(clean.history[59].clocks.receptor));
    });

    test('S01 a few cigarettes at day 60 triggers downpour and preserves growth', () {
      final atDay60 = DateTime(2026, 1, 1, 23, 0).add(const Duration(days: 60));
      final clean = replay(s01(), const [], atDay60);
      final few = replay(
        s01(),
        [slipOnDay(60, amount: SlipAmount.few)],
        atDay60,
      );
      expect(few.weather, equals(Weather.downpour));
      expect(few.currentRun, equals(0));
      expect(few.growthUnits, equals(clean.growthUnits - 1));

      final one = replay(
        s01(),
        [slipOnDay(60, amount: SlipAmount.one)],
        atDay60,
      );
      expect(one.weather, equals(Weather.passingShower));
    });

    test('S01 vape and hookah at day 60', () {
      final atDay60 = DateTime(2026, 1, 1, 23, 0).add(const Duration(days: 60));
      final vape = replay(
        s01(),
        [slipOnDay(60, kind: SlipKind.vape)],
        atDay60,
      );
      expect(vape.vulnerability, closeTo(62, 0.8));
      expect(vape.rawHealth * 100, closeTo(51, 0.8));

      final hookah = replay(
        s01(),
        [slipOnDay(60, kind: SlipKind.hookah)],
        atDay60,
      );
      expect(hookah.vulnerability, closeTo(69, 0.8));
      expect(hookah.rawHealth * 100, closeTo(35, 0.8));
      expect(hookah.weather, equals(Weather.downpour));
    });

    test('S01 1 cig at day 5 triggers earlyStorm', () {
      final snap = replay(
        s01(),
        [slipOnDay(5)],
        quitAt.add(const Duration(days: 30)),
      );
      expect(snap.history[5].vulnerability, closeTo(88, 0.8));
      expect(snap.history[5].weather, equals(Weather.earlyStorm));
      expect(snap.history[12].vulnerability, closeTo(66, 0.8));
      expect(snap.history[30].vulnerability, closeTo(34, 0.8));
    });

    test('S01 1 cig at 1 year', () {
      final snap = replay(
        s01(),
        [slipOnDay(365)],
        quitAt.add(const Duration(days: 395)),
      );
      expect(snap.history[365].vulnerability, closeTo(36, 0.8));
      expect(snap.history[365].durable * 100, closeTo(80, 0.8));
      expect(snap.history[395].vulnerability, closeTo(9, 0.8));
      expect(snap.history[395].durable * 100, closeTo(81, 0.8));
    });

    test('S03 heavy smoker has ceiling ~0.75 and rawHealth ~77 at 1 year', () {
      final snap = replay(s03(), const [], quitAt.add(const Duration(days: 365)));
      expect(snap.ceiling, closeTo(0.75, 0.02));
      expect(snap.rawHealth * 100, closeTo(77, 1.0));
      expect(snap.health, closeTo(snap.rawHealth * snap.ceiling, 1e-9));
    });
  });

  group('Engine invariants & §7 gap rules', () {
    test('growthUnits never decreases and single slip never zeroes durable', () {
      final events = [
        for (var d = 20; d <= 26; d++) slipOnDay(d),
      ];
      final snap = replay(s01(), events, quitAt.add(const Duration(days: 45)));
      expect(snap.history[26].mode, equals(RecoveryMode.relapsed));
      expect(snap.history[26].weather, equals(Weather.longWinter));
      expect(snap.growthUnits, equals(39)); // 46 total days - 7 slip days
      expect(snap.history[20].durable, greaterThan(0.0));
    });

    test('determinism: shuffled events yield identical snapshot', () {
      final a = [
        slipOnDay(10, id: '1'),
        CleanCheckInEvent(id: '2', at: quitAt.add(const Duration(days: 5))),
        CravingWinEvent(
          id: '3',
          at: quitAt.add(const Duration(days: 6)),
          method: CravingWinMethod.gum,
        ),
      ];
      final b = [a[2], a[0], a[1]];

      final sa = replay(s01(), a, quitAt.add(const Duration(days: 20)));
      final sb = replay(s01(), b, quitAt.add(const Duration(days: 20)));

      expect(sa.health, equals(sb.health));
      expect(sa.vulnerability, equals(sb.vulnerability));
      expect(sa.durable, equals(sb.durable));
      expect(sa.blossoms, equals(sb.blossoms));
    });

    test('air quality affects haze only and never touches clocks or growth', () {
      final clean = replay(s01(), const [], quitAt.add(const Duration(days: 30)));
      final smokyAir = replay(
        s01(),
        [
          AirReadingEvent(
            id: 'a1',
            at: quitAt.add(const Duration(days: 29)),
            pm25: 200,
          ),
        ],
        quitAt.add(const Duration(days: 30)),
      );

      expect(smokyAir.haze, equals(HazeLevel.heavy));
      expect(smokyAir.health, equals(clean.health));
      expect(smokyAir.durable, equals(clean.durable));
      expect(smokyAir.vulnerability, equals(clean.vulnerability));
      expect(smokyAir.growthUnits, equals(clean.growthUnits));
    });

    test('blossoms cap at 3 per day and never add growthUnits', () {
      final wins = [
        for (var i = 0; i < 5; i++)
          CravingWinEvent(
            id: 'w$i',
            at: quitAt.add(const Duration(days: 3, hours: 1)),
            method: CravingWinMethod.breathed,
          ),
      ];
      final snap = replay(s01(), wins, quitAt.add(const Duration(days: 5)));
      expect(snap.blossoms, equals(3));
      expect(snap.growthUnits, equals(6));
    });

    test('gap prompt respects §7 thresholds (2, 3, 5, 7 days)', () {
      // Light smoker (<10/day) in first 90 days -> threshold 3
      final s1 = replay(s01(), const [], quitAt.add(const Duration(days: 2)));
      expect(s1.gapPrompt, isNull);
      final s2 = replay(s01(), const [], quitAt.add(const Duration(days: 3)));
      expect(s2.gapPrompt, isNotNull);
      expect(s2.gapPrompt!.thresholdDays, equals(3));
      expect(s2.gapPrompt!.missingDays.length, equals(3));

      // Confirmed check-in yesterday clears trailing gap
      final confirmed = replay(
        s01(),
        [
          CleanCheckInEvent(
            id: 'c1',
            at: quitAt.add(const Duration(days: 2)),
          ),
        ],
        quitAt.add(const Duration(days: 3)),
      );
      expect(confirmed.gapPrompt, isNull);

      // Heavy smoker (>=10/day) in first 90 days -> threshold 2
      final heavy = replay(s03(), const [], quitAt.add(const Duration(days: 2)));
      expect(heavy.gapPrompt, isNotNull);
      expect(heavy.gapPrompt!.thresholdDays, equals(2));
    });
  });
}
