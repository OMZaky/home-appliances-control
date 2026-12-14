import 'package:flutter/material.dart';
import 'bt_controller.dart';

// settings page with demo mode, appearance, bluetooth options, and pinout info
class SettingsScreen extends StatelessWidget {
  final BtController ctrl;

  const SettingsScreen({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const _SectionHeader(title: 'Testing & Demo'),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: cs.outlineVariant),
          ),
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.science, color: Colors.deepPurple),
                title: const Text('Demo Mode (no hardware)'),
                subtitle: const Text('Simulates TM4C123 responses and 1 s temp updates'),
                value: ctrl.demoMode,
                onChanged: (v) => ctrl.toggleDemoMode(v),
              ),
              if (ctrl.demoMode) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: ctrl.toggleDemoDoor,
                          icon: const Icon(Icons.door_front_door_outlined, size: 18),
                          label: const Text('Toggle Door'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: ctrl.triggerDemoHeatSpike,
                          icon: const Icon(Icons.local_fire_department, size: 18, color: Colors.red),
                          label: const Text('Heat Spike'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 14),
        const _SectionHeader(title: 'Appearance & Display'),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: cs.outlineVariant),
          ),
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined, color: Colors.indigo),
                title: const Text('Dark Mode'),
                subtitle: const Text('Switch between light and dark theme'),
                value: ctrl.darkMode,
                onChanged: (v) => ctrl.setDarkMode(v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.thermostat_outlined, color: Colors.orange),
                title: const Text('Display Temperature in °F'),
                subtitle: const Text('Board protocol still uses °C'),
                value: ctrl.useFahrenheit,
                onChanged: (v) => ctrl.setUseFahrenheit(v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.vibration, color: Colors.teal),
                title: const Text('Haptic Feedback'),
                subtitle: const Text('Vibrate gently on switches and alerts'),
                value: ctrl.hapticsEnabled,
                onChanged: (v) => ctrl.setHapticsEnabled(v),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),
        const _SectionHeader(title: 'Bluetooth & Protocol'),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: cs.outlineVariant),
          ),
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.sync, color: Colors.blue),
                title: const Text('Auto-sync on connect'),
                subtitle: const Text('Send STATUS? automatically after HC-05 connects'),
                value: ctrl.autoStatusOnConnect,
                onChanged: (v) => ctrl.setAutoStatusOnConnect(v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.keyboard_return, color: Colors.blueGrey),
                title: const Text('Use CRLF (\\r\\n) line ending'),
                subtitle: const Text('Default is \\n (newline only)'),
                value: ctrl.useCrLf,
                onChanged: (v) => ctrl.setUseCrLf(v),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.refresh),
                title: const Text('Request STATUS? Now'),
                trailing: const Icon(Icons.chevron_right),
                enabled: ctrl.connected,
                onTap: () {
                  ctrl.sendLine('STATUS?');
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Requested STATUS? from board'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),
        const _SectionHeader(title: 'Hardware Reference & Data'),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: cs.outlineVariant),
          ),
          child: Column(
            children: [
              const ExpansionTile(
                leading: Icon(Icons.memory, color: Colors.green),
                title: Text('TM4C123 Pin Map'),
                subtitle: Text('HC-05 default: 9600 baud, PIN 1234'),
                childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'PA2 -> Lamp Relay IN1\n'
                      'PA3 -> Plug Relay IN2\n'
                      'PA4 <- Door Reed Switch (other wire to GND)\n'
                      'PE3 <- LM35 OUT (AIN0)\n'
                      'PB0 <- HC-05 TXD (U1Rx)\n'
                      'PB1 -> HC-05 RXD (U1Tx)\n'
                      'Common GND shared with external 5 V supply',
                      style: TextStyle(fontFamily: 'monospace', fontSize: 12.5, height: 1.5),
                    ),
                  ),
                ],
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: Text('Clear All Saved Logs (${ctrl.logs.length})'),
                onTap: ctrl.logs.isEmpty ? null : () => ctrl.clearLogs(),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.restore),
                title: const Text('Reset App Settings'),
                onTap: () => ctrl.resetSettings(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 6),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
