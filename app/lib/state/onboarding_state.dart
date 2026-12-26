import 'package:flutter/foundation.dart';
import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';

/// Smoking frequency unit in Onboarding Step 2 (`design/canvas/History.dc.html`).
enum SmokingPeriod { day, week }

/// Draft state collected across the 5-step Onboarding flow.
@immutable
class OnboardingDraft {
  OnboardingDraft({
    this.mainProduct = SlipKind.cigarette,
    int amount = 10,
    this.period = SmokingPeriod.day,
    int yearsSmoked = 8,
    this.dailyCostText = '',
    DateTime? quitDate,
    this.quitHour = 22,
    this.quitMinute = 0,
    int age = 30,
    this.species = TreeSpecies.neem,
    this.displayName = '',
    this.avatar = ProfileAvatar.sprout,
    this.cityAirEnabled = false,
    this.cityName = 'Gurugram',
    this.fetchAirOnline = true,
  })  : amount = amount.clamp(1, 200),
        yearsSmoked = yearsSmoked.clamp(0, 80),
        age = age.clamp(13, 100),
        quitDate = quitDate ?? DateTime(2026, 10, 24);

  final SlipKind mainProduct;
  final int amount;
  final SmokingPeriod period;
  final int yearsSmoked;
  final String dailyCostText;
  final DateTime quitDate;
  final int quitHour;
  final int quitMinute;
  final int age;
  final TreeSpecies species;
  final String displayName;
  final ProfileAvatar avatar;
  final bool cityAirEnabled;
  final String cityName;
  final bool fetchAirOnline;

  double get cigsPerDay =>
      period == SmokingPeriod.day ? amount.toDouble() : amount / 7.0;

  String get unitNoun {
    final noun = switch (mainProduct) {
      SlipKind.cigarette => 'cigarettes',
      SlipKind.bidi => 'bidis',
      SlipKind.vape => 'vaping sessions',
      SlipKind.hookah => 'hookah sessions',
      SlipKind.joint => 'joints',
      SlipKind.other => 'times',
    };
    return '$noun ${period == SmokingPeriod.day ? 'a day' : 'a week'}';
  }

  static String productChipLabel(SlipKind kind) => switch (kind) {
        SlipKind.cigarette => 'Cigarettes',
        SlipKind.bidi => 'Bidis',
        SlipKind.vape => 'Vape',
        SlipKind.hookah => 'Hookah',
        SlipKind.joint => 'Joints',
        SlipKind.other => 'Other',
      };

  String get quitDateLabel =>
      '${quitDate.year.toString().padLeft(4, '0')}-'
      '${quitDate.month.toString().padLeft(2, '0')}-'
      '${quitDate.day.toString().padLeft(2, '0')}';

  String get quitTimeLabel =>
      '${quitHour.toString().padLeft(2, '0')}:'
      '${quitMinute.toString().padLeft(2, '0')}';

  OnboardingDraft copyWith({
    SlipKind? mainProduct,
    int? amount,
    SmokingPeriod? period,
    int? yearsSmoked,
    String? dailyCostText,
    DateTime? quitDate,
    int? quitHour,
    int? quitMinute,
    int? age,
    TreeSpecies? species,
    String? displayName,
    ProfileAvatar? avatar,
    bool? cityAirEnabled,
    String? cityName,
    bool? fetchAirOnline,
  }) {
    return OnboardingDraft(
      mainProduct: mainProduct ?? this.mainProduct,
      amount: amount ?? this.amount,
      period: period ?? this.period,
      yearsSmoked: yearsSmoked ?? this.yearsSmoked,
      dailyCostText: dailyCostText ?? this.dailyCostText,
      quitDate: quitDate ?? this.quitDate,
      quitHour: quitHour ?? this.quitHour,
      quitMinute: quitMinute ?? this.quitMinute,
      age: age ?? this.age,
      species: species ?? this.species,
      displayName: displayName ?? this.displayName,
      avatar: avatar ?? this.avatar,
      cityAirEnabled: cityAirEnabled ?? this.cityAirEnabled,
      cityName: cityName ?? this.cityName,
      fetchAirOnline: fetchAirOnline ?? this.fetchAirOnline,
    );
  }
}
