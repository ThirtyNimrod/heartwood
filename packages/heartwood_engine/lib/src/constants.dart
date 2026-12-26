import 'dart:math' as math;

/// Evidence-tagged constants for `docs/heartwood-engine-spec.md` v0.3.
///
/// Each constant carries its evidence ID from `docs/heartwood-evidence.md` or
/// `[modelled]`. Changing any default requires bumping `engineVersion`.
class EngineConstants {
  const EngineConstants({
    required this.tauAcute,
    required this.tauVascularFast,
    required this.tauVascularSlow,
    required this.tauLung,
    required this.tauReceptor,
    required this.wAcute,
    required this.wVascularFast,
    required this.wVascularSlow,
    required this.wLung,
    required this.wReceptor,
    required this.durableHalfDays,
    required this.relapsedExtraCreditDrain,
    required this.tauWithdrawal,
    required this.tauSlipExcess,
    required this.kOcc,
    required this.ritualFloor,
    required this.softCapKnee,
    required this.watchExitCleanDays,
    required this.relapsedExitCleanDays,
    required this.relapsedTriggerSlipRun,
  });

  /// Default v0.3.0 constants matching `prototype/engine_sim.py`.
  const EngineConstants.defaults()
      : tauAcute = 2.0, // A1, A2, A3
        tauVascularFast = 7.0, // A4, A5
        tauVascularSlow = 365.0, // A6, A8, A10
        tauLung = 90.0, // L1, L2, L8
        tauReceptor = 21.0, // N2, N3
        wAcute = 0.10, // [modelled]
        wVascularFast = 0.15, // [modelled]
        wVascularSlow = 0.25, // [modelled]
        wLung = 0.30, // [modelled]
        wReceptor = 0.20, // [modelled]
        durableHalfDays = 90.0, // [modelled]
        relapsedExtraCreditDrain = 3.0, // [modelled]
        tauWithdrawal = 8.0, // N4
        tauSlipExcess = 10.0, // [modelled]
        kOcc = math.ln2 / 0.13, // N1: 50% receptor occupancy at 0.13 cig
        ritualFloor = 0.6, // N13: nicotine-free smoking still primes relapse
        softCapKnee = 60.0, // [decided 2026-12-23]
        watchExitCleanDays = 7, // [modelled]
        relapsedExitCleanDays = 14, // [modelled]
        relapsedTriggerSlipRun = 7; // [convention, to verify]

  final double tauAcute;
  final double tauVascularFast;
  final double tauVascularSlow;
  final double tauLung;
  final double tauReceptor;

  final double wAcute;
  final double wVascularFast;
  final double wVascularSlow;
  final double wLung;
  final double wReceptor;

  final double durableHalfDays;
  final double relapsedExtraCreditDrain;

  final double tauWithdrawal;
  final double tauSlipExcess;
  final double kOcc;
  final double ritualFloor;
  final double softCapKnee;

  final int watchExitCleanDays;
  final int relapsedExitCleanDays;
  final int relapsedTriggerSlipRun;

  EngineConstants copyWith({
    double? tauAcute,
    double? tauVascularFast,
    double? tauVascularSlow,
    double? tauLung,
    double? tauReceptor,
    double? wAcute,
    double? wVascularFast,
    double? wVascularSlow,
    double? wLung,
    double? wReceptor,
    double? durableHalfDays,
    double? relapsedExtraCreditDrain,
    double? tauWithdrawal,
    double? tauSlipExcess,
    double? kOcc,
    double? ritualFloor,
    double? softCapKnee,
    int? watchExitCleanDays,
    int? relapsedExitCleanDays,
    int? relapsedTriggerSlipRun,
  }) {
    return EngineConstants(
      tauAcute: tauAcute ?? this.tauAcute,
      tauVascularFast: tauVascularFast ?? this.tauVascularFast,
      tauVascularSlow: tauVascularSlow ?? this.tauVascularSlow,
      tauLung: tauLung ?? this.tauLung,
      tauReceptor: tauReceptor ?? this.tauReceptor,
      wAcute: wAcute ?? this.wAcute,
      wVascularFast: wVascularFast ?? this.wVascularFast,
      wVascularSlow: wVascularSlow ?? this.wVascularSlow,
      wLung: wLung ?? this.wLung,
      wReceptor: wReceptor ?? this.wReceptor,
      durableHalfDays: durableHalfDays ?? this.durableHalfDays,
      relapsedExtraCreditDrain:
          relapsedExtraCreditDrain ?? this.relapsedExtraCreditDrain,
      tauWithdrawal: tauWithdrawal ?? this.tauWithdrawal,
      tauSlipExcess: tauSlipExcess ?? this.tauSlipExcess,
      kOcc: kOcc ?? this.kOcc,
      ritualFloor: ritualFloor ?? this.ritualFloor,
      softCapKnee: softCapKnee ?? this.softCapKnee,
      watchExitCleanDays: watchExitCleanDays ?? this.watchExitCleanDays,
      relapsedExitCleanDays:
          relapsedExitCleanDays ?? this.relapsedExitCleanDays,
      relapsedTriggerSlipRun:
          relapsedTriggerSlipRun ?? this.relapsedTriggerSlipRun,
    );
  }

