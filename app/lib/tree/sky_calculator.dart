import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/theme/heartwood_theme.dart';
import 'package:heartwood/tree/tree_types.dart';

/// Computed sky, contrast, and atmospheric rendering properties for a frame.
@immutable
class SkyStyle {
  const SkyStyle({
    required this.sky,
    required this.isNight,
    required this.nightFactor,
    required this.hintMain,
    required this.hintSub,
    required this.hazeOpacity,
    required this.showMoonAndStars,
  });

  final Color sky;
  final bool isNight;
  final double nightFactor;
  final Color hintMain;
  final Color hintSub;
  final double hazeOpacity;
  final bool showMoonAndStars;
}

/// Computes the real-time sky, weather tint, haze opacity, and accessible hint
/// colours per `docs/heartwood-ui-spec.md` §2.1.
SkyStyle calculateSky({
  required DateTime now,
  required TreeWeather weather,
  required AirHaze haze,
  double? latitude,
  double? longitude,
  TimeOfDayPhase? overridePhase,
}) {
  late final Color baseSky;
  late final double nightFactor;

  if (overridePhase != null) {
    baseSky = _phaseColor(overridePhase);
    nightFactor = overridePhase == TimeOfDayPhase.night ? 1.0 : 0.0;
  } else {
    final minutes = now.hour * 60.0 + now.minute + now.second / 60.0;
    final bounds = _dayBounds(now, latitude, longitude);
    final result = _blendBaseSky(minutes, bounds);
    baseSky = result.color;
    nightFactor = result.nightFactor;
  }

  final isNight = nightFactor >= 0.5;
  final tint = _weatherTint(weather);
  final sky = tint == null
      ? baseSky
      : mixColor(
          baseSky,
          tint.color,
          tint.strength * (1.0 - 0.7 * nightFactor),
        );

  final hintMain = nightFactor > 0.0 && nightFactor < 1.0
      ? mixColor(
          HeartwoodColors.hintMainDay,
          HeartwoodColors.hintMainNight,
          nightFactor,
        )
      : (isNight
          ? HeartwoodColors.hintMainNight
          : HeartwoodColors.hintMainDay);

  final hintSub = nightFactor > 0.0 && nightFactor < 1.0
      ? mixColor(
          HeartwoodColors.hintSubDay,
          HeartwoodColors.hintSubNight,
          nightFactor,
        )
      : (isNight
          ? HeartwoodColors.hintSubNight
          : HeartwoodColors.hintSubDay);

  final showMoonAndStars = isNight &&
      (weather == TreeWeather.clear || weather == TreeWeather.longWinter);

  return SkyStyle(
    sky: sky,
    isNight: isNight,
    nightFactor: nightFactor,
    hintMain: hintMain,
    hintSub: hintSub,
    hazeOpacity: _hazeOpacity(haze),
    showMoonAndStars: showMoonAndStars,
  );
}

/// Resolves the discrete [TreeTimeOfDay] for [now] using either the offline
/// solar sunrise/sunset bounds or the fixed schedule (`docs/heartwood-ui-spec.md` §2.1).
TreeTimeOfDay resolveTreeTimeOfDay(
  DateTime now, {
  double? latitude,
  double? longitude,
}) {
  final minutes = now.hour * 60.0 + now.minute + now.second / 60.0;
  final b = _dayBounds(now, latitude, longitude);
  if (minutes < b.dawnStart || minutes >= b.nightStart) {
    return TreeTimeOfDay.night;
  }
  if (minutes < b.dayStart) {
    return TreeTimeOfDay.dawn;
  }
  if (minutes < b.duskStart) {
    return TreeTimeOfDay.day;
  }
  return TreeTimeOfDay.dusk;
}

Color _phaseColor(TimeOfDayPhase phase) {
  switch (phase) {
    case TimeOfDayPhase.dawn:
      return HeartwoodColors.skyDawn;
    case TimeOfDayPhase.day:
      return HeartwoodColors.skyDay;
    case TimeOfDayPhase.dusk:
      return HeartwoodColors.skyDusk;
    case TimeOfDayPhase.night:
      return HeartwoodColors.skyNight;
  }
}

class _DayBounds {
  const _DayBounds({
    required this.dawnStart,
    required this.dayStart,
    required this.duskStart,
    required this.nightStart,
  });

  final double dawnStart;
  final double dayStart;
  final double duskStart;
  final double nightStart;
}

_DayBounds _dayBounds(DateTime now, double? latitude, double? longitude) {
  if (latitude == null || longitude == null) {
    // Fixed schedule from UI spec §2.1:
    // dawn 05:30–07:00, day 07:00–17:30, dusk 17:30–19:00, night after.
    return const _DayBounds(
      dawnStart: 330,
      dayStart: 420,
      duskStart: 1050,
      nightStart: 1140,
    );
  }

  final solar = computeSunriseSunsetMinutes(
    date: now,
    latitude: latitude,
    longitude: longitude,
  );
  if (solar == null) {
    return const _DayBounds(
      dawnStart: 330,
      dayStart: 420,
      duskStart: 1050,
      nightStart: 1140,
    );
  }

  // Dawn is 60 min around sunrise; dusk is 60 min around sunset.
  return _DayBounds(
    dawnStart: (solar.sunriseMinutes - 30).clamp(60.0, 720.0),
    dayStart: (solar.sunriseMinutes + 30).clamp(90.0, 780.0),
    duskStart: (solar.sunsetMinutes - 30).clamp(720.0, 1350.0),
    nightStart: (solar.sunsetMinutes + 30).clamp(750.0, 1410.0),
  );
}

