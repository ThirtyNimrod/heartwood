// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/theme/heartwood_theme.dart';
import 'package:heartwood_engine/heartwood_engine.dart' as eng;

/// Hidden Engine Lab screen (`docs/heartwood-engine-spec.md` §11) for
/// inspecting live `replay()` values and tuning `[modelled]` constants without
/// mutating saved history.
class EngineLabScreen extends StatelessWidget {
  const EngineLabScreen({
    super.key,
    required this.controller,
  });

  final HomeController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final c = controller.engineConstants;
        final snap = controller.engineSnapshot;

        return Scaffold(
          backgroundColor: HeartwoodColors.settingsBg,
          appBar: AppBar(
            backgroundColor: HeartwoodColors.settingsBg,
            foregroundColor: HeartwoodColors.breathingText,
            elevation: 0,
            title: const Text(
              'Engine lab',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            actions: [
              TextButton(
                onPressed: () => controller.updateEngineConstants(
                  const eng.EngineConstants.defaults(),
                ),
                child: const Text('Reset defaults'),
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Engine version: ${eng.engineVersion}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: HeartwoodColors.breathingText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (snap == null)
                          const Text(
                            'Stub demo mode active. Complete onboarding or run live mode to inspect replay() output.',
                            style: TextStyle(
                              fontSize: 13,
                              color: HeartwoodColors.hintSubDay,
                            ),
                          )
                        else ...[
                          _ReadoutRow('Mode', snap.mode.name),
                          _ReadoutRow('Weather', snap.weather.name),
                          _ReadoutRow(
                            'Vulnerability (V)',
                            snap.vulnerability.toStringAsFixed(1),
                          ),
                          _ReadoutRow(
                            'Ceiling',
                            snap.ceiling.toStringAsFixed(3),
                          ),
                          _ReadoutRow(
                            'Raw health / Health',
                            '${(snap.rawHealth * 100).toStringAsFixed(1)}% / '
                                '${(snap.health * 100).toStringAsFixed(1)}%',
                          ),
                          _ReadoutRow(
                            'Durable',
                            '${(snap.durable * 100).toStringAsFixed(1)}% '
                                '(${snap.creditedDays.toStringAsFixed(1)} d)',
                          ),
                          _ReadoutRow(
                            'Clocks (A/VF/VS/L/R)',
                            '${(snap.clocks.acute * 100).round()} / '
                                '${(snap.clocks.vascularFast * 100).round()} / '
                                '${(snap.clocks.vascularSlow * 100).round()} / '
                                '${(snap.clocks.lung * 100).round()} / '
                                '${(snap.clocks.receptor * 100).round()}',
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'MODELLED CONSTANTS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.9,
                      color: HeartwoodColors.settingsSection,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ConstantSlider(
                          label: 'durableHalfDays',
                          value: c.durableHalfDays,
                          min: 30,
                          max: 180,
                          divisions: 30,
                          onChanged: (v) => controller.updateEngineConstants(
                            c.copyWith(durableHalfDays: v),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _ConstantSlider(
                          label: 'tauSlipExcess',
                          value: c.tauSlipExcess,
                          min: 3,
                          max: 30,
                          divisions: 27,
                          onChanged: (v) => controller.updateEngineConstants(
                            c.copyWith(tauSlipExcess: v),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _ConstantSlider(
                          label: 'softCapKnee',
                          value: c.softCapKnee,
                          min: 40,
                          max: 80,
                          divisions: 8,
                          onChanged: (v) => controller.updateEngineConstants(
                            c.copyWith(softCapKnee: v),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ReadoutRow extends StatelessWidget {
  const _ReadoutRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: HeartwoodColors.hintSubDay,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: HeartwoodColors.breathingText,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConstantSlider extends StatelessWidget {
  const _ConstantSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: HeartwoodColors.breathingText,
              ),
            ),
            Text(
              value.toStringAsFixed(1),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: HeartwoodColors.primary,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          activeColor: HeartwoodColors.primary,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
