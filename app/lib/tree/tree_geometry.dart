import 'dart:math' as math;
import 'dart:ui';

import 'seeded_rng.dart';
import 'tree_types.dart';

/// Logical design canvas size (matches `design/canvas/Main.dc.html`).
const double kTreeLogicalWidth = 390.0;
const double kTreeLogicalHeight = 844.0;
const double kTreeOriginX = 195.0;
const double kTreeGroundY = 640.0;

/// 6-stop botanical LUT palette passed to `botanical_lut.frag`.
class BotanicalLutPalette {
  const BotanicalLutPalette({
    required this.c0Ink,
    required this.c1Deep,
    required this.c2Dark,
    required this.c3Base,
    required this.c4Sun,
    required this.c5Rim,
  });

  final Color c0Ink;
  final Color c1Deep;
  final Color c2Dark;
  final Color c3Base;
  final Color c4Sun;
  final Color c5Rim;

  List<Color> get stops => [c0Ink, c1Deep, c2Dark, c3Base, c4Sun, c5Rim];
}

/// Complete resolved palette for a tree snapshot.
class TreePalette {
  const TreePalette({
    required this.sky,
    required this.ink,
    required this.bark,
    required this.barkDark,
    required this.barkHi,
    required this.grass,
    required this.grassDark,
    required this.grassHi,
    required this.rootInk,
    required this.rootCol,
    required this.rootDark,
    required this.rootHi,
    required this.fineRootCol,
    required this.frontLut,
    required this.backLut,
    required this.petalColor,
    required this.isNight,
  });

  final Color sky;
  final Color ink;
  final Color bark;
  final Color barkDark;
  final Color barkHi;
  final Color grass;
  final Color grassDark;
  final Color grassHi;
  final Color rootInk;
  final Color rootCol;
  final Color rootDark;
  final Color rootHi;
  final Color fineRootCol;
  final BotanicalLutPalette frontLut;
  final BotanicalLutPalette backLut;
  final Color petalColor;
  final bool isNight;
}

/// A tapered 2.5D cylindrical ribbon (body + sun highlight + core shadow).
class WoodRibbon {
  const WoodRibbon({
    required this.body,
    required this.highlight,
    required this.shadow,
    required this.fillColor,
    required this.inkColor,
    required this.shadowColor,
    required this.hiColor,
    required this.inkWidth,
    this.shadowOpacity = 0.85,
    this.hiOpacity = 0.72,
    this.hasShading = true,
  });

  final List<Offset> body;
  final List<Offset> highlight;
  final List<Offset> shadow;
  final Color fillColor;
  final Color inkColor;
  final Color shadowColor;
  final Color hiColor;
  final double inkWidth;
  final double shadowOpacity;
  final double hiOpacity;
  final bool hasShading;
}

/// A simple stroked or filled decorative vector mark (bark fissure, cut stub, stone, fine rootlet).
class VectorMark {
  const VectorMark({
    required this.points,
    this.fillColor,
    this.strokeColor,
    this.strokeWidth = 0.0,
    this.opacity = 1.0,
    this.closed = false,
    this.isQuad = false,
    this.circleCenter,
    this.circleRadius,
  });

  final List<Offset> points;
  final Color? fillColor;
  final Color? strokeColor;
  final double strokeWidth;
  final double opacity;
  final bool closed;
  final bool isQuad;
  final Offset? circleCenter;
  final double? circleRadius;
}

/// A Banyan aerial prop root with pendulum metadata for physics.
class PropRootItem {
  const PropRootItem({
    required this.anchor,
    required this.length,
    required this.grounded,
    required this.ribbons,
  });

  final Offset anchor;
  final double length;
  final bool grounded;
  final List<WoodRibbon> ribbons;
}

/// A placed Blender 2.5D botanical sprite instance.
class SpritePlacement {
  const SpritePlacement({
    required this.spriteKey,
    required this.rect,
    required this.pivot,
    required this.baseAngleDeg,
    required this.isLut,
    required this.useBackLut,
    this.tier = 1,
    this.heightFactor = 0.6,
    this.bambooSide = 0,
    this.opacity = 1.0,
  });

  final String spriteKey;
  final Rect rect;
  final Offset pivot;
  final double baseAngleDeg;
  final bool isLut;
  final bool useBackLut;

  /// 0 = deep back canopy, 1 = mid crown, 2 = outer weeping tips / plumes.
  final int tier;
  final double heightFactor;
  final int bambooSide;
  final double opacity;
}

/// Complete deterministic scene produced by [buildTreeScene].
class TreeSceneData {
  const TreeSceneData({
    required this.state,
    required this.palette,
    required this.topY,
    required this.shadowRx,
    required this.trunkSpine,
    required this.backFoliage,
    required this.woodRibbons,
    required this.woodMarks,
    required this.propRoots,
    required this.scars,
    required this.frontFoliage,
    required this.outerFoliage,
    required this.groundAccents,
    required this.blossoms,
    required this.underBgMarks,
    required this.underFineRoots,
    required this.underRootRibbons,
    required this.underRootMarks,
    required this.frostPoints,
  });

  final TreeRenderState state;
  final TreePalette palette;
  final double topY;
  final double shadowRx;
  final List<Offset> trunkSpine;
  final List<SpritePlacement> backFoliage;
  final List<WoodRibbon> woodRibbons;
  final List<VectorMark> woodMarks;
  final List<PropRootItem> propRoots;
  final List<SpritePlacement> scars;
  final List<SpritePlacement> frontFoliage;
  final List<SpritePlacement> outerFoliage;
  final List<SpritePlacement> groundAccents;
  final List<SpritePlacement> blossoms;
  final List<VectorMark> underBgMarks;
  final List<VectorMark> underFineRoots;
  final List<WoodRibbon> underRootRibbons;
  final List<VectorMark> underRootMarks;
  final List<Offset> frostPoints;
}

// ---------------------------------------------------------------------------
// Geometry Helpers
// ---------------------------------------------------------------------------

Offset _lerpPt(Offset a, Offset b, double t) =>
    Offset(a.dx + (b.dx - a.dx) * t, a.dy + (b.dy - a.dy) * t);

List<Offset> _sampleQuad(Offset p0, Offset c, Offset p1, int steps) {
  final out = <Offset>[];
  for (int i = 0; i <= steps; i++) {
    final t = i / steps;
    final u = 1.0 - t;
    out.add(Offset(
      u * u * p0.dx + 2 * u * t * c.dx + t * t * p1.dx,
      u * u * p0.dy + 2 * u * t * c.dy + t * t * p1.dy,
    ));
  }
  return out;
}

List<Offset> _sampleSpline(List<Offset> spine, int sub) {
  final out = <Offset>[];
  final n = spine.length - 1;
  for (int i = 0; i < n; i++) {
    final p0 = spine[math.max(0, i - 1)];
    final p1 = spine[i];
    final p2 = spine[i + 1];
    final p3 = spine[math.min(n, i + 2)];
    final limit = i == n - 1 ? sub + 1 : sub;
    for (int s = 0; s < limit; s++) {
      final t = s / sub;
      final t2 = t * t;
      final t3 = t2 * t;
      out.add(Offset(
        0.5 *
            ((2 * p1.dx) +
                (-p0.dx + p2.dx) * t +
                (2 * p0.dx - 5 * p1.dx + 4 * p2.dx - p3.dx) * t2 +
                (-p0.dx + 3 * p1.dx - 3 * p2.dx + p3.dx) * t3),
        0.5 *
            ((2 * p1.dy) +
                (-p0.dy + p2.dy) * t +
                (2 * p0.dy - 5 * p1.dy + 4 * p2.dy - p3.dy) * t2 +
                (-p0.dy + 3 * p1.dy - 3 * p2.dy + p3.dy) * t3),
      ));
    }
  }
  return out;
}

