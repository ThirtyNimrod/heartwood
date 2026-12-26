import 'package:flutter/foundation.dart';
import 'package:heartwood/state/tree_snapshot.dart';

/// Calendar status for a single local day in the Roots view.
enum DayStatus {
  beforeQuit,
  cleanConfirmed,
  cleanAssumed,
  slip,
  future,
}

/// Progress state for a rung on the recovery milestone ladder.
enum MilestoneStatus { reached, now, later }

/// One of the 5 physiological recovery clocks (`docs/heartwood-engine-spec.md` §5.1).
@immutable
class RecoveryClockItem {
  const RecoveryClockItem({
    required this.name,
    required this.fraction,
    required this.note,
  });

  final String name;
  final double fraction;
  final String note;

  int get percent => (fraction.clamp(0.0, 1.0) * 100).round();
}

/// A single rung on the recovery milestone ladder (`docs/heartwood-engine-spec.md` §6.3).
@immutable
class MilestoneRung {
  const MilestoneRung({
    required this.when,
    required this.title,
    required this.description,
    required this.sourceLabel,
    required this.thresholdHours,
    required this.status,
  });

  final String when;
  final String title;
  final String description;
  final String sourceLabel;
  final int thresholdHours;
  final MilestoneStatus status;
}

class _RungSpec {
  const _RungSpec({
    required this.when,
    required this.title,
    required this.description,
    required this.sourceLabel,
    required this.thresholdHours,
  });

  final String when;
  final String title;
  final String description;
  final String sourceLabel;
  final int thresholdHours;
}

const List<_RungSpec> _kRungSpecs = [
  _RungSpec(
    when: 'Within about an hour',
    title: 'Heart rate and artery squeeze eased',
    description:
        'The heart-rate surge and artery squeeze from the last smoke eased.',
    sourceLabel: 'From studies',
    thresholdHours: 1,
  ),
  _RungSpec(
    when: '12 to 15 hours',
    title: 'Carbon monoxide mostly cleared',
    description: 'Most of the carbon monoxide left your blood.',
    sourceLabel: 'From studies',
    thresholdHours: 12,
  ),
  _RungSpec(
    when: 'Week 1',
    title: 'Heart rate calmer; withdrawal peaking',
    description:
        'Daytime heart rate about 7 beats a minute lower. Withdrawal peaked.',
    sourceLabel: 'From studies',
    thresholdHours: 7 * 24,
  ),
  _RungSpec(
    when: 'Weeks 1 to 2',
    title: 'Your airways are waking up',
    description: 'Coughing or cold-like symptoms: your airways waking up.',
    sourceLabel: 'From studies',
    thresholdHours: 10 * 24,
  ),
  _RungSpec(
    when: 'Weeks 3 to 12',
    title: 'Your nicotine receptors are resetting',
    description:
        "For most people, the brain's nicotine receptors return to non-smoker levels between week 3 and week 12. Cravings get quieter as they do.",
    sourceLabel: 'From studies',
    thresholdHours: 21 * 24,
  ),
  _RungSpec(
    when: 'Week 4',
    title: 'Withdrawal symptoms mostly gone',
    description:
        'Irritability, restlessness, and sleep disruption have faded for most people by the end of week 4.',
    sourceLabel: 'From studies',
    thresholdHours: 28 * 24,
  ),
  _RungSpec(
    when: 'Year 1',
    title: 'Lungs and arteries measurably stronger',
    description:
        'Lungs have had their main boost; most symptoms settled; arteries measurably better.',
    sourceLabel: 'From studies',
    thresholdHours: 365 * 24,
  ),
  _RungSpec(
    when: 'Years 10 to 15',
    title: 'Long-term risks halved or near baseline',
    description:
        'Added lung-cancer risk halved; heart risk close to never-smokers.',
    sourceLabel: 'From studies',
    thresholdHours: 3650 * 24,
  ),
];

