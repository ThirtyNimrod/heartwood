/// The engine spec version this package implements.
///
/// Every snapshot records it. Changing any constant bumps it, and stored
/// snapshots are rebuilt by replaying the event log.
const String engineVersion = '0.3.1';
