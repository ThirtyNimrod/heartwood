// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/screens/settings_screen.dart';
import 'package:heartwood/services/air_quality_service.dart';
import 'package:heartwood/services/city_catalog.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/theme/heartwood_theme.dart';
import 'package:heartwood_engine/heartwood_engine.dart' as eng;

void main() {
  group('Open-Meteo URI and parser', () {
    test('buildOpenMeteoUri rounds coordinates to 0.1 degree', () {
      const city = CityEntry(
        name: 'Test',
        latitude: 28.6139,
        longitude: 77.2090,
        seasonalPm25: 150,
      );
      final uri = buildOpenMeteoUri(city);
      expect(uri.host, equals('air-quality-api.open-meteo.com'));
      expect(uri.queryParameters['latitude'], equals('28.6'));
      expect(uri.queryParameters['longitude'], equals('77.2'));
    });

    test('parseOpenMeteoResponse computes 7-day mean ignoring nulls', () {
      const payload = '''
      {
        "current": {"pm2_5": 140.0, "us_aqi": 195},
        "hourly": {"pm2_5": [100.0, null, 200.0, 150.0]}
      }
      ''';
      final parsed = parseOpenMeteoResponse(payload);
      expect(parsed, isNotNull);
      expect(parsed!.currentPm25, equals(140.0));
      expect(parsed.usAqi, equals(195));
      expect(parsed.mean7dPm25, equals(150.0));
    });

    test('AirQualityService caches once per day and degrades silently offline',
        () async {
      var calls = 0;
      final service = AirQualityService(
        fetcher: (_) async {
          calls += 1;
          return '{"current":{"pm2_5":80.0},"hourly":{"pm2_5":[80.0,100.0]}}';
        },
      );

      final city = cityByName('Delhi');
      final day1 = DateTime(2026, 12, 25, 10, 0);
      final first = await service.fetchForCity(city, now: day1);
      final second = await service.fetchForCity(city, now: day1);
      expect(first!.mean7dPm25, equals(90.0));
      expect(second!.mean7dPm25, equals(90.0));
      expect(calls, equals(1));

      await service.fetchForCity(city, now: day1, force: true);
      expect(calls, equals(2));

      final offline = AirQualityService(fetcher: (_) async => throw Exception('offline'));
      expect(await offline.fetchForCity(city, now: day1), isNull);
    });
  });

  group('HomeController AQI & mitigation', () {
    test('refreshCityAir and purifier/N95 change haze without touching health',
        () async {
      final now = DateTime(2026, 12, 25, 14, 0);
      final service = AirQualityService(
        fetcher: (_) async =>
            '{"current":{"pm2_5":260.0},"hourly":{"pm2_5":[260.0,260.0]}}',
      );
      final controller = HomeController.engine(
        clock: () => now,
        airService: service,
        profile: eng.UserProfile(
          quitAt: now.subtract(const Duration(days: 60)),
          ageAtQuit: 26,
          cigsPerDay: 3.8,
          yearsSmoked: 3.16,
        ),
      );

      final baselineHealth = controller.snapshot.health;
      final baselineDurable = controller.snapshot.durable;
      final baselineDays = controller.snapshot.daysClean;

      controller.toggleCityAir();
      final ok = await controller.refreshCityAir(force: true);
      expect(ok, isTrue);
      expect(controller.settings.cityPm25, equals(260));
      expect(controller.settings.airSource, equals('fetched'));
      expect(controller.snapshot.haze, equals(AirHaze.severe));

      // Purifier cuts exposure by 50% -> 130 (heavy)
      controller.toggleAirPurifier();
      expect(controller.snapshot.haze, equals(AirHaze.heavy));

      // Purifier + N95 cuts exposure by 70% -> 78 (moderate)
      controller.toggleN95Mask();
      expect(controller.snapshot.haze, equals(AirHaze.moderate));

      // Smoking recovery metrics never change
      expect(controller.snapshot.health, equals(baselineHealth));
      expect(controller.snapshot.durable, equals(baselineDurable));
      expect(controller.snapshot.daysClean, equals(baselineDays));
    });
  });

  testWidgets('SettingsScreen toggles AQI controls and manual severe preset',
      (tester) async {
    final controller = HomeController.demo();
    await tester.pumpWidget(
      MaterialApp(
        theme: HeartwoodTheme.light(),
        home: SettingsScreen(controller: controller),
      ),
    );

    await tester.ensureVisible(find.text('Show city air as haze'));
    await tester.tap(find.text('Show city air as haze'));
    await tester.pump();

    await tester.ensureVisible(find.text('Current reading'));
    expect(find.text('Current reading'), findsOneWidget);
    expect(find.text('Air purifier indoors'), findsOneWidget);
    expect(find.text('N95 mask outdoors'), findsOneWidget);

    await tester.tap(find.text('Current reading'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('Severe (300)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(controller.settings.cityPm25, equals(300));
    expect(controller.settings.airSource, equals('manual'));
    expect(controller.snapshot.haze, equals(AirHaze.severe));
  });
}
