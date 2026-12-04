import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../services/backup_service.dart';

const String lunoraAppVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: '1.0.1',
);

class LunoraUpdate {
  const LunoraUpdate({
    required this.version,
    required this.notes,
    required this.installerUrl,
    required this.checksumUrl,
  });

  final String version;
  final String notes;
  final String installerUrl;
  final String checksumUrl;
}

class UpdateService {
  UpdateService._();

  static final UpdateService instance = UpdateService._();
  static const _releaseApi =
      'https://api.github.com/repos/IbisClamoris/Lunora/releases?per_page=50';

  Future<LunoraUpdate?> checkForUpdate() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final request = await client.getUrl(Uri.parse(_releaseApi));
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'Lunora-Updater');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('GitHub returned HTTP ${response.statusCode}');
      }

      final payload = jsonDecode(await utf8.decoder.bind(response).join())
          as List<dynamic>;
      final candidates = <({Map<String, dynamic> release, String version})>[];

      for (final item in payload.whereType<Map<String, dynamic>>()) {
        // Test prereleases and drafts must never be offered as application
        // updates, even when GitHub lists one before the latest stable release.
        if (item['draft'] == true || item['prerelease'] == true) continue;

        final tag = (item['tag_name'] as String?) ?? '';
        final version = tag.startsWith('v') ? tag.substring(1) : tag;
        if (!_isValidVersion(version)) continue;

        final assets = (item['assets'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        final installer = assets.firstWhere(
          (asset) => asset['name'] == 'Lunora-Setup-$version.exe',
          orElse: () => <String, dynamic>{},
        );
        final checksum = assets.firstWhere(
          (asset) => asset['name'] == 'Lunora-Setup-$version.exe.sha256',
          orElse: () => <String, dynamic>{},
        );
        if (installer['browser_download_url'] is! String ||
            checksum['browser_download_url'] is! String) {
          continue;
        }

        candidates.add((release: item, version: version));
      }

      candidates.sort((a, b) => _compareVersions(b.version, a.version));
      for (final candidate in candidates) {
        if (!_isNewer(candidate.version, lunoraAppVersion)) continue;

        final release = candidate.release;
        final assets = (release['assets'] as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .toList();
        final installer = assets.firstWhere(
          (asset) => asset['name'] == 'Lunora-Setup-${candidate.version}.exe',
        );
        final checksum = assets.firstWhere(
          (asset) =>
              asset['name'] == 'Lunora-Setup-${candidate.version}.exe.sha256',
        );

        return LunoraUpdate(
          version: candidate.version,
          notes: (release['body'] as String?) ?? '',
          installerUrl: installer['browser_download_url'] as String,
          checksumUrl: checksum['browser_download_url'] as String,
        );
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> downloadVerifyBackupAndInstall(
    LunoraUpdate update, {
    void Function(int received, int? total)? onProgress,
  }) async {
    if (!Platform.isWindows) {
      throw UnsupportedError(
        'Lunora updates are currently available on Windows only.',
      );
    }

    final directory = await getTemporaryDirectory();
    final installer =
        File(p.join(directory.path, 'Lunora-Setup-${update.version}.exe'));
    final checksumFile = File('${installer.path}.sha256');

    await _download(update.installerUrl, installer, onProgress: onProgress);
    await _download(update.checksumUrl, checksumFile);

    final expected = (await checksumFile.readAsString())
        .trim()
        .split(RegExp(r'\s+'))
        .first
        .toLowerCase();
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(expected)) {
      throw const FormatException('The release checksum file is invalid.');
    }

    final actual = await sha256.bind(installer.openRead()).first;
    if (actual.toString() != expected) {
      await installer.delete();
      await checksumFile.delete();
      throw const FormatException(
        'SHA-256 verification failed. The installer was not started.',
      );
    }

    // A verified installer is not allowed to replace the application before a
    // database backup has been completed successfully.
    await BackupService.instance.createBackup();

    await Process.start(
      installer.path,
      const [
        '/VERYSILENT',
        '/SUPPRESSMSGBOXES',
        '/NORESTART',
        '/CLOSEAPPLICATIONS',
        '/RESTARTAPPLICATIONS',
      ],
      mode: ProcessStartMode.detached,
    );

    // Inno Setup closes the running application before replacing its files.
    exit(0);
  }

  Future<void> _download(
    String url,
    File destination, {
    void Function(int received, int? total)? onProgress,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers
        ..set(HttpHeaders.userAgentHeader, 'Lunora-Updater')
        ..set(HttpHeaders.acceptHeader, 'application/octet-stream');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('Download failed with HTTP ${response.statusCode}');
      }
      final total = response.contentLength >= 0 ? response.contentLength : null;
      var received = 0;
      final sink = destination.openWrite();
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;
          onProgress?.call(received, total);
        }
        await sink.flush();
        await sink.close();
      } catch (_) {
        await sink.close();
        if (await destination.exists()) await destination.delete();
        rethrow;
      }
    } finally {
      client.close(force: true);
    }
  }

  bool _isValidVersion(String value) {
    final parts = value.split('.');
    return parts.length == 3 &&
        parts.every((part) => part.isNotEmpty && int.tryParse(part) != null);
  }

  bool _isNewer(String candidate, String current) =>
      _compareVersions(candidate, current) > 0;

  int _compareVersions(String first, String second) {
    final a = _versionParts(first);
    final b = _versionParts(second);
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i].compareTo(b[i]);
    }
    return 0;
  }

  List<int> _versionParts(String value) {
    if (!_isValidVersion(value)) {
      throw FormatException('Invalid application version: $value');
    }
    return value.split('.').map(int.parse).toList();
  }
}
).hasMatch(value);

  bool _isNewer(String candidate, String current) =>
      _compareVersions(candidate, current) > 0;

  int _compareVersions(String first, String second) {
    final a = _versionParts(first);
    final b = _versionParts(second);
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i].compareTo(b[i]);
    }
    return 0;
  }

  List<int> _versionParts(String value) {
    if (!_isValidVersion(value)) {
      throw FormatException('Invalid application version: $value');
    }
    return value.split('.').map(int.parse).toList();
  }
}
