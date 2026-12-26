import 'package:flutter/foundation.dart';
import 'package:heartwood/state/tree_snapshot.dart';

/// Substance logged for a slip (`docs/heartwood-engine-spec.md` §5.2 &
/// `design/canvas/Slip.dc.html`).
enum SlipKind {
  cigarette,
  bidi,
  vape,
  hookah,
  joint,
  other;

  String get label => switch (this) {
        SlipKind.cigarette => 'Cigarette',
        SlipKind.bidi => 'Bidi',
        SlipKind.vape => 'Vape',
        SlipKind.hookah => 'Hookah',
        SlipKind.joint => 'Joint',
        SlipKind.other => 'Other',
      };

  /// Nicotine dose in cigarette equivalents (`docs/heartwood-engine-spec.md` §5.2).
  double get nicotineDose => switch (this) {
        SlipKind.cigarette => 1.0,
        SlipKind.bidi => 1.0,
        SlipKind.vape => 1.0,
        SlipKind.hookah => 1.5,
        SlipKind.joint => 0.0,
        SlipKind.other => 1.0,
      };

  /// Smoke / airway-irritation dose in cigarette equivalents (§5.2).
  double get smokeDose => switch (this) {
        SlipKind.cigarette => 1.0,
        SlipKind.bidi => 1.5,
        SlipKind.vape => 0.1,
        SlipKind.hookah => 10.0,
        SlipKind.joint => 4.0,
        SlipKind.other => 1.0,
      };
}

/// Rough amount logged for a slip (`docs/heartwood-engine-spec.md` §5.2).
enum SlipAmount {
  drag,
  one,
  few,
  lot;

  String get label => switch (this) {
        SlipAmount.drag => 'A drag',
        SlipAmount.one => 'One',
        SlipAmount.few => 'A few',
        SlipAmount.lot => 'A lot',
      };

  /// Dose multiplier (`docs/heartwood-engine-spec.md` §5.2).
  double get multiplier => switch (this) {
        SlipAmount.drag => 0.13,
        SlipAmount.one => 1.0,
        SlipAmount.few => 3.0,
        SlipAmount.lot => 10.0,
      };
}

/// A logged slip event.
@immutable
class SlipRecord {
  const SlipRecord({
    required this.at,
    required this.kind,
    required this.amount,
    this.note,
  });

  final DateTime at;
  final SlipKind kind;
  final SlipAmount amount;
  final String? note;

  double get nicotine => kind.nicotineDose * amount.multiplier;
  double get smoke => kind.smokeDose * amount.multiplier;
  double get vascularDose => smoke + 0.5 * nicotine;
}

/// Formats a local calendar date as `'Saturday 19 Dec'` without `intl`.
String formatGapDayLabel(DateTime date) {
  const weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${weekdays[date.weekday - 1]} ${date.day} ${months[date.month - 1]}';
}

/// Evidence-backed support copy shown on Sheet 2 after logging a slip
/// (`docs/heartwood-ui-spec.md` §3.3.1 & `design/canvas/Slip.dc.html`).
@immutable
class SlipSupportCopy {
  const SlipSupportCopy({
    required this.weatherLabel,
    required this.headline,
    required this.body,
    required this.planTitle,
    required this.planSteps,
    this.closingNote,
  });

  final String weatherLabel;
  final String headline;
  final List<String> body;
  final String planTitle;
  final List<String> planSteps;
  final String? closingNote;
}

/// Returns the non-shaming support copy for [weather], [daysClean], and
/// [daysSinceQuit] per `docs/heartwood-ui-spec.md` §3.3.1.
SlipSupportCopy supportCopyFor({
  required TreeWeather weather,
  required int daysClean,
  required int daysSinceQuit,
}) {
  final n = daysClean < 0 ? 0 : daysClean;
  final t = daysSinceQuit < 0 ? 0 : daysSinceQuit;
  final dayWord = n == 1 ? '1 smoke-free day' : '$n smoke-free days';

  switch (weather) {
    case TreeWeather.clear:
    case TreeWeather.passingShower:
      return SlipSupportCopy(
        weatherLabel: 'A passing shower',
        headline: "You've had $dayWord. That person is still here.",
        body: const [
          'Your body clears most of this within about three days, and your tree looks like itself again soon after.',
          "Most slips don't turn into a full relapse. What you do in the next few hours matters most.",
        ],
        planTitle: 'For the next 24 hours',
        planSteps: const [
          'Get rid of anything left over.',
          "Tell one person you're back on track.",
          'If a craving comes, press and hold your tree.',
        ],
      );
    case TreeWeather.downpour:
      return SlipSupportCopy(
        weatherLabel: 'A downpour',
        headline: "That was a heavy one. It doesn't undo $dayWord.",
        body: const [
          'Your lungs and blood vessels took a real hit. Your body starts clearing it right away, and most of it settles within about two weeks.',
          'Was it a party, a drink, a hard day? A note about it helps you plan around it next time.',
        ],
        planTitle: 'Tonight and tomorrow',
        planSteps: const [
          'Throw out anything left over, lighters too.',
          'Drink some water and get some sleep.',
          'Tomorrow, tap your tree. The first clean day after rain glows brighter.',
        ],
      );
    case TreeWeather.earlyStorm:
      return SlipSupportCopy(
        weatherLabel: 'An early storm',
        headline:
            "Day $t, and you're still here. Let's get through the next few days together.",
        body: const [
          "The first two weeks are the hardest part of quitting, and a slip now makes cravings louder for the next few weeks. That's nicotine, not weakness, and it settles.",
        ],
        planTitle: 'Tonight and tomorrow',
        planSteps: const [
          'Get rid of every cigarette, lighter and ashtray within reach.',
          'Tell one person: "I slipped, and I\'m still quitting."',
          'When a craving comes, press and hold your tree, or get moving: a few minutes of walking eases it.',
          'Nicotine gum or patches make quitting about 1.5 times as likely to work. Use them as directed.',
          'A doctor or a local quit service can add medicine and coaching.',
        ],
        closingNote: 'Each clean day calms the storm a little.',
      );
    case TreeWeather.buildingWind:
      return SlipSupportCopy(
        weatherLabel: 'Building wind',
        headline: "A few slips close together. You haven't lost what you built.",
        body: [
          "You've had $dayWord since you quit. That person is still here.",
          "Slips close together can make each craving stronger than the last. This is the pattern to break now, while it's still small.",
        ],
        planTitle: 'Break the pattern this week',
        planSteps: const [
          'Look at your recent slips in your roots. Same time, place or people?',
          'Change one of those for the next 7 days.',
          'Keep nothing to smoke at home, and stop carrying a lighter.',
          'Nicotine gum or patches take the edge off cravings. Use them as directed.',
          "It's a good time to ask a doctor or a quit service about stronger help.",
        ],
        closingNote: 'Seven clean days in a row and the wind drops.',
      );
    case TreeWeather.longWinter:
      return const SlipSupportCopy(
        weatherLabel: 'A long winter',
        headline:
            'Your tree is resting, not gone. Everything it grew is still here.',
        body: [
          'Most people who quit smoke again at some point. It is part of how quitting usually goes, not the end of it.',
          "When you're ready, your tree is ready too.",
        ],
        planTitle: "When you're ready",
        planSteps: [
          'Pick a day to stop again. It can be today.',
          'On that day, tap your tree. It grows again from right where it is.',
          'Think about what could help this time: gum or patches, a doctor, or telling someone.',
        ],
        closingNote:
            'Spring starts with one clean day. After 14 in a row, the winter lifts.',
      );
  }
}
