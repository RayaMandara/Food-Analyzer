import 'dart:async';

import '../../providers/today_provider.dart';
import '../../providers/activity_provider.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../activity/activity_screen.dart';
import '../chart/chart_screen.dart';
import '../chat/chat_screen.dart';
import '../profile/profile_screen.dart';

/// Bottom-nav shell hosting the primary tabs.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;
  late final AppLifecycleListener _lifecycle;
  late final Timer _timer;
  DateTime _date = DateTime.now();
  void _checkDay() {
    final now = DateTime.now();
    if (DateUtils.isSameDay(now, _date)) return;
    _date = now;
    ref.invalidate(todayProvider);
    ref.invalidate(exerciseProvider);
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _checkDay());
    _lifecycle = AppLifecycleListener(onResume: _checkDay);
  }

  @override
  void dispose() {
    _timer.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  late final _screens = <Widget>[
    ChatScreen(openSummary: () => setState(() => _index = 1)),
    ChartScreen(),
    ActivityScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          for (int i = 0; i < _screens.length; i++)
            AnimatedOpacity(
              opacity: i == _index ? 1 : 0,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              child: TickerMode(enabled: i == _index, child: _screens[i]),
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Chat',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_rounded),
            selectedIcon: Icon(Icons.bar_chart_rounded),
            label: 'Statistik',
          ),
          NavigationDestination(
            icon: Icon(Icons.directions_run_outlined),
            selectedIcon: Icon(Icons.directions_run),
            label: 'Aktivitas',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
