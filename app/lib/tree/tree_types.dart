import 'dart:math' as math;
import 'dart:ui';

/// The four Heartwood tree species (UI Spec §2.2).
enum TreeSpecies {
  neem,
  bamboo,
  banyan,
  bonsai,
}

/// Weather states driven by `heartwood_engine` (Engine Spec §5.8).
enum TreeWeather {
  clear,
  passingShower,
  downpour,
  buildingWind,
  earlyStorm,
  longWinter,
}

/// Real-time sky period (UI Spec §2.1).
enum TreeTimeOfDay {
  dawn,
  day,
  dusk,
  night,
}

/// Optional city air-quality haze overlay (Engine Spec §5.9).
enum TreeHaze {
  clear,
  light,
  moderate,
  heavy,
  severe,
}

/// Immutable render input for the 2.5D hybrid Heartwood tree.
///
/// The app shell can map `heartwood_engine`'s `Snapshot` directly into this
/// value object. When [healthOverride] or [durableOverride] are omitted, the
/// spec reference formulas are computed from [days].
class TreeRenderState {
  const TreeRenderState({
    required this.days,
    this.species = TreeSpecies.neem,
    this.seed = 7,
    this.slips = 0,
    this.blossoms = 0,
    this.weather = TreeWeather.clear,
    this.timeOfDay = TreeTimeOfDay.day,
    this.haze = TreeHaze.clear,
    this.healthOverride,
    this.durableOverride,
  });

  final int days;
  final TreeSpecies species;
  final int seed;
  final int slips;
  final int blossoms;
  final TreeWeather weather;
  final TreeTimeOfDay timeOfDay;
  final TreeHaze haze;

  /// Optional 0..1 honest health value from `heartwood_engine`.
  final double? healthOverride;

  /// Optional 0..1 durable heartwood credit from `heartwood_engine`.
  final double? durableOverride;

  int get clampedDays => days < 0 ? 0 : days;
  int get clampedSlips => slips.clamp(0, 6);
  int get clampedBlossoms => blossoms.clamp(0, 40);

  /// 0..1 physiological recovery health driving foliage tint & fullness.
  double get health {
    if (healthOverride != null) return healthOverride!.clamp(0.0, 1.0);
    final d = clampedDays.toDouble();
    double c(double tau) => 1.0 - math.exp(-(d + 1.0) / tau);
    return (0.10 * c(2) +
            0.15 * c(7) +
            0.25 * c(376) +
            0.30 * c(93) +
            0.20 * c(21))
        .clamp(0.0, 1.0);
  }

  /// 0..1 durable heartwood credit driving underground root spread.
  double get durable {
    if (durableOverride != null) return durableOverride!.clamp(0.0, 1.0);
    final d = clampedDays.toDouble();
    return d / (d + 90.0);
  }

  double get hazeOpacity => switch (haze) {
        TreeHaze.clear => 0.0,
        TreeHaze.light => 0.12,
        TreeHaze.moderate => 0.22,
        TreeHaze.heavy => 0.34,
        TreeHaze.severe => 0.48,
      };

  TreeRenderState copyWith({
    int? days,
    TreeSpecies? species,
    int? seed,
    int? slips,
    int? blossoms,
    TreeWeather? weather,
    TreeTimeOfDay? timeOfDay,
    TreeHaze? haze,
    double? healthOverride,
    double? durableOverride,
  }) {
    return TreeRenderState(
      days: days ?? this.days,
      species: species ?? this.species,
      seed: seed ?? this.seed,
      slips: slips ?? this.slips,
      blossoms: blossoms ?? this.blossoms,
      weather: weather ?? this.weather,
      timeOfDay: timeOfDay ?? this.timeOfDay,
      haze: haze ?? this.haze,
      healthOverride: healthOverride ?? this.healthOverride,
      durableOverride: durableOverride ?? this.durableOverride,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TreeRenderState &&
      other.days == days &&
      other.species == species &&
      other.seed == seed &&
      other.slips == slips &&
      other.blossoms == blossoms &&
      other.weather == weather &&
      other.timeOfDay == timeOfDay &&
      other.haze == haze &&
      other.healthOverride == healthOverride &&
      other.durableOverride == durableOverride;

  @override
  int get hashCode => Object.hash(
        days,
        species,
        seed,
        slips,
        blossoms,
        weather,
        timeOfDay,
        haze,
        healthOverride,
        durableOverride,
      );
}

/// Linear sRGB color interpolation matching `mix()` in the design canvas.
Color mixColor(Color a, Color b, double k) {
  final t = k.clamp(0.0, 1.0);
  return Color.fromARGB(
    ((a.a + (b.a - a.a) * t) * 255).round().clamp(0, 255),
    ((a.r + (b.r - a.r) * t) * 255).round().clamp(0, 255),
    ((a.g + (b.g - a.g) * t) * 255).round().clamp(0, 255),
    ((a.b + (b.b - a.b) * t) * 255).round().clamp(0, 255),
  );
}
