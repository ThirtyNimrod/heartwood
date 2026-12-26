import 'dart:math' as math;
import 'dart:ui';

import 'seeded_rng.dart';
import 'tree_geometry.dart';
import 'tree_types.dart';

class AmbientStar {
  AmbientStar({required this.pos, required this.radius, required this.phase, required this.speed});
  final Offset pos;
  final double radius;
  final double phase;
  final double speed;
}

class AmbientMote {
  AmbientMote({required this.x, required this.y, required this.phase, required this.layer});
  double x;
  double y;
  final double phase;
  final int layer;
}

class RainDropParticle {
  RainDropParticle({required this.x, required this.y, required this.speed, required this.length});
  double x;
  double y;
  final double speed;
  final double length;
}

class SplashRipple {
  SplashRipple({required this.x, required this.y});
  final double x;
  final double y;
  double age = 0.0;
}

class DriftingPetal {
  DriftingPetal({required this.x, required this.y, required this.vy, required this.phase, required this.color});
  double x;
  double y;
  final double vy;
  final double phase;
  final Color color;
  double age = 0.0;
}

/// Coupled 60fps spring, wind-wave, choreography, and micro-atmosphere solver.
class TreePhysicsState {
  TreePhysicsState({int seed = 7}) {
    _initParticles(seed);
  }

  double time = 0.0;
  double trunkAngleDeg = 0.0;
  double trunkVel = 0.0;
  double gustBoost = 0.0;
  double gustWaveX = -200.0;

  double droopCurrent = 0.0;
  double slipDrag = 0.0;
  double slipDragTarget = 0.0;

  double rootsCam = 0.0;
  double rootsTarget = 0.0;

  bool breathing = false;
  double breathTime = 0.0;
  double breathValue = 0.0; // 0..1 coherent 4s inhale / 6s exhale

  // 3-Beat choreography timers (-1 = inactive, 0..1 = active)
  double trunkPulseT = -1.0;
  double glowT = -1.0;
  bool glowIsWatering = false;
  double rootPulseT = -1.0;

  final List<AmbientStar> stars = [];
  final List<AmbientMote> motes = [];
  final List<RainDropParticle> rainDrops = [];
  final List<SplashRipple> splashes = [];
  final List<DriftingPetal> petals = [];

  void _initParticles(int seed) {
    final r = SeededRng(seed * 7331 + 19);
    stars.clear();
    motes.clear();
    rainDrops.clear();
    for (int i = 0; i < 40; i++) {
      stars.add(AmbientStar(
        pos: Offset(r.next() * kTreeLogicalWidth, r.next() * 330),
        radius: 0.6 + r.next() * 1.15,
        phase: r.next() * 6.28,
        speed: 0.7 + r.next() * 1.2,
      ));
    }
    for (int i = 0; i < 28; i++) {
      motes.add(AmbientMote(
        x: r.next() * kTreeLogicalWidth,
        y: 80 + r.next() * 540,
        phase: r.next() * 6.28,
        layer: i < 14 ? 0 : 1,
      ));
    }
    for (int i = 0; i < 60; i++) {
      rainDrops.add(RainDropParticle(
        x: r.next() * 430,
        y: r.next() * kTreeGroundY,
        speed: 520 + r.next() * 240,
        length: 10 + r.next() * 8,
      ));
    }
  }

  /// Traveling wind-wave field W(x, t) across the canopy.
  double windAt(double x, TreeWeather weather) {
    final (amp, freq) = _weatherWind(weather);
    final base = 0.55 * math.sin(time * freq - x * 0.011) +
        0.30 * math.sin(time * freq * 1.67 - x * 0.019 + 1.3) +
        0.15 * math.cos(time * freq * 0.53 + x * 0.006);
    final dist = x - gustWaveX;
    final gust = gustBoost * math.exp(-(dist * dist) / 9500.0);
    return amp * base + gust * 4.2;
  }

  static (double amp, double freq) _weatherWind(TreeWeather w) => switch (w) {
        TreeWeather.clear => (0.65, 1.05),
        TreeWeather.passingShower => (1.25, 1.75),
        TreeWeather.downpour => (1.55, 2.10),
        TreeWeather.buildingWind => (2.85, 2.80),
        TreeWeather.earlyStorm => (3.35, 3.25),
        TreeWeather.longWinter => (0.25, 0.65),
      };

  static (double droop, int rain) _weatherAtmosphere(TreeWeather w) => switch (w) {
        TreeWeather.clear => (0.0, 0),
        TreeWeather.passingShower => (3.0, 20),
        TreeWeather.downpour => (9.5, 64),
        TreeWeather.buildingWind => (1.2, 0),
        TreeWeather.earlyStorm => (6.2, 46),
        TreeWeather.longWinter => (1.0, 0),
      };

  int activeRainCount(TreeWeather weather) =>
      (_weatherAtmosphere(weather).$2 + slipDrag * 38).round();

  void triggerSmokeFree({bool watering = false}) {
    trunkVel += 6.2;
    trunkPulseT = 0.0;
    glowT = 0.0;
    glowIsWatering = watering;
  }

  void triggerBlossom(Offset origin, Color petalColor) {
    trunkVel += 3.5;
    glowT = 0.0;
    glowIsWatering = false;
    for (int k = 0; k < 3; k++) {
      petals.add(DriftingPetal(
        x: origin.dx + (k - 1) * 5.0,
        y: origin.dy,
        vy: 22.0 + k * 7.0,
        phase: k * 2.1,
        color: petalColor,
      ));
    }
  }

