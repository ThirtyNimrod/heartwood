import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'tree_geometry.dart';
import 'tree_painter.dart';
import 'tree_physics.dart';
import 'tree_sprite_atlas.dart';
import 'tree_types.dart';

/// Programmatic animation controller for [HeartwoodTreeView].
class HeartwoodTreeController extends ChangeNotifier {
  TreePhysicsState? _physics;
  TreeSceneData? _scene;

  void _attach(TreePhysicsState physics, TreeSceneData scene) {
    _physics = physics;
    _scene = scene;
  }

  /// Triggers the 3-beat smoke-free tap choreography (tremor -> trunk pulse -> glow).
  void triggerSmokeFree({bool watering = false}) {
    _physics?.triggerSmokeFree(watering: watering);
    notifyListeners();
  }

  /// Triggers blossom sparkle + drifting species petals.
  void triggerBlossom() {
    final s = _scene;
    if (s == null || _physics == null) return;
    final origin = s.blossoms.isNotEmpty
        ? s.blossoms.last.rect.center
        : Offset(kTreeOriginX, (s.topY + kTreeGroundY) * 0.5);
    _physics!.triggerBlossom(origin, s.palette.petalColor);
    notifyListeners();
  }

  /// Sends a left-to-right traveling wind gust across the canopy.
  void triggerWindGust() {
    _physics?.triggerWindGust();
    notifyListeners();
  }

  /// Smoothly pans the 2.5D parallax camera into or out of the underground roots.
  void setRootsOpen(bool open) {
    if (_physics == null) return;
    _physics!.rootsTarget = open ? 1.0 : 0.0;
    if (open) _physics!.triggerRootPulse();
    notifyListeners();
  }

  /// Toggles coherent 4s/6s canopy breathing swell & halo.
  void setBreathing(bool active) {
    if (_physics == null) return;
    _physics!.breathing = active;
    if (active) _physics!.breathTime = 0.0;
    notifyListeners();
  }

  /// Sets live pull-down slip preview progress (0.0 .. 1.0).
  void setSlipDragPreview(double progress) {
    if (_physics == null) return;
    _physics!.slipDragTarget = progress.clamp(0.0, 1.0);
    notifyListeners();
  }
}

/// Interactive 60fps 2.5D hybrid Heartwood living tree widget for the Home screen.
class HeartwoodTreeView extends StatefulWidget {
  const HeartwoodTreeView({
    super.key,
    required this.state,
    this.controller,
    this.onSmokeFreeTap,
    this.onBreathingHold,
    this.onSlipDragUpdate,
    this.onSlipCommit,
    this.onSwipeToRoots,
    this.interactive = true,
  });

  final TreeRenderState state;
  final HeartwoodTreeController? controller;
  final VoidCallback? onSmokeFreeTap;
  final VoidCallback? onBreathingHold;
  final ValueChanged<double>? onSlipDragUpdate;
  final VoidCallback? onSlipCommit;
  final VoidCallback? onSwipeToRoots;
  final bool interactive;

  @override
  State<HeartwoodTreeView> createState() => _HeartwoodTreeViewState();
}

class _HeartwoodTreeViewState extends State<HeartwoodTreeView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _repaint = _PaintNotifier();
  late TreePhysicsState _physics;
  late TreeSceneData _scene;
  HeartwoodSpriteAtlas? _atlas;
  Duration _lastElapsed = Duration.zero;

  double _dragStartY = 0;
  double _slipProgress = 0;
  bool _draggingSlip = false;

  @override
  void initState() {
    super.initState();
    _physics = TreePhysicsState(seed: widget.state.seed);
    _scene = buildTreeScene(widget.state);
    widget.controller?._attach(_physics, _scene);

    unawaited(HeartwoodSpriteAtlas.load().then((atlas) {
      if (!mounted) return;
      setState(() => _atlas = atlas);
      _repaint.tick();
    }));

    _ticker = createTicker(_onTick)..start();
  }

  @override
  void didUpdateWidget(covariant HeartwoodTreeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      _scene = buildTreeScene(widget.state);
      widget.controller?._attach(_physics, _scene);
      _repaint.tick();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    _physics.step(dt, widget.state, _scene.topY, reduceMotion: reduceMotion);
    _repaint.tick();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final painter = HeartwoodTreePainter(
      scene: _scene,
      physics: _physics,
      atlas: _atlas,
      reduceMotion: reduceMotion,
      repaint: _repaint,
    );

    final canvasWidget = RepaintBoundary(
      child: CustomPaint(
        painter: painter,
        size: Size.infinite,
      ),
    );

    if (!widget.interactive) return canvasWidget;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        _physics.triggerSmokeFree(watering: widget.state.weather != TreeWeather.clear);
        widget.onSmokeFreeTap?.call();
      },
      onLongPress: () {
        _physics.breathing = true;
        _physics.breathTime = 0.0;
        widget.onBreathingHold?.call();
      },
      onVerticalDragStart: (d) {
        _dragStartY = d.localPosition.dy;
        _draggingSlip = false;
        _slipProgress = 0;
      },
      onVerticalDragUpdate: (d) {
        final dy = d.localPosition.dy - _dragStartY;
        if (dy > 14) {
          _draggingSlip = true;
          _slipProgress = ((dy - 14) / 130.0).clamp(0.0, 1.0);
          _physics.slipDragTarget = _slipProgress;
          widget.onSlipDragUpdate?.call(_slipProgress);
        } else if (dy < -54 && !_draggingSlip) {
          _physics.rootsTarget = 1.0;
          _physics.triggerRootPulse();
          widget.onSwipeToRoots?.call();
        }
      },
      onVerticalDragEnd: (_) {
        if (_draggingSlip) {
          final commit = _slipProgress >= 0.82;
          _physics.slipDragTarget = 0.0;
          _slipProgress = 0.0;
          _draggingSlip = false;
          widget.onSlipDragUpdate?.call(0.0);
          if (commit) widget.onSlipCommit?.call();
        }
      },
      child: canvasWidget,
    );
  }
}

/// Lightweight static tree preview (no Ticker) for Onboarding Species cards,
/// Welcome screen, Slip sheet backdrop, and home-screen widgets.
class HeartwoodTreePreview extends StatefulWidget {
  const HeartwoodTreePreview({
    super.key,
    required this.state,
    this.cropToTreeBounds = true,
    this.showSky = false,
  });

  final TreeRenderState state;
  final bool cropToTreeBounds;
  final bool showSky;

  @override
  State<HeartwoodTreePreview> createState() => _HeartwoodTreePreviewState();
}

class _HeartwoodTreePreviewState extends State<HeartwoodTreePreview> {
  HeartwoodSpriteAtlas? _atlas;

  @override
  void initState() {
    super.initState();
    unawaited(HeartwoodSpriteAtlas.load().then((atlas) {
      if (mounted) setState(() => _atlas = atlas);
    }));
  }

  @override
  Widget build(BuildContext context) {
    final scene = buildTreeScene(widget.state);
    return CustomPaint(
      painter: HeartwoodTreePainter(
        scene: scene,
        physics: TreePhysicsState(seed: widget.state.seed),
        atlas: _atlas,
        reduceMotion: true,
        showSky: widget.showSky,
        showAmbient: false,
        cropToTreeBounds: widget.cropToTreeBounds,
      ),
      size: Size.infinite,
    );
  }
}

class _PaintNotifier extends ChangeNotifier {
  void tick() => notifyListeners();
}
