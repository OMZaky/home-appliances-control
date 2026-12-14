import 'package:flutter/material.dart';
import 'bt_controller.dart';
import 'home_screen.dart';
import 'terminal_screen.dart';

void main() {
  runApp(const HomeControlApp());
}

// root app widget with home and terminal tabs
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
    return MaterialApp(
      title: 'Home Control',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
      ),
      home: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Home Appliances Control'),
            ),
            body: _tab == 0 ? HomeScreen(ctrl: _ctrl) : TerminalScreen(ctrl: _ctrl),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.terminal_outlined),
                  selectedIcon: Icon(Icons.terminal),
                  label: 'Terminal',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
