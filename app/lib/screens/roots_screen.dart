import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:heartwood/screens/settings_screen.dart';
import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/theme/heartwood_theme.dart';
import 'package:heartwood/widgets/profile_avatar_badge.dart';
import 'package:heartwood/widgets/slip_sheet.dart';

/// Underground progress view (`design/canvas/Roots.dc.html`,
/// `docs/heartwood-ui-spec.md` §3.2).
class RootsScreen extends StatefulWidget {
  const RootsScreen({
    super.key,
    required this.controller,
    this.clock,
  });

  final HomeController controller;
  final DateTime Function()? clock;

  @override
  State<RootsScreen> createState() => _RootsScreenState();
}

class _RootsScreenState extends State<RootsScreen> {
  late DateTime _displayedMonth;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    final now = _now;
    _displayedMonth = DateTime(now.year, now.month, 1);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
        1,
      );
    });
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(controller: widget.controller),
      ),
    );
  }

  Future<void> _editCalendarDay(DateTime day, DayStatus current) async {
    if (current == DayStatus.future || current == DayStatus.beforeQuit) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: HeartwoodColors.rootsCardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  formatDayMonth(day),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: HeartwoodColors.rootsHeading,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Edit this day in your log. Your tree updates from your history.',
                  style: TextStyle(
                    fontSize: 14,
                    color: HeartwoodColors.rootsMuted,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () {
                      widget.controller.setCalendarDayStatus(
                        day,
                        isSlip: false,
                        today: _now,
                      );
                      Navigator.of(sheetCtx).pop();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: HeartwoodColors.rootsCalendarClean,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('Smoke-free'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () {
                      widget.controller.setCalendarDayStatus(
                        day,
                        isSlip: true,
                        today: _now,
                      );
                      Navigator.of(sheetCtx).pop();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: HeartwoodColors.rootsHeading,
                      backgroundColor: current == DayStatus.slip
                          ? HeartwoodColors.slipScar
                          : Colors.transparent,
                      side: const BorderSide(color: HeartwoodColors.slipScar),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('I slipped'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: TextButton(
                    onPressed: () {
                      Navigator.of(sheetCtx).pop();
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (slipCtx) => SlipSheet(
                          controller: widget.controller,
                          forDates: [day],
                          onClose: () => Navigator.of(slipCtx).pop(),
                        ),
                      );
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: HeartwoodColors.accentHeartwood,
                    ),
                    child: const Text('Log slip details'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final snap = widget.controller.snapshot;
        final settings = widget.controller.settings;
        final now = _now;
        final quitAt = snap.quitAt ??
            now.subtract(Duration(days: math.max(0, snap.daysSinceQuit)));
        final elapsed = now.difference(quitAt).isNegative
            ? Duration(days: snap.daysSinceQuit)
            : now.difference(quitAt);

        final ladder = buildMilestoneLadder(elapsed);
        final summary = milestoneSummary(ladder, elapsed);
        final clocks = widget.controller.recoveryClocks;
        final craving = cravingCardCopy(snap.cravingBand, snap.blossoms);
        final ageCard = lifeYearsCardForAge(snap.ageAtQuit);

        final notSmoked = (snap.daysClean * snap.cigsPerDay).round();
        final moneyKept = (notSmoked * snap.pricePerCig).round();
        final durablePct = (snap.durable.clamp(0.0, 1.0) * 100).round();

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
          ),
          child: Scaffold(
          backgroundColor: HeartwoodColors.soilDark,
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Top soil banner with roots illustration, Back & Settings
                Container(
                  height: 150 + MediaQuery.paddingOf(context).top,
                  color: HeartwoodColors.soilBand,
                  child: Stack(
                    children: [
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: MediaQuery.paddingOf(context).top + 24,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0x66000000),
                                Color(0x00000000),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SafeArea(
                        bottom: false,
                        child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _RootsBannerPainter(),
                          ),
                        ),
                        Align(
                          alignment: Alignment.topCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Semantics(
                              button: true,
                              label: 'Back to the tree',
                              child: InkWell(
                                onTap: () => Navigator.of(context).pop(),
                                borderRadius: BorderRadius.circular(20),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minWidth: 140,
                                    minHeight: 44,
                                  ),
                                  child: const Column(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      _ChevronDownIcon(),
                                      SizedBox(height: 4),
                                      Text(
                                        'Back to the tree',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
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
                        Positioned(
                          top: 6,
                          right: 10,
                          child: Semantics(
                            button: true,
                            label: 'Settings',
                            child: IconButton(
                              onPressed: _openSettings,
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              icon: const Icon(
                                Icons.settings_outlined,
                                color: HeartwoodColors.rootsHandle,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Padding(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 2. Header
                      Builder(
                        builder: (context) {
                          final displayName =
                              widget.controller.settings.displayName.trim();
                          final heading = displayName.isEmpty
                              ? 'Your roots'
                              : "$displayName's roots";
                          return Row(
                            children: [
                              if (displayName.isNotEmpty) ...[
                                ProfileAvatarBadge(
                                  avatar: widget.controller.settings.avatar,
                                  size: 36,
                                  selected: true,
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: Text(
                                  heading,
                                  style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w700,
                                    color: HeartwoodColors.rootsHeading,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${snap.daysSinceQuit} days since you quit on ${formatDayMonth(quitAt)}. '
                        '${snap.daysClean} of them smoke-free, and ${snap.currentRun} in a row right now.',
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: HeartwoodColors.rootsMuted,
                        ),
                      ),
                      const SizedBox(height: 22),

                      // 3. Where you are now
                      _RootsCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'WHERE YOU ARE NOW',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                                color: HeartwoodColors.accentHeartwood,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              summary.current.title,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: HeartwoodColors.rootsHeading,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              summary.current.description,
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.55,
                                color: HeartwoodColors.rootsBody,
                              ),
                            ),
                            if (summary.next != null &&
                                summary.nextCountdown != null) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.only(top: 10),
                                decoration: const BoxDecoration(
                                  border: Border(
                                    top: BorderSide(
                                      color: HeartwoodColors.rootsDivider,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Next: ${summary.next!.title}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: HeartwoodColors.rootsMuted,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      summary.nextCountdown!,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: HeartwoodColors.rootsHandle,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),

                      // 4. Your heartwood
                      _RootsCard(
                        child: Row(
                          children: [
                            SizedBox(
                              width: 84,
                              height: 84,
                              child: CustomPaint(
                                painter: _HeartwoodRingPainter(
                                  fraction: snap.durable,
                                ),
                                child: Center(
                                  child: Text(
                                    '$durablePct%',
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      color: HeartwoodColors.rootsHeading,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Your heartwood',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: HeartwoodColors.rootsHeading,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'It remembers ${snap.creditedDays} smoke-free days. '
                                    'A slip takes only a day or two off; it never starts over.',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      height: 1.5,
                                      color: HeartwoodColors.rootsBody,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),

                      // 5. How your body is recovering (5 bars)
                      const Text(
                        'How your body is recovering',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: HeartwoodColors.rootsHeading,
                        ),
                      ),
                      const SizedBox(height: 14),
                      for (var i = 0; i < clocks.length; i++) ...[
                        if (i > 0) const SizedBox(height: 14),
                        _RecoveryClockRow(item: clocks[i]),
                      ],
                      const SizedBox(height: 22),

                      // 6. Cravings
                      _RootsCard(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(
                              width: 36,
                              height: 36,
                              child: CustomPaint(painter: _WindIconPainter()),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    craving.title,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: HeartwoodColors.rootsHeading,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    craving.subtitle,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      height: 1.5,
                                      color: HeartwoodColors.rootsBody,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),

                      // 7. Calendar
                      _buildCalendarSection(now),
                      const SizedBox(height: 22),

                      // 8. 2x2 Counters
                      _buildCountersGrid(
                        notSmoked: notSmoked,
                        moneyKept: moneyKept,
                        currency: snap.currencySymbol,
                        longestRun: snap.longestRun,
                        blossoms: snap.blossoms,
                      ),
                      const SizedBox(height: 22),

                      // 9. Recovery milestones
                      const Text(
                        'Recovery milestones',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: HeartwoodColors.rootsHeading,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final rung in ladder) _MilestoneRow(rung: rung),
                      const SizedBox(height: 22),

                      // 10. Quitting at your age (L12)
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: HeartwoodColors.rootsAgeCardBg,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ageCard.title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: HeartwoodColors.rootsAgeTitle,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              ageCard.body,
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.55,
                                color: HeartwoodColors.rootsAgeBody,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              ageCard.source,
                              style: const TextStyle(
                                fontSize: 11,
                                color: HeartwoodColors.rootsAgeSource,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 11. City air (only when enabled in Settings)
                      if (settings.cityAirEnabled) ...[
                        const SizedBox(height: 22),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: HeartwoodColors.rootsDivider,
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Estimated city air: ${hazeLabel(snap.haze)}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: HeartwoodColors.rootsHeading,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${settings.cityName}, about ${settings.cityPm25} µg/m³ PM2.5 outdoors'
                                '${(settings.airPurifier || settings.n95Mask) ? " (${settings.effectiveCityPm25} µg/m³ effective)" : ""} this week. '
                                'This explains a tight chest or cough; it never changes your progress.',
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.5,
                                  color: HeartwoodColors.rootsMuted,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                switch (settings.airSource) {
                                  'fetched' =>
                                    'Open-Meteo · Copernicus CAMS model estimate',
                                  'manual' => 'Manual air reading',
                                  _ => 'Built-in seasonal city estimate',
                                },
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: HeartwoodColors.rootsSource,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),

                      // 12. Disclaimer
                      const Text(
                        "Heartwood shows research-based estimates for most people. It isn't a medical test or a substitute for a doctor.",
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: HeartwoodColors.rootsDisclaimer,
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

  Widget _buildCalendarSection(DateTime now) {
    final firstOfMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month, 1);
    final daysInMonth =
        DateTime(_displayedMonth.year, _displayedMonth.month + 1, 0).day;
    final leadingBlanks = firstOfMonth.weekday - 1; // Monday = 1
    final todayDay = DateTime(now.year, now.month, now.day);
    final totalCells = leadingBlanks + daysInMonth;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  formatMonthYear(_displayedMonth),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: HeartwoodColors.rootsHeading,
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  onPressed: () => _shiftMonth(-1),
                  constraints:
                      const BoxConstraints(minWidth: 44, minHeight: 44),
                  icon: const Icon(
                    Icons.chevron_left,
                    color: HeartwoodColors.rootsMuted,
                  ),
                  tooltip: 'Previous month',
                ),
                IconButton(
                  onPressed: () => _shiftMonth(1),
                  constraints:
                      const BoxConstraints(minWidth: 44, minHeight: 44),
                  icon: const Icon(
                    Icons.chevron_right,
                    color: HeartwoodColors.rootsMuted,
                  ),
                  tooltip: 'Next month',
                ),
              ],
            ),
            const Text(
              'Tap a day to edit it',
              style: TextStyle(
                fontSize: 12,
                color: HeartwoodColors.rootsSubtle,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final w in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(
                child: Text(
                  w,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: HeartwoodColors.rootsSubtle,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: totalCells,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            mainAxisExtent: 44,
          ),
          itemBuilder: (context, index) {
            if (index < leadingBlanks) {
              return const SizedBox.shrink();
            }
            final dayNum = index - leadingBlanks + 1;
            final date = DateTime(
              _displayedMonth.year,
              _displayedMonth.month,
              dayNum,
            );
            final status = widget.controller.statusForDay(date, now);
            final isToday = date == todayDay;

            final Color bg;
            final Color fg;
            Border? border;

            switch (status) {
              case DayStatus.slip:
                bg = HeartwoodColors.slipScar;
                fg = HeartwoodColors.rootsHeading;
              case DayStatus.future:
              case DayStatus.beforeQuit:
                bg = Colors.transparent;
                fg = HeartwoodColors.rootsCalendarFuture;
              case DayStatus.cleanAssumed:
                bg = Colors.transparent;
                fg = HeartwoodColors.textOnSoil;
                border = Border.all(
                  color: HeartwoodColors.rootsCalendarClean,
                  width: 1.5,
                );
              case DayStatus.cleanConfirmed:
                bg = HeartwoodColors.rootsCalendarClean;
                fg = const Color(0xFFF4F8EF);
            }

            if (isToday) {
              border = Border.all(
                color: HeartwoodColors.accentHeartwood,
                width: 2,
              );
            }

            final editable = status != DayStatus.future &&
                status != DayStatus.beforeQuit;

            return InkWell(
              onTap: editable ? () => _editCalendarDay(date, status) : null,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                  border: border,
                ),
                alignment: Alignment.center,
                child: Text(
                  '$dayNum',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        const Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            _LegendItem(
              color: HeartwoodColors.rootsCalendarClean,
              outlined: false,
              label: 'Smoke-free',
            ),
            _LegendItem(
              color: HeartwoodColors.rootsCalendarClean,
              outlined: true,
              label: 'Not logged, counted as smoke-free',
            ),
            _LegendItem(
              color: HeartwoodColors.slipScar,
              outlined: false,
              label: 'Slip',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCountersGrid({
    required int notSmoked,
    required int moneyKept,
    required String currency,
    required int longestRun,
    required int blossoms,
  }) {
    final items = [
      (formatGroupedInt(notSmoked), 'cigarettes not smoked'),
      ('$currency${formatGroupedInt(moneyKept)}', 'kept in your pocket'),
      (
        longestRun == 1 ? '$longestRun day' : '$longestRun days',
        'longest smoke-free run',
      ),
      ('$blossoms', blossoms == 1 ? 'craving beaten' : 'cravings beaten'),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 86,
      ),
      itemBuilder: (context, index) {
        final (val, label) = items[index];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: HeartwoodColors.rootsCardBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                val,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: HeartwoodColors.rootsHeading,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: HeartwoodColors.rootsMuted,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RootsCard extends StatelessWidget {
  const _RootsCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: HeartwoodColors.rootsCardBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    );
  }
}

class _RecoveryClockRow extends StatelessWidget {
  const _RecoveryClockRow({required this.item});

  final RecoveryClockItem item;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                item.name,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: HeartwoodColors.textOnSoil,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${item.percent}%',
              style: const TextStyle(
                fontSize: 14,
                color: HeartwoodColors.rootsMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: item.fraction.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: HeartwoodColors.rootsTrack,
            valueColor:
                const AlwaysStoppedAnimation<Color>(HeartwoodColors.rootsBarFill),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          item.note,
          style: const TextStyle(
            fontSize: 12,
            color: HeartwoodColors.rootsSubtle,
          ),
        ),
      ],
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({required this.rung});

  final MilestoneRung rung;

  @override
  Widget build(BuildContext context) {
    final isLater = rung.status == MilestoneStatus.later;
    final Widget dot = switch (rung.status) {
      MilestoneStatus.reached => Container(
          width: 22,
          height: 22,
          decoration: const BoxDecoration(
            color: HeartwoodColors.rootsBarFill,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Text(
            '✓',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF22301B),
            ),
          ),
        ),
      MilestoneStatus.now => Container(
          width: 22,
          height: 22,
          decoration: const BoxDecoration(
            color: HeartwoodColors.accentHeartwood,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Text(
            '•',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: HeartwoodColors.soilDark,
            ),
          ),
        ),
      MilestoneStatus.later => Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0xFF6A5A4C),
              width: 1.5,
            ),
          ),
        ),
    };

    return Opacity(
      opacity: isLater ? 0.72 : 1.0,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: HeartwoodColors.rootsTrack),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            dot,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rung.when,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: HeartwoodColors.accentHeartwood,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    rung.description,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: HeartwoodColors.textOnSoil,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    rung.sourceLabel,
                    style: const TextStyle(
                      fontSize: 11,
                      color: HeartwoodColors.rootsSource,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.outlined,
    required this.label,
  });

  final Color color;
  final bool outlined;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: outlined ? Colors.transparent : color,
            borderRadius: BorderRadius.circular(4),
            border: outlined ? Border.all(color: color, width: 1.5) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: HeartwoodColors.rootsMuted,
          ),
        ),
      ],
    );
  }
}

class _ChevronDownIcon extends StatelessWidget {
  const _ChevronDownIcon();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(22, 12),
      painter: _ChevronDownPainter(),
    );
  }
}

class _ChevronDownPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = HeartwoodColors.rootsHandle
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(2, 2)
      ..lineTo(size.width / 2, size.height - 2)
      ..lineTo(size.width - 2, 2);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RootsBannerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 390.0;
    final sy = size.height / 150.0;
    canvas.save();
    canvas.scale(sx, sy);

    void drawRoot(Path path, Color color, double width) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round,
      );
    }

    drawRoot(
      Path()
        ..moveTo(195, 0)
        ..quadraticBezierTo(170, 40, 120, 70)
        ..quadraticBezierTo(80, 95, 40, 120),
      const Color(0xFF6B5444),
      5.0,
    );
    drawRoot(
      Path()
        ..moveTo(195, 0)
        ..quadraticBezierTo(220, 50, 270, 80)
        ..quadraticBezierTo(315, 105, 360, 130),
      const Color(0xFF6B5444),
      4.5,
    );
    drawRoot(
      Path()
        ..moveTo(195, 0)
        ..quadraticBezierTo(196, 60, 186, 110)
        ..quadraticBezierTo(192, 130, 200, 150),
      const Color(0xFF7A6150),
      7.0,
    );
    drawRoot(
      Path()
        ..moveTo(150, 50)
        ..quadraticBezierTo(120, 80, 90, 82),
      const Color(0xFF5E4A3C),
      2.5,
    );
    drawRoot(
      Path()
        ..moveTo(245, 55)
        ..quadraticBezierTo(270, 100, 300, 105),
      const Color(0xFF5E4A3C),
      2.5,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HeartwoodRingPainter extends CustomPainter {
  const _HeartwoodRingPainter({required this.fraction});

  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const radius = 34.0;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = HeartwoodColors.rootsDivider
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.0,
    );

    final sweep = 2.0 * math.pi * fraction.clamp(0.0, 1.0);
    if (sweep > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..color = HeartwoodColors.accentHeartwood
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9.0
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HeartwoodRingPainter oldDelegate) {
    return oldDelegate.fraction != fraction;
  }
}

class _WindIconPainter extends CustomPainter {
  const _WindIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = HeartwoodColors.accentHeartwood
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(4, 12)
      ..lineTo(22, 12)
      ..arcToPoint(const Offset(17, 7), radius: const Radius.circular(5), clockwise: false)
      ..moveTo(4, 20)
      ..lineTo(28, 20)
      ..arcToPoint(const Offset(23, 25), radius: const Radius.circular(5))
      ..moveTo(4, 28)
      ..lineTo(16, 28);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
