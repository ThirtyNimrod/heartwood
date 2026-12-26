import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/tree/tree_types.dart';
import 'package:heartwood_engine/heartwood_engine.dart' as eng;

eng.Species toEngineSpecies(TreeSpecies s) => switch (s) {
      TreeSpecies.neem => eng.Species.neem,
      TreeSpecies.bamboo => eng.Species.bamboo,
      TreeSpecies.banyan => eng.Species.banyan,
      TreeSpecies.bonsai => eng.Species.bonsai,
    };

TreeSpecies fromEngineSpecies(eng.Species s) => switch (s) {
      eng.Species.neem => TreeSpecies.neem,
      eng.Species.bamboo => TreeSpecies.bamboo,
      eng.Species.banyan => TreeSpecies.banyan,
      eng.Species.bonsai => TreeSpecies.bonsai,
    };

eng.SlipKind toEngineSlipKind(SlipKind k) => switch (k) {
      SlipKind.cigarette => eng.SlipKind.cigarette,
      SlipKind.bidi => eng.SlipKind.bidi,
      SlipKind.vape => eng.SlipKind.vape,
      SlipKind.hookah => eng.SlipKind.hookah,
      SlipKind.joint => eng.SlipKind.joint,
      SlipKind.other => eng.SlipKind.other,
    };

SlipKind fromEngineSlipKind(eng.SlipKind k) => switch (k) {
      eng.SlipKind.cigarette => SlipKind.cigarette,
      eng.SlipKind.bidi => SlipKind.bidi,
      eng.SlipKind.vape => SlipKind.vape,
      eng.SlipKind.hookah => SlipKind.hookah,
      eng.SlipKind.joint || eng.SlipKind.spliff => SlipKind.joint,
      eng.SlipKind.other => SlipKind.other,
    };

eng.SlipAmount toEngineSlipAmount(SlipAmount a) => switch (a) {
      SlipAmount.drag => eng.SlipAmount.drag,
      SlipAmount.one => eng.SlipAmount.one,
      SlipAmount.few => eng.SlipAmount.few,
      SlipAmount.lot => eng.SlipAmount.many,
    };

TreeWeather fromEngineWeather(eng.Weather w) => switch (w) {
      eng.Weather.clear => TreeWeather.clear,
      eng.Weather.passingShower => TreeWeather.passingShower,
      eng.Weather.downpour => TreeWeather.downpour,
      eng.Weather.buildingWind => TreeWeather.buildingWind,
      eng.Weather.earlyStorm => TreeWeather.earlyStorm,
      eng.Weather.longWinter => TreeWeather.longWinter,
    };

AirHaze fromEngineHaze(eng.HazeLevel h) => switch (h) {
      eng.HazeLevel.clear => AirHaze.clear,
      eng.HazeLevel.light => AirHaze.light,
      eng.HazeLevel.moderate => AirHaze.moderate,
      eng.HazeLevel.heavy => AirHaze.heavy,
      eng.HazeLevel.severe => AirHaze.severe,
    };

TreeHaze toTreeHaze(AirHaze h) => switch (h) {
      AirHaze.clear => TreeHaze.clear,
      AirHaze.light => TreeHaze.light,
      AirHaze.moderate => TreeHaze.moderate,
      AirHaze.heavy => TreeHaze.heavy,
      AirHaze.severe => TreeHaze.severe,
    };

TreeHaze fromEngineHazeToTreeHaze(eng.HazeLevel h) => switch (h) {
      eng.HazeLevel.clear => TreeHaze.clear,
      eng.HazeLevel.light => TreeHaze.light,
      eng.HazeLevel.moderate => TreeHaze.moderate,
      eng.HazeLevel.heavy => TreeHaze.heavy,
      eng.HazeLevel.severe => TreeHaze.severe,
    };

CravingBand fromEngineCravingBand(eng.CravingBand b) => switch (b) {
      eng.CravingBand.calm => CravingBand.calm,
      eng.CravingBand.breezy => CravingBand.breezy,
      eng.CravingBand.windy => CravingBand.windy,
      eng.CravingBand.stormy => CravingBand.stormy,
    };

RecoveryMode fromEngineMode(eng.RecoveryMode m) => switch (m) {
      eng.RecoveryMode.recovering => RecoveryMode.recovering,
      eng.RecoveryMode.relapseWatch => RecoveryMode.relapseWatch,
      eng.RecoveryMode.relapsed => RecoveryMode.relapsed,
    };

DayStatus fromEngineDayResolution(eng.DayResolution r) => switch (r) {
      eng.DayResolution.cleanConfirmed => DayStatus.cleanConfirmed,
      eng.DayResolution.cleanAssumed => DayStatus.cleanAssumed,
      eng.DayResolution.slip => DayStatus.slip,
    };

