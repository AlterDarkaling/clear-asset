import 'dart:io';
import 'dart:typed_data';

import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/settings_repository.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:clear_asset/features/settings/privacy_lock_gate.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Raw file payload returned by [BackupFilePort.pickFile].
final class PickedFileData {
  const PickedFileData({
    required this.fileName,
    required this.bytes,
  });

  final String fileName;
  final Uint8List bytes;
}

/// Injectable file export/import port so Settings backup, CSV/XLSX import, and
/// export workflows are decoupled from platform plugins and cleanly testable.
abstract interface class BackupFilePort {
  Future<bool> saveFileLocally({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
  });

  Future<void> shareFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? subject,
  });

  Future<PickedFileData?> pickFile({String? dialogTitle});
}

/// Default [BackupFilePort] using `path_provider`, `share_plus` v13, and
/// `file_picker` v13 with zero storage permissions via Android SAF / iOS Files.
class DefaultBackupFilePort implements BackupFilePort {
  const DefaultBackupFilePort();

  static String _sanitizeFileName(String fileName) {
    return fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  }

  @override
  Future<bool> saveFileLocally({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
  }) async {
    final safeName = _sanitizeFileName(fileName);
    final savedUri = await FilePicker.saveFile(
      dialogTitle: dialogTitle,
      fileName: safeName,
      bytes: bytes,
      mimeType: mimeType,
    );
    return savedUri != null;
  }

  static const int maxPickedFileBytes = 20 * 1024 * 1024;

  static Future<Directory> _exportTempDir() async {
    final tempDir = await getTemporaryDirectory();
    final dir = Directory('${tempDir.path}/clearasset_exports');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Removes any plaintext temporary backup/CSV/AI-report files written for
  /// system sharing.
  static Future<void> clearExportTempCache() async {
    try {
      final tempDir = await getTemporaryDirectory();
      final dir = Directory('${tempDir.path}/clearasset_exports');
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } on Object {
      // Best-effort temp cache cleanup.
    }
  }

  @override
  Future<void> shareFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? subject,
  }) async {
    await clearExportTempCache();
    final exportDir = await _exportTempDir();
    final safeName = _sanitizeFileName(fileName);
    final file = File('${exportDir.path}/$safeName');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        subject: subject,
      ),
    );
  }

  @override
  Future<PickedFileData?> pickFile({String? dialogTitle}) async {
    // Use FileType.any so OEM file managers (e.g. ColorOS 安全访问文件管理) do
    // not hide or grey out `.json` / `.csv` files due to strict MIME filters.
    final picked = await FilePicker.pickFile(
      dialogTitle: dialogTitle,
      type: FileType.any,
    );
    if (picked == null) return null;
    try {
      final bytes = await picked.readAsBytes();
      if (bytes.length > maxPickedFileBytes) {
        throw const FormatException('所选文件超过 20MB 限制，已拒绝读取');
      }
      return PickedFileData(fileName: picked.name, bytes: bytes);
    } finally {
      try {
        await FilePicker.clearTemporaryFiles();
      } on Object {
        // Ignore on unsupported platforms / test stubs.
      }
    }
  }
}

final appPreferencesProvider = StreamProvider<AppPreferences>((ref) {
  return ref.watch(settingsRepositoryProvider).watchPreferences();
});

final archivedAccountsProvider = StreamProvider<List<AccountRow>>((ref) {
  return ref.watch(accountRepositoryProvider).watchArchivedAccounts();
});

final biometricAuthenticatorProvider = Provider<BiometricAuthenticator>((ref) {
  return LocalAuthBiometricAuthenticator();
});

final backupPortProvider = Provider<BackupFilePort>((ref) {
  return const DefaultBackupFilePort();
});
