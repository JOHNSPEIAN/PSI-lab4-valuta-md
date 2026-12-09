import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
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
    if (state == AppLifecycleState.resumed) AppScope.of(context).rates.load();
  }

  void go(int tab) {
    if (tab == index) return;
    HapticFeedback.selectionClick();
    setState(() => index = tab);
  }

  @override
  Widget build(BuildContext context) {
    const pages = [ConverterScreen()];
    return Scaffold(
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
