import 'package:heartwood_engine/heartwood_engine.dart';
import 'package:test/test.dart';

void main() {
  test('engine version follows the spec version', () {
    expect(engineVersion, startsWith('0.3'));
  });
}
