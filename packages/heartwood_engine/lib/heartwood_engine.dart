/// Heartwood's recovery engine.
///
/// Implements docs/heartwood-engine-spec.md. The engine is one pure function,
/// `replay(profile, events, now) -> Snapshot`: no clock reads, no randomness
/// except our own seeded generator, no I/O and no Flutter imports.
library;

export 'src/constants.dart';
export 'src/models.dart';
export 'src/replay.dart';
export 'src/snapshot.dart';
export 'src/version.dart';