/// Builds the recovery milestone ladder for [elapsed] since quit or last slip.
List<MilestoneRung> buildMilestoneLadder(Duration elapsed) {
  final elapsedHours = elapsed.inHours < 0 ? 0 : elapsed.inHours;
  var activeIndex = 0;
  for (var i = 0; i < _kRungSpecs.length; i++) {
    if (elapsedHours >= _kRungSpecs[i].thresholdHours) {
      activeIndex = i;
    } else {
      break;
    }
  }

  return [
    for (var i = 0; i < _kRungSpecs.length; i++)
      MilestoneRung(
        when: _kRungSpecs[i].when,
        title: _kRungSpecs[i].title,
        description: _kRungSpecs[i].description,
        sourceLabel: _kRungSpecs[i].sourceLabel,
        thresholdHours: _kRungSpecs[i].thresholdHours,
        status: i < activeIndex
            ? MilestoneStatus.reached
            : (i == activeIndex ? MilestoneStatus.now : MilestoneStatus.later),
      ),
  ];
}

/// Returns the active milestone, optional next milestone, and human countdown.
({MilestoneRung current, MilestoneRung? next, String? nextCountdown})
    milestoneSummary(List<MilestoneRung> ladder, Duration elapsed) {
  final nowIdx = ladder.indexWhere((r) => r.status == MilestoneStatus.now);
  final current = nowIdx >= 0 ? ladder[nowIdx] : ladder.first;
  final next =
      (nowIdx >= 0 && nowIdx + 1 < ladder.length) ? ladder[nowIdx + 1] : null;
  if (next == null) {
    return (current: current, next: null, nextCountdown: null);
  }

  final elapsedHours = elapsed.inHours < 0 ? 0 : elapsed.inHours;
  final remainingHours =
      (next.thresholdHours - elapsedHours).clamp(1, 1000000);
  final String countdown;
  if (remainingHours < 24) {
    countdown = remainingHours == 1 ? 'in 1 hour' : 'in $remainingHours hours';
  } else if (remainingHours < 365 * 24) {
    final days = (remainingHours / 24).ceil();
    countdown = days == 1 ? 'in 1 day' : 'in $days days';
  } else {
    final years = (remainingHours / (365 * 24)).ceil();
    countdown = years == 1 ? 'in about 1 year' : 'in about $years years';
  }

  return (current: current, next: next, nextCountdown: countdown);
}

/// Confirmed L12 life-years regained card (`docs/heartwood-evidence.md`).
({String title, String body, String source}) lifeYearsCardForAge(
  int ageAtQuit,
) {
  const source = 'Jha et al., NEJM 2013 · 202,248 adults';
  if (ageAtQuit < 35) {
    return (
      title: 'Quitting at $ageAtQuit',
      body:
          'On average, people who quit between 25 and 34 gain back about 10 years of life compared with continuing to smoke.',
      source: source,
    );
  }
  if (ageAtQuit <= 44) {
    return (
      title: 'Quitting at $ageAtQuit',
      body:
          'On average, people who quit between 35 and 44 gain back about 9 years of life compared with continuing to smoke.',
      source: source,
    );
  }
  if (ageAtQuit <= 54) {
    return (
      title: 'Quitting at $ageAtQuit',
      body:
          'On average, people who quit between 45 and 54 gain back about 6 years of life compared with continuing to smoke.',
      source: source,
    );
  }
  if (ageAtQuit <= 64) {
    return (
      title: 'Quitting at $ageAtQuit',
      body:
          'On average, people who quit between 55 and 64 gain back about 4 years of life compared with continuing to smoke.',
      source: source,
    );
  }
  return (
    title: 'Quitting at $ageAtQuit',
    body:
        'Stopping smoking still lowers heart and lung risk at any age, and circulation begins recovering within weeks.',
    source: source,
  );
}

/// Copy for the cravings card in Roots (`Roots.dc.html` & `docs/heartwood-ui-spec.md`).
({String title, String subtitle}) cravingCardCopy(
  CravingBand band,
  int blossoms,
) {
  final blossomWord = blossoms == 1 ? '1 craving' : '$blossoms cravings';
  final bandLabel = switch (band) {
    CravingBand.calm => 'a light breeze',
    CravingBand.breezy => 'a steady breeze',
    CravingBand.windy => 'gusty today',
    CravingBand.stormy => 'strong winds',
  };
  final bandNote = switch (band) {
    CravingBand.calm =>
      'Lower than last week. Cues like a drink or a break can still bring one on.',
    CravingBand.breezy =>
      'Cues can still stir cravings up. Press and hold your tree whenever one hits.',
    CravingBand.windy =>
      'Cravings are louder right now. Short walks or nicotine gum can take the edge off.',
    CravingBand.stormy =>
      'Cravings are heavy today. Stay close to your plan and take them one hour at a time.',
  };
  return (
    title: 'Cravings: $bandLabel',
    subtitle:
        '$bandNote $blossomWord beaten so far, each one a blossom on your tree.',
  );
}

