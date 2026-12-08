import 'dart:convert' as convert;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'cloud_storage_provider.dart';
import 'google_oauth_config.dart';
import 'google_drive_windows_auth.dart';

/// Google Drive adapter for Android and Windows.
/// Android uses Google Sign-In; Windows uses native-app OAuth with PKCE.
class GoogleDriveProvider implements CloudStorageProvider {
  GoogleDriveProvider({http.Client? client}) : _client = client ?? http.Client();

  static const _apiBase = 'https://www.googleapis.com/drive/v3';
  static const _uploadBase = 'https://www.googleapis.com/upload/drive/v3';
  static const _backupPropertyKey = 'lunoraBackup';
  static const _backupPropertyValue = 'true';

  static final GoogleSignIn _signIn = GoogleSignIn.instance;
  static Future<void>? _initialization;

  final http.Client _client;
  GoogleSignInAccount? _signedInAccount;
  final GoogleDriveWindowsAuth _windowsAuth = GoogleDriveWindowsAuth();

  @override
  String get providerId => 'google_drive';

  @override
  String get displayName => 'Google Drive';

  Future<void> _initialize() {
    return _initialization ??= _signIn.initialize(
      serverClientId: GoogleOAuthConfig.webClientId,
    );
  }

  /// Attempts to restore a previously authorized account without showing UI.
  /// Returns null when no reusable session is available.
  Future<CloudStorageAccount?> restoreSession() async {
    if (Platform.isWindows) {
      final email = await _windowsAuth.restoreSession();
      if (email == null || email.isEmpty) return null;
      return CloudStorageAccount(
        id: 'google_drive:$email',
        providerId: providerId,
        providerAccountId: email,
        displayName: email,
        secureCredentialKey: 'google_drive_windows_refresh_token',
      );
    }
    if (!Platform.isAndroid) return null;

    await _initialize();
    final user = await _signIn.attemptLightweightAuthentication();
    if (user == null) return null;
    final authorization = await user.authorizationClient.authorizationForScopes(
      const [GoogleOAuthConfig.driveScope],
    );
    if (authorization == null || authorization.accessToken.isEmpty) {
      return null;
    }
    _signedInAccount = user;
    return CloudStorageAccount(
      id: 'google_drive:${user.id}',
      providerId: providerId,
      providerAccountId: user.id,
      displayName: user.email,
      secureCredentialKey: 'google_drive:${user.id}',
    );
  }

  @override
  Future<CloudStorageAccount> authorize() async {
    if (Platform.isWindows) {
      final email = await _windowsAuth.authorize();
      return CloudStorageAccount(
        id: 'google_drive:$email',
        providerId: providerId,
        providerAccountId: email,
        displayName: email,
        secureCredentialKey: 'google_drive_windows_refresh_token',
      );
    }
    if (!Platform.isAndroid) {
      throw UnsupportedError('Google Drive is supported on Android and Windows.');
    }

    await _initialize();
    if (!_signIn.supportsAuthenticate()) {
      throw UnsupportedError('Google Sign-In is unavailable on this device.');
    }

    final user = await _signIn.authenticate();
    final authorization = await user.authorizationClient.authorizeScopes(
      const [GoogleOAuthConfig.driveScope],
    );

    if (authorization.accessToken.isEmpty) {
      throw StateError('Google did not return a Drive access token.');
    }

    _signedInAccount = user;
    return CloudStorageAccount(
      id: 'google_drive:${user.id}',
      providerId: providerId,
      providerAccountId: user.id,
      displayName: user.email,
      secureCredentialKey: 'google_drive:${user.id}',
    );
  }

  GoogleSignInAccount _requireAccount(CloudStorageAccount account) {
    if (account.providerId != providerId ||
        _signedInAccount?.id != account.providerAccountId) {
      throw StateError(
        'Google Drive account is not active. Connect the account again.',
      );
    }
    return _signedInAccount!;
  }

  Future<Map<String, String>> _headers(CloudStorageAccount account) async {
    if (Platform.isWindows) {
      if (account.providerId != providerId || account.providerAccountId.isEmpty) {
        throw StateError('Google Drive account is not active. Connect the account again.');
      }
      final token = await _windowsAuth.getAccessToken();
      return {
        HttpHeaders.authorizationHeader: 'Bearer $token',
        HttpHeaders.acceptHeader: 'application/json',
      };
    }
    final user = _requireAccount(account);
    final authorization = await user.authorizationClient.authorizationForScopes(
      const [GoogleOAuthConfig.driveScope],
    );
    final token = authorization?.accessToken;
    if (token == null || token.isEmpty) {
      throw StateError(
        'Google Drive authorization expired. Connect the account again.',
      );
    }
    return {
      HttpHeaders.authorizationHeader: 'Bearer $token',
      HttpHeaders.acceptHeader: 'application/json',
    };
  }

  Uri _apiUri(String path, [Map<String, String>? query]) {
    return Uri.parse('$_apiBase/$path').replace(queryParameters: query);
  }

