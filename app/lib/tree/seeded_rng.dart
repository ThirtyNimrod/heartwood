/// Hand-written deterministic Mulberry32 PRNG (Heartwood Decisions §4).
///
/// Never uses `dart:math` `Random`, guaranteeing identical trees across
/// Dart/Flutter SDK upgrades and matching the design canvas RNG stream.
class SeededRng {
  SeededRng(int seed) : _state = seed & 0xFFFFFFFF;

  int _state;

  /// Returns a deterministic double in [0.0, 1.0).
  double next() {
    _state = (_state + 0x6D2B79F5) & 0xFFFFFFFF;
    int t = _imul(_state ^ (_state >>> 15), 1 | _state);
    t = (t + _imul(t ^ (t >>> 7), 61 | t)) ^ t;
    final out = (t ^ (t >>> 14)) & 0xFFFFFFFF;
    return out / 4294967296.0;
  }

  static int _imul(int a, int b) {
    final aHi = (a >>> 16) & 0xFFFF;
    final aLo = a & 0xFFFF;
    final bHi = (b >>> 16) & 0xFFFF;
    final bLo = b & 0xFFFF;
    return ((aLo * bLo) + (((aHi * bLo + aLo * bHi) & 0xFFFF) << 16)) &
        0xFFFFFFFF;
  }
}
