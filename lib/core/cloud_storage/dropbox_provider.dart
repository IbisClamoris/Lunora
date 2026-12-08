import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'cloud_storage_provider.dart';
import 'dropbox_oauth_config.dart';

/// Dropbox adapter for Windows and Android using OAuth Authorization Code
/// + PKCE. Refresh tokens are stored only in the platform secure store.
class DropboxProvider implements CloudStorageProvider {
  DropboxProvider({http.Client? client})
      : _client = client ?? http.Client();

  static const _authorizeEndpoint = 'https://www.dropbox.com/oauth2/authorize';
  static const _tokenEndpoint = 'https://api.dropboxapi.com/oauth2/token';
  static const _apiEndpoint = 'https://api.dropboxapi.com/2';
  static const _contentEndpoint = 'https://content.dropboxapi.com/2';

  final http.Client _client;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  String? _accessToken;
  DateTime? _accessTokenExpiresAt;
  String? _cachedAccountId;

  @override
  String get providerId => 'dropbox';

  @override
  String get displayName => 'Dropbox';

  @override
  Future<CloudStorageAccount> authorize() async {
    if (!Platform.isWindows && !Platform.isAndroid) {
      throw UnsupportedError('Dropbox is supported on Android and Windows.');
    }

    final verifier = _randomUrlSafe(64);
    final challenge = base64Url
        .encode(sha256.convert(utf8.encode(verifier)).bytes)
        .replaceAll('=', '');
    final state = _randomUrlSafe(32);

    HttpServer? server;
    try {
      server = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        DropboxOAuthConfig.callbackPort,
        shared: false,
      );
    } on SocketException catch (error) {
      throw StateError(
        'Не удалось открыть локальный OAuth-порт ${DropboxOAuthConfig.callbackPort}. '
        'Закрой другое приложение, использующее этот порт, и повтори попытку. $error',
      );
    }