  void triggerWindGust() {
    gustWaveX = -40.0;
    gustBoost = 1.65;
    trunkVel += 9.5;
  }

  void triggerRootPulse() {
    rootPulseT = 0.0;
  }

  /// Advances physics by [dt] seconds. Respects [reduceMotion] (UI Spec §4).
  void step(double dt, TreeRenderState state, double topY, {bool reduceMotion = false}) {
    final clampedDt = dt.clamp(0.0, 0.05);
    if (!reduceMotion) time += clampedDt;

    final (amp, _) = _weatherWind(state.weather);
    final (baseDroop, _) = _weatherAtmosphere(state.weather);

    slipDrag += (slipDragTarget - slipDrag) * math.min(1.0, clampedDt * 10.0);
    final droopTarget = baseDroop + slipDrag * 7.5;
    droopCurrent += (droopTarget - droopCurrent) * (reduceMotion ? 1.0 : math.min(1.0, clampedDt * 2.2));

    if (gustBoost > 0.01) {
      gustWaveX += clampedDt * 310.0;
      gustBoost *= math.pow(0.28, clampedDt).toDouble();
      if (gustWaveX > 560.0) gustBoost = 0.0;
    }

    if (!reduceMotion) {
      final targetAng = windAt(kTreeOriginX, state.weather) * 0.72;
      final acc = 18.0 * (targetAng - trunkAngleDeg) - 4.6 * trunkVel;
      trunkVel += acc * clampedDt;
      trunkAngleDeg += trunkVel * clampedDt;
    } else {
      trunkAngleDeg = 0.0;
      trunkVel = 0.0;
    }

    if (breathing && !reduceMotion) {
      breathTime = (breathTime + clampedDt) % 10.0;
      if (breathTime < 4.0) {
        breathValue = 0.5 - 0.5 * math.cos((breathTime / 4.0) * math.pi);
      } else {
        breathValue = 0.5 + 0.5 * math.cos(((breathTime - 4.0) / 6.0) * math.pi);
      }
    } else {
      breathValue += (0.0 - breathValue) * math.min(1.0, clampedDt * 6.0);
    }

    rootsCam += (rootsTarget - rootsCam) * (reduceMotion ? 1.0 : math.min(1.0, clampedDt * 6.5));

    if (trunkPulseT >= 0.0) {
      trunkPulseT += clampedDt * 2.2;
      if (trunkPulseT > 1.0) trunkPulseT = -1.0;
    }
    if (glowT >= 0.0) {
      glowT += clampedDt / (glowIsWatering ? 1.8 : 1.5);
      if (glowT > 1.0) glowT = -1.0;
    }
    if (rootPulseT >= 0.0) {
      rootPulseT += clampedDt * 0.85;
      if (rootPulseT > 1.0) rootPulseT = -1.0;
    }

    if (reduceMotion) return;

    // Ambient particles
    final rainCount = activeRainCount(state.weather);
    if (state.weather == TreeWeather.longWinter) {
      for (final m in motes) {
        final spd = m.layer == 0 ? 18.0 : 34.0;
        m.y = (m.y + clampedDt * spd) % kTreeGroundY;
        m.x = (m.x + clampedDt * (math.sin(time * 1.1 + m.phase) * 14 + amp * 8) + kTreeLogicalWidth) % kTreeLogicalWidth;
      }
    } else if (rainCount == 0 && state.timeOfDay != TreeTimeOfDay.night) {
      for (int i = 0; i < 10 && i < motes.length; i++) {
        final m = motes[i];
        m.x = (m.x + clampedDt * (7 + amp * 14) + kTreeLogicalWidth) % kTreeLogicalWidth;
        m.y = (m.y + math.sin(time * 0.9 + m.phase) * clampedDt * 8 + 600) % 600;
      }
      if (motes.length > 12) {
        final lf = motes[12];
        lf.y += clampedDt * (20 + amp * 6);
        lf.x += clampedDt * (math.sin(time * 2.1 + lf.phase) * 28 + amp * 16);
        if (lf.y > kTreeGroundY || lf.x > 405 || lf.x < -15) {
          lf.y = topY + 40;
          lf.x = 120 + ((time * 53) % 150);
        }
      }
    }

    for (int i = petals.length - 1; i >= 0; i--) {
      final p = petals[i];
      p.age += clampedDt;
      p.y += clampedDt * p.vy;
      p.x += clampedDt * (math.sin(p.age * 3.2 + p.phase) * 24 + amp * 10);
      if (p.age > 3.2 || p.y > kTreeGroundY + 4) petals.removeAt(i);
    }

    if (rainCount > 0) {
      for (int i = 0; i < math.min(rainCount, rainDrops.length); i++) {
        final d = rainDrops[i];
        d.y += clampedDt * d.speed;
        d.x -= clampedDt * (45 + amp * 28);
        if (d.y > kTreeGroundY) {
          if (splashes.length < 14 && i % 3 == 0) {
            splashes.add(SplashRipple(x: d.x, y: kTreeGroundY - 1 + (i % 5)));
          }
          d.y = -20.0 - (i % 40);
          d.x = (d.x + 420) % 420;
        }
      }
      for (int i = splashes.length - 1; i >= 0; i--) {
        splashes[i].age += clampedDt * 2.8;
        if (splashes[i].age >= 1.0) splashes.removeAt(i);
      }
    }
  }
}
