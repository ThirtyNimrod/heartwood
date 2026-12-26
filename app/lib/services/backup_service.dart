import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cryptography/cryptography.dart';
import 'package:heartwood/storage/heartwood_store.dart';
import 'package:heartwood_engine/heartwood_engine.dart' as eng;
import 'package:path_provider/path_provider.dart';

/// Thrown when decrypting or parsing a `.heartwood` backup archive fails.
class BackupDecryptionException implements Exception {
  const BackupDecryptionException(this.message);

  final String message;

  @override
  String toString() => 'BackupDecryptionException: $message';
}

const List<int> _kMagic = [0x48, 0x57, 0x42, 0x4B]; // 'HWBK'
const int _kFormatVersion = 1;
const int _kSaltLength = 16;
const int _kNonceLength = 12;
const int _kMacLength = 16;
const int _kHeaderLength = 4 + 1 + _kSaltLength + _kNonceLength + _kMacLength;
const int _kPbkdf2Iterations = 100000;

/// Formats [events] as an RFC-4180 CSV table (`logs.csv`) for human-readable
/// inspection inside the encrypted backup ZIP.
String buildLogsCsv(List<eng.EngineEvent> events) {
  final buf = StringBuffer('id,timestamp,local_date,kind,details\n');
  for (final e in events) {
    final kind = switch (e) {
      eng.SlipEvent() => 'slip',
      eng.CleanCheckInEvent() => 'clean_check_in',
      eng.CravingWinEvent() => 'craving_win',
      eng.AirReadingEvent() => 'air_reading',
    };
    final details = switch (e) {
      eng.SlipEvent(:final kind, :final amount, :final note) =>
        '${kind.name}:${amount.name}${note == null ? '' : ' ($note)'}',
      eng.CleanCheckInEvent() => 'smoke_free',
      eng.CravingWinEvent(:final method) => method.name,
      eng.AirReadingEvent(
        :final pm25,
        :final source,
        :final purifier,
        :final n95,
      ) =>
        'pm25=${pm25.toStringAsFixed(1)} source=${source.name} '
            'purifier=$purifier n95=$n95',
    };
    buf
      ..write(_csvField(e.id))
      ..write(',')
      ..write(_csvField(e.at.toIso8601String()))
      ..write(',')
      ..write(_csvField(e.localDate.toIsoDate()))
      ..write(',')
      ..write(_csvField(kind))
      ..write(',')
      ..write(_csvField(details))
      ..write('\n');
  }
  return buf.toString();
}

String _csvField(String value) {
  final escaped = value.replaceAll('"', '""');
  if (escaped.contains(',') ||
      escaped.contains('"') ||
      escaped.contains('\n') ||
      escaped.contains('\r')) {
    return '"$escaped"';
  }
  return escaped;
}

/// Packages [state] into a ZIP (`state.json` + `logs.csv`) and encrypts it
/// with PBKDF2-HMAC-SHA256 (100,000 iterations) + AES-256-GCM.
Future<Uint8List> encryptBackupArchive({
  required PersistedAppState state,
  required String passphrase,
}) async {
  if (passphrase.isEmpty) {
    throw const BackupDecryptionException('Passphrase cannot be empty.');
  }

  final stateBytes = utf8.encode(encodeBackupPayload(state));
  final csvBytes = utf8.encode(buildLogsCsv(state.events));

  final archive = Archive()
    ..addFile(ArchiveFile('state.json', stateBytes.length, stateBytes))
    ..addFile(ArchiveFile('logs.csv', csvBytes.length, csvBytes));
  final zipBytes = ZipEncoder().encode(archive);
  if (zipBytes == null) {
    throw const BackupDecryptionException('Failed to encode ZIP archive.');
  }

  final rng = Random.secure();
  final salt = Uint8List.fromList(
    List<int>.generate(_kSaltLength, (_) => rng.nextInt(256)),
  );
  final nonce = Uint8List.fromList(
    List<int>.generate(_kNonceLength, (_) => rng.nextInt(256)),
  );

  final key = await _deriveKey(passphrase: passphrase, salt: salt);
  final aes = AesGcm.with256bits();
  final box = await aes.encrypt(
    zipBytes,
    secretKey: key,
    nonce: nonce,
  );

  final out = BytesBuilder(copy: false)
    ..add(_kMagic)
    ..addByte(_kFormatVersion)
    ..add(salt)
    ..add(nonce)
    ..add(box.mac.bytes)
    ..add(box.cipherText);
  return out.toBytes();
}