/// Projects an engine [eng.Snapshot] and [eng.UserProfile] into the UI's
/// [TreeSnapshot].
TreeSnapshot treeSnapshotFromEngine({
  required eng.UserProfile profile,
  required eng.Snapshot engineSnap,
  required bool cityAirEnabled,
  required bool loggedToday,
  String currencySymbol = '₹',
}) {
  final pendingGapDays = engineSnap.gapPrompt == null
      ? const <DateTime>[]
      : [
          for (final d in engineSnap.gapPrompt!.missingDays)
            DateTime(d.year, d.month, d.day),
        ];

  return TreeSnapshot(
    daysClean: engineSnap.cleanDaysTotal,
    daysSinceQuit: engineSnap.daysSinceQuit,
    health: engineSnap.health,
    durable: engineSnap.durable,
    slips: engineSnap.scars,
    blossoms: engineSnap.blossoms,
    species: fromEngineSpecies(profile.species),
    seed: profile.treeSeed,
    weather: fromEngineWeather(engineSnap.weather),
    haze: cityAirEnabled ? fromEngineHaze(engineSnap.haze) : AirHaze.clear,
    cravingBand: fromEngineCravingBand(engineSnap.cravingBand),
    mode: fromEngineMode(engineSnap.mode),
    loggedToday: loggedToday,
    firstCleanAfterWeather: engineSnap.firstCleanAfterWeather,
    defaultSlipKind: fromEngineSlipKind(profile.mainProduct),
    pendingGapDays: List<DateTime>.unmodifiable(pendingGapDays),
    quitAt: profile.quitAt,
    currentRun: engineSnap.currentRun,
    longestRun: engineSnap.longestRun,
    creditedDays: engineSnap.creditedDays.round(),
    cigsPerDay: profile.cigsPerDay,
    pricePerCig: profile.pricePerUnit ?? 0.0,
    currencySymbol: currencySymbol,
    ageAtQuit: profile.ageAtQuit,
  );
}

/// Maps the 5 engine recovery clocks into UI [RecoveryClockItem]s.
List<RecoveryClockItem> recoveryClocksFromEngine(eng.RecoveryClocks clocks) {
  return [
    RecoveryClockItem(
      name: 'Carbon monoxide and heart rate',
      fraction: clocks.acute,
      note: 'From studies · cleared within days',
    ),
    RecoveryClockItem(
      name: 'Platelets and circulation',
      fraction: clocks.vascularFast,
      note: 'From studies · about 2 weeks',
    ),
    RecoveryClockItem(
      name: 'Nicotine receptors',
      fraction: clocks.receptor,
      note: 'From studies · 3 to 12 weeks',
    ),
    RecoveryClockItem(
      name: 'Lungs and airways',
      fraction: clocks.lung,
      note: 'From studies · most of the gain in year 1',
    ),
    RecoveryClockItem(
      name: 'Long-term artery healing',
      fraction: clocks.vascularSlow,
      note: 'Modelled · builds over years',
    ),
  ];
}

/// Maps a UI [TreeSnapshot] into a 2.5D [TreeRenderState].
TreeRenderState treeRenderStateFromSnapshot(
  TreeSnapshot snap, {
  required TreeTimeOfDay timeOfDay,
}) {
  return TreeRenderState(
    days: snap.daysClean,
    species: snap.species,
    seed: snap.seed,
    slips: snap.slips,
    blossoms: snap.blossoms,
    weather: snap.weather,
    timeOfDay: timeOfDay,
    haze: toTreeHaze(snap.haze),
    healthOverride: snap.health,
    durableOverride: snap.durable,
  );
}

/// Maps an [eng.Snapshot] directly into a 2.5D [TreeRenderState] without
/// duplicating engine formulas.
TreeRenderState fromEngineSnapshot(
  eng.Snapshot snap, {
  required eng.UserProfile profile,
  required TreeTimeOfDay timeOfDay,
  bool cityAirEnabled = false,
}) {
  return TreeRenderState(
    days: snap.cleanDaysTotal,
    species: fromEngineSpecies(profile.species),
    seed: profile.treeSeed,
    slips: snap.scars,
    blossoms: snap.blossoms,
    weather: fromEngineWeather(snap.weather),
    timeOfDay: timeOfDay,
    haze: cityAirEnabled
        ? fromEngineHazeToTreeHaze(snap.haze)
        : TreeHaze.clear,
    healthOverride: snap.health,
    durableOverride: snap.durable,
  );
}
