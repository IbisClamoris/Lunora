/// Common contract for user-owned cloud backup providers.
///
/// Provider implementations must keep OAuth credentials in the platform
/// secure credential store and must never persist tokens in the Lunora DB.
abstract interface class CloudStorageProvider {
  String get providerId;
  String get displayName;

  Future<CloudStorageAccount> authorize();
  Future<List<CloudBackupFile>> listBackups(CloudStorageAccount account);
  Future<CloudBackupFile> uploadBackup({
    required CloudStorageAccount account,
    required String localFilePath,
    required String fileName,
  });
  Future<void> downloadBackup({
    required CloudStorageAccount account,
    required CloudBackupFile backup,
    required String destinationPath,
  });
  Future<void> deleteBackup({
    required CloudStorageAccount account,
    required CloudBackupFile backup,
  });
  Future<void> disconnect(CloudStorageAccount account);
}

class CloudStorageAccount {
  const CloudStorageAccount({
    required this.id,
    required this.providerId,
    required this.providerAccountId,
    required this.displayName,
    required this.secureCredentialKey,
  });

  final String id;
  final String providerId;
  final String providerAccountId;
  final String displayName;

  /// Reference to a credential stored in the OS secure store, not the token.
  final String secureCredentialKey;
}

class CloudBackupFile {
  const CloudBackupFile({
    required this.id,
    required this.name,
    required this.sizeBytes,
    required this.createdAt,
  });

  final String id;
  final String name;
  final int sizeBytes;
  final DateTime createdAt;
}