({Color color, double nightFactor}) _blendBaseSky(
  double minutes,
  _DayBounds b,
) {
  const double halfBlend = 22.5; // 45-minute smooth transition across boundaries

  if (minutes < b.dawnStart - halfBlend) {
    return (color: HeartwoodColors.skyNight, nightFactor: 1.0);
  }
  if (minutes < b.dawnStart + halfBlend) {
    final t = (minutes - (b.dawnStart - halfBlend)) / (2 * halfBlend);
    return (
      color: mixColor(HeartwoodColors.skyNight, HeartwoodColors.skyDawn, t),
      nightFactor: 1.0 - t,
    );
  }
  if (minutes < b.dayStart - halfBlend) {
    return (color: HeartwoodColors.skyDawn, nightFactor: 0.0);
  }
  if (minutes < b.dayStart + halfBlend) {
    final t = (minutes - (b.dayStart - halfBlend)) / (2 * halfBlend);
    return (
      color: mixColor(HeartwoodColors.skyDawn, HeartwoodColors.skyDay, t),
      nightFactor: 0.0,
    );
  }
  if (minutes < b.duskStart - halfBlend) {
    return (color: HeartwoodColors.skyDay, nightFactor: 0.0);
  }
  if (minutes < b.duskStart + halfBlend) {
    final t = (minutes - (b.duskStart - halfBlend)) / (2 * halfBlend);
    return (
      color: mixColor(HeartwoodColors.skyDay, HeartwoodColors.skyDusk, t),
      nightFactor: 0.0,
    );
  }
  if (minutes < b.nightStart - halfBlend) {
    return (color: HeartwoodColors.skyDusk, nightFactor: 0.0);
  }
  if (minutes < b.nightStart + halfBlend) {
    final t = (minutes - (b.nightStart - halfBlend)) / (2 * halfBlend);
    return (
      color: mixColor(HeartwoodColors.skyDusk, HeartwoodColors.skyNight, t),
      nightFactor: t,
    );
  }
  return (color: HeartwoodColors.skyNight, nightFactor: 1.0);
}

({Color color, double strength})? _weatherTint(TreeWeather weather) {
  switch (weather) {
    case TreeWeather.clear:
      return null;
    case TreeWeather.passingShower:
      return (color: const Color(0xFF9FB0B4), strength: 0.25);
    case TreeWeather.downpour:
      return (color: const Color(0xFF7E8E95), strength: 0.45);
    case TreeWeather.buildingWind:
      return (color: const Color(0xFFD9B978), strength: 0.30);
    case TreeWeather.earlyStorm:
      return (color: const Color(0xFF6F7C84), strength: 0.55);
    case TreeWeather.longWinter:
      return (color: const Color(0xFFD8E2EC), strength: 0.50);
  }
}

double _hazeOpacity(AirHaze haze) {
  switch (haze) {
    case AirHaze.clear:
      return 0.0;
    case AirHaze.light:
      return 0.12;
    case AirHaze.moderate:
      return 0.22;
    case AirHaze.heavy:
      return 0.34;
    case AirHaze.severe:
      return 0.48;
  }
}

/// Computes local sunrise and sunset times in minutes from local midnight
/// using the standard NOAA solar equation (pure offline calculation).
/// Returns `null` for polar day/night where the sun does not cross -0.833°.
({double sunriseMinutes, double sunsetMinutes})? computeSunriseSunsetMinutes({
  required DateTime date,
  required double latitude,
  required double longitude,
}) {
  final startOfYear = DateTime(date.year, 1, 1);
  final dayOfYear = date.difference(startOfYear).inDays + 1;
  final gamma = (2.0 * math.pi / 365.0) * (dayOfYear - 1);

  final eqTime = 229.18 *
      (0.000075 +
          0.001868 * math.cos(gamma) -
          0.032077 * math.sin(gamma) -
          0.014615 * math.cos(2 * gamma) -
          0.040849 * math.sin(2 * gamma));

  final decl = 0.006918 -
      0.399912 * math.cos(gamma) +
      0.070257 * math.sin(gamma) -
      0.006758 * math.cos(2 * gamma) +
      0.000907 * math.sin(2 * gamma) -
      0.002697 * math.cos(3 * gamma) +
      0.00148 * math.sin(3 * gamma);

  final latRad = latitude * math.pi / 180.0;
  const zenithRad = 90.833 * math.pi / 180.0;

  final cosHa = (math.cos(zenithRad) / (math.cos(latRad) * math.cos(decl))) -
      math.tan(latRad) * math.tan(decl);

  if (cosHa < -1.0 || cosHa > 1.0) {
    return null;
  }

  final haDeg = math.acos(cosHa) * 180.0 / math.pi;
  final tzOffsetMinutes = date.timeZoneOffset.inMinutes.toDouble();

  final sunriseUtc = 720.0 - 4.0 * (longitude + haDeg) - eqTime;
  final sunsetUtc = 720.0 - 4.0 * (longitude - haDeg) - eqTime;

  return (
    sunriseMinutes: sunriseUtc + tzOffsetMinutes,
    sunsetMinutes: sunsetUtc + tzOffsetMinutes,
  );
}
