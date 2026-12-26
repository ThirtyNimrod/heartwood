import 'package:heartwood_engine/src/models.dart';

/// Five physiological recovery clocks in `[0.0, 1.0]` (§5.1).
class RecoveryClocks {
  const RecoveryClocks({
    required this.acute,
    required this.vascularFast,
    required this.vascularSlow,
    required this.lung,
    required this.receptor,
  });

  final double acute;
  final double vascularFast;
  final double vascularSlow;
  final double lung;
  final double receptor;
}

/// Per-day replay snapshot (§6.2, §11).
class DaySnapshot {
  const DaySnapshot({
    required this.dayIndex,
    required this.date,
    required this.status,
    required this.clocks,
    required this.rawHealth,
    required this.health,
    required this.durable,
    required this.creditedDays,
    required this.withdrawal,
    required this.cue,
    required this.slipExcess,
    required this.vulnerabilityRaw,
    required this.vulnerability,
    required this.mode,
    required this.weather,
    required this.cravingBand,
  });

  final int dayIndex;
  final LocalDate date;
  final DayResolution status;
  final RecoveryClocks clocks;
  final double rawHealth;
  final double health;
  final double durable;
  final double creditedDays;
  final double withdrawal;
  final double cue;
  final double slipExcess;
  final double vulnerabilityRaw;
  final double vulnerability;
  final RecoveryMode mode;
  final Weather weather;
  final CravingBand cravingBand;
}

/// Missing-days check-in prompt (§7).
class GapPrompt {
  const GapPrompt({
    required this.missingDays,
    required this.thresholdDays,
  });

  final List<LocalDate> missingDays;
  final int thresholdDays;
}

/// Complete engine output returned by `replay(profile, events, now)` (§6.1).
class Snapshot {
  const Snapshot({
    required this.engineVersion,
    required this.asOf,
    required this.daysSinceQuit,
    required this.growthUnits,
    required this.cleanDaysTotal,
    required this.currentRun,
    required this.longestRun,
    required this.rings,
    required this.scars,
    required this.blossoms,
    required this.clocks,
    required this.ceiling,
    required this.rawHealth,
    required this.health,
    required this.durable,
    required this.creditedDays,
    required this.vulnerability,
    required this.cravingBand,
    required this.mode,
    required this.weather,
    required this.haze,
    required this.effectivePm257d,
    required this.notSmoked,
    required this.moneySaved,
    required this.firstCleanAfterWeather,
    required this.elapsedSinceLastSmoke,
    required this.dayStatuses,
    required this.history,
    required this.gapPrompt,
  });

  final String engineVersion;
  final DateTime asOf;
  final int daysSinceQuit;

  // Growth layer (never decreases)
  final int growthUnits;
  final int cleanDaysTotal;
  final int currentRun;
  final int longestRun;
  final int rings;
  final int scars;
  final int blossoms;

  // Health & craving layer
  final RecoveryClocks clocks;
  final double ceiling;
  final double rawHealth;
  final double health;
  final double durable;
  final double creditedDays;
  final double vulnerability;
  final CravingBand cravingBand;
  final RecoveryMode mode;
  final Weather weather;

  // Air quality (visual only)
  final HazeLevel haze;
  final double effectivePm257d;

  // Counters
  final double notSmoked;
  final double moneySaved;

  // UI helpers
  final bool firstCleanAfterWeather;
  final Duration elapsedSinceLastSmoke;
  final Map<LocalDate, DayResolution> dayStatuses;
  final List<DaySnapshot> history;
  final GapPrompt? gapPrompt;
}