/// Decrypts and authenticates an `.heartwood` archive with [passphrase] and
/// decodes `state.json` into [PersistedAppState].
Future<PersistedAppState> decryptBackupArchive({
  required Uint8List bytes,
  required String passphrase,
}) async {
  if (passphrase.isEmpty) {
    throw const BackupDecryptionException('Passphrase cannot be empty.');
  }
  if (bytes.length <= _kHeaderLength) {
    throw const BackupDecryptionException('Backup file is too short.');
  }
  for (var i = 0; i < _kMagic.length; i++) {
    if (bytes[i] != _kMagic[i]) {
      throw const BackupDecryptionException('Not a valid Heartwood backup.');
    }
  }
  final version = bytes[4];
  if (version != _kFormatVersion) {
    throw BackupDecryptionException(
      'Unsupported backup version ($version).',
    );
  }

  var offset = 5;
  final salt = bytes.sublist(offset, offset + _kSaltLength);
  offset += _kSaltLength;
  final nonce = bytes.sublist(offset, offset + _kNonceLength);
  offset += _kNonceLength;
  final macBytes = bytes.sublist(offset, offset + _kMacLength);
  offset += _kMacLength;
  final cipherText = bytes.sublist(offset);

  final key = await _deriveKey(passphrase: passphrase, salt: salt);
  final aes = AesGcm.with256bits();

  final List<int> zipBytes;
  try {
    zipBytes = await aes.decrypt(
      SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
      secretKey: key,
    );
  } on SecretBoxAuthenticationError {
    throw const BackupDecryptionException(
      'Wrong passphrase or corrupted backup file.',
    );
  } catch (e) {
    throw BackupDecryptionException('Could not decrypt backup: $e');
  }

  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(zipBytes);
  } catch (e) {
    throw BackupDecryptionException('Backup archive is invalid: $e');
  }

  for (final file in archive) {
    if (file.isFile && file.name == 'state.json') {
      final raw = utf8.decode(file.content as List<int>);
      try {
        return decodeBackupPayload(raw);
      } catch (e) {
        throw BackupDecryptionException('Backup state.json is invalid: $e');
      }
    }
  }

  throw const BackupDecryptionException('Backup is missing state.json.');
}

Future<SecretKey> _deriveKey({
  required String passphrase,
  required List<int> salt,
}) {
  final pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _kPbkdf2Iterations,
    bits: 256,
  );
  return pbkdf2.deriveKeyFromPassword(
    password: passphrase,
    nonce: salt,
  );
}

/// Saves an encrypted `.heartwood` archive in the app's local backups folder.
Future<File> saveBackupFile(
  Uint8List bytes, {
  Future<Directory> Function()? directoryProvider,
  DateTime? now,
}) async {
  final dir = await (directoryProvider ?? getApplicationDocumentsDirectory)();
  final backupsDir =
      Directory('${dir.path}${Platform.pathSeparator}backups');
  if (!backupsDir.existsSync()) {
    backupsDir.createSync(recursive: true);
  }
  final ts = (now ?? DateTime.now())
      .toIso8601String()
      .replaceAll(':', '-')
      .split('.')
      .first;
  final file = File(
    '${backupsDir.path}${Platform.pathSeparator}heartwood_$ts.heartwood',
  );
  await file.writeAsBytes(bytes, flush: true);
  return file;
}

/// Lists saved `.heartwood` backup files newest-first.
Future<List<File>> listBackupFiles({
  Future<Directory> Function()? directoryProvider,
}) async {
  final dir = await (directoryProvider ?? getApplicationDocumentsDirectory)();
  final backupsDir =
      Directory('${dir.path}${Platform.pathSeparator}backups');
  if (!backupsDir.existsSync()) return const [];
  final files = backupsDir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.heartwood'))
      .toList()
    ..sort((a, b) => b.path.compareTo(a.path));
  return files;
}
