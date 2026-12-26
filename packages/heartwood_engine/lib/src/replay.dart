import 'dart:math' as math;

import 'package:heartwood_engine/src/constants.dart';
import 'package:heartwood_engine/src/models.dart';
import 'package:heartwood_engine/src/snapshot.dart';
import 'package:heartwood_engine/src/version.dart';

/// Computes the structural ceiling in `[0.6, 1.0]` (§5.7).
double computeCeiling(double packYears, int ageAtQuit) {
  final double ageFactor;
  if (ageAtQuit < 35) {
    ageFactor = 1.00; // L12
  } else if (ageAtQuit <= 44) {
    ageFactor = 0.97; // L12
  } else if (ageAtQuit <= 54) {
    ageFactor = 0.92; // L12
  } else if (ageAtQuit <= 64) {
    ageFactor = 0.88; // L12
  } else {
    ageFactor = 0.85; // L12
  }

  // 0.2 is the residual share of lung decline in former smokers (L11).
  final pyTerm =
      packYears <= 0 ? 1.0 : (1.0 - 0.2 * packYears / (packYears + 10.0));
  return (pyTerm * ageFactor).clamp(0.6, 1.0);
}

/// Pure, deterministic replay of [profile] and [events] up to [now]
/// (`docs/heartwood-engine-spec.md` §1–§7).
Snapshot replay(
  UserProfile profile,
  List<EngineEvent> events,
  DateTime now, {
  EngineConstants constants = const EngineConstants.defaults(),
}) {
  final sortedEvents = List<EngineEvent>.from(events)
    ..sort((a, b) {
      final tCmp = a.at.compareTo(b.at);
      return tCmp != 0 ? tCmp : a.id.compareTo(b.id);
    });

  final slipsByDay = <LocalDate, List<SlipEvent>>{};
  final cleanCheckIns = <LocalDate>{};
  final cravingWinsByDay = <LocalDate, int>{};
  final airReadingsByDay = <LocalDate, AirReadingEvent>{};

  SlipEvent? lastSlipBeforeNow;
  for (final e in sortedEvents) {
    if (e.at.isAfter(now)) continue;
    switch (e) {
      case SlipEvent():
        slipsByDay.putIfAbsent(e.localDate, () => []).add(e);
        lastSlipBeforeNow = e;
      case CleanCheckInEvent():
        cleanCheckIns.add(e.localDate);
      case CravingWinEvent():
        cravingWinsByDay[e.localDate] =
            (cravingWinsByDay[e.localDate] ?? 0) + 1;
      case AirReadingEvent():
        airReadingsByDay[e.localDate] = e;
    }
  }

  final quitDate = profile.quitLocalDate;
  final nowDate = LocalDate.fromDateTime(now);
  final totalDays = math.max(0, quitDate.daysBetween(nowDate));

  final pyFactor = 1.0 + profile.packYears / 20.0; // [modelled] A8, L15
  final tauAcute = constants.tauAcute;
  final tauVFast = constants.tauVascularFast;
  final tauVSlow = constants.tauVascularSlow * pyFactor;
  final tauLung = constants.tauLung * pyFactor;
  final tauReceptor = constants.tauReceptor;

  final ceiling = computeCeiling(profile.packYears, profile.ageAtQuit);

  double occ(double n) => 1.0 - math.exp(-constants.kOcc * n);

  double initialWithdrawal(double cpd) {
    if (cpd >= 10.0) return 40.0; // N4, N14
    if (cpd >= 3.0) return 30.0;
    return 15.0;
  }

  double cueFloor(int t) => 5.0 + 20.0 / (1.0 + t / 60.0); // N11, N12, N15

  double incubation(int t) =>
      10.0 * (t / 35.0) * math.exp(1.0 - t / 35.0); // N5

  double softCap(double raw) {
    final knee = constants.softCapKnee;
    if (raw <= knee) return raw;
    final room = 100.0 - knee;
    return knee + room * (1.0 - math.exp(-(raw - knee) / room));
  }

  CravingBand bandFor(double v) {
    if (v < 15.0) return CravingBand.calm;
    if (v < 35.0) return CravingBand.breezy;
    if (v < 60.0) return CravingBand.windy;
    return CravingBand.stormy;
  }

  var acute = 0.0;
  var vFast = 0.0;
  var vSlow = 0.0;
  var lung = 0.0;
  var receptor = 0.0;

  var creditedDays = 0.0;
  var withdrawal = initialWithdrawal(profile.cigsPerDay);
  var slipExcess = 0.0;

  var growthUnits = 0;
  var cleanDaysTotal = 0;
  var currentRun = 0;
  var longestRun = 0;
  var scars = 0;
  var blossoms = 0;
  var consecutiveSlipDays = 0;

  var mode = RecoveryMode.recovering;
  var showerActive = false;
  var downpourActive = false;
  var earlyStormActive = false;
  var prevWeather = Weather.clear;
  var currentWeather = Weather.clear;
  var firstCleanAfterWeather = false;

  final recentSlipDays = <int>[];
  final dayStatuses = <LocalDate, DayResolution>{};
  final history = <DaySnapshot>[];

  for (var t = 0; t <= totalDays; t++) {
    final date = quitDate.addDays(t);
    final daySlips = slipsByDay[date];
    final cue = cueFloor(t) + incubation(t);

    final DayResolution status;
    var hadRepeatEscalation = false;

    if (daySlips != null && daySlips.isNotEmpty) {
      status = DayResolution.slip;
      var dayNicotine = 0.0;
      var daySmoke = 0.0;
      for (final s in daySlips) {
        dayNicotine += s.nicotine;
        daySmoke += s.smoke;
      }
      final x = daySmoke + 0.5 * dayNicotine; // A5

      acute *= math.exp(-x);
      vFast *= 1.0 - math.min(0.60, 0.12 * math.pow(x, 0.7));
      vSlow *= 1.0 - math.min(0.15, 0.01 * math.pow(x, 0.7));
      lung *= 1.0 - math.min(0.35, 0.03 * math.pow(daySmoke, 0.75));
      receptor *= 1.0 -
          math.min(0.85, 0.25 * occ(dayNicotine) * (2.0 - receptor));

      creditedDays = math.max(
        0.0,
        creditedDays - math.min(14.0, 2.0 * math.pow(x, 0.7)),
      );
      if (mode == RecoveryMode.relapsed) {
        creditedDays =
            math.max(0.0, creditedDays - constants.relapsedExtraCreditDrain);
      }

      final w0 = initialWithdrawal(profile.cigsPerDay);
      withdrawal = math.max(
        withdrawal,
        w0 * math.min(1.0, dayNicotine / math.max(profile.cigsPerDay, 1.0)),
      );

      final r = math.max(occ(dayNicotine), constants.ritualFloor);
      final kEarly = t < 14 ? 1.5 : 1.0; // N6, N7
      final priorIn14 = recentSlipDays.where((d) => t - d <= 14).length;
      final kRepeat = math.min(2.0, 1.0 + 0.25 * priorIn14); // N10
      hadRepeatEscalation = kRepeat > 1.0;

      final currentV = softCap(withdrawal + cue + slipExcess);
      final spike = math.max(currentV, 20.0) * r * kEarly * kRepeat; // N13
      slipExcess += spike;

      recentSlipDays.add(t);
      scars += daySlips.length;
      currentRun = 0;
      consecutiveSlipDays += 1;

      final slipsIn7 = recentSlipDays.where((d) => t - d < 7).length;
      if (consecutiveSlipDays >= constants.relapsedTriggerSlipRun) {
        mode = RecoveryMode.relapsed;
      } else if (mode == RecoveryMode.recovering &&
          (slipsIn7 >= 2 || consecutiveSlipDays >= 3)) {
        mode = RecoveryMode.relapseWatch;
      }

      if (t < 14) {
        earlyStormActive = true;
      } else if (x >= 3.0) {
        downpourActive = true;
      } else {
        showerActive = true;
      }
    } else {
      status = cleanCheckIns.contains(date)
          ? DayResolution.cleanConfirmed
          : DayResolution.cleanAssumed;

      acute += (1.0 - acute) * (1.0 - math.exp(-1.0 / tauAcute));
      vFast += (1.0 - vFast) * (1.0 - math.exp(-1.0 / tauVFast));
      vSlow += (1.0 - vSlow) * (1.0 - math.exp(-1.0 / tauVSlow));
      lung += (1.0 - lung) * (1.0 - math.exp(-1.0 / tauLung));
      receptor += (1.0 - receptor) * (1.0 - math.exp(-1.0 / tauReceptor));

      creditedDays += 1.0;
      growthUnits += 1;
      cleanDaysTotal += 1;
      currentRun += 1;
      if (currentRun > longestRun) longestRun = currentRun;
      consecutiveSlipDays = 0;

      withdrawal *= math.exp(-1.0 / constants.tauWithdrawal);
      slipExcess *= math.exp(-1.0 / constants.tauSlipExcess);

      if (mode == RecoveryMode.relapsed &&
          currentRun >= constants.relapsedExitCleanDays) {
        mode = RecoveryMode.recovering;
      } else if (mode == RecoveryMode.relapseWatch &&
          currentRun >= constants.watchExitCleanDays) {
        mode = RecoveryMode.recovering;
      }
    }

    // Craving wins become blossoms (at most 3/day, never add size; §4).
    final winsToday = cravingWinsByDay[date] ?? 0;
    blossoms += math.min(3, winsToday);

    final vRaw = withdrawal + cue + slipExcess;
    final v = softCap(vRaw);

    // Clear weather latches when recovery thresholds are met (§5.8).
    if (showerActive && acute > 0.9) showerActive = false;
    if (downpourActive && vFast > 0.9) downpourActive = false;
    if (earlyStormActive && v < 35.0) earlyStormActive = false;

    prevWeather = currentWeather;
    if (mode == RecoveryMode.relapsed) {
      currentWeather = Weather.longWinter;
    } else if (mode == RecoveryMode.relapseWatch || hadRepeatEscalation) {
      currentWeather = Weather.buildingWind;
    } else if (earlyStormActive) {
      currentWeather = Weather.earlyStorm;
    } else if (downpourActive) {
      currentWeather = Weather.downpour;
    } else if (showerActive) {
      currentWeather = Weather.passingShower;
    } else {
      currentWeather = Weather.clear;
    }

    firstCleanAfterWeather =
        status != DayResolution.slip && prevWeather != Weather.clear;

    final rawHealth = constants.wAcute * acute +
        constants.wVascularFast * vFast +
        constants.wVascularSlow * vSlow +
        constants.wLung * lung +
        constants.wReceptor * receptor;
    final health = rawHealth * ceiling;
    final durable = creditedDays / (creditedDays + constants.durableHalfDays);

    dayStatuses[date] = status;
    history.add(DaySnapshot(
      dayIndex: t,
      date: date,
      status: status,
      clocks: RecoveryClocks(
        acute: acute,
        vascularFast: vFast,
        vascularSlow: vSlow,
        lung: lung,
        receptor: receptor,
      ),
      rawHealth: rawHealth,
      health: health,
      durable: durable,
      creditedDays: creditedDays,
      withdrawal: withdrawal,
      cue: cue,
      slipExcess: slipExcess,
      vulnerabilityRaw: vRaw,
      vulnerability: v,
      mode: mode,
      weather: currentWeather,
      cravingBand: bandFor(v),
    ));
  }

  // 7-day effective PM2.5 and haze (§5.9) — never touches smoking scores.
  var pmSum = 0.0;
  var pmCount = 0;
  for (var i = 0; i < 7; i++) {
    final d = nowDate.addDays(-i);
    final reading = airReadingsByDay[d];
    if (reading != null) {
      pmSum += reading.effectivePm25;
      pmCount += 1;
    }
  }
  final effectivePm257d = pmCount > 0 ? pmSum / pmCount : 0.0;
  final HazeLevel haze;
  if (effectivePm257d <= 15.0) {
    haze = HazeLevel.clear;
  } else if (effectivePm257d <= 60.0) {
    haze = HazeLevel.light;
  } else if (effectivePm257d <= 120.0) {
    haze = HazeLevel.moderate;
  } else if (effectivePm257d <= 250.0) {
    haze = HazeLevel.heavy;
  } else {
    haze = HazeLevel.severe;
  }

  // Missing-days prompt (§7): trailing unlogged days strictly before today.
  final trailingAssumed = <LocalDate>[];
  for (var t = totalDays - 1; t >= 0; t--) {
    if (history[t].status == DayResolution.cleanAssumed) {
      trailingAssumed.add(history[t].date);
    } else {
      break;
    }
  }
  final missingDays = trailingAssumed.reversed.toList();

  final bool slipInLast14 =
      recentSlipDays.any((d) => totalDays - d <= 14);
  final int gapThreshold;
  if (slipInLast14 ||
      mode == RecoveryMode.relapseWatch ||
      mode == RecoveryMode.relapsed) {
    gapThreshold = 2;
  } else if (totalDays < 90 && profile.cigsPerDay >= 10.0) {
    gapThreshold = 2;
  } else if (totalDays < 90) {
    gapThreshold = 3;
  } else if (totalDays <= 180) {
    gapThreshold = 5;
  } else {
    gapThreshold = 7;
  }

  final gapPrompt = missingDays.length >= gapThreshold
      ? GapPrompt(missingDays: missingDays, thresholdDays: gapThreshold)
      : null;

  final lastSmokeAt = lastSlipBeforeNow != null &&
          lastSlipBeforeNow.at.isAfter(profile.quitAt)
      ? lastSlipBeforeNow.at
      : profile.quitAt;
  final elapsedSinceLastSmoke = now.isAfter(lastSmokeAt)
      ? now.difference(lastSmokeAt)
      : Duration.zero;

  final finalDay = history.last;
  final notSmoked = cleanDaysTotal * profile.cigsPerDay;
  final moneySaved =
      profile.pricePerUnit != null ? notSmoked * profile.pricePerUnit! : 0.0;

  return Snapshot(
    engineVersion: engineVersion,
    asOf: now,
    daysSinceQuit: totalDays,
    growthUnits: growthUnits,
    cleanDaysTotal: cleanDaysTotal,
    currentRun: currentRun,
    longestRun: longestRun,
    rings: cleanDaysTotal ~/ 30,
    scars: scars,
    blossoms: blossoms,
    clocks: finalDay.clocks,
    ceiling: ceiling,
    rawHealth: finalDay.rawHealth,
    health: finalDay.health,
    durable: finalDay.durable,
    creditedDays: finalDay.creditedDays,
    vulnerability: finalDay.vulnerability,
    cravingBand: finalDay.cravingBand,
    mode: finalDay.mode,
    weather: finalDay.weather,
    haze: haze,
    effectivePm257d: effectivePm257d,
    notSmoked: notSmoked,
    moneySaved: moneySaved,
    firstCleanAfterWeather: firstCleanAfterWeather,
    elapsedSinceLastSmoke: elapsedSinceLastSmoke,
    dayStatuses: Map<LocalDate, DayResolution>.unmodifiable(dayStatuses),
    history: List<DaySnapshot>.unmodifiable(history),
    gapPrompt: gapPrompt,
  );
}
