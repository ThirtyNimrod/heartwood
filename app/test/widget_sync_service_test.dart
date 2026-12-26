import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/services/widget_sync_service.dart';
import 'package:heartwood/state/onboarding_state.dart';
import 'package:heartwood/state/tree_snapshot.dart';

void main() {
  group('WidgetSyncService', () {
    test('widgetStatusLabel has zero digits and reflects logged state', () {
      final unlogged = widgetStatusLabel(loggedToday: false);
      final logged = widgetStatusLabel(loggedToday: true);

      expect(unlogged, 'Tap if smoke-free');
      expect(logged, 'Today is logged');
      expect(RegExp(r'\d').hasMatch(unlogged), isFalse);
      expect(RegExp(r'\d').hasMatch(logged), isFalse);
    });

    test('HomeController syncs widget state on onboarding and logCleanToday',
        () {
      final recorder = RecordingWidgetSyncService();
      final now = DateTime(2026, 12, 25, 18, 0);
      final controller = HomeController.live(
        clock: () => now,
        widgetSyncService: recorder,
      );

      controller.applyOnboarding(
        OnboardingDraft(
          quitDate: DateTime(2026, 12, 10),
          species: TreeSpecies.bamboo,
        ),
        now: now,
      );
      expect(recorder.calls.last.species, 'bamboo');
      expect(recorder.calls.last.loggedToday, isFalse);
      expect(recorder.calls.last.statusLabel, 'Tap if smoke-free');

      expect(controller.logCleanToday(), isTrue);
      expect(recorder.calls.last.loggedToday, isTrue);
      expect(recorder.calls.last.statusLabel, 'Today is logged');
    });
  });
}
