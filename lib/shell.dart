import 'package:flutter/material.dart';
import 'home.dart';
import 'more.dart';
import 'quran_pages.dart';
import 'stats_page.dart';
import 'store.dart';
import 'tools.dart';

class Shell extends StatefulWidget {
  final Store s;
  const Shell(this.s, {super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int i = 0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: IndexedStack(
        index: i,
        children: [
          Home(widget.s, onTab: (v) => setState(() => i = v)),
          QuranPage(widget.s),
          ToolsPage(widget.s),
          StatsPage(widget.s),
          MorePage(widget.s),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: cs.outlineVariant))),
        child: NavigationBar(
          selectedIndex: i,
          onDestinationSelected: (v) => setState(() => i = v),
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
            NavigationDestination(
                icon: Icon(Icons.auto_stories_outlined),
                selectedIcon: Icon(Icons.auto_stories),
                label: 'المصحف'),
            NavigationDestination(
                icon: Icon(Icons.apps_outlined), selectedIcon: Icon(Icons.apps), label: 'الأدوات'),
            NavigationDestination(
                icon: Icon(Icons.bar_chart_outlined),
                selectedIcon: Icon(Icons.bar_chart),
                label: 'الإحصائيات'),
            NavigationDestination(
                icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'حسابي'),
          ],
        ),
      ),
    );
  }
}