  void _checkResponse(http.Response response, String operation) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    throw HttpException(
      'Google Drive $operation failed (${response.statusCode}): '
      '${response.body}',
    );
  }

  @override
  Future<List<CloudBackupFile>> listBackups(
    CloudStorageAccount account,
  ) async {
    final headers = await _headers(account);
    final files = <CloudBackupFile>[];
    String? pageToken;

    do {
      final query = <String, String>{
        'q': "trashed = false and appProperties has { key='$_backupPropertyKey' and value='$_backupPropertyValue' }",
        'spaces': 'drive',
        'pageSize': '100',
        'orderBy': 'createdTime desc',
        'fields': 'nextPageToken,files(id,name,size,createdTime)',
      };
      if (pageToken != null) query['pageToken'] = pageToken;

      final response = await _client.get(
        _apiUri('files', query),
        headers: headers,
      );
      _checkResponse(response, 'list');
      final payload = httpClientJsonDecode(response.body);
      final entries = payload['files'] as List<dynamic>? ?? const [];
      for (final entry in entries) {
        final item = entry as Map<String, dynamic>;
        files.add(CloudBackupFile(
          id: item['id'] as String,
          name: item['name'] as String? ?? 'Lunora backup',
          sizeBytes: int.tryParse(item['size']?.toString() ?? '') ?? 0,
          createdAt: DateTime.tryParse(item['createdTime'] as String? ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0),
        ));
      }
      pageToken = payload['nextPageToken'] as String?;
    } while (pageToken != null && pageToken.isNotEmpty);

    return files;
  }

  @override
  Future<CloudBackupFile> uploadBackup({
    required CloudStorageAccount account,
    required String localFilePath,
    required String fileName,
  }) async {
    final file = File(localFilePath);
    if (!await file.exists()) {
      throw FileSystemException('Backup file does not exist', localFilePath);
    }

    final headers = await _headers(account);
    final metadata = <String, Object>{
      'name': fileName,
      'mimeType': 'application/octet-stream',
      'appProperties': {_backupPropertyKey: _backupPropertyValue},
    };
    final start = await _client.post(
      Uri.parse('$_uploadBase/files').replace(queryParameters: {
        'uploadType': 'resumable',
        'fields': 'id,name,size,createdTime',
      }),
      headers: {
        ...headers,
        HttpHeaders.contentTypeHeader: 'application/json; charset=UTF-8',
        'X-Upload-Content-Type': 'application/octet-stream',
        'X-Upload-Content-Length': '${await file.length()}',
      },
      body: httpClientJsonEncode(metadata),
    );
    if (start.statusCode < 200 || start.statusCode >= 300) {
      _checkResponse(start, 'start upload');
    }

    final uploadUrl = start.headers['location'];
    if (uploadUrl == null || uploadUrl.isEmpty) {
      throw const HttpException('Google Drive did not return an upload URL.');
    }

    final request = http.StreamedRequest('PUT', Uri.parse(uploadUrl))
      ..contentLength = await file.length()
      ..headers[HttpHeaders.contentTypeHeader] = 'application/octet-stream';
    final responseFuture = _client.send(request);
    await request.sink.addStream(file.openRead());
    await request.sink.close();
    final response = await http.Response.fromStream(await responseFuture);
    _checkResponse(response, 'upload');

    final result = httpClientJsonDecode(response.body);
    return CloudBackupFile(
      id: result['id'] as String,
      name: result['name'] as String? ?? fileName,
      sizeBytes: int.tryParse(result['size']?.toString() ?? '') ??
          await file.length(),
      createdAt: DateTime.tryParse(result['createdTime'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  @override
  Future<void> downloadBackup({
    required CloudStorageAccount account,
    required CloudBackupFile backup,
    required String destinationPath,
  }) async {
    final headers = await _headers(account);
    final request = http.Request(
      'GET',
      _apiUri('files/${Uri.encodeComponent(backup.id)}', {'alt': 'media'}),
    )..headers.addAll(headers);
    final response = await _client.send(request);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = await http.Response.fromStream(response);
      _checkResponse(error, 'download');
    }

    final destination = File(destinationPath);
    await destination.parent.create(recursive: true);
    final sink = destination.openWrite();
    try {
      await response.stream.pipe(sink);
    } catch (_) {
      await sink.close();
      if (await destination.exists()) await destination.delete();
      rethrow;
    }
  }

  @override
  Future<void> deleteBackup({
    required CloudStorageAccount account,
    required CloudBackupFile backup,
  }) async {
    final response = await _client.delete(
      _apiUri('files/${Uri.encodeComponent(backup.id)}'),
      headers: await _headers(account),
    );
    if (response.statusCode != 204) _checkResponse(response, 'delete');
  }

  @override
  Future<void> disconnect(CloudStorageAccount account) async {
    if (Platform.isWindows) {
      if (account.providerId != providerId) {
        throw StateError('This is not a Google Drive account.');
      }
      await _windowsAuth.disconnect();
      return;
    }
    _requireAccount(account);
    await _signIn.signOut();
    _signedInAccount = null;
  }

  @visibleForTesting
  void dispose() {
    _client.close();
    _windowsAuth.dispose();
  }
}

/// Kept local to avoid exposing JSON implementation details in the provider API.
Map<String, dynamic> httpClientJsonDecode(String source) =>
    Map<String, dynamic>.from(_jsonDecode(source) as Map);

String httpClientJsonEncode(Object value) => _jsonEncode(value);

// Imported through dart:convert aliases to keep the provider self-contained.
dynamic _jsonDecode(String source) => convert.jsonDecode(source);
String _jsonEncode(Object value) => convert.jsonEncode(value);
