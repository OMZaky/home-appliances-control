import 'package:flutter/material.dart';
import 'package:flutter_blue_classic/flutter_blue_classic.dart';
import 'bt_controller.dart';

// main dashboard tab for controlling lamp, plug, limit, and viewing door log
class HomeScreen extends StatelessWidget {
  final BtController ctrl;

  const HomeScreen({super.key, required this.ctrl});

  Future<void> _pickDevice(BuildContext context) async {
    final devices = await ctrl.getPairedDevices();
    if (!context.mounted) return;

    if (devices.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No paired devices found. Pair HC-05 in phone settings first (PIN 1234).'),
        ),
      );
      return;
    }

    final picked = await showDialog<BluetoothDevice>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Select HC-05 Device'),
        children: devices
            .map(
              (d) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, d),
                child: ListTile(
                  leading: const Icon(Icons.bluetooth),
                  title: Text(d.name ?? 'Unknown'),
                  subtitle: Text(d.address),
                ),
              ),
            )
            .toList(),
      ),
    );

    if (picked != null && context.mounted) {
      final err = await ctrl.connectToDevice(picked);
      if (err != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Connection failed: $err')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // bluetooth connection card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      ctrl.connected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                      color: ctrl.connected ? Colors.green : cs.outline,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        ctrl.connecting
                            ? 'Connecting...'
                            : ctrl.connected
                                ? 'Connected: ${ctrl.deviceName}'
                                : 'Disconnected',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                    ),
                    FilledButton(
                      onPressed: ctrl.connecting
                          ? null
                          : () {
                              if (ctrl.connected) {
                                ctrl.disconnect();
                              } else {
                                _pickDevice(context);
                              }
                            },
                      child: Text(ctrl.connected ? 'Disconnect' : 'Connect'),
                    ),
                  ],
                ),
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Demo Mode (no hardware)'),
                    Switch(
                      value: ctrl.demoMode,
                      onChanged: (v) => ctrl.toggleDemoMode(v),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 10),

        // temperature alarm banner
        if (ctrl.alarmOn)
          Card(
            color: cs.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: cs.onErrorContainer),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Alert: room temperature is above ${ctrl.tempLimit} °C!',
                      style: TextStyle(
                        color: cs.onErrorContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        if (ctrl.alarmOn) const SizedBox(height: 10),

        // temperature card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Room Temperature', style: TextStyle(color: cs.outline)),
                    const SizedBox(height: 4),
                    Text(
                      ctrl.tempC == null ? '--.- °C' : '${ctrl.tempC!.toStringAsFixed(1)} °C',
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Updated', style: TextStyle(color: cs.outline)),
                    const SizedBox(height: 4),
                    Text(ctrl.tempAgeText, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 10),

        // lamp and plug controls
        Row(
          children: [
            Expanded(
              child: _ApplianceCard(
                title: 'Lamp',
                icon: Icons.lightbulb_outline,
                isOn: ctrl.lampOn,
                pending: ctrl.lampPending,
                enabled: ctrl.connected,
                onChanged: (v) => ctrl.setLamp(v),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ApplianceCard(
                title: 'Power Plug',
                icon: Icons.power_outlined,
                isOn: ctrl.plugOn,
                pending: ctrl.plugPending,
                enabled: ctrl.connected,
                onChanged: (v) => ctrl.setPlug(v),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // door status card
        Card(
          child: ListTile(
            leading: Icon(
              ctrl.doorState == 'OPEN' ? Icons.door_front_door_outlined : Icons.door_front_door,
              color: ctrl.doorState == 'OPEN' ? Colors.red : Colors.green,
            ),
            title: const Text('Door Status'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (ctrl.demoMode)
                  TextButton(
                    onPressed: ctrl.toggleDemoDoor,
                    child: const Text('Simulate'),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: ctrl.doorState == 'OPEN'
                        ? Colors.red.withValues(alpha: 0.15)
                        : ctrl.doorState == 'CLOSED'
                            ? Colors.green.withValues(alpha: 0.15)
                            : cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    ctrl.doorState,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: ctrl.doorState == 'OPEN'
                          ? Colors.red
                          : ctrl.doorState == 'CLOSED'
                              ? Colors.green
                              : cs.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 10),

        // temperature limit stepper card
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Expanded(
                  child: Text('Temp Limit', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
                IconButton(
                  onPressed: () => ctrl.changeLimitStep(-1),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text(
                  '${ctrl.tempLimit} °C',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  onPressed: () => ctrl.changeLimitStep(1),
                  icon: const Icon(Icons.add_circle_outline),
                ),
                const SizedBox(width: 4),
                FilledButton.tonal(
                  onPressed: ctrl.connected ? ctrl.sendLimit : null,
                  child: const Text('Set'),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 10),

        // door log card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Door Event Log',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      onPressed: ctrl.connected ? () => ctrl.sendLine('STATUS?') : null,
                      child: const Text('Sync'),
                    ),
                    TextButton(
                      onPressed: ctrl.doorLog.isEmpty ? null : ctrl.clearDoorLog,
                      child: const Text('Clear'),
                    ),
                  ],
                ),
                const Divider(),
                if (ctrl.doorLog.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: Text('No door events recorded yet.')),
                  )
                else
                  ...ctrl.doorLog.map(
                    (item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(item.time, style: const TextStyle(fontFamily: 'monospace')),
                          Text(
                            item.state,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: item.state == 'OPEN' ? Colors.red : Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ApplianceCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool isOn;
  final bool pending;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _ApplianceCard({
    required this.title,
    required this.icon,
    required this.isOn,
    required this.pending,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: isOn ? Colors.amber.shade700 : null),
                Switch(
                  value: isOn,
                  onChanged: enabled ? onChanged : null,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(
              pending ? 'Waiting...' : (isOn ? 'ON' : 'OFF'),
              style: TextStyle(
                color: isOn ? Colors.green : Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