WoodRibbon _makeRibbon({
  required List<Offset> pts,
  required List<double> widths,
  required Color fillColor,
  required Color inkColor,
  required Color shadowColor,
  required Color hiColor,
  double inkWidth = 2.6,
  double shadowOpacity = 0.85,
  double hiOpacity = 0.72,
}) {
  final m = pts.length;
  final nrms = <Offset>[];
  for (int i = 0; i < m; i++) {
    final a = pts[math.max(0, i - 1)];
    final b = pts[math.min(m - 1, i + 1)];
    double dx = b.dx - a.dx;
    double dy = b.dy - a.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len > 1e-4) {
      dx /= len;
      dy /= len;
    } else {
      dx = 0;
      dy = -1;
    }
    double nx = dy;
    double ny = -dx;
    if (nx > 0.15) {
      nx = -nx;
      ny = -ny;
    }
    nrms.add(Offset(nx, ny));
  }

  List<Offset> poly(double oA, double oB) {
    final left = <Offset>[];
    final right = <Offset>[];
    for (int i = 0; i < m; i++) {
      final p = pts[i];
      final n = nrms[i];
      final hw = widths[i] * 0.5;
      left.add(Offset(p.dx + n.dx * hw * oA, p.dy + n.dy * hw * oA));
      right.add(Offset(p.dx + n.dx * hw * oB, p.dy + n.dy * hw * oB));
    }
    return [...left, ...right.reversed];
  }

  return WoodRibbon(
    body: poly(1.0, -1.0),
    highlight: poly(0.84, 0.24),
    shadow: poly(-0.14, -0.96),
    fillColor: fillColor,
    inkColor: inkColor,
    shadowColor: shadowColor,
    hiColor: hiColor,
    inkWidth: inkWidth,
    shadowOpacity: shadowOpacity,
    hiOpacity: hiOpacity,
    hasShading: widths.isNotEmpty && widths.first > 3.0,
  );
}

// ---------------------------------------------------------------------------
// Palette Resolution
// ---------------------------------------------------------------------------

Color computeSkyColor(TreeTimeOfDay tod, TreeWeather weather,
    {double slipDrag = 0.0}) {
  final isNight = tod == TreeTimeOfDay.night;
  final base = switch (tod) {
    TreeTimeOfDay.dawn => const Color(0xFFF1DCCB),
    TreeTimeOfDay.day => const Color(0xFFE7EEE3),
    TreeTimeOfDay.dusk => const Color(0xFFDDB89E),
    TreeTimeOfDay.night => const Color(0xFF1E2733),
  };
  final tint = switch (weather) {
    TreeWeather.clear => null,
    TreeWeather.passingShower => (const Color(0xFF9FB0B4), 0.25),
    TreeWeather.downpour => (const Color(0xFF7E8E95), 0.45),
    TreeWeather.buildingWind => (const Color(0xFFD9B978), 0.30),
    TreeWeather.earlyStorm => (const Color(0xFF6F7C84), 0.55),
    TreeWeather.longWinter => (const Color(0xFFD8E2EC), 0.50),
  };
  var sky =
      tint != null ? mixColor(base, tint.$1, tint.$2 * (isNight ? 0.3 : 1.0)) : base;
  if (slipDrag > 0.005) {
    sky = mixColor(
      sky,
      isNight ? const Color(0xFF18222D) : const Color(0xFF8FA0A8),
      slipDrag * 0.48,
    );
  }
  return sky;
}

TreePalette _buildPalette(TreeRenderState state) {
  final isNight = state.timeOfDay == TreeTimeOfDay.night;
  final isWinter = state.weather == TreeWeather.longWinter;
  final isHeavyStorm = state.weather == TreeWeather.downpour ||
      state.weather == TreeWeather.earlyStorm;
  final h = state.health;

  Color shade(Color c) {
    if (isNight) return mixColor(c, const Color(0xFF1E2733), 0.36);
    if (state.timeOfDay == TreeTimeOfDay.dusk) {
      return mixColor(c, const Color(0xFF4E3429), 0.14);
    }
    if (state.timeOfDay == TreeTimeOfDay.dawn) {
      return mixColor(c, const Color(0xFF564148), 0.10);
    }
    return c;
  }

  final spLeaf = switch (state.species) {
    TreeSpecies.neem => const Color(0xFF3E7A3B),
    TreeSpecies.banyan => const Color(0xFF356B35),
    TreeSpecies.bonsai => const Color(0xFF6F8A55),
    TreeSpecies.bamboo => const Color(0xFF5E8F3F),
  };
  final spBark = switch (state.species) {
    TreeSpecies.neem => const Color(0xFF5A4334),
    TreeSpecies.banyan => const Color(0xFF7A6656),
    TreeSpecies.bonsai => const Color(0xFF7B6B5A),
    TreeSpecies.bamboo => const Color(0xFF629143),
  };
  final petalCol = switch (state.species) {
    TreeSpecies.neem => const Color(0xFFFBF6E4),
    TreeSpecies.banyan => const Color(0xFFDF6B52),
    TreeSpecies.bonsai => const Color(0xFFF4BCCB),
    TreeSpecies.bamboo => const Color(0xFFEFE3A0),
  };

  final ink = isNight ? const Color(0xFF151A20) : const Color(0xFF2B2A22);
  final baseLeaf = mixColor(const Color(0xFFB7A862), spLeaf, h);
  final rawLeaf = isWinter
      ? const Color(0xFF94A1A0)
      : (isHeavyStorm
          ? mixColor(baseLeaf, const Color(0xFF8C8D64), 0.32)
          : baseLeaf);
  final leafBase = shade(rawLeaf);
  final leafDeep = isWinter
      ? shade(const Color(0xFF465153))
      : mixColor(
          leafBase,
          isNight ? const Color(0xFF0D1715) : const Color(0xFF162917),
          0.56,
        );
  final leafDark = isWinter
      ? shade(const Color(0xFF6C797B))
      : mixColor(
          leafBase,
          isNight ? const Color(0xFF13221E) : const Color(0xFF1F3D20),
          0.32,
        );
  final leafSun = isWinter
      ? shade(const Color(0xFFC6D2D7))
      : mixColor(
          leafBase,
          state.timeOfDay == TreeTimeOfDay.dusk
              ? const Color(0xFFE4B878)
              : state.timeOfDay == TreeTimeOfDay.dawn
                  ? const Color(0xFFEAC7A8)
                  : const Color(0xFFA9D173),
          isNight ? 0.22 : 0.36,
        );
  final leafRim = isWinter
      ? (isNight ? const Color(0xFFB9C8D2) : const Color(0xFFF4F8FB))
      : isNight
          ? mixColor(leafBase, const Color(0xFF86A5B2), 0.44)
          : state.timeOfDay == TreeTimeOfDay.dusk
              ? mixColor(leafSun, const Color(0xFFF5C494), 0.55)
              : state.timeOfDay == TreeTimeOfDay.dawn
                  ? mixColor(leafSun, const Color(0xFFF7D5C4), 0.52)
                  : mixColor(leafSun, const Color(0xFFEAEEAF), 0.48);

  Color bt(Color c, double k) => mixColor(
        c,
        isNight ? const Color(0xFF101820) : const Color(0xFF1B311E),
        k,
      );

  final frontLut = BotanicalLutPalette(
    c0Ink: ink,
    c1Deep: leafDeep,
    c2Dark: leafDark,
    c3Base: leafBase,
    c4Sun: leafSun,
    c5Rim: leafRim,
  );
  final backLut = BotanicalLutPalette(
    c0Ink: ink,
    c1Deep: bt(leafDeep, 0.26),
    c2Dark: bt(leafDark, 0.30),
    c3Base: bt(leafBase, 0.28),
    c4Sun: bt(leafSun, 0.26),
    c5Rim: bt(leafRim, 0.24),
  );

  final bark = shade(isWinter ? const Color(0xFF6E6662) : spBark);
  final barkDark = mixColor(bark, const Color(0xFF1A120D), 0.34);
  final barkHi = mixColor(
    bark,
    state.timeOfDay == TreeTimeOfDay.dusk
        ? const Color(0xFFE8BE90)
        : const Color(0xFFDFC9AA),
    isNight ? 0.16 : 0.30,
  );

  return TreePalette(
    sky: computeSkyColor(state.timeOfDay, state.weather),
    ink: ink,
    bark: bark,
    barkDark: barkDark,
    barkHi: barkHi,
    grass: shade(
      isWinter
          ? const Color(0xFFB9C3B8)
          : mixColor(const Color(0xFF9C9A5C), const Color(0xFF5E8A45), h),
    ),
    grassDark: shade(
      isWinter
          ? const Color(0xFF939E95)
          : mixColor(const Color(0xFF706E3E), const Color(0xFF3D612B), h),
    ),
    grassHi: shade(
      isWinter
          ? const Color(0xFFE8EEF2)
          : mixColor(const Color(0xFFC5C282), const Color(0xFF97BF6E), h),
    ),
    rootInk: const Color(0xFF150F0B),
    rootCol: shade(const Color(0xFF9E8064)),
    rootDark: shade(const Color(0xFF6C543E)),
    rootHi: shade(const Color(0xFFCBB092)),
    fineRootCol: shade(const Color(0xFF856A51)),
    frontLut: frontLut,
    backLut: backLut,
    petalColor: petalCol,
    isNight: isNight,
  );
}

// ---------------------------------------------------------------------------
// Dense 2-Year Species Templates (Exact parity with design/tools/sync_hybrid_tree.py)
// ---------------------------------------------------------------------------

