import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'tree_geometry.dart';
import 'tree_physics.dart';
import 'tree_sprite_atlas.dart';
import 'tree_types.dart';

/// Renders the 2.5D hybrid Heartwood tree (`390×844` logical space) onto any
/// [Canvas] — Home screen, Onboarding Species cards, Slip sheet, or Home Widget.
class HeartwoodTreePainter extends CustomPainter {
  HeartwoodTreePainter({
    required this.scene,
    required this.physics,
    required this.atlas,
    this.reduceMotion = false,
    this.showSoilAndRoots = true,
    this.showSky = true,
    this.showAmbient = true,
    this.cropToTreeBounds = false,
    super.repaint,
  });

  final TreeSceneData scene;
  final TreePhysicsState physics;
  final HeartwoodSpriteAtlas? atlas;
  final bool reduceMotion;
  final bool showSoilAndRoots;
  final bool showSky;
  final bool showAmbient;

  /// When true (e.g., onboarding Species cards or 2x2 widget), zooms cleanly to
  /// frame the tree from [scene.topY] down to the turf line.
  final bool cropToTreeBounds;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // Map logical 390x844 coordinates into target widget size
    if (cropToTreeBounds) {
      final top = scene.topY - 14.0;
      final logicalH = (kTreeGroundY + 24.0) - top;
      final logicalW = logicalH * (size.width / size.height);
      final left = kTreeOriginX - logicalW * 0.5;
      final sx = size.width / logicalW;
      final sy = size.height / logicalH;
      canvas.scale(sx, sy);
      canvas.translate(-left, -top);
    } else {
      final scale = math.max(size.width / kTreeLogicalWidth, size.height / kTreeLogicalHeight);
      final dx = (size.width - kTreeLogicalWidth * scale) * 0.5;
      final dy = (size.height - kTreeLogicalHeight * scale) * 0.5;
      canvas.translate(dx, dy);
      canvas.scale(scale, scale);
    }

    final pal = scene.palette;
    final state = scene.state;
    final camY = -188.0 * physics.rootsCam;

    // 1. Sky backdrop
    if (showSky) {
      final skyColor = computeSkyColor(
        state.timeOfDay,
        state.weather,
        slipDrag: physics.slipDrag,
      );
      canvas.drawRect(
        const Rect.fromLTWH(-400, -400, 1200, 1600),
        Paint()..color = skyColor,
      );

      // Stars & crescent moon (0.42x vertical parallax)
      if (pal.isNight &&
          (state.weather == TreeWeather.clear ||
              state.weather == TreeWeather.longWinter)) {
        canvas.save();
        canvas.translate(0, camY * 0.42);
        final starPaint = Paint()..style = PaintingStyle.fill;
        for (final st in physics.stars) {
          final op = reduceMotion
              ? 0.72
              : 0.35 + 0.60 * (0.5 + 0.5 * math.sin(physics.time * st.speed + st.phase));
          starPaint.color = const Color(0xFFF3EFD9).withValues(alpha: op);
          canvas.drawCircle(st.pos, st.radius, starPaint);
        }
        canvas.drawCircle(const Offset(312, 118), 17, Paint()..color = const Color(0xFFF1EBCF));
        canvas.drawCircle(const Offset(320, 112), 15, Paint()..color = skyColor);
        canvas.restore();
      }
    }

    // 2. Tree & Crown Glow Layer (0.85x vertical parallax)
    canvas.save();
    canvas.translate(0, camY * 0.85);

    final glowY = (scene.topY + kTreeGroundY) * 0.5;

