import 'package:flutter/material.dart';
import 'bt_controller.dart';

// clean settings page for demo mode, preferences, pin map, and log cleanup
class SettingsScreen extends StatelessWidget {
  final BtController ctrl;

  const SettingsScreen({super.key, required this.ctrl});

  Future<void> _confirmClearLogs(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Saved Logs?'),
        content: Text('This will remove all ${ctrl.logs.length} saved log events.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await ctrl.clearLogs();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        // highlighted demo mode card
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          decoration: BoxDecoration(
            color: ctrl.demoMode
                ? Colors.deepPurple.withValues(alpha: 0.12)
                : cs.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: ctrl.demoMode ? Colors.deepPurple : cs.outlineVariant,
              width: ctrl.demoMode ? 1.5 : 1.0,
            ),
          ),
          child: SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            secondary: const _IconBadge(
              icon: Icons.science_rounded,
              color: Colors.deepPurple,
            ),
            title: const Text(
              'Demo Mode',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            subtitle: const Text(
              'Simulate the TM4C123 board without hardware',
              style: TextStyle(fontSize: 12.5),
            ),
            value: ctrl.demoMode,
            onChanged: (v) => ctrl.toggleDemoMode(v),
          ),
        ),

        const SizedBox(height: 18),
        const _SectionLabel(title: 'Preferences'),

        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: cs.outlineVariant),
          ),
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                secondary: const _IconBadge(
                  icon: Icons.dark_mode_rounded,
                  color: Colors.indigo,
                ),
                title: const Text(
                  'Dark Mode',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                subtitle: const Text('Use dark color theme', style: TextStyle(fontSize: 12)),
                value: ctrl.darkMode,
                onChanged: (v) => ctrl.setDarkMode(v),
              ),
              const Divider(height: 1, indent: 68),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    const _IconBadge(
                      icon: Icons.thermostat_rounded,
                      color: Colors.orange,
                    ),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Temperature Unit',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                          ),
                          Text(
                            'Display scale on dashboard',
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      style: ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        padding: WidgetStateProperty.all(
                          const EdgeInsets.symmetric(horizontal: 10),
                        ),
                      ),
                      segments: const [
                        ButtonSegment(value: false, label: Text('°C')),
                        ButtonSegment(value: true, label: Text('°F')),
                      ],
                      selected: {ctrl.useFahrenheit},
                      onSelectionChanged: (set) => ctrl.setUseFahrenheit(set.first),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, indent: 68),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                secondary: const _IconBadge(
                  icon: Icons.vibration_rounded,
                  color: Colors.teal,
                ),
                title: const Text(
                  'Haptic Feedback',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                subtitle: const Text('Light vibration on switches and alerts', style: TextStyle(fontSize: 12)),
                value: ctrl.hapticsEnabled,
                onChanged: (v) => ctrl.setHapticsEnabled(v),
              ),
              const Divider(height: 1, indent: 68),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                secondary: const _IconBadge(
                  icon: Icons.notifications_active_rounded,
                  color: Colors.redAccent,
                ),
                title: const Text(
                  'Notifications',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                subtitle: const Text('Alert on high temp and door opened', style: TextStyle(fontSize: 12)),
                value: ctrl.notificationsEnabled,
                onChanged: (v) => ctrl.setNotificationsEnabled(v),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        const _SectionLabel(title: 'Hardware & Data'),

        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: cs.outlineVariant),
          ),
          child: Column(
            children: [
              const ExpansionTile(
                tilePadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                childrenPadding: EdgeInsets.fromLTRB(16, 4, 16, 14),
                shape: Border(),
                leading: _IconBadge(
                  icon: Icons.memory_rounded,
                  color: Colors.green,
                ),
                title: Text(
                  'Hardware Pin Map',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                subtitle: Text(
                  'TM4C123 · HC-05 (9600 baud, PIN 1234)',
                  style: TextStyle(fontSize: 12),
                ),
                children: [
                  _PinRow(pin: 'PA2', color: Colors.amber, label: 'Lamp Relay (IN1)'),
                  _PinRow(pin: 'PA3', color: Colors.teal, label: 'Plug Relay (IN2)'),
                  _PinRow(pin: 'PA4', color: Colors.deepPurple, label: 'Magnetic Door Switch'),
                  _PinRow(pin: 'PE3', color: Colors.orange, label: 'LM35 Temp Sensor (AIN0)'),
                  _PinRow(pin: 'PB0', color: Colors.blue, label: 'HC-05 TXD (U1Rx)'),
                  _PinRow(pin: 'PB1', color: Colors.indigo, label: 'HC-05 RXD (U1Tx)'),
                  _PinRow(pin: 'GND', color: Colors.blueGrey, label: 'Common Ground (5 V Supply)'),
                ],
              ),
              const Divider(height: 1, indent: 68),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: const _IconBadge(
                  icon: Icons.delete_outline_rounded,
                  color: Colors.redAccent,
                ),
                title: const Text(
                  'Clear Saved Logs',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                subtitle: Text(
                  ctrl.logs.isEmpty ? 'No events stored' : '${ctrl.logs.length} saved events',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right),
                enabled: ctrl.logs.isNotEmpty,
                onTap: () => _confirmClearLogs(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String title;

  const _SectionLabel({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 8),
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

class _IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _IconBadge({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, color: color, size: 21),
    );
  }
}

class _PinRow extends StatelessWidget {
  final String pin;
  final Color color;
  final String label;

  const _PinRow({
    required this.pin,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 46,
            padding: const EdgeInsets.symmetric(vertical: 3),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              pin,
              style: TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}
