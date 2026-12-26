import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heartwood/services/backup_service.dart';
import 'package:heartwood/state/onboarding_state.dart';
import 'package:heartwood/state/roots_models.dart';
import 'package:heartwood/state/slip_models.dart';
import 'package:heartwood/state/tree_snapshot.dart';
import 'package:heartwood/storage/heartwood_store.dart';

void main() {
  group('BackupService encrypted archive', () {
    test('encryptBackupArchive + decryptBackupArchive round-trip & CSV',
        () async {
      final store = EncryptedSqliteStore.inMemory();
      addTearDown(store.close);

      final now = DateTime(2026, 12, 25, 20, 0);
      final controller = HomeController.live(clock: () => now, store: store);
      controller.applyOnboarding(
        OnboardingDraft(
          mainProduct: SlipKind.cigarette,
          amount: 10,
          period: SmokingPeriod.day,
          yearsSmoked: 6,
          quitDate: DateTime(2026, 12, 1),
          age: 29,
          species: TreeSpecies.banyan,
          displayName: 'Sam',
          avatar: ProfileAvatar.tree,
        ),
        now: now,
      );
      controller.logCleanToday();
      controller.logCravingWin(usedGum: true);
      controller.logSlip(
        kind: SlipKind.cigarette,
        amount: SlipAmount.one,
        note: 'After dinner, outside',
        at: now.subtract(const Duration(days: 3)),
      );
      await Future<void>.delayed(Duration.zero);

      final state = await store.loadState();
      final csv = buildLogsCsv(state.events);
      expect(csv, contains('id,timestamp,local_date,kind,details'));
      expect(csv, contains('"cigarette:one (After dinner, outside)"'));

      final encrypted = await controller.exportEncryptedBackup('forest-pass-9');
      expect(String.fromCharCodes(encrypted.sublist(0, 4)), 'HWBK');

      final decrypted = await decryptBackupArchive(
        bytes: encrypted,
        passphrase: 'forest-pass-9',
      );
      expect(decrypted.onboardingComplete, isTrue);
      expect(decrypted.settings.displayName, 'Sam');
      expect(decrypted.settings.avatar, ProfileAvatar.tree);
      expect(decrypted.events.length, 3);

      // Wrong passphrase fails loudly.
      await expectLater(
        () => decryptBackupArchive(
          bytes: encrypted,
          passphrase: 'wrong-passphrase',
        ),
        throwsA(isA<BackupDecryptionException>()),
      );

      // Tampered ciphertext fails MAC verification.
      final tampered = Uint8List.fromList(encrypted);
      tampered[tampered.length - 1] ^= 0xFF;
      await expectLater(
        () => decryptBackupArchive(
          bytes: tampered,
          passphrase: 'forest-pass-9',
        ),
        throwsA(isA<BackupDecryptionException>()),
      );

      // Restore into a fresh store and verify HomeController replays cleanly.
      final freshStore = EncryptedSqliteStore.inMemory();
      addTearDown(freshStore.close);
      final restoredController =
          HomeController.live(clock: () => now, store: freshStore);
      await restoredController.restoreEncryptedBackup(
        encrypted,
        'forest-pass-9',
      );
      expect(restoredController.snapshot.species, TreeSpecies.banyan);
      expect(restoredController.snapshot.slips, 1);
      expect(restoredController.snapshot.blossoms, 1);
      expect(restoredController.settings.displayName, 'Sam');
    });
  });
}