class _WoodSpeciesSpec {
  const _WoodSpeciesSpec({
    required this.sx,
    required this.k,
    required this.drop,
    required this.bend,
    required this.flat,
    required this.trunk,
    required this.br,
    required this.pads,
    this.props = const [],
  });

  final double sx;
  final double k;
  final int drop;
  final double bend;
  final bool flat;
  final List<List<double>> trunk;
  final List<List<double>> br;
  final List<List<double>> pads;
  final List<List<double>> props;
}

const _neemSpec = _WoodSpeciesSpec(
  sx: 0.94,
  k: 1.0,
  drop: 2,
  bend: 16,
  flat: false,
  trunk: [
    [0, 0], [3, -50], [-3, -110], [2, -162], [0, -198],
  ],
  br: [
    [0, -198, -5, -284, 4, -374, 0.08, 10.5],
    [0, -198, -42, -242, -102, -304, 0.14, 9.5],
    [0, -198, 42, -246, 98, -312, 0.14, 9.5],
    [-2, -142, -54, -162, -132, -216, 0.24, 7.0],
    [2, -150, 58, -172, 136, -228, 0.26, 7.0],
    [-64, -266, -116, -292, -162, -300, 0.36, 5.2],
    [60, -272, 110, -290, 162, -294, 0.38, 5.2],
    [2, -302, -34, -364, -64, -408, 0.34, 4.8],
    [3, -320, 44, -374, 74, -412, 0.36, 4.8],
    [-84, -292, -102, -344, -122, -370, 0.48, 4.2],
    [84, -302, 102, -354, 122, -364, 0.50, 4.2],
    [-74, -182, -116, -206, -164, -244, 0.56, 4.2],
    [78, -190, 120, -212, 168, -250, 0.58, 4.2],
    [-30, -242, -62, -252, -96, -246, 0.62, 3.8],
    [34, -248, 66, -258, 100, -252, 0.64, 3.8],
    [-116, -310, -152, -338, -178, -334, 0.74, 3.4],
    [114, -312, 152, -340, 178, -332, 0.76, 3.4],
    [-42, -366, -84, -396, -104, -404, 0.82, 3.2],
    [46, -372, 86, -400, 108, -406, 0.84, 3.2],
    [2, -362, -4, -406, 6, -432, 0.88, 3.2],
  ],
  pads: [
    [0, -320, 68, 46, 0.18, -1, 0, 4],
    [-52, -264, 54, 38, 0.24, -1, 0, 4],
    [54, -272, 54, 38, 0.26, -1, 0, 4],
    [-94, -246, 48, 34, 0.44, -1, 0, 4],
    [96, -252, 48, 34, 0.46, -1, 0, 4],
    [0, -372, 58, 40, 0.54, -1, 0, 0],
    [4, -386, 64, 44, 0.08, 0, 1, 0],
    [-104, -308, 56, 40, 0.14, 1, 1, 1],
    [100, -316, 56, 40, 0.14, 2, 1, 2],
    [-134, -224, 50, 34, 0.24, 3, 1, 1],
    [138, -234, 50, 34, 0.26, 4, 1, 2],
    [-164, -302, 46, 34, 0.36, 5, 1, 1],
    [164, -296, 46, 34, 0.38, 6, 1, 2],
    [-64, -414, 46, 34, 0.34, 7, 1, 1],
    [74, -418, 46, 34, 0.36, 8, 1, 2],
    [-124, -374, 44, 32, 0.48, 9, 1, 0],
    [124, -368, 44, 32, 0.50, 10, 1, 0],
    [-96, -252, 44, 30, 0.62, 13, 1, 4],
    [100, -258, 44, 30, 0.64, 14, 1, 4],
    [-166, -250, 46, 34, 0.56, 11, 2, 3],
    [170, -256, 46, 34, 0.58, 12, 2, 3],
    [-178, -338, 42, 32, 0.74, 15, 2, 3],
    [178, -336, 42, 32, 0.76, 16, 2, 3],
    [-104, -410, 42, 30, 0.82, 17, 2, 3],
    [108, -412, 42, 30, 0.84, 18, 2, 3],
    [6, -438, 52, 36, 0.88, 19, 2, 0],
  ],
);

const _banyanSpec = _WoodSpeciesSpec(
  sx: 0.78,
  k: 1.0,
  drop: 2,
  bend: 16,
  flat: false,
  trunk: [
    [0, 0], [-5, -52], [4, -106], [0, -152],
  ],
  br: [
    [0, -152, 4, -234, -4, -296, 0.08, 11],
    [0, -152, -84, -168, -176, -188, 0.16, 11],
    [0, -152, 84, -172, 176, -196, 0.16, 11],
    [-92, -170, -112, -230, -116, -270, 0.32, 6.5],
    [96, -176, 118, -236, 122, -274, 0.34, 6.5],
    [2, -116, -64, -114, -138, -132, 0.38, 7.5],
    [-2, -120, 66, -118, 142, -140, 0.40, 7.5],
    [-2, -230, -44, -256, -72, -264, 0.30, 5.2],
    [2, -234, 46, -260, 74, -268, 0.32, 5.2],
    [-136, -180, -175, -214, -206, -234, 0.56, 4.8],
    [140, -186, 178, -218, 208, -238, 0.58, 4.8],
    [-64, -120, -104, -152, -158, -162, 0.64, 4.4],
    [68, -124, 108, -156, 162, -168, 0.66, 4.4],
    [-4, -274, -42, -310, -76, -324, 0.70, 4.2],
    [4, -278, 46, -312, 80, -326, 0.72, 4.2],
    [-114, -242, -150, -274, -176, -284, 0.80, 3.8],
    [118, -246, 154, -278, 180, -288, 0.82, 3.8],
    [0, -286, 8, -324, 2, -344, 0.86, 3.6],
  ],
  pads: [
    [0, -238, 72, 44, 0.20, -1, 0, 4],
    [-84, -206, 58, 36, 0.26, -1, 0, 4],
    [84, -210, 58, 36, 0.28, -1, 0, 4],
    [-44, -282, 56, 36, 0.46, -1, 0, 0],
    [48, -286, 56, 36, 0.48, -1, 0, 0],
    [-128, -178, 54, 34, 0.62, -1, 0, 4],
    [132, -184, 54, 34, 0.64, -1, 0, 4],
    [-4, -306, 74, 44, 0.08, 0, 1, 0],
    [-170, -194, 58, 36, 0.16, 1, 1, 1],
    [170, -200, 58, 36, 0.16, 2, 1, 2],
    [-116, -282, 58, 38, 0.32, 3, 1, 1],
    [122, -286, 58, 38, 0.34, 4, 1, 2],
    [-140, -144, 52, 30, 0.38, 5, 1, 1],
    [144, -152, 52, 30, 0.40, 6, 1, 2],
    [-72, -272, 52, 34, 0.30, 7, 1, 0],
    [74, -276, 52, 34, 0.32, 8, 1, 0],
    [-76, -334, 50, 32, 0.70, 13, 1, 1],
    [80, -336, 50, 32, 0.72, 14, 1, 2],
    [-206, -242, 56, 32, 0.56, 9, 2, 3],
    [208, -246, 56, 32, 0.58, 10, 2, 3],
    [-176, -292, 48, 30, 0.80, 15, 2, 3],
    [180, -296, 48, 30, 0.82, 16, 2, 3],
    [2, -352, 62, 34, 0.86, 17, 2, 3],
  ],
  props: [
    [-152, -186, 0.42, 1.45], [-118, -180, 0.48, 1.35],
    [144, -194, 0.46, 1.45], [164, -197, 0.52, 1.30],
    [-126, -132, 0.58, 1.25], [130, -140, 0.60, 1.25],
    [-64, -166, 0.66, 1.15], [68, -170, 0.68, 1.15],
    [-186, -220, 0.76, 1.10], [188, -224, 0.78, 1.10],
    [-92, -162, 0.82, 1.00], [96, -166, 0.84, 1.00],
    [-42, -158, 0.88, 0.95], [46, -160, 0.90, 0.95],
  ],
);

