import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import 'screens/profile/profile_screen.dart';

import 'models/profile.dart';
import 'providers/repository_providers.dart';
import 'services/chat_repository.dart';
import 'providers/chat_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/today_provider.dart';
import 'providers/activity_provider.dart';
import 'portrait.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'food_theme.dart';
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
      theme: foodTheme(),
      builder: (_, child) => Opening(child: child!),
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

    if (user != null) {
      return ProviderScope(
        key: ValueKey(user.id),
        overrides: [
          chatRepositoryProvider.overrideWith((ref) {
            final repo = ChatRepository.forAccount(user.id);
            ref.onDispose(repo.close);
            return repo;
          }),
          chatProvider.overrideWith(ChatController.new),
          profileProvider.overrideWith(ProfileController.new),
          todayProvider.overrideWith(TodayController.new),
          exerciseProvider.overrideWith(ExerciseController.new),
          nicknameProvider.overrideWith(nickname),
        ],
        child: ProfileGate(uid: user.id),
      );
    }
    return const LoginScreen();
  }
}

class ProfileGate extends ConsumerStatefulWidget {
  const ProfileGate({super.key, required this.uid});
  final String uid;
  @override
  ConsumerState<ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends ConsumerState<ProfileGate> {
  bool? ready;
  bool failed = false;
  String get key => 'profile_setup_v1_${widget.uid}';
  late final AppLifecycleListener listener;
  @override
  void initState() {
    super.initState();
    listener = AppLifecycleListener(
      onResume: () {
        if (ready == true) _syncZone();
      },
    );
    _start();
  }

  @override
  void dispose() {
    listener.dispose();
    super.dispose();
  }

  Future<void> _syncZone() async {
    try {
      final zone = (await FlutterTimezone.getLocalTimezone()).identifier;
      if (!mounted) return;
      final profile = await ref.read(profileProvider.future);
      if (!mounted || profile == null || profile.timezone == zone) return;
      await ref.read(profileRepositoryProvider).updateZone(zone);
      if (!mounted) return;
      ref.invalidate(profileProvider);
      ref.invalidate(todayProvider);
      ref.invalidate(exerciseProvider);
    } catch (_) {
      /* Retry on resume when the network is available. */
    }
  }

  Future<void> _start() async {
    try {
      var complete = await SharedPreferencesAsync().getBool(key) ?? false;
      if (!mounted) return;
      if (!complete) {
        final profile = await ref.read(profileProvider.future);
        if (!mounted) return;
        complete = _isProfileComplete(profile);
        if (complete) {
          await SharedPreferencesAsync().setBool(key, true);
        }
      }
      if (!mounted) return;
      setState(() => ready = complete);
      if (complete) _syncZone();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  static bool _isProfileComplete(Profile? p) =>
      p != null &&
      p.heightCm != null &&
      p.weightKg != null &&
      p.birthDate != null &&
      (p.sex ?? '').isNotEmpty;

  Future<void> _done() async {
    await SharedPreferencesAsync().setBool(key, true);
    if (mounted) setState(() => ready = true);
  }

  @override
  Widget build(BuildContext context) {
    if (failed) {
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () {
              setState(() => failed = false);
              ref.invalidate(profileProvider);
              _start();
            },
            child: const Text('Profil belum termuat. Coba lagi'),
          ),
        ),
      );
    }
    if (ready == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return ready! ? const HomeShell() : ProfileScreen(onComplete: _done);
  }
}
