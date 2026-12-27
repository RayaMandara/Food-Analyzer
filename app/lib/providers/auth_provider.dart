import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'repository_providers.dart';

/// Emits auth state changes (signed in / signed out / initial).
final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authRepositoryProvider).stateChanges;
});

/// The current authenticated user, or null.
final currentUserProvider = Provider<User?>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  return auth.currentUser;
});
