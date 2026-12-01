import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../services/backup_service.dart';

class AndroidAppUpdate {
  const AndroidAppUpdate({
    required this.version,
    required this.notes,
    required this.apkUrl,
    required this.checksumUrl,
  });

  final String version;
  final String notes;
  final String apkUrl;
  final String checksumUrl;
}

class AndroidUpdateService {
  AndroidUpdateService._();

  static final AndroidUpdateService instance = AndroidUpdateService._();
  static const _releaseApi =
      'https://api.github.com/repos/IbisClamoris/Lunora/releases?per_page=20';

  Future<PackageInfo> getInstalledInfo() => PackageInfo.fromPlatform();

  Future<AndroidAppUpdate?> checkForUpdate() async {
    final installed = await PackageInfo.fromPlatform();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final request = await client.getUrl(Uri.parse(_releaseApi));
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'Lunora-Android-Updater');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('GitHub returned HTTP ${response.statusCode}');
      }

      final payload = jsonDecode(await utf8.decoder.bind(response).join())
          as List<dynamic>;
      // Accept legacy Android-only tags and unified cross-platform tags.
      final androidReleases = payload
          .whereType<Map<String, dynamic>>()
          .where((item) {
            final tag = (item['tag_name'] as String?) ?? '';
            final hasAndroidApk = ((item['assets'] as List<dynamic>?) ?? [])
                .whereType<Map<String, dynamic>>()
                .any((asset) =>
                    (asset['name'] as String?) == 'Lunora-Android-arm64.apk');
            return item['draft'] != true &&
                item['prerelease'] != true &&
                (tag.startsWith('android-v') || tag.startsWith('v')) &&
                hasAndroidApk;
          })
          .toList()
        ..sort((a, b) {
          String versionOf(Map<String, dynamic> item) {
            final tag = (item['tag_name'] as String?) ?? '';
            return tag.startsWith('android-v')
                ? tag.substring('android-v'.length)
                : tag.substring(1);
          }

          final aParts = _versionParts(versionOf(a));
          final bParts = _versionParts(versionOf(b));
          for (var i = 0; i < 3; i++) {
            final comparison = bParts[i].compareTo(aParts[i]);
            if (comparison != 0) return comparison;
          }
          return 0;
        });
      if (androidReleases.isEmpty) return null;
      final release = androidReleases.first;
      final tag = (release['tag_name'] as String?) ?? '';
      final version = tag.startsWith('android-v')
          ? tag.substring('android-v'.length)
          : (tag.startsWith('v') ? tag.substring(1) : tag);
      if (version.isEmpty || !_isNewer(version, installed.version)) {
        return null;
      }

      final assets = (release['assets'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();
      final apk = assets.firstWhere(
        (asset) => (asset['name'] as String?) == 'Lunora-Android-arm64.apk',
        orElse: () => <String, dynamic>{},
      );
      final checksum = assets.firstWhere(
        (asset) => (asset['name'] as String?) == 'Lunora-Android-arm64.apk.sha256',
        orElse: () => <String, dynamic>{},
      );
      final apkUrl = apk['browser_download_url'] as String?;
      final checksumUrl = checksum['browser_download_url'] as String?;
      if (apkUrl == null || checksumUrl == null) {
        throw const FormatException(
          'GitHub Release does not contain the Android APK and SHA-256 file.',
        );
      }

      return AndroidAppUpdate(
        version: version,
        notes: (release['body'] as String?) ?? '',
        apkUrl: apkUrl,
        checksumUrl: checksumUrl,
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<void> downloadVerifyBackupAndInstall(
    AndroidAppUpdate update, {
    void Function(int received, int? total)? onProgress,
  }) async {
    final directory = await getTemporaryDirectory();
    final apk = File(p.join(directory.path, 'Lunora-${update.version}.apk'));
    final checksumFile = File('${apk.path}.sha256');

    await _download(update.apkUrl, apk, onProgress: onProgress);
    try {
      await _download(update.checksumUrl, checksumFile);
      final expected = (await checksumFile.readAsString())
          .trim()
          .split(RegExp(r'\s+'))
          .first
          .toLowerCase();
      if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(expected)) {
        throw const FormatException('The release SHA-256 file is invalid.');
      }

      final actual = await sha256.bind(apk.openRead()).first;
      if (actual.toString() != expected) {
        throw const FormatException(
          'SHA-256 verification failed. The APK was not opened.',
        );
      }

      // Android itself verifies that the APK is signed with the same
      // certificate as the installed app before allowing an update.
      await BackupService.instance.createBackup();
      await OpenFilex.open(apk.path);
    } catch (_) {
      if (await apk.exists()) await apk.delete();
      rethrow;
    } finally {
      if (await checksumFile.exists()) await checksumFile.delete();
    }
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
        ..set(HttpHeaders.userAgentHeader, 'Lunora-Android-Updater')
        ..set(HttpHeaders.acceptHeader, 'application/octet-stream');
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('Download failed with HTTP ${response.statusCode}');
      }

      final total = response.contentLength >= 0
          ? response.contentLength
          : null;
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

  bool _isNewer(String candidate, String current) {
    final next = _versionParts(candidate);
    final installed = _versionParts(current);
    for (var i = 0; i < 3; i++) {
      if (next[i] != installed[i]) return next[i] > installed[i];
    }
    return false;
  }

  List<int> _versionParts(String value) {
    final parts = value.split('.').take(3).toList();
    if (parts.length != 3 ||
        parts.any((part) => int.tryParse(part) == null)) {
      throw FormatException('Invalid application version: $value');
    }
    return parts.map(int.parse).toList();
  }
}
