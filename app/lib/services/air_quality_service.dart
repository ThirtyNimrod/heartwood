import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:heartwood/services/city_catalog.dart';

/// Parsed Open-Meteo Copernicus CAMS air quality reading (`docs/heartwood-engine-spec.md` §5.9).
@immutable
class AirFetchResult {
  const AirFetchResult({
    required this.currentPm25,
    required this.mean7dPm25,
    this.usAqi,
  });

  final double currentPm25;
  final double mean7dPm25;
  final int? usAqi;
}

/// Builds the Open-Meteo Air Quality API URI with coordinates rounded to 0.1°.
Uri buildOpenMeteoUri(CityEntry city) {
  return Uri.https(
    'air-quality-api.open-meteo.com',
    '/v1/air-quality',
    {
      'latitude': city.latitude.toStringAsFixed(1),
      'longitude': city.longitude.toStringAsFixed(1),
      'current': 'pm2_5,us_aqi',
      'past_days': '6',
      'hourly': 'pm2_5',
      'forecast_days': '1',
    },
  );
}

/// Parses an Open-Meteo Air Quality JSON response. Returns `null` on invalid
/// or empty payloads.
AirFetchResult? parseOpenMeteoResponse(String jsonBody) {
  try {
    final decoded = jsonDecode(jsonBody);
    if (decoded is! Map<String, dynamic>) return null;

    double? currentPm25;
    int? usAqi;

    final current = decoded['current'];
    if (current is Map<String, dynamic>) {
      final rawPm = current['pm2_5'];
      if (rawPm is num && rawPm.isFinite && rawPm >= 0) {
        currentPm25 = rawPm.toDouble();
      }
      final rawAqi = current['us_aqi'];
      if (rawAqi is num && rawAqi.isFinite && rawAqi >= 0) {
        usAqi = rawAqi.round();
      }
    }

    var hourlySum = 0.0;
    var hourlyCount = 0;
    final hourly = decoded['hourly'];
    if (hourly is Map<String, dynamic>) {
      final list = hourly['pm2_5'];
      if (list is List) {
        for (final item in list) {
          if (item is num && item.isFinite && item >= 0) {
            hourlySum += item.toDouble();
            hourlyCount += 1;
          }
        }
      }
    }

    if (currentPm25 == null && hourlyCount == 0) return null;
    final resolvedCurrent = currentPm25 ?? (hourlySum / hourlyCount);
    final resolvedMean =
        hourlyCount > 0 ? (hourlySum / hourlyCount) : resolvedCurrent;

    return AirFetchResult(
      currentPm25: resolvedCurrent,
      mean7dPm25: resolvedMean,
      usAqi: usAqi,
    );
  } catch (_) {
    return null;
  }
}

/// Fetches city-level CAMS air quality estimates from Open-Meteo at most once
/// per city per calendar day, degrading silently to `null` when offline.
class AirQualityService {
  AirQualityService({
    Future<String?> Function(Uri uri)? fetcher,
  }) : _fetcher = fetcher ?? _defaultHttpGet;

  final Future<String?> Function(Uri uri) _fetcher;
  final Map<String, AirFetchResult> _dailyCache = {};

  /// Returns a cached reading for [city] on [now]'s local date, or fetches one
  /// if not cached (or when [force] is `true`).
  Future<AirFetchResult?> fetchForCity(
    CityEntry city, {
    required DateTime now,
    bool force = false,
  }) async {
    final key = '${city.name}:${now.year}-${now.month}-${now.day}';
    if (!force && _dailyCache.containsKey(key)) {
      return _dailyCache[key];
    }

    try {
      final body = await _fetcher(buildOpenMeteoUri(city));
      if (body == null) return null;
      final parsed = parseOpenMeteoResponse(body);
      if (parsed != null) {
        _dailyCache[key] = parsed;
      }
      return parsed;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _defaultHttpGet(Uri uri) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 6);
    try {
      final request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 6));
      final response = await request
          .close()
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return null;
      return await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 6));
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
