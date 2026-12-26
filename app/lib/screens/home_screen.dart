import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:heartwood/screens/roots_screen.dart';
import 'package:heartwood/services/city_catalog.dart';
import 'package:heartwood/state/engine_adapter.dart';
import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/theme/heartwood_theme.dart';
import 'package:heartwood/tree/heartwood_tree.dart';
import 'package:heartwood/tree/sky_calculator.dart';
import 'package:heartwood/widgets/breathing_overlay.dart';
import 'package:heartwood/widgets/missing_days_dialog.dart';
import 'package:heartwood/widgets/slip_sheet.dart';

/// The Heartwood home screen: only the living 2.5D hybrid tree, real-time sky,
/// soil band, and first-run gesture hints (`docs/heartwood-ui-spec.md` §3.1).
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    this.clock,
    this.latitude,
    this.longitude,
  });

  final HomeController controller;
  final DateTime Function()? clock;
  final double? latitude;
  final double? longitude;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final HeartwoodTreeController _treeController = HeartwoodTreeController();
  Timer? _skyTimer;
  DateTime _now = DateTime.now();

  bool _breathingOpen = false;
  bool _slipSheetOpen = false;

  @override
  void initState() {
    super.initState();
    _now = (widget.clock ?? DateTime.now)();
    widget.controller.addListener(_onControllerChanged);

    _skyTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      setState(() {
        _now = (widget.clock ?? DateTime.now)();
      });
    });
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _handleCleanTap({bool fromTreeView = false}) {
    final snap = widget.controller.snapshot;
    final wasAfterWeather = snap.firstCleanAfterWeather;
    widget.controller.logCleanToday();
    HapticFeedback.lightImpact();
    if (!fromTreeView || (wasAfterWeather && snap.weather == TreeWeather.clear)) {
      _treeController.triggerSmokeFree(
        watering: wasAfterWeather || snap.weather != TreeWeather.clear,
      );
    }
  }

  void _openBreathing() {
    if (!mounted || _breathingOpen) return;
    HapticFeedback.mediumImpact();
    _treeController.setBreathing(true);
    setState(() {
      _breathingOpen = true;
    });
  }

  Future<void> _openSlipSheet({List<DateTime> forDates = const []}) async {
    if (!mounted || _slipSheetOpen) return;
    setState(() {
      _slipSheetOpen = true;
    });
    if (widget.controller.snapshot.weather == TreeWeather.clear) {
      _treeController.setSlipDragPreview(0.65);
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.12),
      builder: (sheetContext) {
        return SlipSheet(
          controller: widget.controller,
          forDates: forDates,
          onClose: () => Navigator.of(sheetContext).pop(),
        );
      },
    );

    if (!mounted) return;
    _treeController.setSlipDragPreview(0.0);
    setState(() {
      _slipSheetOpen = false;
    });
  }

  Future<void> _openRootsSheet() async {
    if (!mounted) return;
    _treeController.setRootsOpen(true);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 280),
        pageBuilder: (_, __, ___) => RootsScreen(
          controller: widget.controller,
          clock: widget.clock,
        ),
        transitionsBuilder: (_, animation, __, child) {
          if (reducedMotion) {
            return FadeTransition(opacity: animation, child: child);
          }
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          );
        },
      ),
    );
    if (!mounted) return;
    _treeController.setRootsOpen(false);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _skyTimer?.cancel();
    _treeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snap = widget.controller.snapshot;
    final hints = widget.controller.hints;
    final settings = widget.controller.settings;

    double? lat = widget.latitude;
    double? lon = widget.longitude;
    if (lat == null && lon == null && settings.cityAirEnabled) {
      final city = cityByName(settings.cityName);
      lat = city.latitude;
      lon = city.longitude;
    }

    final sky = calculateSky(
      now: _now,
      weather: snap.weather,
      haze: snap.haze,
      latitude: lat,
      longitude: lon,
    );
    final timeOfDay = resolveTreeTimeOfDay(
      _now,
      latitude: lat,
      longitude: lon,
    );
    final renderState = treeRenderStateFromSnapshot(
      snap,
      timeOfDay: timeOfDay,
    );
    final showGapDialog =
        snap.pendingGapDays.isNotEmpty && !_breathingOpen && !_slipSheetOpen;
    final slippedToday =
        widget.controller.statusForDay(_now, _now) == DayStatus.slip;
    final treeSemanticsLabel = slippedToday
        ? 'Logged a slip today. Press and hold to breathe through a craving.'
        : 'Smoke-free today. Press and hold to breathe through a craving.';
    final useLightStatusBar = timeOfDay == TreeTimeOfDay.night ||
        timeOfDay == TreeTimeOfDay.dusk;
    final overlayStyle = (useLightStatusBar
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark)
        .copyWith(statusBarColor: Colors.transparent);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Main 2.5D tree canvas + gesture layer
          Semantics(
            button: true,
            label: treeSemanticsLabel,
            customSemanticsActions: {
              const CustomSemanticsAction(label: 'Log smoke-free day'): () =>
                  _handleCleanTap(),
              const CustomSemanticsAction(label: 'Breathe through a craving'):
                  _openBreathing,
              const CustomSemanticsAction(label: 'Log a slip'): _openSlipSheet,
              const CustomSemanticsAction(label: 'Open roots'): _openRootsSheet,
            },
            child: HeartwoodTreeView(
              state: renderState,
              controller: _treeController,
              interactive: !showGapDialog && !_breathingOpen,
              onSmokeFreeTap: () => _handleCleanTap(fromTreeView: true),
              onBreathingHold: _openBreathing,
              onSlipCommit: () => _openSlipSheet(),
              onSwipeToRoots: _openRootsSheet,
            ),
          ),

          // Top pull-down handle for logging a slip
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Center(
                child: Semantics(
                  button: true,
                  label: 'Pull down to log a slip',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: showGapDialog ? null : _openSlipSheet,
                    child: SizedBox(
                      width: 180,
                      height: 44,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: sky.hintSub.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          if (hints.showPullHint) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Pull down if you slipped',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: sky.hintSub,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // First-run top-center hints
          if (hints.anyTopHint)
            Positioned(
              top: 76,
              left: 24,
              right: 24,
              child: SafeArea(
                bottom: false,
                child: IgnorePointer(
                  child: Column(
                    children: [
                      if (hints.showTapHint)
                        Text(
                          'Tap the tree when today is smoke-free',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: sky.hintMain,
                          ),
                        ),
                      if (hints.showTapHint && hints.showHoldHint)
                        const SizedBox(height: 6),
                      if (hints.showHoldHint)
                        Text(
                          'Press and hold to breathe through a craving',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: sky.hintSub,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

          // Permanent "Roots" affordance at the bottom
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Semantics(
                button: true,
                label:
                    'Swipe up to see your roots: progress, calendar and recovery stage',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: showGapDialog ? null : _openRootsSheet,
                  child: SizedBox(
                    height: 96,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CustomPaint(
                          size: const Size(22, 12),
                          painter: _ChevronUpPainter(
                            color: HeartwoodColors.rootsHandle,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Roots',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                            color: HeartwoodColors.rootsHandle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Missing-days check-in dialog over dimmed tree
          if (showGapDialog)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: ColoredBox(
                  color: const Color(0x591E2A22),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: MissingDaysDialog(
                      days: snap.pendingGapDays,
                      onConfirmAllClean: widget.controller.confirmGapAllClean,
                      onSaveWithSlips: (marked) {
                        final dates =
                            widget.controller.resolveGapWithSlips(marked);
                        _openSlipSheet(forDates: dates);
                      },
                    ),
                  ),
                ),
              ),
            ),

          // Breathing overlay (600 ms hold)
          if (_breathingOpen)
            BreathingOverlay(
              onPassed: () {
                widget.controller.logCravingWin(usedGum: false);
                _treeController.setBreathing(false);
                _treeController.triggerBlossom();
                setState(() => _breathingOpen = false);
              },
              onUsedGum: () {
                widget.controller.logCravingWin(usedGum: true);
                _treeController.setBreathing(false);
                _treeController.triggerBlossom();
                setState(() => _breathingOpen = false);
              },
              onClose: () {
                _treeController.setBreathing(false);
                setState(() => _breathingOpen = false);
              },
            ),
        ],
      ),
      ),
    );
  }
}

class _ChevronUpPainter extends CustomPainter {
  const _ChevronUpPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(2, size.height - 2)
      ..lineTo(size.width / 2, 2)
      ..lineTo(size.width - 2, size.height - 2);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ChevronUpPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
