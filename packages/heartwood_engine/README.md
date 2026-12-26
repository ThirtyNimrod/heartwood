# heartwood_engine

The deterministic recovery engine behind Heartwood. Pure Dart, so it runs and
tests without Flutter or a device.

- Spec: [`docs/heartwood-engine-spec.md`](../../docs/heartwood-engine-spec.md) (v0.3)
- Evidence behind each constant: [`docs/heartwood-evidence.md`](../../docs/heartwood-evidence.md)
- Reference implementation: [`prototype/engine_sim.py`](../../prototype/engine_sim.py)
- Test cases: the expected-behaviour table in spec §9

```
cd packages/heartwood_engine
dart pub get
dart test
```

Status: skeleton only. The engine itself is the next piece of work.
