// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/theme/heartwood_theme.dart';

/// Two-step bottom sheet for logging a slip and showing non-shaming,
/// weather-matched recovery support (`design/canvas/Slip.dc.html`,
/// `docs/heartwood-ui-spec.md` §3.3).
class SlipSheet extends StatefulWidget {
  const SlipSheet({
    super.key,
    required this.controller,
    required this.onClose,
    this.forDates = const [],
  });

  final HomeController controller;
  final List<DateTime> forDates;
  final VoidCallback onClose;

  @override
  State<SlipSheet> createState() => _SlipSheetState();
}

class _SlipSheetState extends State<SlipSheet> {
  late SlipKind _kind;
  SlipAmount _amount = SlipAmount.one;
  final TextEditingController _noteController = TextEditingController();
  int _dateIndex = 0;
  SlipSupportCopy? _supportCopy;

  @override
  void initState() {
    super.initState();
    _kind = widget.controller.snapshot.defaultSlipKind;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _submitSlip() {
    final currentDate = widget.forDates.isNotEmpty
        ? widget.forDates[_dateIndex]
        : null;

    final weather = widget.controller.logSlip(
      kind: _kind,
      amount: _amount,
      note: _noteController.text,
      at: currentDate,
    );

    if (_dateIndex + 1 < widget.forDates.length) {
      setState(() {
        _dateIndex += 1;
        _kind = widget.controller.snapshot.defaultSlipKind;
        _amount = SlipAmount.one;
        _noteController.clear();
      });
      return;
    }

    final snap = widget.controller.snapshot;
    setState(() {
      _supportCopy = supportCopyFor(
        weather: weather,
        daysClean: snap.daysClean,
        daysSinceQuit: snap.daysSinceQuit,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: const BoxDecoration(
          color: HeartwoodColors.sheetWarmBg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          boxShadow: [
            BoxShadow(
              color: Color(0x2E141E19),
              blurRadius: 30,
              offset: Offset(0, -8),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(22, 14, 22, 24 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: HeartwoodColors.sheetDragPill,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_supportCopy == null)
                  _buildAskingStep()
                else
                  _buildSupportStep(_supportCopy!),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAskingStep() {
    final currentDate = widget.forDates.isNotEmpty
        ? widget.forDates[_dateIndex]
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (currentDate != null) ...[
          Text(
            formatGapDayLabel(currentDate),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: HeartwoodColors.gapAccent,
            ),
          ),
          const SizedBox(height: 4),
        ],
        const Text(
          "It's okay. Let's get back up.",
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingText,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          "Logging it honestly is part of quitting. Nothing you've grown will disappear.",
          style: TextStyle(
            fontSize: 14,
            height: 1.5,
            color: HeartwoodColors.hintSubDay,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'What was it?',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingBody,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final kind in SlipKind.values)
              _SelectableChip(
                label: kind.label,
                selected: _kind == kind,
                onTap: () => setState(() => _kind = kind),
              ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'Roughly how much?',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingBody,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < SlipAmount.values.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _SelectableChip(
                  label: SlipAmount.values[i].label,
                  selected: _amount == SlipAmount.values[i],
                  compact: true,
                  onTap: () => setState(() => _amount = SlipAmount.values[i]),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'What was happening? (optional)',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingBody,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _noteController,
          textInputAction: TextInputAction.done,
          style: const TextStyle(
            fontSize: 14,
            color: Color(0xFF1E2A22),
          ),
          decoration: InputDecoration(
            hintText: 'Stressful call, a party, after a drink…',
            hintStyle: const TextStyle(
              fontSize: 14,
              color: Color(0xFF7B857D),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: HeartwoodColors.chipBorder,
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: HeartwoodColors.primary,
                width: 1.8,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: _submitSlip,
            style: FilledButton.styleFrom(
              backgroundColor: HeartwoodColors.primary,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Log it and keep going'),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: SizedBox(
            height: 44,
            child: TextButton(
              onPressed: widget.onClose,
              style: TextButton.styleFrom(
                foregroundColor: HeartwoodColors.primary,
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Not now, back to my tree'),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSupportStep(SlipSupportCopy copy) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          copy.weatherLabel.toUpperCase(),
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.9,
            color: HeartwoodColors.weatherOverline,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          copy.headline,
          style: const TextStyle(
            fontSize: 22,
            height: 1.3,
            fontWeight: FontWeight.w700,
            color: HeartwoodColors.breathingText,
          ),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < copy.body.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          Text(
            copy.body[i],
            style: const TextStyle(
              fontSize: 14,
              height: 1.55,
              color: Color(0xFF3D4A40),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                copy.planTitle,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: HeartwoodColors.breathingBody,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < copy.planSteps.length; i++) ...[
                if (i > 0) const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 20,
                      child: Text(
                        '${i + 1}.',
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF3D4A40),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        copy.planSteps[i],
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: Color(0xFF3D4A40),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (copy.closingNote != null) ...[
          const SizedBox(height: 12),
          Text(
            copy.closingNote!,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: HeartwoodColors.primary,
            ),
          ),
        ],
        const SizedBox(height: 14),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: widget.onClose,
            style: FilledButton.styleFrom(
              backgroundColor: HeartwoodColors.primary,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Back to my tree'),
          ),
        ),
      ],
    );
  }
}

class _SelectableChip extends StatelessWidget {
  const _SelectableChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? HeartwoodColors.primary : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected
                ? HeartwoodColors.primary
                : HeartwoodColors.chipBorder,
            width: 1.5,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 16),
              child: Center(
                widthFactor: compact ? null : 1.0,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? Colors.white
                        : HeartwoodColors.chipOffText,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
