/// Pure Dart date, profile, and event models for `heartwood_engine`.
///
/// No Flutter imports, no `dart:io`, no `DateTime.now()`.
class LocalDate implements Comparable<LocalDate> {
  const LocalDate(this.year, this.month, this.day);

  factory LocalDate.fromDateTime(DateTime dt) =>
      LocalDate(dt.year, dt.month, dt.day);

  final int year;
  final int month;
  final int day;

  /// Returns the [LocalDate] that is [days] calendar days after this date.
  LocalDate addDays(int days) {
    final utc = DateTime.utc(year, month, day + days);
    return LocalDate(utc.year, utc.month, utc.day);
  }

  /// Signed calendar-day difference (`other - this`) using UTC midnights so
  /// DST transitions never cause off-by-one errors.
  int daysBetween(LocalDate other) {
    final a = DateTime.utc(year, month, day);
    final b = DateTime.utc(other.year, other.month, other.day);
    return b.difference(a).inDays;
  }

  String toIsoDate() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  @override
  int compareTo(LocalDate other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocalDate &&
          year == other.year &&
          month == other.month &&
          day == other.day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => toIsoDate();
}

enum SmokingPattern { daily, weekly, occasional }

enum Sex { male, female, unspecified }

enum Species { neem, bamboo, banyan, bonsai }

/// Substance logged for a slip (`docs/heartwood-engine-spec.md` §5.2).
enum SlipKind {
  cigarette,
  bidi,
  vape,
  hookah,
  joint,
  spliff,
  other;

  /// Nicotine dose in cigarette equivalents (§5.2).
  double get nicotineDose => switch (this) {
        SlipKind.cigarette => 1.0,
        SlipKind.bidi => 1.0, // P5
        SlipKind.vape => 1.0, // P4
        SlipKind.hookah => 1.5, // P1, P2
        SlipKind.joint => 0.0, // P3
        SlipKind.spliff => 0.5, // P3 [modelled]
        SlipKind.other => 1.0, // [modelled]
      };

  /// Smoke / airway-irritation dose in cigarette equivalents (§5.2).
  double get smokeDose => switch (this) {
        SlipKind.cigarette => 1.0,
        SlipKind.bidi => 1.5, // P5
        SlipKind.vape => 0.1, // P4 (airway irritation only)
        SlipKind.hookah => 10.0, // P1, P2
        SlipKind.joint => 4.0, // P3
        SlipKind.spliff => 3.0, // P3 [modelled]
        SlipKind.other => 1.0, // [modelled]
      };
}

/// Rough amount logged for a slip (`docs/heartwood-engine-spec.md` §5.2).
enum SlipAmount {
  drag,
  one,
  few,
  many;

  /// Dose multiplier (§5.2).
  double get multiplier => switch (this) {
        SlipAmount.drag => 0.13, // N1 (1–2 puffs = 0.13 of a cigarette)
        SlipAmount.one => 1.0,
        SlipAmount.few => 3.0, // [modelled]
        SlipAmount.many => 10.0, // [modelled]
      };
}

enum CravingWinMethod { breathed, gum, other }

enum AirSource { manual, fetched, seasonal }

enum DayResolution { cleanConfirmed, cleanAssumed, slip }

enum RecoveryMode { recovering, relapseWatch, relapsed }

enum CravingBand { calm, breezy, windy, stormy }

enum Weather {
  clear,
  passingShower,
  downpour,
  buildingWind,
  earlyStorm,
  longWinter,
}

enum HazeLevel { clear, light, moderate, heavy, severe }

/// Immutable user profile (`docs/heartwood-engine-spec.md` §2.1).
class UserProfile {
  UserProfile({
    required this.quitAt,
    LocalDate? quitLocalDate,
    required this.ageAtQuit,
    this.sex = Sex.unspecified,
    required this.cigsPerDay,
    required this.yearsSmoked,
    this.pattern = SmokingPattern.daily,
    this.mainProduct = SlipKind.cigarette,
    this.species = Species.neem,
    this.treeSeed = 7,
    this.city,
    this.pricePerUnit,
  }) : quitLocalDate = quitLocalDate ?? LocalDate.fromDateTime(quitAt);

  final DateTime quitAt;
  final LocalDate quitLocalDate;
  final int ageAtQuit;
  final Sex sex;
  final double cigsPerDay;
  final double yearsSmoked;
  final SmokingPattern pattern;
  final SlipKind mainProduct;
  final Species species;
  final int treeSeed;
  final String? city;
  final double? pricePerUnit;

  /// `packYears = cigsPerDay * yearsSmoked / 20` (§2.1).
  double get packYears => cigsPerDay * yearsSmoked / 20.0;
}

/// Append-only event base class (`docs/heartwood-engine-spec.md` §2.2).
sealed class EngineEvent {
  const EngineEvent({
    required this.id,
    required this.at,
    required this.localDate,
  });

  final String id;
  final DateTime at;
  final LocalDate localDate;
}

final class SlipEvent extends EngineEvent {
  SlipEvent({
    required super.id,
    required super.at,
    LocalDate? localDate,
    required this.kind,
    required this.amount,
    this.note,
  }) : super(localDate: localDate ?? LocalDate.fromDateTime(at));

  final SlipKind kind;
  final SlipAmount amount;
  final String? note;

  double get nicotine => kind.nicotineDose * amount.multiplier;
  double get smoke => kind.smokeDose * amount.multiplier;

  /// Vascular dose: `smoke + 0.5 * nicotine` (A5).
  double get vascularDose => smoke + 0.5 * nicotine;
}

final class CleanCheckInEvent extends EngineEvent {
  CleanCheckInEvent({
    required super.id,
    required super.at,
    LocalDate? localDate,
  }) : super(localDate: localDate ?? LocalDate.fromDateTime(at));
}

final class CravingWinEvent extends EngineEvent {
  CravingWinEvent({
    required super.id,
    required super.at,
    LocalDate? localDate,
    required this.method,
  }) : super(localDate: localDate ?? LocalDate.fromDateTime(at));

  final CravingWinMethod method;
}

final class AirReadingEvent extends EngineEvent {
  AirReadingEvent({
    required super.id,
    required super.at,
    LocalDate? localDate,
    required this.pm25,
    this.source = AirSource.manual,
    this.purifier = false,
    this.n95 = false,
  }) : super(localDate: localDate ?? LocalDate.fromDateTime(at));

  final double pm25;
  final AirSource source;
  final bool purifier;
  final bool n95;

  /// `effective = outdoor * (1 - 0.5*purifier - 0.2*n95)` `[modelled]` (§5.9).
  double get effectivePm25 {
    final reduction = (purifier ? 0.5 : 0.0) + (n95 ? 0.2 : 0.0);
    final factor = (1.0 - reduction).clamp(0.0, 1.0);
    return pm25 < 0 ? 0.0 : pm25 * factor;
  }
}
