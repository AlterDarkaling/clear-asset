import 'dart:convert';
import 'dart:io';

import 'package:clear_asset/data/db/app_database.dart';
import 'package:clear_asset/data/repositories/settings_repository.dart';
import 'package:clear_asset/features/assets/assets_providers.dart';
import 'package:clear_asset/features/settings/privacy_lock_gate.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Injectable file export/import port so Settings backup & CSV workflows are
/// decoupled from platform plugins and cleanly testable.
abstract interface class BackupFilePort {
  Future<void> exportFile({
    required String fileName,
    required String content,
    required String mimeType,
    String? subject,
  });

  Future<String?> pickJsonContent();
}

/// Default [BackupFilePort] using `path_provider`, `share_plus` v13, and
/// `file_picker` v13.
class DefaultBackupFilePort implements BackupFilePort {
  const DefaultBackupFilePort();

  @override
  Future<void> exportFile({
    required String fileName,
    required String content,
    required String mimeType,
    String? subject,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File('${tempDir.path}/$safeName');
    await file.writeAsBytes(utf8.encode(content), flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        subject: subject,
      ),
    );
  }

  @override
  Future<String?> pickJsonContent() async {
    final picked = await FilePicker.pickFile(
      dialogTitle: '选择净界 ClearAsset 备份文件 (.json)',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    return utf8.decode(bytes);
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
