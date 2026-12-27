import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'repository_providers.dart';

/// Emits auth state changes (signed in / signed out / initial).
final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authRepositoryProvider).stateChanges;
});

/// The current authenticated user, or null. Recomputes whenever the auth
/// stream emits so the UI reacts to sign in/out.
final currentUserProvider = Provider<User?>((ref) {
  ref.watch(authStateProvider); // recompute on auth change
  try {
    return ref.read(authRepositoryProvider).currentUser;
  } catch (_) {
    return null;
  }
});
