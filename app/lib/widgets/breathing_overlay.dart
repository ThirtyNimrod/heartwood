// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:heartwood/theme/heartwood_theme.dart';

/// Full-screen breathing overlay opened on 600 ms press-and-hold of the tree
/// (`docs/heartwood-ui-spec.md` §3.1 & §3.3.1).
class BreathingOverlay extends StatefulWidget {
  const BreathingOverlay({
    super.key,
    required this.onPassed,
    required this.onUsedGum,
    required this.onClose,
  });

  final VoidCallback onPassed;
  final VoidCallback onUsedGum;
  final VoidCallback onClose;

  @override
  State<BreathingOverlay> createState() => _BreathingOverlayState();
}

class _BreathingOverlayState extends State<BreathingOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (reducedMotion) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    return ColoredBox(
      color: HeartwoodColors.breathingOverlayBg,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 32).clamp(0.0, double.infinity),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final v = _controller.value;
                    final isInhale = !reducedMotion && v < 0.4;
                    final double scale;
                    if (reducedMotion) {
                      scale = 1.0;
                    } else if (v < 0.4) {
                      final t = Curves.easeInOut.transform(v / 0.4);
                      scale = 0.78 + (1.12 - 0.78) * t;
                    } else {
                      final t = Curves.easeInOut.transform((v - 0.4) / 0.6);
                      scale = 1.12 - (1.12 - 0.78) * t;
                    }

                    return SizedBox(
                      width: 240,
                      height: 240,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Transform.scale(
                            scale: scale,
                            child: Container(
                              width: 240,
                              height: 240,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: HeartwoodColors.breathingRingFill,
                                border: Border.all(
                                  color: HeartwoodColors.breathingRingStroke,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                          Text(
                            isInhale ? 'Breathe in…' : '…and out',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: HeartwoodColors.breathingText,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 22),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: const Text(
                    "Cravings come and go, even when this one feels like it won't. "
                    'Breathe with the circle, or get up and move: a few minutes of '
                    'walking eases a craving.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.5,
                      color: HeartwoodColors.breathingBody,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: widget.onPassed,
                        style: FilledButton.styleFrom(
                          backgroundColor: HeartwoodColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('It passed'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: widget.onClose,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: HeartwoodColors.primary,
                          side: const BorderSide(
                            color: HeartwoodColors.primary,
                            width: 1.5,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('Close'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 44,
                  child: TextButton(
                    onPressed: widget.onUsedGum,
                    style: TextButton.styleFrom(
                      foregroundColor: HeartwoodColors.primary,
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                    child: const Text('I used nicotine gum instead'),
                  ),
                ),
              ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
