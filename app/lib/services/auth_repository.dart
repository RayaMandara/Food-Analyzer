import 'package:supabase_flutter/supabase_flutter.dart';

/// Thin wrapper over Supabase auth (email + password only for MVP).
class AuthRepository {
  AuthRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Stream<AuthState> get stateChanges => _client.auth.onAuthStateChange;

  User? get currentUser => _client.auth.currentUser;

  Future<void> signIn(String email, String password) async {
    await _client.auth.signInWithPassword(email: email, password: password);
  }

  /// Returns `true` if the user is signed in immediately (auto-confirm),
  /// `false` if email confirmation is required first.
  Future<bool> signUp(String email, String password, String name) async {
    final res = await _client.auth.signUp(
      email: email,
      password: password,
      data: {'display_name': name.trim()},
    );
    if (res.user == null) {
      throw Exception('Pendaftaran gagal.');
    }
    return res.session != null;
  }

  Future<void> signOut() => _client.auth.signOut(scope: SignOutScope.local);

  /// Throws if there is no logged-in user.
  String requireUserId() {
    final id = currentUser?.id;
    if (id == null) throw Exception('Belum masuk.');
    return id;
  }
}