const _bonsaiSpec = _WoodSpeciesSpec(
  sx: 1.0,
  k: 1.15,
  drop: 0,
  bend: 24,
  flat: true,
  trunk: [
    [0, 0], [22, -34], [32, -74], [14, -118],
    [-18, -156], [-22, -200], [4, -242], [10, -276],
  ],
  br: [
    [10, -276, 6, -304, -2, -322, 0.06, 7.2],
    [28, -72, 74, -76, 128, -94, 0.14, 9.2],
    [-12, -148, -68, -152, -124, -168, 0.20, 8.2],
    [-20, -196, 36, -208, 96, -224, 0.28, 6.8],
    [-18, -172, -56, -206, -94, -242, 0.36, 5.4],
    [72, -78, 108, -96, 146, -114, 0.44, 4.8],
    [86, -84, 110, -68, 134, -74, 0.50, 4.0],
    [-64, -154, -106, -176, -144, -190, 0.48, 4.6],
    [-78, -158, -104, -142, -128, -148, 0.54, 3.8],
    [44, -210, 82, -234, 118, -252, 0.58, 4.2],
    [52, -214, 82, -204, 112, -210, 0.64, 3.6],
    [-58, -212, -92, -254, -118, -268, 0.68, 3.8],
    [4, -254, -38, -280, -68, -296, 0.72, 4.2],
    [6, -262, 44, -288, 74, -304, 0.76, 4.0],
    [2, -292, -26, -322, -46, -334, 0.84, 3.4],
    [6, -296, 32, -324, 50, -336, 0.88, 3.4],
  ],
  pads: [
    [-2, -286, 56, 32, 0.32, -1, 0, 0],
    [78, -216, 48, 26, 0.46, -1, 0, 4],
    [-78, -166, 50, 26, 0.42, -1, 0, 4],
    [-2, -332, 66, 36, 0.06, 0, 1, 0],
    [128, -104, 68, 30, 0.14, 1, 1, 2],
    [-124, -176, 64, 30, 0.20, 2, 1, 1],
    [98, -234, 58, 28, 0.28, 3, 1, 2],
    [-96, -252, 54, 26, 0.36, 4, 1, 1],
    [148, -122, 48, 22, 0.44, 5, 2, 3],
    [-144, -198, 48, 22, 0.48, 7, 2, 3],
    [118, -262, 50, 24, 0.58, 9, 2, 3],
    [-118, -276, 46, 22, 0.68, 11, 2, 4],
    [-68, -306, 52, 26, 0.72, 12, 2, 1],
    [74, -314, 50, 25, 0.76, 13, 2, 2],
    [-44, -342, 46, 24, 0.84, 14, 2, 4],
    [48, -344, 46, 24, 0.88, 15, 2, 4],
  ],
);

// [xOff, hMul, born, lean, archPx, depth(0=mist,1=mid,2=bold), wMul]
const _bambooCulms = <List<double>>[
  [-4, 1.00, 0.00, -0.02, -26, 2, 1.15],
  [20, 0.94, 0.08, 0.04, 48, 2, 1.08],
  [-30, 0.88, 0.14, -0.07, -76, 1, 0.96],
  [44, 0.84, 0.22, 0.09, 98, 1, 0.92],
  [-54, 0.78, 0.30, -0.12, -124, 1, 0.84],
  [10, 0.98, 0.38, 0.02, 22, 0, 0.82],
  [-18, 0.92, 0.46, -0.04, -44, 0, 0.78],
  [62, 0.76, 0.54, 0.14, 136, 1, 0.82],
  [-70, 0.70, 0.62, -0.16, -142, 0, 0.74],
  [34, 0.90, 0.70, 0.06, 68, 2, 1.02],
  [-40, 0.86, 0.78, -0.08, -88, 2, 0.98],
  [8, 0.82, 0.86, 0.01, 18, 0, 0.76],
];

// ---------------------------------------------------------------------------
// Main Pure Deterministic Scene Builder
// ---------------------------------------------------------------------------

