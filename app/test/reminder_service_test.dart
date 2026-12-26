import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/services/reminder_service.dart';
import 'package:heartwood/state/onboarding_state.dart';
import 'package:heartwood/state/tree_snapshot.dart';

void main() {
  group('nextDailyReminderDateTime', () {
    test('schedules today when target time is still ahead', () {
      final now = DateTime(2026, 12, 25, 17, 30);
      expect(
        nextDailyReminderDateTime(now, 21, 0),
        DateTime(2026, 12, 25, 21, 0),
      );
    });

    test('schedules tomorrow when target time already passed or equals now',
        () {
      final exact = DateTime(2026, 12, 25, 21, 0);
      expect(
        nextDailyReminderDateTime(exact, 21, 0),
        DateTime(2026, 12, 26, 21, 0),
      );

      final after = DateTime(2026, 12, 31, 22, 15);
      expect(
        nextDailyReminderDateTime(after, 21, 0),
        DateTime(2027, 1, 1, 21, 0),
      );
    });
  });

  group('HomeController reminder schedule sync', () {
    test('syncs schedule on onboarding, toggleReminder, and setReminderTime',
        () {
      final recorder = RecordingReminderService();
      final now = DateTime(2026, 12, 25, 18, 0);
      final controller = HomeController.live(
        clock: () => now,
        reminderService: recorder,
      );

      controller.applyOnboarding(
        OnboardingDraft(quitDate: DateTime(2026, 12, 20)),
        now: now,
      );
      expect(recorder.calls.last, (enabled: true, hour: 21, minute: 0));

      controller.setReminderTime(20, 30);
      expect(recorder.calls.last, (enabled: true, hour: 20, minute: 30));

      controller.toggleReminder();
      expect(recorder.calls.last, (enabled: false, hour: 20, minute: 30));
    });
  });
}
