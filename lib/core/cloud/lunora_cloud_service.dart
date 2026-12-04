import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Public client configuration. The publishable key is safe for client apps
/// only while every exposed table is protected by correctly configured RLS.
abstract final class LunoraCloudConfig {
  static const projectUrl = 'https://wpkfeaorjrqpfskmesov.supabase.co';
  static const publishableKey =
      'sb_publishable_GpTZN2V2LEMu-W5E5XJESg_Yk1fxxpH';

  static bool get isConfigured =>
      projectUrl.startsWith('https://') &&
      publishableKey.startsWith('sb_publishable_');
}

/// Initializes the cloud SDK without making cloud availability a startup
/// requirement. SQLite remains usable when the device is offline.
class LunoraCloudService {
  LunoraCloudService._();

  static final LunoraCloudService instance = LunoraCloudService._();

  bool _initialized = false;
  bool get isInitialized => _initialized;

  SupabaseClient? get client =>
      _initialized ? Supabase.instance.client : null;

  Future<void> initialize() async {
    if (_initialized || !LunoraCloudConfig.isConfigured) return;

    try {
      await Supabase.initialize(
        url: LunoraCloudConfig.projectUrl,
        publishableKey: LunoraCloudConfig.publishableKey,
      );
      _initialized = true;
      debugPrint('LUNORA CLOUD: client initialized');
    } catch (error, stackTrace) {
      // Cloud connectivity must never prevent access to local data.
      debugPrint('LUNORA CLOUD: initialization unavailable: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }
}
