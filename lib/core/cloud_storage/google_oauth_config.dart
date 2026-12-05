/// Public OAuth client identifiers for the Lunora Google Drive integration.
///
/// These identifiers are not secrets. Never add OAuth client secrets, access
/// tokens, or refresh tokens to this file or to source control.
abstract final class GoogleOAuthConfig {
  static const androidClientId =
      '631724650709-7v25t01gch0vungre0n8e83e2rqpvemc.apps.googleusercontent.com';

  /// Android Google Sign-In requires the Web application client ID as
  /// serverClientId when google-services.json is not used.
  static const webClientId =
      '631724650709-0r693k9jrfokfoi8e4plc0s1115kmo2f.apps.googleusercontent.com';

  /// Windows uses the Desktop OAuth client with the system browser and
  /// loopback redirect flow.
  static const windowsClientId =
      '631724650709-e50v6p0gb5mnm6omambp93sgf41023ep.apps.googleusercontent.com';

  /// Desktop client secret is supplied at build time via GitHub Actions secret.
  /// Google treats installed-app secrets as non-confidential; PKCE remains enabled.
  static const windowsClientSecret =
      String.fromEnvironment('GOOGLE_WINDOWS_CLIENT_SECRET');

  static const driveScope = 'https://www.googleapis.com/auth/drive.file';
}