    try {
      final authorizationUri = Uri.parse(_authorizeEndpoint).replace(
        queryParameters: {
          'client_id': DropboxOAuthConfig.appKey,
          'redirect_uri': DropboxOAuthConfig.redirectUri,
          'response_type': 'code',
          'token_access_type': 'offline',
          'code_challenge': challenge,
          'code_challenge_method': 'S256',
          'state': state,
          'scope': DropboxOAuthConfig.scopes.join(' '),
        },
      );

      final launched = await launchUrl(
        authorizationUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw StateError('Не удалось открыть браузер для входа в Dropbox.');
      }

      final request = await server.first.timeout(const Duration(minutes: 4));
      final parameters = request.uri.queryParameters;
      final error = parameters['error'];
      if (error != null) {
        request.response
          ..statusCode = HttpStatus.badRequest
          ..headers.contentType = ContentType.html
          ..write('<html><body>Dropbox authorization was not completed. You can close this tab.</body></html>');
        await request.response.close();
        throw StateError('Dropbox authorization failed: $error');
      }

      if (parameters['state'] != state) {
        request.response
          ..statusCode = HttpStatus.badRequest
          ..headers.contentType = ContentType.html
          ..write('<html><body>Invalid OAuth state. You can close this tab.</body></html>');
        await request.response.close();
        throw StateError('Dropbox returned an invalid OAuth state.');
      }

      final code = parameters['code'];
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.html
        ..write('<html><body><h2>Lunora connected</h2><p>You can close this tab and return to Lunora.</p></body></html>');
      await request.response.close();

      if (code == null || code.isEmpty) {
        throw StateError('Dropbox did not return an authorization code.');
      }

      final tokenData = await _requestToken({
        'code': code,
        'grant_type': 'authorization_code',
        'client_id': DropboxOAuthConfig.appKey,
        'redirect_uri': DropboxOAuthConfig.redirectUri,
        'code_verifier': verifier,
      });

      final accessToken = tokenData['access_token'] as String?;
      final refreshToken = tokenData['refresh_token'] as String?;
      if (accessToken == null || accessToken.isEmpty ||
          refreshToken == null || refreshToken.isEmpty) {
        throw StateError(
          'Dropbox не вернул refresh token. Проверь token_access_type=offline '
          'и повтори подключение.',
        );
      }

      _setAccessToken(tokenData);
      final accountInfo = await _getCurrentAccount();
      final accountId = accountInfo['account_id'] as String?;
      if (accountId == null || accountId.isEmpty) {
        throw StateError('Dropbox не вернул идентификатор аккаунта.');
      }

      final credentialKey = _credentialKey(accountId);
      await _storage.write(key: credentialKey, value: refreshToken);
      await _storage.write(key: 'dropbox_account_id', value: accountId);
      final savedDisplayName = (accountInfo['name'] as Map?)?['display_name'] as String? ?? accountInfo['email'] as String? ?? 'Dropbox';
      await _storage.write(key: 'dropbox_display_name', value: savedDisplayName);
      _cachedAccountId = accountId;

      final displayName = savedDisplayName;

      return CloudStorageAccount(
        id: 'dropbox:$accountId',
        providerId: providerId,
        providerAccountId: accountId,
        displayName: displayName,
        secureCredentialKey: credentialKey,
      );
    } finally {
      await server.close(force: true);
    }
  }

  /// Restores the last connected Dropbox account without opening a browser.
  Future<CloudStorageAccount?> restoreSavedSession() async {
    final accountId = await _storage.read(key: 'dropbox_account_id');
    final displayName = await _storage.read(key: 'dropbox_display_name');
    if (accountId == null || accountId.isEmpty) return null;
    return restoreSession(
      accountId: accountId,
      displayName: displayName ?? 'Dropbox',
    );
  }

  /// Restores a saved account without opening a browser.
  Future<CloudStorageAccount?> restoreSession({
    required String accountId,
    required String displayName,
  }) async {
    final key = _credentialKey(accountId);
    final refreshToken = await _storage.read(key: key);
    if (refreshToken == null || refreshToken.isEmpty) return null;
    await _refreshAccessToken(refreshToken, accountId: accountId);
    return CloudStorageAccount(
      id: 'dropbox:$accountId',
      providerId: providerId,
      providerAccountId: accountId,
      displayName: displayName,
      secureCredentialKey: key,
    );
  }

  Future<Map<String, dynamic>> _requestToken(
    Map<String, String> body,
  ) async {
    final response = await _client.post(
      Uri.parse(_tokenEndpoint),
      headers: {
        HttpHeaders.contentTypeHeader:
            'application/x-www-form-urlencoded',
      },
      body: body,
    );
    return _decodeResponse(response, 'OAuth token');
  }

  Future<void> _refreshAccessToken(String refreshToken, {required String accountId}) async {
    final data = await _requestToken({
      'grant_type': 'refresh_token',
      'refresh_token': refreshToken,
      'client_id': DropboxOAuthConfig.appKey,
    });
    _setAccessToken(data);
    _cachedAccountId = accountId;
  }

  void _setAccessToken(Map<String, dynamic> data) {
    final token = data['access_token'] as String?;
    if (token == null || token.isEmpty) {
      throw StateError('Dropbox did not return an access token.');
    }
    final expiresIn =
        int.tryParse(data['expires_in']?.toString() ?? '') ?? 14400;
    _accessToken = token;
    _accessTokenExpiresAt = DateTime.now().add(
      Duration(seconds: expiresIn > 90 ? expiresIn - 60 : 30),
    );
  }

  Future<String> _accessTokenFor(CloudStorageAccount account) async {
    _validateAccount(account);
    if (_cachedAccountId == account.providerAccountId &&
        _accessToken != null &&
        _accessTokenExpiresAt != null &&
        DateTime.now().isBefore(_accessTokenExpiresAt!)) {
      return _accessToken!;
    }
    final refreshToken =
        await _storage.read(key: account.secureCredentialKey);
    if (refreshToken == null || refreshToken.isEmpty) {
      throw StateError('Dropbox session expired. Connect the account again.');
    }
    await _refreshAccessToken(refreshToken, accountId: account.providerAccountId);
    return _accessToken!;
  }

  Future<Map<String, dynamic>> _getCurrentAccount() async {
    final response = await _client.post(
      Uri.parse('$_apiEndpoint/users/get_current_account'),
      headers: {
        HttpHeaders.authorizationHeader: 'Bearer $_accessToken',
        HttpHeaders.contentTypeHeader: 'application/json',
      },
      body: jsonEncode({}),
    );
    return _decodeResponse(response, 'account lookup');
  }

  Future<Map<String, dynamic>> _rpc(
    CloudStorageAccount account,
    String endpoint,
    Map<String, dynamic> arguments,
  ) async {
    final token = await _accessTokenFor(account);
    final response = await _client.post(
      Uri.parse('$_apiEndpoint/$endpoint'),
      headers: {
        HttpHeaders.authorizationHeader: 'Bearer $token',
        HttpHeaders.contentTypeHeader: 'application/json',
      },
      body: jsonEncode(arguments),
    );
    return _decodeResponse(response, endpoint);
  }

  @override
  Future<List<CloudBackupFile>> listBackups(
    CloudStorageAccount account,
  ) async {
    final files = <CloudBackupFile>[];
    String? cursor;
    var hasMore = true;

    while (hasMore) {
      final payload = cursor == null
          ? await _rpc(account, 'files/list_folder', {
              'path': '',
              'recursive': false,
              'include_deleted': false,
              'limit': 2000,
            })
          : await _rpc(account, 'files/list_folder/continue', {
              'cursor': cursor,
            });

      final entries = payload['entries'] as List<dynamic>? ?? const [];
      for (final raw in entries) {
        final item = Map<String, dynamic>.from(raw as Map);
        if (item['.tag'] != 'file') continue;
        final name = item['name'] as String? ?? '';
        if (!name.endsWith('.lunora')) continue;
        final path = item['id'] as String? ??
            item['path_lower'] as String? ??
            item['path_display'] as String?;
        if (path == null) continue;
        files.add(CloudBackupFile(
          id: path,
          name: name,
          sizeBytes: (item['size'] as num?)?.toInt() ?? 0,
          createdAt: DateTime.tryParse(
                item['server_modified'] as String? ?? '',
              ) ??
              DateTime.fromMillisecondsSinceEpoch(0),
        ));
      }
      cursor = payload['cursor'] as String?;
      hasMore = payload['has_more'] == true;
    }

    files.sort((a, b) => b.createdAt.compareTo(a.createdAt));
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

    final token = await _accessTokenFor(account);
    final bytes = await file.readAsBytes();
    final response = await _client.post(
      Uri.parse('$_contentEndpoint/files/upload'),
      headers: {
        HttpHeaders.authorizationHeader: 'Bearer $token',
        HttpHeaders.contentTypeHeader: 'application/octet-stream',
        'Dropbox-API-Arg': jsonEncode({
          'path': '/$fileName',
          'mode': 'add',
          'autorename': true,
          'mute': true,
          'strict_conflict': false,
        }),
      },
      body: bytes,
    );
    final metadata = _decodeResponse(response, 'upload');
    return CloudBackupFile(
      id: metadata['id'] as String? ??
          metadata['path_display'] as String? ??
          '/$fileName',
      name: metadata['name'] as String? ?? fileName,
      sizeBytes: (metadata['size'] as num?)?.toInt() ?? bytes.length,
      createdAt: DateTime.tryParse(
            metadata['server_modified'] as String? ?? '',
          ) ??
          DateTime.now(),
    );
  }

  @override
  Future<void> downloadBackup({
    required CloudStorageAccount account,
    required CloudBackupFile backup,
    required String destinationPath,
  }) async {
    final token = await _accessTokenFor(account);
    final response = await _client.post(
      Uri.parse('$_contentEndpoint/files/download'),
      headers: {
        HttpHeaders.authorizationHeader: 'Bearer $token',
        'Dropbox-API-Arg': jsonEncode({'path': backup.id}),
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _decodeResponse(response, 'download');
    }

    final destination = File(destinationPath);
    await destination.parent.create(recursive: true);
    await destination.writeAsBytes(response.bodyBytes, flush: true);
  }

  @override
  Future<void> deleteBackup({
    required CloudStorageAccount account,
    required CloudBackupFile backup,
  }) async {
    await _rpc(account, 'files/delete_v2', {'path': backup.id});
  }

  @override
  Future<void> disconnect(CloudStorageAccount account) async {
    _validateAccount(account);
    await _storage.delete(key: account.secureCredentialKey);
    _accessToken = null;
    _accessTokenExpiresAt = null;
    _cachedAccountId = null;
    await _storage.delete(key: 'dropbox_account_id');
    await _storage.delete(key: 'dropbox_display_name');
  }

  void _validateAccount(CloudStorageAccount account) {
    if (account.providerId != providerId ||
        account.providerAccountId.isEmpty) {
      throw StateError('This is not a valid Dropbox account.');
    }
  }

  String _credentialKey(String accountId) =>
      'dropbox_refresh_token_${base64Url.encode(utf8.encode(accountId)).replaceAll('=', '')}';

  Map<String, dynamic> _decodeResponse(
    http.Response response,
    String operation,
  ) {
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      decoded = null;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = decoded is Map
          ? decoded['error_description'] ?? decoded['error'] ?? decoded
          : response.body;
      throw HttpException(
        'Dropbox $operation failed (${response.statusCode}): $detail',
      );
    }
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    return <String, dynamic>{};
  }

  String _randomUrlSafe(int length) {
    final random = Random.secure();
    final bytes = List<int>.generate(length, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  @visibleForTesting
  void dispose() => _client.close();
}
