import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'providers/auth_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/shell/home_shell.dart';

class FoodAnalyzerApp extends ConsumerWidget {
  const FoodAnalyzerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Food Analyzer',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.green,
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

/// Routes to LoginScreen when signed out, HomeShell when signed in.
/// Rebuilds on every auth state change.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Subscribe to auth changes so the gate re-evaluates on sign in/out.
    ref.watch(authStateProvider);
    final user = ref.watch(currentUserProvider);

    if (user != null) return const HomeShell();
    return const LoginScreen();
  }
}
