import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/state/onboarding_state.dart';
import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/storage/heartwood_store.dart';
import 'package:heartwood_engine/heartwood_engine.dart' as eng;

void main() {
  group('HeartwoodStore & HomeController persistence', () {
    test('InMemoryHeartwoodStore round-trips onboarding, events, and profile',
        () async {
      final store = InMemoryHeartwoodStore();
      var now = DateTime(2026, 11, 10, 20, 0);
      final controller = HomeController.live(clock: () => now, store: store);

      controller.applyOnboarding(
        OnboardingDraft(
          mainProduct: SlipKind.cigarette,
          amount: 10,
          period: SmokingPeriod.day,
          yearsSmoked: 6,
          dailyCostText: '180',
          quitDate: DateTime(2026, 11, 1),
          quitHour: 9,
          quitMinute: 0,
          age: 28,
          species: TreeSpecies.banyan,
          displayName: 'Aarav',
          avatar: ProfileAvatar.tree,
          cityAirEnabled: false,
        ),
        now: now,
      );

      expect(controller.logCleanToday(), isTrue);
      controller.logCravingWin(usedGum: true);
      controller.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.few,
        note: 'Stressful evening',
        at: now.subtract(const Duration(days: 2)),
      );
      controller.setSpecies(TreeSpecies.neem);
      controller.setProfileIdentity(
        displayName: 'Aarav K',
        avatar: ProfileAvatar.leaf,
      );

      // Allow unawaited persistence futures to flush.
      await Future<void>.delayed(Duration.zero);

      final loaded = await store.loadState();
      expect(loaded.onboardingComplete, isTrue);
      expect(loaded.profile, isNotNull);
      expect(loaded.profile!.species, eng.Species.neem);
      expect(loaded.settings.displayName, 'Aarav K');
      expect(loaded.settings.avatar, ProfileAvatar.leaf);
      expect(loaded.hints.showTapHint, isFalse);
      expect(loaded.hints.showHoldHint, isFalse);
      expect(loaded.hints.showPullHint, isFalse);
      expect(loaded.events.length, 3);

      final restored = HomeController.engine(
        profile: loaded.profile!,
        events: loaded.events,
        settings: loaded.settings,
        hints: loaded.hints,
        clock: () => now,
        store: store,
      );
      expect(restored.snapshot.species, controller.snapshot.species);
      expect(restored.snapshot.daysClean, controller.snapshot.daysClean);
      expect(restored.snapshot.slips, controller.snapshot.slips);
      expect(restored.snapshot.blossoms, controller.snapshot.blossoms);
      expect(restored.settings.displayName, 'Aarav K');
      expect(restored.settings.avatar, ProfileAvatar.leaf);

      final backupJson = await restored.exportBackupJson();
      final decoded = jsonDecode(backupJson) as Map<String, Object?>;
      expect(decoded['version'], 1);
      expect(decoded['onboardingComplete'], isTrue);
      expect((decoded['events'] as List<Object?>).length, 3);
    });

    test('EncryptedSqliteStore.inMemory persists profile, settings, and events',
        () async {
      final store = EncryptedSqliteStore.inMemory();
      addTearDown(store.close);

      final quitAt = DateTime(2026, 10, 1, 9, 0);
      final profile = eng.UserProfile(
        quitAt: quitAt,
        ageAtQuit: 30,
        cigsPerDay: 10,
        yearsSmoked: 8,
        species: eng.Species.bamboo,
        treeSeed: 17,
      );
      const settings = AppSettingsState(
        displayName: 'Maya',
        avatar: ProfileAvatar.flower,
        cityAirEnabled: true,
        cityName: 'Delhi',
      );
      const hints = HomeHintsState(showTapHint: false);

      await store.saveProfile(profile);
      await store.saveSettings(settings);
      await store.saveHints(hints);
      await store.saveOnboardingComplete(true);

      final day = const eng.LocalDate(2026, 10, 5);
      await store.appendEvent(
        eng.CleanCheckInEvent(
          id: 'c1',
          at: DateTime(2026, 10, 5, 21, 0),
          localDate: day,
        ),
      );
      await store.appendEvent(
        eng.CravingWinEvent(
          id: 'w1',
          at: DateTime(2026, 10, 6, 14, 0),
          method: eng.CravingWinMethod.breathed,
        ),
      );
      await store.replaceDayEvents(day, [
        eng.SlipEvent(
          id: 's1',
          at: DateTime(2026, 10, 5, 20, 0),
          localDate: day,
          kind: eng.SlipKind.cigarette,
          amount: eng.SlipAmount.one,
        ),
      ]);

      final loaded = await store.loadState();
      expect(loaded.onboardingComplete, isTrue);
      expect(loaded.profile?.species, eng.Species.bamboo);
      expect(loaded.settings.displayName, 'Maya');
      expect(loaded.settings.avatar, ProfileAvatar.flower);
      expect(loaded.hints.showTapHint, isFalse);
      expect(loaded.events.length, 2);
      expect(loaded.events.any((e) => e is eng.SlipEvent), isTrue);
      expect(loaded.events.any((e) => e is eng.CravingWinEvent), isTrue);
    });
  });
}
