import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/tree/heartwood_tree.dart';

void main() {
  group('SeededRng determinism', () {
    test('produces identical sequence for same seed', () {
      final a = SeededRng(42);
      final b = SeededRng(42);
      for (int i = 0; i < 50; i++) {
        expect(a.next(), equals(b.next()));
      }
    });
  });

  group('buildTreeScene 2-year botanical geometry', () {
    test('is 100% deterministic for identical TreeRenderState', () {
      const st = TreeRenderState(
        days: 365,
        species: TreeSpecies.neem,
        seed: 7,
        slips: 2,
        blossoms: 6,
      );
      final s1 = buildTreeScene(st);
      final s2 = buildTreeScene(st);
      expect(s1.topY, equals(s2.topY));
      expect(s1.woodRibbons.length, equals(s2.woodRibbons.length));
      expect(s1.frontFoliage.length, equals(s2.frontFoliage.length));
      expect(s1.outerFoliage.length, equals(s2.outerFoliage.length));
      expect(s1.underRootRibbons.length, equals(s2.underRootRibbons.length));
    });

    test('grows denser from Day 5 -> Year 1 -> Year 2 across all 4 species', () {
      for (final sp in TreeSpecies.values) {
        final d5 = buildTreeScene(TreeRenderState(days: 5, species: sp, seed: 7));
        final y1 = buildTreeScene(TreeRenderState(days: 365, species: sp, seed: 7, blossoms: 5, slips: 1));
        final y2 = buildTreeScene(TreeRenderState(days: 730, species: sp, seed: 7, blossoms: 10, slips: 2));

        final fol5 = d5.backFoliage.length + d5.frontFoliage.length + d5.outerFoliage.length;
        final folY1 = y1.backFoliage.length + y1.frontFoliage.length + y1.outerFoliage.length;
        final folY2 = y2.backFoliage.length + y2.frontFoliage.length + y2.outerFoliage.length;

        expect(folY1, greaterThan(fol5), reason: '$sp should grow from day 5 to year 1');
        expect(folY2, greaterThanOrEqualTo(folY1), reason: '$sp should grow into year 2');
        expect(y2.underRootRibbons.length, greaterThan(d5.underRootRibbons.length));
        expect(y2.blossoms.length, equals(10));
      }
    });

    test('Banyan grows aerial prop roots and subterranean prop root flares at Year 2', () {
      final banyan = buildTreeScene(
        const TreeRenderState(days: 730, species: TreeSpecies.banyan, seed: 7),
      );
      expect(banyan.propRoots.length, greaterThanOrEqualTo(12));
      expect(banyan.underFineRoots.length, greaterThan(20));
    });

    test('all 34 sprite keys referenced by scenes exist in kHeartwoodSpriteKeys', () {
      final validKeys = kHeartwoodSpriteKeys.toSet();
      for (final sp in TreeSpecies.values) {
        final scene = buildTreeScene(
          TreeRenderState(days: 730, species: sp, seed: 7, blossoms: 8, slips: 2),
        );
        final all = [
          ...scene.backFoliage,
          ...scene.frontFoliage,
          ...scene.outerFoliage,
          ...scene.groundAccents,
          ...scene.scars,
          ...scene.blossoms,
        ];
        for (final item in all) {
          expect(validKeys.contains(item.spriteKey), isTrue, reason: 'Missing key ${item.spriteKey}');
        }
      }
    });
  });

  group('TreePhysicsState', () {
    test('respects reduceMotion by freezing sway and ambient motion', () {
      final phys = TreePhysicsState(seed: 7);
      const st = TreeRenderState(days: 365, weather: TreeWeather.buildingWind);
      phys.step(0.016, st, 220, reduceMotion: true);
      expect(phys.trunkAngleDeg, equals(0.0));
      expect(phys.time, equals(0.0));
    });

    test('downpour thins foliage and droops harder than passingShower', () {
      const clearSt = TreeRenderState(days: 365, species: TreeSpecies.neem, seed: 7);
      const downpourSt = TreeRenderState(
        days: 365,
        species: TreeSpecies.neem,
        seed: 7,
        weather: TreeWeather.downpour,
      );
      final clearScene = buildTreeScene(clearSt);
      final downpourScene = buildTreeScene(downpourSt);
      final clearFol = clearScene.backFoliage.length +
          clearScene.frontFoliage.length +
          clearScene.outerFoliage.length;
      final downpourFol = downpourScene.backFoliage.length +
          downpourScene.frontFoliage.length +
          downpourScene.outerFoliage.length;
      expect(downpourFol, lessThan(clearFol));

      final showerPhys = TreePhysicsState(seed: 7);
      final downpourPhys = TreePhysicsState(seed: 7);
      showerPhys.step(
        1.0,
        const TreeRenderState(days: 365, weather: TreeWeather.passingShower),
        220,
        reduceMotion: true,
      );
      downpourPhys.step(1.0, downpourSt, 220, reduceMotion: true);
      expect(downpourPhys.droopCurrent, greaterThan(showerPhys.droopCurrent));
    });

    testWidgets('HeartwoodTreePreview renders all 4 species without error', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              for (final sp in TreeSpecies.values)
                Expanded(
                  child: HeartwoodTreePreview(
                    state: TreeRenderState(days: 365, species: sp, blossoms: 3),
                  ),
                ),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(HeartwoodTreePreview), findsNWidgets(4));
    });
  });
}