    // Smoke-free radial crown glow / watering sheen
    if (physics.glowT >= 0.0) {
      final u = physics.glowT.clamp(0.0, 1.0);
      final op = u < 0.25 ? (u / 0.25) : math.pow(1.0 - (u - 0.25) / 0.75, 1.4).toDouble();
      final radius = physics.glowIsWatering ? 130.0 + 135.0 * u : 115.0 + 105.0 * u;
      final colors = physics.glowIsWatering
          ? [
              const Color(0xFFFFF9D6).withValues(alpha: op),
              const Color(0xFFD9F5B8).withValues(alpha: op * 0.48),
              const Color(0xFFFFF9D6).withValues(alpha: 0.0),
            ]
          : [
              const Color(0xFFFFF5C4).withValues(alpha: op * 0.85),
              const Color(0xFFFFE89C).withValues(alpha: op * 0.32),
              const Color(0xFFFFF5C4).withValues(alpha: 0.0),
            ];
      canvas.drawCircle(
        Offset(kTreeOriginX, glowY),
        radius,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(kTreeOriginX, glowY),
            radius,
            colors,
            const [0.0, 0.58, 1.0],
          ),
      );
    }

    // Coherent canopy breathing halo
    if (physics.breathing) {
      final hr = 115.0 + physics.breathValue * 52.0;
      final hop = 0.45 + physics.breathValue * 0.45;
      canvas.drawCircle(
        Offset(kTreeOriginX, glowY),
        hr,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(kTreeOriginX, glowY),
            hr,
            [
              const Color(0xFFF2F8E8).withValues(alpha: hop * 0.45),
              const Color(0xFF97C986).withValues(alpha: hop * 0.22),
              const Color(0xFF97C986).withValues(alpha: 0.0),
            ],
            const [0.0, 0.65, 1.0],
          ),
      );
      canvas.drawCircle(
        Offset(kTreeOriginX, glowY),
        hr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFFCFE6C2).withValues(alpha: hop),
      );
    }

    // Coupled Trunk Pivot (rotation + breathing swell)
    canvas.save();
    final breathScale = 1.0 + physics.breathValue * 0.026;
    canvas.translate(kTreeOriginX, kTreeGroundY);
    canvas.rotate(physics.trunkAngleDeg * math.pi / 180.0);
    canvas.scale(breathScale, breathScale);
    canvas.translate(-kTreeOriginX, -kTreeGroundY);

    // 2a. Back canopy (z=0)
    for (int i = 0; i < scene.backFoliage.length; i++) {
      _drawDynamicSprite(canvas, scene.backFoliage[i], i, pal);
    }

    // 2b. Tapered 2.5D Cylindrical Wood (shared ink pass behind fills so joints merge!)
    _drawWoodRibbons(canvas, scene.woodRibbons);
    _drawVectorMarks(canvas, scene.woodMarks);

    // 2c. Banyan Pendulum Aerial Prop Roots
    for (final pr in scene.propRoots) {
      canvas.save();
      if (!reduceMotion) {
        final omega = math.sqrt(180.0 / pr.length) * 1.65;
        final dampAmp = pr.grounded ? 0.32 : 1.0;
        final pAng = math.sin(physics.time * omega - pr.anchor.dx * 0.015) *
                (0.6 + physics.windAt(pr.anchor.dx, state.weather).abs() * 0.65) *
                dampAmp +
            physics.trunkAngleDeg * 0.55;
        canvas.translate(pr.anchor.dx, pr.anchor.dy);
        canvas.rotate(pAng * math.pi / 180.0);
        canvas.translate(-pr.anchor.dx, -pr.anchor.dy);
      }
      _drawWoodRibbons(canvas, pr.ribbons);
      canvas.restore();
    }

    // 2d. 2-Stage Healed Callus Scars
    for (int i = 0; i < scene.scars.length; i++) {
      _drawStaticSprite(canvas, scene.scars[i], pal);
    }

    // 2e. Mid (z=1) & Outer Weeping (z=2) Foliage
    for (int i = 0; i < scene.frontFoliage.length; i++) {
      _drawDynamicSprite(canvas, scene.frontFoliage[i], i + 20, pal);
    }
    for (int i = 0; i < scene.outerFoliage.length; i++) {
      _drawDynamicSprite(canvas, scene.outerFoliage[i], i + 50, pal);
    }

    // 2f. Root-collar moss tufts & Bamboo ground shoots
    for (final gAcc in scene.groundAccents) {
      _drawStaticSprite(canvas, gAcc, pal);
    }

    // 2g. Blossoms & Banyan Syconium Figs
    for (int i = 0; i < scene.blossoms.length; i++) {
      _drawDynamicSprite(canvas, scene.blossoms[i], i + 80, pal);
    }

    // 2h. Beat-1 Rising Trunk Heartwood Pulse
    if (physics.trunkPulseT >= 0.0 && scene.trunkSpine.length >= 2) {
      final t = physics.trunkPulseT.clamp(0.0, 1.0);
      final idx = (t * (scene.trunkSpine.length - 1)).floor().clamp(0, scene.trunkSpine.length - 1);
      final pt = scene.trunkSpine[idx];
      final pr = 16.0 + 18.0 * math.sin(t * math.pi);
      final pop = math.sin(t * math.pi) * 0.92;
      canvas.drawCircle(
        pt,
        pr,
        Paint()
          ..shader = ui.Gradient.radial(
            pt,
            pr,
            [
              const Color(0xFFFFE89C).withValues(alpha: pop),
              const Color(0xFFC9A86A).withValues(alpha: 0.0),
            ],
          ),
      );
    }

    canvas.restore(); // trunkPivot
    canvas.restore(); // treeParallax

    // 3. Soil Horizon, Canopy Ground Shadow & 3-Order Roots (1.0x parallax)
    if (showSoilAndRoots) {
      canvas.save();
      canvas.translate(0, camY);

      canvas.drawRect(
        const Rect.fromLTWH(-400, 636, 1200, 460),
        Paint()..color = const Color(0xFF33271F),
      );
      final deepSoil = Path()
        ..moveTo(-400, 662)
        ..quadraticBezierTo(110, 654, 210, 664)
        ..quadraticBezierTo(310, 672, 800, 660)
        ..lineTo(800, 1096)
        ..lineTo(-400, 1096)
        ..close();
      canvas.drawPath(deepSoil, Paint()..color = const Color(0xFF2A2019).withValues(alpha: 0.68));

      final grassUnder = Path()
        ..moveTo(-400, 642)
        ..quadraticBezierTo(97, 630, 195, 640)
        ..quadraticBezierTo(292, 648, 800, 638)
        ..lineTo(800, 656)
        ..lineTo(-400, 656)
        ..close();
      canvas.drawPath(grassUnder, Paint()..color = pal.grassDark);

      final grassMain = Path()
        ..moveTo(-400, 640)
        ..quadraticBezierTo(97, 628, 195, 638)
        ..quadraticBezierTo(292, 646, 800, 636)
        ..lineTo(800, 650)
        ..lineTo(-400, 650)
        ..close();
      canvas.drawPath(grassMain, Paint()..color = pal.grass);

      final grassEdge = Path()
        ..moveTo(-400, 640)
        ..quadraticBezierTo(97, 628, 195, 638)
        ..quadraticBezierTo(292, 646, 800, 636);
      canvas.drawPath(
        grassEdge,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = pal.grassHi.withValues(alpha: 0.65),
      );

      // Soft canopy shadow on turf
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(kTreeOriginX, 642), width: scene.shadowRx * 2, height: 11),
        Paint()..color = const Color(0xFF182619).withValues(alpha: 0.22),
      );

      // 3-Order Subterranean Roots
      _drawVectorMarks(canvas, scene.underBgMarks);
      _drawVectorMarks(canvas, scene.underFineRoots);
      _drawWoodRibbons(canvas, scene.underRootRibbons);
      _drawVectorMarks(canvas, scene.underRootMarks);

      // Warm Heartwood Amber Root Pulse when panning into Roots
      if (physics.rootPulseT >= 0.0) {
        final pop = math.sin(physics.rootPulseT.clamp(0.0, 1.0) * math.pi) * 0.72;
        final glowPaint = Paint()..color = const Color(0xFFE8C57B).withValues(alpha: pop);
        for (final rb in scene.underRootRibbons) {
          canvas.drawPath(_polygonPath(rb.body), glowPaint);
        }
      }

      // Winter frost specks
      if (scene.frostPoints.isNotEmpty) {
        final fp = Paint()..color = const Color(0xFFEEF3F7).withValues(alpha: 0.85);
        for (final pt in scene.frostPoints) {
          canvas.drawCircle(pt, 1.5, fp);
        }
      }

      canvas.restore();
    }

    // 4. Ambient Micro-Atmosphere (Fireflies, Pollen, Species Leaf, Sunbeams, Snow, Rain & Splashes)
    if (showAmbient) {
      _drawAmbientAndWeather(canvas, pal, state);
    }

    // 5. Optional City Air-Quality Haze
    if (state.hazeOpacity > 0.001) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, kTreeLogicalWidth, kTreeLogicalHeight),
        Paint()..color = const Color(0xFFB8A57E).withValues(alpha: state.hazeOpacity),
      );
    }

    canvas.restore();
  }

  void _drawWoodRibbons(Canvas canvas, List<WoodRibbon> ribbons) {
    // Pass 1: all outer botanical ink contours behind fills so branch joints merge cleanly
    for (final rb in ribbons) {
      final path = _polygonPath(rb.body);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = rb.inkWidth
          ..strokeJoin = StrokeJoin.round
          ..color = rb.inkColor,
      );
    }
    // Pass 2: fills + cylindrical core shadow + upper-left sun highlight
    for (final rb in ribbons) {
      canvas.drawPath(_polygonPath(rb.body), Paint()..color = rb.fillColor);
      if (rb.hasShading) {
        canvas.drawPath(
          _polygonPath(rb.shadow),
          Paint()..color = rb.shadowColor.withValues(alpha: rb.shadowOpacity),
        );
        canvas.drawPath(
          _polygonPath(rb.highlight),
          Paint()..color = rb.hiColor.withValues(alpha: rb.hiOpacity),
        );
      }
    }
  }

  void _drawVectorMarks(Canvas canvas, List<VectorMark> marks) {
    for (final mk in marks) {
      if (mk.circleCenter != null && mk.circleRadius != null) {
        if (mk.fillColor != null) {
          canvas.drawCircle(
            mk.circleCenter!,
            mk.circleRadius!,
            Paint()..color = mk.fillColor!.withValues(alpha: mk.opacity),
          );
        }
        if (mk.strokeColor != null && mk.strokeWidth > 0) {
          canvas.drawCircle(
            mk.circleCenter!,
            mk.circleRadius!,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = mk.strokeWidth
              ..color = mk.strokeColor!.withValues(alpha: mk.opacity),
          );
        }
        continue;
      }
      if (mk.points.length < 2) continue;
      final path = Path()..moveTo(mk.points.first.dx, mk.points.first.dy);
      if (mk.isQuad && mk.points.length == 3) {
        path.quadraticBezierTo(mk.points[1].dx, mk.points[1].dy, mk.points[2].dx, mk.points[2].dy);
      } else {
        for (int i = 1; i < mk.points.length; i++) {
          path.lineTo(mk.points[i].dx, mk.points[i].dy);
        }
        if (mk.closed) path.close();
      }
      if (mk.fillColor != null) {
        canvas.drawPath(path, Paint()..color = mk.fillColor!.withValues(alpha: mk.opacity));
      }
      if (mk.strokeColor != null && mk.strokeWidth > 0) {
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = mk.strokeWidth
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = mk.strokeColor!.withValues(alpha: mk.opacity),
        );
      }
    }
  }

  void _drawDynamicSprite(Canvas canvas, SpritePlacement sp, int idx, TreePalette pal) {
    final tierStiff = sp.tier == 0 ? 0.62 : sp.tier == 2 ? 1.48 : 1.0;
    final localW = reduceMotion ? 0.0 : physics.windAt(sp.pivot.dx, scene.state.weather);
    final ang = sp.baseAngleDeg +
        (localW * 1.45 * sp.heightFactor * tierStiff) +
        (physics.trunkVel * 0.14 * sp.heightFactor * tierStiff) +
        (sp.bambooSide != 0 ? sp.bambooSide * physics.droopCurrent * 1.7 : 0.0);
    final dy = physics.droopCurrent * (0.55 + 0.45 * sp.heightFactor) -
        physics.breathValue * 4.5 * sp.heightFactor;

    canvas.save();
    canvas.translate(0, dy);
    canvas.translate(sp.pivot.dx, sp.pivot.dy);
    canvas.rotate(ang * math.pi / 180.0);
    canvas.translate(-sp.pivot.dx, -sp.pivot.dy);
    _blitSprite(
      canvas,
      sp,
      pal,
      windAmpUv: reduceMotion || !sp.isLut ? 0.0 : (0.004 + localW.abs() * 0.003) * tierStiff,
      phase: idx * 0.73,
    );
    canvas.restore();
  }

  void _drawStaticSprite(Canvas canvas, SpritePlacement sp, TreePalette pal) {
    canvas.save();
    if (sp.baseAngleDeg.abs() > 0.2) {
      canvas.translate(sp.pivot.dx, sp.pivot.dy);
      canvas.rotate(sp.baseAngleDeg * math.pi / 180.0);
      canvas.translate(-sp.pivot.dx, -sp.pivot.dy);
    }
    _blitSprite(canvas, sp, pal, windAmpUv: 0.0, phase: 0.0);
    canvas.restore();
  }

  void _blitSprite(
    Canvas canvas,
    SpritePlacement sp,
    TreePalette pal, {
    required double windAmpUv,
    required double phase,
  }) {
    final img = atlas?[sp.spriteKey];
    if (img == null) {
      // Minimal geometric fallback if sprites are still loading
      if (sp.isLut) {
        final lut = sp.useBackLut ? pal.backLut : pal.frontLut;
        canvas.drawOval(sp.rect.deflate(sp.rect.width * 0.08), Paint()..color = lut.c3Base.withValues(alpha: sp.opacity));
      }
      return;
    }

    final prog = atlas?.lutProgram;
    if (prog != null) {
      final shader = prog.fragmentShader();
      final lut = sp.useBackLut ? pal.backLut : pal.frontLut;
      // uRect (0..3)
      shader.setFloat(0, sp.rect.left);
      shader.setFloat(1, sp.rect.top);
      shader.setFloat(2, sp.rect.width);
      shader.setFloat(3, sp.rect.height);
      // uWind (4..7)
      shader.setFloat(4, physics.time);
      shader.setFloat(5, windAmpUv);
      shader.setFloat(6, 2.8);
      shader.setFloat(7, phase);
      // uC0..uC5 (8..25)
      int idx = 8;
      for (final c in lut.stops) {
        shader.setFloat(idx++, c.r);
        shader.setFloat(idx++, c.g);
        shader.setFloat(idx++, c.b);
      }
      // uFlags (26..29)
      shader.setFloat(26, sp.opacity);
      shader.setFloat(27, sp.isLut ? 1.0 : 0.0);
      shader.setFloat(28, pal.isNight ? 1.0 : 0.0);
      shader.setFloat(29, 0.0);
      shader.setImageSampler(0, img);

      canvas.drawRect(sp.rect, Paint()..shader = shader);
    } else {
      // Graceful software-test fallback without FragmentShader
      final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
      final paint = Paint()..filterQuality = FilterQuality.medium;
      if (sp.isLut) {
        final lut = sp.useBackLut ? pal.backLut : pal.frontLut;
        paint.colorFilter = ColorFilter.mode(lut.c3Base, BlendMode.modulate);
      }
      if (sp.opacity < 1.0) {
        paint.color = Color.fromRGBO(255, 255, 255, sp.opacity);
      }
      canvas.drawImageRect(img, src, sp.rect, paint);
    }
  }

  void _drawAmbientAndWeather(Canvas canvas, TreePalette pal, TreeRenderState state) {
    final rainCount = physics.activeRainCount(state.weather);

    if (!reduceMotion) {
      if (state.weather == TreeWeather.longWinter) {
        for (final m in physics.motes) {
          canvas.drawCircle(
            Offset(m.x, m.y),
            m.layer == 0 ? 1.4 : 2.3,
            Paint()..color = const Color(0xFFF4F8FB).withValues(alpha: m.layer == 0 ? 0.55 : 0.85),
          );
        }
      } else if (pal.isNight && rainCount == 0) {
        for (int i = 0; i < 6 && i < physics.motes.length; i++) {
          final m = physics.motes[i];
          final fx = 70 + 250 * (0.5 + 0.45 * math.sin(physics.time * (0.28 + i * 0.05) + m.phase));
          final fy = 410 + 205 * (0.5 + 0.46 * math.cos(physics.time * (0.34 + i * 0.04) + m.phase * 1.3));
          final pulse = 0.25 + 0.75 * math.pow(0.5 + 0.5 * math.sin(physics.time * 1.6 + m.phase * 2), 2).toDouble();
          canvas.drawCircle(Offset(fx, fy), 7.5, Paint()..color = const Color(0xFFE8F4A6).withValues(alpha: pulse * 0.20));
          canvas.drawCircle(Offset(fx, fy), 1.9, Paint()..color = const Color(0xFFF9FFD1).withValues(alpha: pulse));
        }
      } else if (rainCount == 0) {
        final moteCol = state.timeOfDay == TreeTimeOfDay.dusk
            ? const Color(0xFFFFE2B8)
            : state.timeOfDay == TreeTimeOfDay.dawn
                ? const Color(0xFFFFE6D8)
                : const Color(0xFFF8F7D6);
        for (int i = 0; i < 10 && i < physics.motes.length; i++) {
          final m = physics.motes[i];
          final op = 0.18 + 0.42 * (0.5 + 0.5 * math.sin(physics.time * 1.2 + m.phase));
          canvas.drawCircle(Offset(m.x, m.y + 40), 1.1 + (i % 3) * 0.45, Paint()..color = moteCol.withValues(alpha: op));
        }
        // Species-matched 3D Blender drifting leaf
        if (physics.motes.length > 12) {
          final lf = physics.motes[12];
          final leafKey = 'leaf_${state.species.name}';
          _drawStaticSprite(
            canvas,
            SpritePlacement(
              spriteKey: leafKey,
              rect: Rect.fromCenter(center: Offset(lf.x, lf.y), width: 14, height: 10),
              pivot: Offset(lf.x, lf.y),
              baseAngleDeg: math.sin(physics.time * 2.4 + lf.phase) * 38.0,
              isLut: true,
              useBackLut: false,
              opacity: 0.88,
            ),
            pal,
          );
        }
        // Year-1 / Year-2 diagonal canopy sunbeam shafts
        if (state.clampedDays >= 180) {
          final beamOp = (0.06 + 0.04 * math.sin(physics.time * 0.55)) *
              math.min(1.0, (state.clampedDays - 150) / 300.0);
          final beamCol = state.timeOfDay == TreeTimeOfDay.dusk
              ? const Color(0xFFFFD49B)
              : state.timeOfDay == TreeTimeOfDay.dawn
                  ? const Color(0xFFFFE0CE)
                  : const Color(0xFFFFFBE0);
          final p1 = Path()
            ..moveTo(30, 0)..lineTo(135, 0)..lineTo(285, kTreeGroundY)..lineTo(175, kTreeGroundY)..close();
          final p2 = Path()
            ..moveTo(155, 0)..lineTo(235, 0)..lineTo(370, kTreeGroundY)..lineTo(295, kTreeGroundY)..close();
          canvas.drawPath(p1, Paint()..color = beamCol.withValues(alpha: beamOp));
          canvas.drawPath(p2, Paint()..color = beamCol.withValues(alpha: beamOp * 0.72));
        }
      }
    }

    // Drifting blossom petals
    for (final pt in physics.petals) {
      final op = math.min(1.0, (3.2 - pt.age) * 0.9);
      canvas.save();
      canvas.translate(pt.x, pt.y);
      canvas.rotate(math.sin(pt.age * 3.8 + pt.phase) * 0.68);
      canvas.drawOval(const Rect.fromLTWH(-3.4, -2.0, 6.8, 4.0), Paint()..color = pt.color.withValues(alpha: op));
      canvas.restore();
    }

    // Rain streaks & turf splash ripples
    if (rainCount > 0) {
      final rPaint = Paint()
        ..color = const Color(0xFF6F8796).withValues(alpha: 0.72)
        ..strokeWidth = 1.35
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < math.min(rainCount, physics.rainDrops.length); i++) {
        final d = physics.rainDrops[i];
        canvas.drawLine(Offset(d.x, d.y), Offset(d.x - 3.5, d.y + d.length), rPaint);
      }
      final spPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      for (final sp in physics.splashes) {
        spPaint.color = const Color(0xFFC8DCE4).withValues(alpha: (1.0 - sp.age) * 0.65);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(sp.x, sp.y), width: (2 + sp.age * 8.5) * 2, height: (0.8 + sp.age * 2.4) * 2),
          spPaint,
        );
      }
    }
  }

  static Path _polygonPath(List<Offset> pts) {
    final p = Path();
    if (pts.isEmpty) return p;
    p.moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      p.lineTo(pts[i].dx, pts[i].dy);
    }
    p.close();
    return p;
  }

  @override
  bool shouldRepaint(covariant HeartwoodTreePainter oldDelegate) =>
      oldDelegate.scene != scene ||
      oldDelegate.atlas != atlas ||
      oldDelegate.reduceMotion != reduceMotion ||
      oldDelegate.cropToTreeBounds != cropToTreeBounds;
}
