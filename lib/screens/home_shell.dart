import 'package:flutter/material.dart';

import '../nav.dart';
import '../theme.dart';
import 'analyze_tab.dart';
import 'coach_tab.dart';
import 'progress_tab.dart';
import 'settings_screen.dart';
import 'today_tab.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: homeTab,
      builder: (context, tab, _) {
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 20,
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.bolt, color: lightPurple),
                SizedBox(width: 6),
                Text('Sportiva', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Settings',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
                icon: const Icon(Icons.settings_outlined),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: IndexedStack(
            index: tab,
            children: const [TodayTab(), AnalyzeTab(), ProgressTab(), CoachTab()],
          ),
          bottomNavigationBar: NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: cardColor,
              surfaceTintColor: Colors.transparent,
              indicatorColor: purple.withValues(alpha: .28),
              height: 68,
              labelTextStyle: WidgetStateProperty.resolveWith(
                (states) => TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: states.contains(WidgetState.selected) ? Colors.white : faint,
                ),
              ),
              iconTheme: WidgetStateProperty.resolveWith(
                (states) => IconThemeData(
                  color: states.contains(WidgetState.selected) ? Colors.white : faint,
                ),
              ),
            ),
            child: NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) => homeTab.value = i,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.today_outlined),
                  selectedIcon: Icon(Icons.today),
                  label: 'Today',
                ),
                NavigationDestination(
                  icon: Icon(Icons.videocam_outlined),
                  selectedIcon: Icon(Icons.videocam),
                  label: 'Analyze',
                ),
                NavigationDestination(
                  icon: Icon(Icons.show_chart),
                  selectedIcon: Icon(Icons.show_chart),
                  label: 'Progress',
                ),
                NavigationDestination(
                  icon: Icon(Icons.forum_outlined),
                  selectedIcon: Icon(Icons.forum),
                  label: 'Coach',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