  Map<String, Object> toJson() => {
        'tauAcute': tauAcute,
        'tauVascularFast': tauVascularFast,
        'tauVascularSlow': tauVascularSlow,
        'tauLung': tauLung,
        'tauReceptor': tauReceptor,
        'wAcute': wAcute,
        'wVascularFast': wVascularFast,
        'wVascularSlow': wVascularSlow,
        'wLung': wLung,
        'wReceptor': wReceptor,
        'durableHalfDays': durableHalfDays,
        'relapsedExtraCreditDrain': relapsedExtraCreditDrain,
        'tauWithdrawal': tauWithdrawal,
        'tauSlipExcess': tauSlipExcess,
        'kOcc': kOcc,
        'ritualFloor': ritualFloor,
        'softCapKnee': softCapKnee,
        'watchExitCleanDays': watchExitCleanDays,
        'relapsedExitCleanDays': relapsedExitCleanDays,
        'relapsedTriggerSlipRun': relapsedTriggerSlipRun,
      };

  factory EngineConstants.fromJson(Map<String, Object?> json) {
    const d = EngineConstants.defaults();
    double numVal(String k, double fallback) {
      final v = json[k];
      return v is num ? v.toDouble() : fallback;
    }

    int intVal(String k, int fallback) {
      final v = json[k];
      return v is num ? v.toInt() : fallback;
    }

    return EngineConstants(
      tauAcute: numVal('tauAcute', d.tauAcute),
      tauVascularFast: numVal('tauVascularFast', d.tauVascularFast),
      tauVascularSlow: numVal('tauVascularSlow', d.tauVascularSlow),
      tauLung: numVal('tauLung', d.tauLung),
      tauReceptor: numVal('tauReceptor', d.tauReceptor),
      wAcute: numVal('wAcute', d.wAcute),
      wVascularFast: numVal('wVascularFast', d.wVascularFast),
      wVascularSlow: numVal('wVascularSlow', d.wVascularSlow),
      wLung: numVal('wLung', d.wLung),
      wReceptor: numVal('wReceptor', d.wReceptor),
      durableHalfDays: numVal('durableHalfDays', d.durableHalfDays),
      relapsedExtraCreditDrain:
          numVal('relapsedExtraCreditDrain', d.relapsedExtraCreditDrain),
      tauWithdrawal: numVal('tauWithdrawal', d.tauWithdrawal),
      tauSlipExcess: numVal('tauSlipExcess', d.tauSlipExcess),
      kOcc: numVal('kOcc', d.kOcc),
      ritualFloor: numVal('ritualFloor', d.ritualFloor),
      softCapKnee: numVal('softCapKnee', d.softCapKnee),
      watchExitCleanDays: intVal('watchExitCleanDays', d.watchExitCleanDays),
      relapsedExitCleanDays:
          intVal('relapsedExitCleanDays', d.relapsedExitCleanDays),
      relapsedTriggerSlipRun:
          intVal('relapsedTriggerSlipRun', d.relapsedTriggerSlipRun),
    );
  }
}