/// Preset local botanical avatars (no photo permissions or network upload).
enum ProfileAvatar {
  sprout('Sprout'),
  leaf('Leaf'),
  tree('Tree'),
  flower('Blossom'),
  sun('Sun'),
  moon('Moon');

  const ProfileAvatar(this.label);

  final String label;
}

/// App preferences managed in Settings (`design/canvas/Settings.dc.html`).
@immutable
class AppSettingsState {
  const AppSettingsState({
    this.displayName = '',
    this.avatar = ProfileAvatar.sprout,
    this.reminderEnabled = true,
    this.reminderHour = 21,
    this.reminderMinute = 0,
    this.cityAirEnabled = false,
    this.cityName = 'Gurugram',
    this.cityPm25 = 180,
    this.fetchAirOnline = true,
    this.airPurifier = false,
    this.n95Mask = false,
    this.airSource = 'seasonal',
    this.isFetchingAir = false,
    this.engineLabUnlocked = false,
  });

  final String displayName;
  final ProfileAvatar avatar;
  final bool reminderEnabled;
  final int reminderHour;
  final int reminderMinute;
  final bool cityAirEnabled;
  final String cityName;
  final int cityPm25;
  final bool fetchAirOnline;
  final bool airPurifier;
  final bool n95Mask;
  final String airSource;
  final bool isFetchingAir;
  final bool engineLabUnlocked;

  int get effectiveCityPm25 {
    final reduction = (airPurifier ? 0.5 : 0.0) + (n95Mask ? 0.2 : 0.0);
    final factor = (1.0 - reduction).clamp(0.0, 1.0);
    return (cityPm25 * factor).round();
  }

  String get reminderTimeLabel =>
      '${reminderHour.toString().padLeft(2, '0')}:${reminderMinute.toString().padLeft(2, '0')}';

  AppSettingsState copyWith({
    String? displayName,
    ProfileAvatar? avatar,
    bool? reminderEnabled,
    int? reminderHour,
    int? reminderMinute,
    bool? cityAirEnabled,
    String? cityName,
    int? cityPm25,
    bool? fetchAirOnline,
    bool? airPurifier,
    bool? n95Mask,
    String? airSource,
    bool? isFetchingAir,
    bool? engineLabUnlocked,
  }) {
    return AppSettingsState(
      displayName: displayName ?? this.displayName,
      avatar: avatar ?? this.avatar,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      cityAirEnabled: cityAirEnabled ?? this.cityAirEnabled,
      cityName: cityName ?? this.cityName,
      cityPm25: cityPm25 ?? this.cityPm25,
      fetchAirOnline: fetchAirOnline ?? this.fetchAirOnline,
      airPurifier: airPurifier ?? this.airPurifier,
      n95Mask: n95Mask ?? this.n95Mask,
      airSource: airSource ?? this.airSource,
      isFetchingAir: isFetchingAir ?? this.isFetchingAir,
      engineLabUnlocked: engineLabUnlocked ?? this.engineLabUnlocked,
    );
  }
}

const List<String> _kFullMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String formatDayMonth(DateTime d) => '${d.day} ${_kFullMonths[d.month - 1]}';

String formatMonthYear(DateTime d) => '${_kFullMonths[d.month - 1]} ${d.year}';

String formatGroupedInt(int value) {
  final neg = value < 0;
  final s = value.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) {
      buf.write(',');
    }
    buf.write(s[i]);
  }
  return neg ? '-${buf.toString()}' : buf.toString();
}

String speciesDisplayName(TreeSpecies species) => switch (species) {
      TreeSpecies.neem => 'Neem',
      TreeSpecies.bamboo => 'Bamboo',
      TreeSpecies.banyan => 'Banyan',
      TreeSpecies.bonsai => 'Bonsai',
    };

String hazeLabel(AirHaze haze) => switch (haze) {
      AirHaze.clear => 'clear air',
      AirHaze.light => 'light haze',
      AirHaze.moderate => 'moderate haze',
      AirHaze.heavy => 'heavy haze',
      AirHaze.severe => 'severe haze',
    };
