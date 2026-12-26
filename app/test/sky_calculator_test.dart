import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/theme/heartwood_theme.dart';
import 'package:heartwood/tree/sky_calculator.dart';

void main() {
  group('calculateSky', () {
    test('fixed schedule hits dawn, day, dusk, and night', () {
      final dawn = calculateSky(
        now: DateTime(2026, 6, 15, 6, 15),
        weather: TreeWeather.clear,
        haze: AirHaze.clear,
      );
      expect(dawn.sky, equals(HeartwoodColors.skyDawn));
      expect(dawn.isNight, isFalse);

      final day = calculateSky(
        now: DateTime(2026, 6, 15, 12, 0),
        weather: TreeWeather.clear,
        haze: AirHaze.clear,
      );
      expect(day.sky, equals(HeartwoodColors.skyDay));
      expect(day.isNight, isFalse);

      final dusk = calculateSky(
        now: DateTime(2026, 6, 15, 18, 15),
        weather: TreeWeather.clear,
        haze: AirHaze.clear,
      );
      expect(dusk.sky, equals(HeartwoodColors.skyDusk));
      expect(dusk.isNight, isFalse);

      final night = calculateSky(
        now: DateTime(2026, 6, 15, 22, 0),
        weather: TreeWeather.clear,
        haze: AirHaze.clear,
      );
      expect(night.sky, equals(HeartwoodColors.skyNight));
      expect(night.isNight, isTrue);
      expect(night.showMoonAndStars, isTrue);
    });

    test('blends smoothly across phase boundary without jumping', () {
      final before = calculateSky(
        now: DateTime(2026, 6, 15, 5, 20),
        weather: TreeWeather.clear,
        haze: AirHaze.clear,
      );
      final mid = calculateSky(
        now: DateTime(2026, 6, 15, 5, 30),
        weather: TreeWeather.clear,
        haze: AirHaze.clear,
      );
      final after = calculateSky(
        now: DateTime(2026, 6, 15, 5, 45),
        weather: TreeWeather.clear,
        haze: AirHaze.clear,
      );

      expect(mid.sky, isNot(equals(before.sky)));
      expect(mid.sky, isNot(equals(after.sky)));
      expect(mid.nightFactor, closeTo(0.5, 0.05));
    });

    test('weather tint is weaker at night than during the day', () {
      final dayStorm = calculateSky(
        now: DateTime(2026, 6, 15, 12, 0),
        weather: TreeWeather.earlyStorm,
        haze: AirHaze.clear,
      );
      final nightStorm = calculateSky(
        now: DateTime(2026, 6, 15, 23, 0),
        weather: TreeWeather.earlyStorm,
        haze: AirHaze.clear,
      );

      expect(dayStorm.sky, isNot(equals(HeartwoodColors.skyDay)));
      // Stormy night stays dark and hides moon/stars.
      expect(nightStorm.sky.computeLuminance(), lessThan(0.08));
      expect(nightStorm.showMoonAndStars, isFalse);
    });

    test('computes reasonable solar sunrise and sunset for Delhi', () {
      final solar = computeSunriseSunsetMinutes(
        date: DateTime(2026, 3, 21), // equinox
        latitude: 28.6139,
        longitude: 77.2090,
      );
      expect(solar, isNotNull);
      // On equinox, sunrise is near 6:00 local solar time (around 360 min)
      expect(solar!.sunriseMinutes, inInclusiveRange(300, 440));
      expect(solar.sunsetMinutes, inInclusiveRange(1020, 1160));
    });

    test('maps haze levels to expected opacities', () {
      final expected = {
        AirHaze.clear: 0.0,
        AirHaze.light: 0.12,
        AirHaze.moderate: 0.22,
        AirHaze.heavy: 0.34,
        AirHaze.severe: 0.48,
      };
      for (final entry in expected.entries) {
        final sky = calculateSky(
          now: DateTime(2026, 6, 15, 12, 0),
          weather: TreeWeather.clear,
          haze: entry.key,
        );
        expect(sky.hazeOpacity, equals(entry.value));
      }
    });
  });
}