TreeSceneData buildTreeScene(TreeRenderState state) {
  final days = state.clampedDays;
  final slips = state.clampedSlips;
  final blossoms = state.clampedBlossoms;
  final seed = state.seed;
  final h = state.health;
  final durable = state.durable;
  final isWinter = state.weather == TreeWeather.longWinter;
  final isHeavyStorm = state.weather == TreeWeather.downpour ||
      state.weather == TreeWeather.earlyStorm;
  final pal = _buildPalette(state);

  final g = 1.0 - math.exp(-(days + 4.0) / 230.0);
  final kSpecies = state.species == TreeSpecies.bonsai ? _bonsaiSpec.k : 1.0;
  final sc = (0.14 + 0.86 * math.pow(g, 0.72)) * kSpecies;

  final sr = SeededRng(seed * 9973);
  final mirror = sr.next() < 0.5 ? -1.0 : 1.0;
  final lean = (sr.next() - 0.5) * 0.09;
  final bend = (sr.next() - 0.5) *
      (state.species == TreeSpecies.bonsai ? _bonsaiSpec.bend : 16.0);

  final backFol = <SpritePlacement>[];
  final woodRibbons = <WoodRibbon>[];
  final woodMarks = <VectorMark>[];
  final propRoots = <PropRootItem>[];
  final scars = <SpritePlacement>[];
  final frontFol = <SpritePlacement>[];
  final outerFol = <SpritePlacement>[];
  final groundAcc = <SpritePlacement>[];
  final bloomItems = <SpritePlacement>[];
  final tips = <({double cx, double cy, double rx, double ry})>[];
  var trunkSpine = <Offset>[];
  final culmBases = <double>[];
  double topY = kTreeGroundY;

  Offset transformWood(double x, double y, double sx) {
    final up = -y;
    return Offset(
      kTreeOriginX +
          sc *
              (mirror * x * sx +
                  lean * up +
                  bend * math.sin(math.min(1.0, up / 430.0) * math.pi)),
      kTreeGroundY + sc * y,
    );
  }

  if (state.species != TreeSpecies.bamboo) {
    final sp = state.species == TreeSpecies.banyan
        ? _banyanSpec
        : state.species == TreeSpecies.bonsai
            ? _bonsaiSpec
            : _neemSpec;

    Offset tPt(double x, double y) => transformWood(x, y, sp.sx);

    final tw0 = state.species == TreeSpecies.bonsai
        ? 4.2 + 32.0 * math.pow(g, 1.0)
        : 3.2 + 26.0 * math.pow(g, 1.05);
    final ctrl = sp.trunk.map((p) => tPt(p[0], p[1])).toList();
    trunkSpine = _sampleSpline(ctrl, 6);
    final m = trunkSpine.length - 1;

    double wAt(double u) {
      final flare = u < 0.22
          ? 1.0 +
              (state.species == TreeSpecies.bonsai ? 0.65 : 0.42) *
                  math.pow(1.0 - u / 0.22, 2)
          : 1.0;
      return tw0 * (1.0 - 0.58 * u) * flare;
    }

    final tWidths = List.generate(trunkSpine.length, (i) => wAt(i / m));
    woodRibbons.add(_makeRibbon(
      pts: trunkSpine,
      widths: tWidths,
      fillColor: pal.bark,
      inkColor: pal.ink,
      shadowColor: pal.barkDark,
      hiColor: pal.barkHi,
    ));

    // Root-flare buttresses (4-claw nebari on Bonsai)
    final heavy = sr.next() < 0.5 ? -1.0 : 1.0;
    final buttresses = state.species == TreeSpecies.bonsai
        ? [(heavy, 1.25), (-heavy, 0.92), (heavy * 0.55, 0.72), (-heavy * 0.48, 0.60)]
        : [(heavy, 1.05), (-heavy, 0.65)];
    for (final (side, k) in buttresses) {
      final bPts = _sampleQuad(
        Offset(trunkSpine.first.dx + side * tw0 * 0.14, kTreeGroundY - tw0 * 0.92 * k),
        Offset(kTreeOriginX + side * tw0 * 0.52, kTreeGroundY - tw0 * 0.20 * k),
        Offset(kTreeOriginX + side * tw0 * (1.16 + 0.48 * k), kTreeGroundY + 3.5),
        6,
      );
      woodRibbons.add(_makeRibbon(
        pts: bPts,
        widths: List.generate(
          bPts.length,
          (i) => math.max(1.4, tw0 * 0.42 * k * (1.0 - 0.72 * (i / 6.0))),
        ),
        fillColor: pal.bark,
        inkColor: pal.ink,
        shadowColor: pal.barkDark,
        hiColor: pal.barkHi,
      ));
    }

    // Bonsai weathered shari streak & mossy suiseki stone
    if (state.species == TreeSpecies.bonsai && g > 0.45) {
      final endIdx = (m * 0.58).floor();
      if (endIdx > 4) {
        final shPts = <Offset>[];
        final shW = <double>[];
        for (int idx = 2; idx < endIdx; idx++) {
          shPts.add(Offset(trunkSpine[idx].dx - tWidths[idx] * 0.12, trunkSpine[idx].dy));
          final u = (idx - 1) / (endIdx - 1);
          shW.add(math.max(1.2, tWidths[idx] * 0.24 * math.sin(u * math.pi)));
        }
        final shRb = _makeRibbon(
          pts: shPts,
          widths: shW,
          fillColor: mixColor(const Color(0xFFCBB9A0), pal.sky, pal.isNight ? 0.35 : 0.0),
          inkColor: pal.ink,
          shadowColor: pal.barkDark,
          hiColor: pal.barkHi,
          inkWidth: 0.7,
        );
        woodMarks.add(VectorMark(
          points: shRb.body,
          fillColor: shRb.fillColor,
          strokeColor: pal.ink,
          strokeWidth: 0.7,
          opacity: 0.72,
          closed: true,
        ));
      }
      final rx = kTreeOriginX - heavy * (tw0 * 0.92);
      const ry = kTreeGroundY + 1.0;
      woodMarks.add(VectorMark(
        points: [
          Offset(rx - 22, ry + 3),
          Offset(rx - 14, ry - 14),
          Offset(rx + 4, ry - 11),
          Offset(rx + 22, ry - 6),
          Offset(rx + 24, ry + 3),
        ],
        fillColor: pal.isNight ? const Color(0xFF4D5150) : const Color(0xFF78776E),
        strokeColor: pal.ink,
        strokeWidth: 1.6,
        closed: true,
      ));
    }

    // Deliberate seeded dropped pads -> cut stubs
    final elig = <int>[];
    for (int i = 0; i < sp.pads.length; i++) {
      if (i > 0 && sp.pads[i][6] == 1) elig.add(i);
    }
    final d1 = sr.next(), d2 = sr.next(), d3 = sr.next(), d4 = sr.next();
    final dropped = <int>{};
    if (sp.drop >= 1 && d1 < 0.55 && elig.isNotEmpty) {
      dropped.add(elig[(d2 * elig.length).floor()]);
    }
    if (sp.drop >= 2 && d3 < 0.25 && elig.isNotEmpty) {
      dropped.add(elig[(d4 * elig.length).floor()]);
    }
    final cutBr = <int>{};
    for (int i = 0; i < sp.pads.length; i++) {
      if (dropped.contains(i) && sp.pads[i][5] >= 0) {
        cutBr.add(sp.pads[i][5].toInt());
      }
    }

    // Branches
    final brS = <int, ({Offset p0, double f})>{};
    final brJ = List.generate(sp.br.length, (i) {
      final r = SeededRng(seed * 613 + i * 29 + 7);
      return Offset((r.next() - 0.5) * 28, (r.next() - 0.5) * 20);
    });
    for (int i = 0; i < sp.br.length; i++) {
      final b = sp.br[i];
      if (g < b[6]) continue;
      double f = math.min(1.0, (g - b[6]) / 0.18);
      final isCut = cutBr.contains(i);
      if (isCut) f = math.min(f, 0.42);
      final j = brJ[i];
      final p0 = tPt(b[0], b[1]);
      final c = tPt(b[2] + j.dx * 0.5, b[3] + j.dy * 0.5);
      final p1 = tPt(b[4] + j.dx, b[5] + j.dy);
      final c1 = _lerpPt(p0, c, f);
      final e = _lerpPt(_lerpPt(p0, c, f), _lerpPt(c, p1, f), f);
      final wb = b[7] * (0.32 + 0.68 * f) * (0.34 + 0.66 * g);
      brS[i] = (p0: p0, f: f);
      final qPts = _sampleQuad(p0, c1, e, 7);
      woodRibbons.add(_makeRibbon(
        pts: qPts,
        widths: List.generate(
          qPts.length,
          (idx) => math.max(1.2, wb * (1.08 - 0.66 * math.pow(idx / 7.0, 0.85))),
        ),
        fillColor: pal.bark,
        inkColor: pal.ink,
        shadowColor: pal.barkDark,
        hiColor: pal.barkHi,
      ));
      if (isCut && f >= 0.42) {
        woodMarks.add(VectorMark(
          points: const [],
          circleCenter: e,
          circleRadius: math.max(1.5, wb * 0.30),
          fillColor: pal.isNight ? const Color(0xFF83786A) : const Color(0xFFCDB491),
          strokeColor: pal.ink,
          strokeWidth: 1.1,
        ));
      }
    }

    // Banyan pendulum aerial prop roots + Year-2 braided companion strands
    for (int i = 0; i < sp.props.length; i++) {
      final q = sp.props[i];
      if (g < q[2]) continue;
      final f = math.min(1.0, (g - q[2]) / 0.22);
      final top = tPt(q[0], q[1]);
      final len = (kTreeGroundY + 2.0 - top.dy) * f;
      final wob = (i.isOdd ? 1.0 : -1.0) * 3.8;
      final pPts = _sampleQuad(
        top,
        Offset(top.dx - wob, top.dy + len * 0.52),
        Offset(top.dx + wob * 0.6, top.dy + len),
        6,
      );
      final rw = (1.1 + 2.5 * f * g) * q[3];
      final ribbons = <WoodRibbon>[
        _makeRibbon(
          pts: pPts,
          widths: List.generate(
            pPts.length,
            (idx) => rw * (idx == 6 && f > 0.92 ? 1.4 : (1.0 - 0.16 * math.sin((idx / 6.0) * math.pi))),
          ),
          fillColor: pal.bark,
          inkColor: pal.ink,
          shadowColor: pal.barkDark,
          hiColor: pal.barkHi,
          inkWidth: 2.4,
        ),
      ];
      if (q[3] >= 1.3 && f > 0.9 && g > 0.72) {
        final sPts = _sampleQuad(
          Offset(top.dx + 2.2, top.dy + 4.0),
          Offset(top.dx + wob * 0.8, top.dy + len * 0.48),
          Offset(top.dx - 1.8, top.dy + len),
          6,
        );
        ribbons.add(_makeRibbon(
          pts: sPts,
          widths: List.filled(sPts.length, math.max(1.0, rw * 0.46)),
          fillColor: pal.bark,
          inkColor: pal.ink,
          shadowColor: pal.barkDark,
          hiColor: pal.barkHi,
          inkWidth: 2.0,
        ));
      }
      propRoots.add(PropRootItem(
        anchor: top,
        length: math.max(40.0, len),
        grounded: f > 0.92,
        ribbons: ribbons,
      ));
    }

    // Bark fissures
    if (tw0 > 7) {
      for (int k = 0; k < 6; k++) {
        final i0 = ((0.06 + k * 0.14) * m).floor();
        final i1 = math.min(m, (math.min(0.92, 0.21 + k * 0.14) * m).ceil());
        if (i1 > i0) {
          final side = k.isOdd ? 0.18 : -0.14;
          final a = trunkSpine[i0], b = trunkSpine[i1];
          final wa = tWidths[i0], wb2 = tWidths[i1];
          final mid = _lerpPt(a, b, 0.5);
          woodMarks.add(VectorMark(
            points: [
              Offset(a.dx + side * wa, a.dy),
              Offset(mid.dx + side * wa * 1.15, mid.dy),
              Offset(b.dx + side * wb2, b.dy),
            ],
            strokeColor: pal.ink,
            strokeWidth: 0.85,
            opacity: 0.28,
            isQuad: true,
          ));
        }
      }
    }

    // 2-Stage Healed Callus Scars
    final scR = SeededRng(seed * 4241 + 17);
    final s0 = scR.next();
    for (int k = 0; k < slips; k++) {
      final u = 0.14 + 0.60 * ((s0 + k * 0.382) % 1.0);
      final idx = (u * m).floor().clamp(1, m - 1);
      final pt = trunkSpine[idx], prev = trunkSpine[idx - 1], next = trunkSpine[idx + 1];
      final ang = math.atan2(next.dy - prev.dy, next.dx - prev.dx) * 180 / math.pi + 90;
      final w = tWidths[idx];
      final sw = math.max(5.5, w * 0.50);
      final sh = sw * 1.50;
      final sx = pt.dx + (k.isOdd ? 1 : -1) * w * 0.10;
      final sy = pt.dy;
      scars.add(SpritePlacement(
        spriteKey: (k < slips - 1 || days > 240) ? 'scar_callus_old' : 'scar_callus',
        rect: Rect.fromCenter(center: Offset(sx, sy), width: sw, height: sh),
        pivot: Offset(sx, sy),
        baseAngleDeg: ang,
        isLut: false,
        useBackLut: false,
        opacity: 0.96,
      ));
    }

    // 3-Tier Foliage Pads
    final pads = <({int i, double cx, double cy, double rx, double ry, int z, double f, double tilt, int variant})>[];
    for (int i = 0; i < sp.pads.length; i++) {
      final p = sp.pads[i];
      if (g < p[4] || dropped.contains(i)) continue;
      final r = SeededRng(seed * 7919 + i * 131 + 1);
      final f = math.min(1.0, (g - p[4]) / 0.18);
      final keep = r.next();
      if (isWinter && i > 0 && keep > 0.62) continue;
      if (isHeavyStorm && i > 0 && keep > 0.80) continue;
      final brIdx = p[5].toInt();
      final pj = brIdx >= 0 ? brJ[brIdx] : Offset.zero;
      var pt = tPt(p[0] + pj.dx + (r.next() - 0.5) * 10, p[1] + pj.dy + (r.next() - 0.5) * 8);
      final bs = brIdx >= 0 ? brS[brIdx] : null;
      if (bs != null) pt = _lerpPt(bs.p0, pt, bs.f);
      final k = sc *
          (0.28 + 0.72 * f) *
          (0.78 + 0.22 * h) *
          (isWinter ? 0.78 : (isHeavyStorm ? 0.86 : 1.0));
      final prx = p[2] * k * (0.93 + 0.14 * r.next());
      final pry = p[3] * k * (0.93 + 0.14 * r.next());
      final tilt = (r.next() - 0.5) * (sp.flat ? 4.5 : 10.0);
      pads.add((
        i: i,
        cx: pt.dx.clamp(prx + 3.0, kTreeLogicalWidth - 3.0 - prx),
        cy: pt.dy,
        rx: prx,
        ry: pry,
        z: p[6].toInt(),
        f: f,
        tilt: tilt,
        variant: p[7].toInt(),
      ));
    }
    pads.sort((a, b) => a.z != b.z ? a.z.compareTo(b.z) : a.cy.compareTo(b.cy));

    final spPrefix = switch (state.species) {
      TreeSpecies.banyan => 'banyan_pad_',
      TreeSpecies.bonsai => 'bonsai_pad_',
      _ => 'neem_pad_',
    };
    final wMul = state.species == TreeSpecies.bonsai
        ? 2.42
        : state.species == TreeSpecies.banyan
            ? 2.38
            : 2.36;
    final hMul = state.species == TreeSpecies.bonsai
        ? 2.38
        : state.species == TreeSpecies.banyan
            ? 2.30
            : 2.34;

    for (final pd in pads) {
      final iw = pd.rx * wMul;
      final ih = pd.ry * hMul;
      final item = SpritePlacement(
        spriteKey: '$spPrefix${pd.variant % 5}',
        rect: Rect.fromLTWH(pd.cx - iw * 0.5, pd.cy - ih * 0.52, iw, ih),
        pivot: Offset(pd.cx, pd.cy),
        baseAngleDeg: pd.tilt,
        isLut: true,
        useBackLut: pd.z == 0,
        tier: pd.z,
        heightFactor: math.max(0.25, (kTreeGroundY - pd.cy) / 440.0),
      );
      if (pd.z == 0) {
        backFol.add(item);
      } else if (pd.z == 2) {
        outerFol.add(item);
      } else {
        frontFol.add(item);
      }
      tips.add((cx: pd.cx, cy: pd.cy, rx: pd.rx * 0.90, ry: pd.ry * 0.86));
      topY = math.min(topY, pd.cy - pd.ry * 1.06);
    }

    // Seedling sprout
    final apex = pads.where((p) => p.i == 0 || p.z == 1).firstOrNull;
    final af = apex?.f ?? 0.0;
    if (days < 18 || af < 0.55) {
      final top = trunkSpine.last;
      frontFol.add(SpritePlacement(
        spriteKey: 'seedling_sprout',
        rect: Rect.fromLTWH(top.dx - 16, top.dy - 20.5, 32, 25),
        pivot: top,
        baseAngleDeg: 0,
        isLut: true,
        useBackLut: false,
        opacity: math.max(0.2, 1.0 - af / 0.6),
      ));
      topY = math.min(topY, top.dy - 18);
    }
    topY = math.min(topY, trunkSpine.last.dy);

    // Root-collar moss tufts
    if (days >= 18) {
      final mSc = math.min(1.0, (days - 15) / 220.0);
      final mw = 26 + 22 * mSc, mh = mw * 0.60;
      groundAcc.add(SpritePlacement(
        spriteKey: 'moss_tuft_0',
        rect: Rect.fromLTWH(kTreeOriginX - tw0 * 0.95 - mw * 0.45, kTreeGroundY - mh * 0.78, mw, mh),
        pivot: const Offset(kTreeOriginX, kTreeGroundY),
        baseAngleDeg: 0,
        isLut: true,
        useBackLut: false,
        opacity: 0.92,
      ));
      if (days >= 90) {
        groundAcc.add(SpritePlacement(
          spriteKey: 'moss_tuft_1',
          rect: Rect.fromLTWH(kTreeOriginX + tw0 * 0.85 - mw * 0.45, kTreeGroundY - mh * 0.74, mw * 0.92, mh * 0.92),
          pivot: const Offset(kTreeOriginX, kTreeGroundY),
          baseAngleDeg: 0,
          isLut: true,
          useBackLut: false,
          opacity: 0.90,
        ));
      }
    }
  } else {
    // BAMBOO: Bowing 12-culm Asian grove across 3 atmospheric depth planes
    final culmCol = pal.bark;
    final culmDark = mixColor(culmCol, const Color(0xFF1A3014), 0.38);
    final culmLight = mixColor(culmCol, const Color(0xFFF3F0C8), 0.54);
    final culmMist = mixColor(
      culmCol,
      pal.isNight ? const Color(0xFF1E2733) : const Color(0xFFC8D8C2),
      0.36,
    );
    final hs = 0.16 + 0.84 * math.pow(g, 0.58);
    trunkSpine = [const Offset(kTreeOriginX, kTreeGroundY), Offset(kTreeOriginX, kTreeGroundY - 380 * hs)];
    final vis = [for (int i = 0; i < _bambooCulms.length; i++) if (g >= _bambooCulms[i][2]) i];
    final scarsOn = <int, List<int>>{};
    for (int k = 0; k < slips && vis.isNotEmpty; k++) {
      (scarsOn[vis[k % vis.length]] ??= []).add(k);
    }

    for (final i in const [8, 6, 5, 11, 4, 7, 2, 3, 10, 9, 1, 0]) {
      final c = _bambooCulms[i];
      if (g < c[2]) continue;
      final depth = c[5].toInt();
      final r = SeededRng(seed * 31 + i * 977 + 5);
      final f = math.min(1.0, (g - c[2]) / 0.24);
      final H = 485 * c[1] * hs * (0.35 + 0.65 * f) * (0.94 + 0.12 * r.next());
      final x0 = kTreeOriginX + mirror * c[0] * (0.58 + 0.42 * g);
      culmBases.add(x0);
      final tilt = c[3] * mirror + lean * 0.6;
      final arch = c[4] * mirror * g * (0.65 + 0.35 * f);
      Offset at(double t) => Offset(x0 + tilt * H * t + arch * math.pow(t, 2.2), kTreeGroundY - H * t);
      final w = (2.8 + 7.2 * math.pow(g, 0.78)) * (0.62 + 0.38 * f) * c[6];
      final nSeg = math.max(3, (H / 38).round());

      final cPts = <Offset>[];
      final cW = <double>[];
      for (int s = 0; s <= nSeg * 2; s++) {
        final t = s / (nSeg * 2);
        cPts.add(at(t));
        cW.add(math.max(1.6, w * (1.08 - 0.42 * t)));
      }
      woodRibbons.add(_makeRibbon(
        pts: cPts,
        widths: cW,
        fillColor: depth == 0 ? culmMist : depth == 1 ? mixColor(culmCol, const Color(0xFF233D1B), 0.14) : culmCol,
        inkColor: depth == 0 ? mixColor(pal.ink, culmMist, 0.35) : pal.ink,
        shadowColor: culmDark,
        hiColor: culmLight,
        inkWidth: depth == 0 ? 1.8 : 2.5,
        shadowOpacity: depth == 0 ? 0.35 : 0.78,
        hiOpacity: depth == 0 ? 0.35 : 0.70,
      ));

      for (int s = 1; s < nSeg; s++) {
        final t = s / nSeg;
        final p = at(t);
        final ws = w * (1.06 - 0.40 * t) * 0.62;
        woodMarks.add(VectorMark(
          points: [Offset(p.dx - ws * 1.22, p.dy), Offset(p.dx + ws * 1.22, p.dy)],
          strokeColor: pal.ink,
          strokeWidth: depth == 0 ? 1.3 : 2.1,
          opacity: depth == 0 ? 0.65 : 1.0,
        ));
        woodMarks.add(VectorMark(
          points: [Offset(p.dx - ws * 1.02, p.dy + 2.0), Offset(p.dx + ws * 1.02, p.dy + 2.0)],
          strokeColor: const Color(0xFFEFEBC8),
          strokeWidth: 1.3,
          opacity: depth == 0 ? 0.45 : 0.88,
        ));

        if (t > 0.46) {
          final outward = arch != 0 ? arch.sign.toInt() : ((s + i).isOdd ? 1 : -1);
          final sides = (t > 0.64 && h > 0.4) ? [outward, -outward] : [outward];
          for (int q = 0; q < sides.length; q++) {
            final side = sides[q];
            final r0 = r.next(), r1 = r.next(), r2 = r.next(), r3 = r.next();
            if (isWinter && (s + q).isOdd) continue;
            final end = Offset(p.dx + side * (9 + 7 * r0), p.dy - 4 - 4 * r1);
            woodMarks.add(VectorMark(
              points: [p, end],
              strokeColor: pal.ink,
              strokeWidth: 1.2,
              opacity: depth == 0 ? 0.6 : 0.95,
            ));
            final useLush = t > 0.58 && (depth >= 1 || g > 0.5);
            final fw = (useLush ? 44 + 28 * hs : 34 + 22 * hs) * (0.82 + 0.22 * h) * (0.88 + 0.24 * r3) * (isWinter ? 0.80 : 1.0);
            final fh = fw * 0.78;
            final rot = side * ((r2 - 0.35) * 16 + t * 10);
            final fx = side > 0 ? end.dx - fw * 0.14 : end.dx - fw * 0.86;
            final fy = end.dy - fh * 0.56;
            final spKey = side > 0
                ? (useLush ? 'bamboo_fan_R_lush' : 'bamboo_fan_R')
                : (useLush ? 'bamboo_fan_L_lush' : 'bamboo_fan_L');
            final item = SpritePlacement(
              spriteKey: spKey,
              rect: Rect.fromLTWH(fx, fy, fw, fh),
              pivot: end,
              baseAngleDeg: rot,
              isLut: true,
              useBackLut: depth == 0,
              tier: depth,
              heightFactor: 0.45 + 0.55 * t,
              bambooSide: side,
              opacity: depth == 0 ? 0.84 : 1.0,
            );
            if (depth == 0) {
              backFol.add(item);
            } else {
              frontFol.add(item);
            }
            tips.add((cx: end.dx + side * fw * 0.36, cy: end.dy, rx: 14, ry: 9));
          }
        }
      }

      for (final k in scarsOn[i] ?? const <int>[]) {
        final t = (1 + ((k * 3 + 1) % math.max(1, nSeg - 2))) / nSeg + 0.5 / nSeg;
        final p = at(t);
        final ws = w * (1.06 - 0.40 * t) * 0.58;
        woodMarks.add(VectorMark(
          points: [Offset(p.dx - ws, p.dy), Offset(p.dx + ws, p.dy)],
          strokeColor: mixColor(culmCol, const Color(0xFF4A2E1B), 0.65),
          strokeWidth: 4.0,
        ));
      }

      final tp = at(1.0);
      if (f >= 0.45 && g >= 0.12) {
        final pw = (34 + 30 * hs) * (0.65 + 0.35 * f), ph = pw * 0.84;
        outerFol.add(SpritePlacement(
          spriteKey: 'bamboo_plume_top',
          rect: Rect.fromLTWH(tp.dx - pw * 0.5, tp.dy - ph * 0.84, pw, ph),
          pivot: tp,
          baseAngleDeg: tilt * 48 + arch / 4.2,
          isLut: true,
          useBackLut: depth == 0,
          tier: 2,
          heightFactor: 1.0,
          opacity: depth == 0 ? 0.86 : 1.0,
        ));
        topY = math.min(topY, tp.dy - ph * 0.82);
      } else if (i == 0 && g < 0.12) {
        frontFol.add(SpritePlacement(
          spriteKey: 'seedling_sprout',
          rect: Rect.fromLTWH(tp.dx - 15, tp.dy - 18, 30, 23),
          pivot: tp,
          baseAngleDeg: 0,
          isLut: true,
          useBackLut: false,
        ));
      }
      topY = math.min(topY, tp.dy);
    }

    if (g > 0.42) {
      final sh1 = 22 + 14 * math.min(1.0, (g - 0.42) / 0.3);
      groundAcc.add(SpritePlacement(
        spriteKey: 'bamboo_shoot',
        rect: Rect.fromLTWH(kTreeOriginX - mirror * 82 - sh1 * 0.32, kTreeGroundY - sh1 * 1.05, sh1 * 0.65, sh1 * 1.05),
        pivot: const Offset(kTreeOriginX, kTreeGroundY),
        baseAngleDeg: 0,
        isLut: false,
        useBackLut: false,
        opacity: 0.96,
      ));
    }
    if (g > 0.68) {
      final sh2 = 18 + 14 * math.min(1.0, (g - 0.68) / 0.24);
      groundAcc.add(SpritePlacement(
        spriteKey: 'bamboo_shoot',
        rect: Rect.fromLTWH(kTreeOriginX + mirror * 82 - sh2 * 0.32, kTreeGroundY - sh2 * 1.05, sh2 * 0.65, sh2 * 1.05),
        pivot: const Offset(kTreeOriginX, kTreeGroundY),
        baseAngleDeg: 0,
        isLut: false,
        useBackLut: false,
        opacity: 0.96,
      ));
    }
    if (days >= 20) {
      groundAcc.add(SpritePlacement(
        spriteKey: 'moss_tuft_0',
        rect: const Rect.fromLTWH(kTreeOriginX - 68, kTreeGroundY - 18, 42, 24),
        pivot: const Offset(kTreeOriginX, kTreeGroundY),
        baseAngleDeg: 0,
        isLut: true,
        useBackLut: false,
        opacity: 0.90,
      ));
      groundAcc.add(SpritePlacement(
        spriteKey: 'moss_tuft_1',
        rect: const Rect.fromLTWH(kTreeOriginX + 24, kTreeGroundY - 17, 40, 23),
        pivot: const Offset(kTreeOriginX, kTreeGroundY),
        baseAngleDeg: 0,
        isLut: true,
        useBackLut: false,
        opacity: 0.90,
      ));
    }
  }

  // Blossoms & Banyan figs
  final bloomKey = switch (state.species) {
    TreeSpecies.banyan => 'bloom_banyan',
    TreeSpecies.bonsai => 'bloom_bonsai',
    TreeSpecies.bamboo => 'bloom_bamboo',
    TreeSpecies.neem => 'bloom_neem',
  };
  final bSize = state.species == TreeSpecies.banyan
      ? 14.5
      : state.species == TreeSpecies.bonsai
          ? 15.5
          : 16.0;
  if (tips.isNotEmpty) {
    for (int i = 0; i < blossoms; i++) {
      final t = tips[(i * 5 + 1) % tips.length];
      final ph = (i * 0.618 + 0.13) % 1.0;
      final a = -math.pi * (0.10 + 0.80 * ph);
      final bx = t.cx + math.cos(a) * t.rx * 0.76;
      final by = t.cy + math.sin(a) * t.ry * 0.74;
      final rot = ((i * 47) % 36) - 18.0;
      bloomItems.add(SpritePlacement(
        spriteKey: bloomKey,
        rect: Rect.fromCenter(center: Offset(bx, by), width: bSize, height: bSize),
        pivot: Offset(t.cx, t.cy),
        baseAngleDeg: rot,
        isLut: false,
        useBackLut: false,
        tier: 2,
        heightFactor: math.max(0.25, (kTreeGroundY - t.cy) / 440.0),
      ));
    }
  }

  // 3-Order Subterranean Botanical Roots + Buried Loam Stones + Heartwood Aura
  final underBg = <VectorMark>[];
  final underFine = <VectorMark>[];
  final underRibbons = <WoodRibbon>[];
  final underMarks = <VectorMark>[];

  final stR = SeededRng(seed * 8191 + 43);
  for (int s = 0; s < 8; s++) {
    final sx = 24 + stR.next() * 342;
    final sy = 668 + stR.next() * 110;
    final sr2 = 2.5 + stR.next() * 5.2;
    underBg.add(VectorMark(
      points: const [],
      circleCenter: Offset(sx, sy),
      circleRadius: sr2,
      fillColor: const Color(0xFF4A3A2E),
      strokeColor: const Color(0xFF231A14),
      strokeWidth: 0.9,
      opacity: 0.55,
    ));
  }
  if (durable > 0.15) {
    underBg.add(VectorMark(
      points: const [],
      circleCenter: const Offset(kTreeOriginX, 668),
      circleRadius: 22 + 34 * durable,
      fillColor: const Color(0xFFC9A86A),
      opacity: 0.08 * durable,
    ));
  }

  void addRootRibbon(List<Offset> pts, double wS, double wE, [Color? colB]) {
    final ws = List.generate(
      pts.length,
      (idx) => math.max(0.75, wS + (wE - wS) * math.pow(idx / math.max(1, pts.length - 1), 0.85)),
    );
    underRibbons.add(_makeRibbon(
      pts: pts,
      widths: ws,
      fillColor: colB ?? pal.rootCol,
      inkColor: pal.rootInk,
      shadowColor: pal.rootDark,
      hiColor: pal.rootHi,
      inkWidth: 2.0,
      hiOpacity: 0.58,
    ));
  }

  void addHair(Offset p0, double ang, double len, SeededRng rr) {
    final mid = Offset(
      p0.dx + math.sin(ang + (rr.next() - 0.5) * 0.5) * len * 0.52,
      math.min(795.0, p0.dy + math.cos(ang) * len * 0.48 + 3),
    );
    final end = Offset(
      p0.dx + math.sin(ang + (rr.next() - 0.5) * 0.9) * len,
      math.min(802.0, p0.dy + math.cos(ang) * len * 0.72 + 5),
    );
    underFine.add(VectorMark(
      points: [p0, mid, end],
      strokeColor: pal.fineRootCol,
      strokeWidth: 0.95,
      opacity: 0.62,
      isQuad: true,
    ));
  }

  if (state.species == TreeSpecies.bamboo) {
    final spread = 42 + 132 * durable;
    final tiers = durable > 0.45
        ? [(662.0, 1.0, 0.0), (686.0, 0.82, 1.9), (708.0, 0.62, 3.7)]
        : [(664.0, 1.0, 0.0), (688.0, 0.72, 2.1)];
    for (int tIdx = 0; tIdx < tiers.length; tIdx++) {
      final (yBase, scT, ph) = tiers[tIdx];
      final spW = spread * scT;
      final rawPts = List.generate(11, (k) {
        final t = k / 10.0;
        return Offset(kTreeOriginX - spW + 2 * spW * t, yBase + math.sin(t * 7.5 + seed + ph) * (5 + 3 * tIdx));
      });
      final rw = (3.8 + 3.4 * durable) * (1 - 0.18 * tIdx);
      addRootRibbon(_sampleSpline(rawPts, 3), rw * 0.86, rw * 0.76, tIdx == 0 ? pal.rootCol : pal.rootDark);
      for (int k = 1; k < 10; k++) {
        final p = rawPts[k];
        final nr = SeededRng(seed * 919 + tIdx * 97 + k * 13);
        underMarks.add(VectorMark(
          points: [Offset(p.dx, p.dy - rw * 0.52), Offset(p.dx, p.dy + rw * 0.52)],
          strokeColor: pal.rootInk,
          strokeWidth: 1.35,
        ));
        for (int f = 0; f < 3; f++) {
          addHair(Offset(p.dx, p.dy + rw * 0.3), (f - 1) * 0.42 + (nr.next() - 0.5) * 0.25, 12 + 18 * durable * (0.6 + 0.5 * nr.next()), nr);
        }
      }
    }
    for (int idx = 0; idx < math.min(7, culmBases.length); idx++) {
      final bx = culmBases[idx];
      addRootRibbon(
        _sampleQuad(Offset(bx, 642), Offset(bx + (idx.isOdd ? -6 : 6), 654), Offset(bx + (idx.isOdd ? -10 : 10), 664), 4),
        2.8 + 1.8 * durable,
        2.2 + 1.2 * durable,
      );
    }
  } else {
    final isBonsai = state.species == TreeSpecies.bonsai;
    final isBanyan = state.species == TreeSpecies.banyan;
    final dirs = isBonsai
        ? const [-1.38, 1.38, -1.16, 1.16, -0.88, 0.90, -0.52, 0.56, -0.18, 0.22]
        : const [-0.06, -0.54, 0.56, -0.96, 0.98, -1.26, 1.24, -0.32, 0.36];
    final nr = 3 + ((dirs.length - 3) * durable).round();
    for (int i = 0; i < nr; i++) {
      final rr = SeededRng(seed * 104729 + i * 19 + 5);
      final dir = dirs[i] * mirror;
      final isTap = !isBonsai && i == 0;
      final lr = (isTap ? 48 + 118 * durable : 28 + 145 * durable) * (0.72 + 0.32 * rr.next());
      double x = kTreeOriginX + dir * 4.5, y = 644, a = dir;
      final w0 = (isTap ? 3.2 + 7.2 * durable : 2.2 + 5.8 * durable) * (1 - math.min(1.0, dir.abs()) * 0.24);
      final rawPts = <Offset>[Offset(x, y)];
      final depthScale = isBonsai ? 0.38 : isTap ? 0.92 : 0.62;
      for (int st = 0; st < 5; st++) {
        a += (rr.next() - 0.5) * 0.52 + (isBonsai ? dir.sign * 0.08 : 0);
        x += math.sin(a) * (lr / 5);
        y = math.min(isBonsai ? 728.0 : 788.0, y + math.cos(a).abs() * (lr / 5) * depthScale + (isTap ? 7 : 3.5));
        rawPts.add(Offset(x, y));
      }
      addRootRibbon(_sampleSpline(rawPts, 4), w0, math.max(0.9, w0 * 0.14));
      for (int fIdx = 0; fIdx < 2; fIdx++) {
        final pN = rawPts[2 + fIdx];
        final forkSide = (fIdx == 0 ? -1 : 1) * (rr.next() < 0.5 ? -1 : 1);
        final a2 = a + forkSide * (0.55 + rr.next() * 0.45);
        final fLen = lr * (0.34 - fIdx * 0.06);
        final mid2 = Offset(pN.dx + math.sin(a2) * fLen * 0.52 + (rr.next() - 0.5) * 8, math.min(790.0, pN.dy + math.cos(a2).abs() * fLen * 0.42 + 4));
        final end2 = Offset(pN.dx + math.sin(a2) * fLen, math.min(796.0, pN.dy + math.cos(a2).abs() * fLen * 0.62 + 8));
        addRootRibbon(_sampleQuad(pN, mid2, end2, 5), math.max(1.2, w0 * (0.42 - fIdx * 0.08)), 0.7);
        addHair(end2, a2 - 0.45, 14 + 14 * durable, rr);
        addHair(end2, a2 + 0.45, 12 + 12 * durable, rr);
      }
      addHair(rawPts.last, a - 0.3, 16 + 16 * durable, rr);
      addHair(rawPts.last, a + 0.3, 14 + 14 * durable, rr);
    }

    if (isBanyan) {
      for (int idx = 0; idx < propRoots.length; idx++) {
        final prItem = propRoots[idx];
        if (!prItem.grounded) continue;
        final pr = SeededRng(seed * 331 + idx * 17);
        final px = prItem.anchor.dx + (idx.isOdd ? 1 : -1) * 2.2;
        for (final ang in const [-0.75, 0.75]) {
          final fL = 16 + 22 * durable;
          final pPts = _sampleQuad(Offset(px, 643), Offset(px + math.sin(ang) * fL * 0.5, 654), Offset(px + math.sin(ang) * fL, 666 + pr.next() * 14), 4);
          addRootRibbon(pPts, 2.2, 0.6, pal.rootDark);
          addHair(pPts.last, ang, 10 + 10 * durable, pr);
        }
      }
    }
  }

  final frostPoints = <Offset>[];
  if (isWinter) {
    final frR = SeededRng(seed * 31337 + 11);
    for (int i = 0; i < 65; i++) {
      frostPoints.add(Offset(frR.next() * kTreeLogicalWidth, kTreeGroundY + frR.next() * 42));
    }
  }

  final shadowRx = 24 +
      124 *
          sc *
          (state.species == TreeSpecies.banyan
              ? 1.18
              : state.species == TreeSpecies.bamboo
                  ? 0.74
                  : 0.98);

  return TreeSceneData(
    state: state,
    palette: pal,
    topY: topY,
    shadowRx: shadowRx,
    trunkSpine: trunkSpine,
    backFoliage: backFol,
    woodRibbons: woodRibbons,
    woodMarks: woodMarks,
    propRoots: propRoots,
    scars: scars,
    frontFoliage: frontFol,
    outerFoliage: outerFol,
    groundAccents: groundAcc,
    blossoms: bloomItems,
    underBgMarks: underBg,
    underFineRoots: underFine,
    underRootRibbons: underRibbons,
    underRootMarks: underMarks,
    frostPoints: frostPoints,
  );
}
