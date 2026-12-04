import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'lunora_cloud_service.dart';

class LunoraAuthService extends ChangeNotifier {
  LunoraAuthService._();
  static final LunoraAuthService instance = LunoraAuthService._();

  SupabaseClient? get _client => LunoraCloudService.instance.client;
  User? get currentUser => _client?.auth.currentUser;
  bool get isSignedIn => currentUser != null;
  Stream<AuthState> get authChanges =>
      _client?.auth.onAuthStateChange ?? const Stream.empty();

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final client = _requireClient();
    await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    notifyListeners();
  }

  Future<void> signUp({
    required String email,
    required String password,
  }) async {
    final client = _requireClient();
    await client.auth.signUp(
      email: email.trim(),
      password: password,
    );
    notifyListeners();
  }

  Future<void> signOut() async {
    final client = _requireClient();
    await client.auth.signOut();
    notifyListeners();
  }

  Future<void> resetPassword(String email) async {
    await _requireClient().auth.resetPasswordForEmail(email.trim());
  }

  SupabaseClient _requireClient() {
    final client = _client;
    if (client == null) {
      throw StateError('Облачный сервис ещё не инициализирован. Проверьте подключение к интернету и повторите попытку.');
    }
    return client;
  }
}
