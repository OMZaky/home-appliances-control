import 'package:flutter/material.dart';
import 'bt_controller.dart';
import 'home_screen.dart';
import 'logs_screen.dart';
import 'terminal_screen.dart';
import 'settings_screen.dart';

void main() {
  runApp(const HomeControlApp());
}

// root widget managing theme and 4-tab navigation
class HomeControlApp extends StatefulWidget {
  const HomeControlApp({super.key});

  @override
  State<HomeControlApp> createState() => _HomeControlAppState();
}

class _HomeControlAppState extends State<HomeControlApp> {
  final BtController _ctrl = BtController();
  int _tab = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return MaterialApp(
          title: 'Home Control',
          debugShowCheckedModeBanner: false,
          themeMode: _ctrl.darkMode ? ThemeMode.dark : ThemeMode.light,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.indigo,
              brightness: Brightness.light,
            ),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.indigo,
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
          ),
          home: Scaffold(
            appBar: AppBar(
              title: const Text(
                'Home Appliances',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              actions: [
                if (_ctrl.alarmOn)
                  const Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: Icon(Icons.warning_amber_rounded, color: Colors.red),
                  ),
              ],
            ),
            body: IndexedStack(
              index: _tab,
              children: [
                HomeScreen(ctrl: _ctrl),
                LogsScreen(ctrl: _ctrl),
                TerminalScreen(ctrl: _ctrl),
                SettingsScreen(ctrl: _ctrl),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Badge.count(
                    count: _ctrl.logs.length,
                    isLabelVisible: _ctrl.logs.isNotEmpty,
                    child: const Icon(Icons.history),
                  ),
                  label: 'Logs',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.terminal_outlined),
                  selectedIcon: Icon(Icons.terminal),
                  label: 'Terminal',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: 'Settings',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
