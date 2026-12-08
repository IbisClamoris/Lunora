import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'google_oauth_config.dart';

/// Native Windows OAuth using Google's installed-app loopback + PKCE flow.
/// Refresh credentials are kept in Windows-protected secure storage only.
class GoogleDriveWindowsAuth {
  GoogleDriveWindowsAuth({http.Client? client})
      : _client = client ?? http.Client();

  static const _tokenEndpoint = 'https://oauth2.googleapis.com/token';
  static const _authorizationEndpoint =
      'https://accounts.google.com/o/oauth2/v2/auth';
  static const _userInfoEndpoint =
      'https://openidconnect.googleapis.com/v1/userinfo';
  static const _refreshTokenKey = 'google_drive_windows_refresh_token';

  final http.Client _client;
  final FlutterSecureStorage _storage = FlutterSecureStorage();

  String? _accessToken;
  DateTime? _accessTokenExpiresAt;
  String? _accountEmail;

  Future<String> authorize() async {
    final verifier = _randomUrlSafe(64);
    final challenge = base64Url.encode(sha256.convert(utf8.encode(verifier)).bytes)
        .replaceAll('=', '');
    final state = _randomUrlSafe(32);
    final server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      0,
      shared: false,
    );
    final redirectUri = 'http://127.0.0.1:${server.port}/';

    final authorizationUri = Uri.parse(_authorizationEndpoint).replace(
      queryParameters: {
        'client_id': GoogleOAuthConfig.windowsClientId,
        'redirect_uri': redirectUri,
        'response_type': 'code',
        'scope': 'openid email ${GoogleOAuthConfig.driveScope}',
        'state': state,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        'access_type': 'offline',
        'prompt': 'consent',
      },
    );

    try {
      final launched = await launchUrl(
        authorizationUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw StateError('Could not open the system browser for Google sign-in.');
      }

      final request = await server.first.timeout(const Duration(minutes: 3));
      final parameters = request.uri.queryParameters;
      final error = parameters['error'];
      if (error != null) {
        request.response
          ..statusCode = HttpStatus.badRequest
          ..headers.contentType = ContentType.html
          ..write('<html><body>Google sign-in was not completed. You can close this tab.</body></html>');
        await request.response.close();
        throw StateError('Google authorization failed: $error');
      }

      if (parameters['state'] != state) {
        request.response
          ..statusCode = HttpStatus.badRequest
          ..write('Invalid OAuth state. You can close this tab.');
        await request.response.close();
        throw StateError('Google authorization returned an invalid state.');
      }

      final code = parameters['code'];
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.html
        ..write('<html><body><h2>Lunora connected</h2><p>You can close this tab and return to Lunora.</p></body></html>');
      await request.response.close();

      if (code == null || code.isEmpty) {
        throw StateError('Google did not return an authorization code.');
      }

      final tokenResponse = await _client.post(
        Uri.parse(_tokenEndpoint),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'client_id': GoogleOAuthConfig.windowsClientId,
          'client_secret': GoogleOAuthConfig.windowsClientSecret,
          'code': code,
          'code_verifier': verifier,
          'redirect_uri': redirectUri,
          'grant_type': 'authorization_code',
        },
      );
      final tokenData = _decodeResponse(tokenResponse, 'authorization');
      final refreshToken = tokenData['refresh_token'] as String?;
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _storage.write(key: _refreshTokenKey, value: refreshToken);
      } else {
        final existing = await _storage.read(key: _refreshTokenKey);
        if (existing == null || existing.isEmpty) {
          throw StateError('Google did not issue a refresh token. Revoke Lunora access in your Google account and connect again.');
        }
      }

      _setAccessToken(tokenData);
      _accountEmail = await _fetchEmail();
      return _accountEmail!;
    } finally {
      await server.close(force: true);
    }
  }

  /// Restores an existing Windows session from the refresh token in secure storage.
  /// Returns null when the user has never connected or has disconnected.
  Future<String?> restoreSession() async {
    final refreshToken = await _storage.read(key: _refreshTokenKey);
    if (refreshToken == null || refreshToken.isEmpty) return null;
    await getAccessToken();
    _accountEmail = await _fetchEmail();
    return _accountEmail;
  }

  Future<String> getAccessToken() async {
    if (_accessToken != null &&
        _accessTokenExpiresAt != null &&
        DateTime.now().isBefore(_accessTokenExpiresAt!)) {
      return _accessToken!;
    }

    final refreshToken = await _storage.read(key: _refreshTokenKey);
    if (refreshToken == null || refreshToken.isEmpty) {
      throw StateError('Google Drive session expired. Connect the account again.');
    }

    final response = await _client.post(
      Uri.parse(_tokenEndpoint),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'client_id': GoogleOAuthConfig.windowsClientId,
        'client_secret': GoogleOAuthConfig.windowsClientSecret,
        'refresh_token': refreshToken,
        'grant_type': 'refresh_token',
      },
    );
    final data = _decodeResponse(response, 'token refresh');
    _setAccessToken(data);
    return _accessToken!;
  }

  Future<void> disconnect() async {
    await _storage.delete(key: _refreshTokenKey);
    _accessToken = null;
    _accessTokenExpiresAt = null;
    _accountEmail = null;
  }

  Future<String> _fetchEmail() async {
    final response = await _client.get(
      Uri.parse(_userInfoEndpoint),
      headers: {HttpHeaders.authorizationHeader: 'Bearer ${await getAccessToken()}'},
    );
    final data = _decodeResponse(response, 'account lookup');
    final email = data['email'] as String?;
    if (email == null || email.isEmpty) {
      throw StateError('Google did not return the account email address.');
    }
    return email;
  }

  Map<String, dynamic> _decodeResponse(http.Response response, String action) {
    final decoded = jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final details = decoded is Map ? decoded['error_description'] ?? decoded['error'] : response.body;
      throw HttpException('Google OAuth $action failed (${response.statusCode}): $details');
    }
    return Map<String, dynamic>.from(decoded as Map);
  }

  void _setAccessToken(Map<String, dynamic> data) {
    final token = data['access_token'] as String?;
    if (token == null || token.isEmpty) {
      throw StateError('Google did not return an access token.');
    }
    final expiresIn = int.tryParse(data['expires_in']?.toString() ?? '') ?? 3600;
    _accessToken = token;
    _accessTokenExpiresAt = DateTime.now().add(
      Duration(seconds: expiresIn > 90 ? expiresIn - 60 : 30),
    );
  }

  String _randomUrlSafe(int length) {
    final random = Random.secure();
    final bytes = List<int>.generate(length, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  void dispose() => _client.close();
}
