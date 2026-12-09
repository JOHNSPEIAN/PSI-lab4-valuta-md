import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import 'analytics/analytics_screen.dart';
import 'converter/converter_screen.dart';

/// Bottom navigation between the app's sections.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => HomeShellState();

  static HomeShellState of(BuildContext context) => context.findAncestorStateOfType<HomeShellState>()!;
}

class HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Coming back to the app (e.g. after airplane mode) re-checks the rates.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final services = AppScope.of(context);
    services.rates.load();
    services.week.retryGaps();
    services.month.retryGaps();
  }

  void go(int tab) {
    if (tab == index) return;
    HapticFeedback.selectionClick();
    setState(() => index = tab);
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final pages = [
      const ConverterScreen(),
      AnalyticsScreen(controller: services.week, title: 'Неделя'),
      AnalyticsScreen(controller: services.month, title: 'Месяц'),
    ];
    return Scaffold(
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: go,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.currency_exchange_outlined),
            selectedIcon: Icon(Icons.currency_exchange_rounded),
            label: 'Конвертер',
          ),
          NavigationDestination(
            icon: Icon(Icons.show_chart_outlined),
            selectedIcon: Icon(Icons.show_chart_rounded),
            label: 'Неделя',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights_rounded),
            label: 'Месяц',
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        switchInCurve: Curves.easeOutCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(animation),
            child: child,
          ),
        ),
        child: KeyedSubtree(key: ValueKey(index), child: pages[index]),
      ),
    );
  }
}
