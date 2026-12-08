/// Public Dropbox OAuth application identifier.
///
/// This is an app key, not an app secret. Dropbox public clients use PKCE
/// and must not embed an app secret in the application.
abstract final class DropboxOAuthConfig {
  static const appKey = '5vvvckbv501222h';
  static const redirectUri = 'http://127.0.0.1:53682/';
  static const callbackPort = 53682;
  static const scopes = <String>[
    'account_info.read',
    'files.metadata.read',
    'files.metadata.write',
    'files.content.read',
    'files.content.write',
  ];
}
