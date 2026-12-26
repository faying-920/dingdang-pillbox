import 'package:flutter/material.dart';

import 'medicine_list_page.dart';
import 'stats_page.dart';
import 'today_page.dart';

/// 应用主框架：底部三个页签 —— 今日服药 / 我的药品 / 服药统计。
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  // 每次切回页签时递增，用于重建对应页面并重新查库，
  // 否则 IndexedStack 会一直复用旧状态（跨天、打卡后都可能显示过期数据）。
  int _todayTick = 0;
  int _statsTick = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          KeyedSubtree(
            key: ValueKey('today-$_todayTick'),
            child: const TodayPage(),
          ),
          const MedicineListPage(),
          KeyedSubtree(
            key: ValueKey('stats-$_statsTick'),
            child: const StatsPage(),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() {
          if (i == 0) _todayTick++;
          if (i == 2) _statsTick++;
          _index = i;
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note),
            label: '今日服药',
          ),
          NavigationDestination(
            icon: Icon(Icons.medication_outlined),
            selectedIcon: Icon(Icons.medication),
            label: '我的药品',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: '服药统计',
          ),
        ],
      ),
    );
  }
}
