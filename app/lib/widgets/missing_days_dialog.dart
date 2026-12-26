// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/theme/heartwood_theme.dart';

/// Check-in dialog shown over a dimmed tree after a quiet gap
/// (`design/canvas/Gap.dc.html`, `docs/heartwood-ui-spec.md` §3.4).
class MissingDaysDialog extends StatefulWidget {
  const MissingDaysDialog({
    super.key,
    required this.days,
    required this.onConfirmAllClean,
    required this.onSaveWithSlips,
  });

  final List<DateTime> days;
  final VoidCallback onConfirmAllClean;
  final ValueChanged<Set<DateTime>> onSaveWithSlips;

  @override
  State<MissingDaysDialog> createState() => _MissingDaysDialogState();
}

class _MissingDaysDialogState extends State<MissingDaysDialog> {
  final Set<DateTime> _markedSlips = <DateTime>{};

  DateTime _dayKey(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context) {
    final anySlip = _markedSlips.isNotEmpty;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: 'Were these days smoke-free?',
            child: Container(
              decoration: BoxDecoration(
                color: HeartwoodColors.dialogWarmBg,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x40141E19),
                    blurRadius: 40,
                    offset: Offset(0, 16),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Welcome back',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: HeartwoodColors.gapAccent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Were these days smoke-free?',
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                        color: HeartwoodColors.breathingText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Your tree already counted them. A quick check keeps it honest.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: HeartwoodColors.hintSubDay,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final day in widget.days)
                              _GapDayRow(
                                label: formatGapDayLabel(day),
                                isSlip: _markedSlips.contains(_dayKey(day)),
                                onSetClean: () => setState(() {
                                  _markedSlips.remove(_dayKey(day));
                                }),
                                onSetSlip: () => setState(() {
                                  _markedSlips.add(_dayKey(day));
                                }),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: anySlip
                            ? () => widget.onSaveWithSlips(
                                  Set<DateTime>.unmodifiable(_markedSlips),
                                )
                            : widget.onConfirmAllClean,
                        style: FilledButton.styleFrom(
                          backgroundColor: HeartwoodColors.primary,
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: Text(
                          anySlip
                              ? 'Save, then tell me what happened'
                              : 'Yes, all smoke-free',
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Heartwood asks after 2 to 7 quiet days, depending on how recent your quit and any slips are.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: Color(0xFF6A746B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GapDayRow extends StatelessWidget {
  const _GapDayRow({
    required this.label,
    required this.isSlip,
    required this.onSetClean,
    required this.onSetSlip,
  });

  final String label;
  final bool isSlip;
  final VoidCallback onSetClean;
  final VoidCallback onSetSlip;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: HeartwoodColors.gapRowDivider),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Color(0xFF26332A),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: HeartwoodColors.gapPillTrack,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _SegmentPill(
                  label: 'Smoke-free',
                  selected: !isSlip,
                  activeBg: Colors.white,
                  activeFg: HeartwoodColors.breathingText,
                  hasShadow: !isSlip,
                  onTap: onSetClean,
                ),
                _SegmentPill(
                  label: 'I slipped',
                  selected: isSlip,
                  activeBg: HeartwoodColors.slipScar,
                  activeFg: Colors.white,
                  hasShadow: false,
                  onTap: onSetSlip,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  const _SegmentPill({
    required this.label,
    required this.selected,
    required this.activeBg,
    required this.activeFg,
    required this.hasShadow,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeBg;
  final Color activeFg;
  final bool hasShadow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            boxShadow: hasShadow
                ? const [
                    BoxShadow(
                      color: Color(0x1F000000),
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? activeFg : const Color(0xFF5D675F),
            ),
          ),
        ),
      ),
    );
  }
}
