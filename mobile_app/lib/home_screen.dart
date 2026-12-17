import 'package:flutter/material.dart';
import 'package:flutter_blue_classic/flutter_blue_classic.dart';
import 'bt_controller.dart';
import 'temp_chart.dart';

// main dashboard with controls, live graph, countdown timers, and auto-rule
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
                  leading: const Icon(Icons.bluetooth, color: Colors.indigo),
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

  void _openTimerPicker(
    BuildContext context, {
    required String title,
    required int? activeSecs,
    required ValueChanged<int> onPick,
    required VoidCallback onCancel,
  }) {
    const presets = <(String, int)>[
      ('10 sec', 10),
      ('1 min', 60),
      ('5 min', 300),
      ('15 min', 900),
      ('30 min', 1800),
    ];

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$title Auto-Off Timer',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text('Turns on now and switches off automatically when time ends.'),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ...presets.map(
                  (item) => ActionChip(
                    avatar: const Icon(Icons.timer_outlined, size: 17),
                    label: Text(item.$1),
                    onPressed: () {
                      Navigator.pop(ctx);
                      onPick(item.$2);
                    },
                  ),
                ),
                if (activeSecs != null)
                  ActionChip(
                    avatar: const Icon(Icons.close, size: 17, color: Colors.red),
                    label: const Text('Cancel Timer'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      onCancel();
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Color> _tempGradient() {
    if (ctrl.alarmOn) {
      return [Colors.red.shade600, Colors.deepOrange.shade600];
    }
    if (ctrl.tempC != null && ctrl.tempC! >= ctrl.tempLimit - 2) {
      return [Colors.orange.shade600, Colors.amber.shade700];
    }
    return [Colors.indigo.shade600, Colors.cyan.shade600];
  }

  String _ruleHint(TempAutoRule rule) {
    switch (rule) {
      case TempAutoRule.none:
        return 'Shows the red alert banner only without changing the socket.';
      case TempAutoRule.autoCool:
        return 'Turns Power Plug ON when hot (e.g. fan) and turns it back OFF once cool.';
      case TempAutoRule.safetyCut:
        return 'Cuts Power Plug OFF immediately if room temperature exceeds the limit.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final doorOpen = ctrl.doorState == 'OPEN';
    final doorClosed = ctrl.doorState == 'CLOSED';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        // connection status bar
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: ctrl.connected
                ? Colors.green.withValues(alpha: 0.12)
                : cs.surfaceContainerHighest.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: ctrl.connected ? Colors.green.withValues(alpha: 0.4) : cs.outlineVariant,
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ctrl.connecting
                      ? Colors.amber
                      : ctrl.connected
                          ? Colors.green
                          : Colors.grey,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            ctrl.connecting
                                ? 'Connecting...'
                                : ctrl.connected
                                    ? ctrl.deviceName
                                    : 'Not Connected',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (ctrl.demoMode) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.deepPurple.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'DEMO',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.deepPurple,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      ctrl.connected
                          ? '9600 baud link active'
                          : 'Connect HC-05 or enable Demo in Settings',
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: ctrl.connecting
                    ? null
                    : () {
                        if (ctrl.connected) {
                          ctrl.disconnect();
                        } else {
                          _pickDevice(context);
                        }
                      },
                icon: Icon(ctrl.connected ? Icons.link_off : Icons.bluetooth_searching, size: 18),
                label: Text(ctrl.connected ? 'Disconnect' : 'Connect'),
              ),
            ],
          ),
        ),

        // animated high-temperature alert banner
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          child: ctrl.alarmOn
              ? Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.red.shade700, Colors.redAccent.shade400],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.red.withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'High Temperature Alert! Room exceeded ${ctrl.tempLimit} °C.',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),

        const SizedBox(height: 12),

        // room temperature hero card
        AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: _tempGradient(),
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: _tempGradient().first.withValues(alpha: 0.28),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.thermostat, color: Colors.white, size: 36),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Room Temperature',
                      style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 4),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Text(
                        ctrl.tempC == null ? '--.- ${ctrl.tempUnit}' : ctrl.formatTemp(ctrl.tempC!),
                        key: ValueKey(ctrl.tempC?.toStringAsFixed(1) ?? 'none'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      ctrl.tempAgeText,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 6),
                  IconButton(
                    tooltip: 'Sync STATUS?',
                    onPressed: ctrl.connected ? () => ctrl.sendLine('STATUS?') : null,
                    icon: const Icon(Icons.sync, color: Colors.white),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // live temperature graph with limit threshold line
        TempChartCard(
          history: ctrl.tempHistory,
          limitC: ctrl.tempLimit,
          alarmOn: ctrl.alarmOn,
          formatTempShort: ctrl.formatTempShort,
        ),

        const SizedBox(height: 12),

        // lamp and power plug toggle cards with auto-off timers
        Row(
          children: [
            Expanded(
              child: _ApplianceCard(
                title: 'Lamp',
                activeColor: Colors.amber.shade700,
                activeBg: Colors.amber.withValues(alpha: 0.16),
                iconOn: Icons.lightbulb,
                iconOff: Icons.lightbulb_outline,
                isOn: ctrl.lampOn,
                syncing: ctrl.lampSyncing,
                enabled: ctrl.connected,
                timerText: ctrl.lampTimerSecs == null ? null : ctrl.formatCountdown(ctrl.lampTimerSecs!),
                onToggle: () => ctrl.setLamp(!ctrl.lampOn),
                onChanged: (v) => ctrl.setLamp(v),
                onTimerTap: () => _openTimerPicker(
                  context,
                  title: 'Lamp',
                  activeSecs: ctrl.lampTimerSecs,
                  onPick: ctrl.startLampTimer,
                  onCancel: ctrl.cancelLampTimer,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ApplianceCard(
                title: 'Power Plug',
                activeColor: Colors.teal.shade600,
                activeBg: Colors.teal.withValues(alpha: 0.16),
                iconOn: Icons.bolt,
                iconOff: Icons.power_outlined,
                isOn: ctrl.plugOn,
                syncing: ctrl.plugSyncing,
                enabled: ctrl.connected,
                timerText: ctrl.plugTimerSecs == null ? null : ctrl.formatCountdown(ctrl.plugTimerSecs!),
                onToggle: () => ctrl.setPlug(!ctrl.plugOn),
                onChanged: (v) => ctrl.setPlug(v),
                onTimerTap: () => _openTimerPicker(
                  context,
                  title: 'Power Plug',
                  activeSecs: ctrl.plugTimerSecs,
                  onPick: ctrl.startPlugTimer,
                  onCancel: ctrl.cancelPlugTimer,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // animated door status card with styled timestamp
        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: ctrl.connected ? ctrl.toggleDoor : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: doorOpen
                  ? Colors.red.withValues(alpha: 0.10)
                  : doorClosed
                      ? Colors.green.withValues(alpha: 0.10)
                      : cs.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: doorOpen
                    ? Colors.red.withValues(alpha: 0.45)
                    : doorClosed
                        ? Colors.green.withValues(alpha: 0.45)
                        : cs.outlineVariant,
              ),
            ),
            child: Row(
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                  child: CircleAvatar(
                    key: ValueKey(ctrl.doorState),
                    radius: 24,
                    backgroundColor: doorOpen
                        ? Colors.red.withValues(alpha: 0.18)
                        : doorClosed
                            ? Colors.green.withValues(alpha: 0.18)
                            : cs.surfaceContainerHighest,
                    child: Icon(
                      doorOpen
                          ? Icons.meeting_room
                          : doorClosed
                              ? Icons.door_front_door
                              : Icons.help_outline,
                      color: doorOpen ? Colors.red : doorClosed ? Colors.green : cs.onSurfaceVariant,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Door Status',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: doorOpen
                                  ? Colors.red
                                  : doorClosed
                                      ? Colors.green
                                      : Colors.grey,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              ctrl.doorState,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: cs.surface.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.schedule, size: 13, color: cs.onSurfaceVariant),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                ctrl.lastDoorTimeNice ?? 'No door events yet',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: cs.onSurfaceVariant,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: doorOpen,
                  activeTrackColor: Colors.red,
                  onChanged: ctrl.connected ? (v) => ctrl.setDoor(v) : null,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // temperature limit slider and stepper card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: cs.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Icons.tune, color: cs.primary),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Temperature Alert Limit',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                    IconButton(
                      onPressed: ctrl.connected ? () => ctrl.changeLimitStep(-1) : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text(
                      '${ctrl.tempLimit} °C',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    IconButton(
                      onPressed: ctrl.connected ? () => ctrl.changeLimitStep(1) : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                Slider(
                  min: 15,
                  max: 60,
                  divisions: 45,
                  value: ctrl.tempLimit.clamp(15, 60).toDouble(),
                  label: '${ctrl.tempLimit} °C',
                  onChanged: ctrl.connected ? (v) => ctrl.setLimitDraft(v.round()) : null,
                  onChangeEnd: ctrl.connected ? (v) => ctrl.commitLimit(v.round()) : null,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // overheat protection mode card
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: cs.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.security_rounded, color: cs.primary, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Overheat Protection',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: ctrl.autoCoolActive
                            ? Colors.teal.withValues(alpha: 0.16)
                            : ctrl.tempAutoRule != TempAutoRule.none
                                ? cs.primaryContainer
                                : cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        ctrl.autoCoolActive
                            ? 'Cooling'
                            : ctrl.tempAutoRule != TempAutoRule.none
                                ? 'Armed'
                                : 'Alert Only',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: ctrl.autoCoolActive
                              ? Colors.teal
                              : ctrl.tempAutoRule != TempAutoRule.none
                                  ? cs.onPrimaryContainer
                                  : cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _ProtectionModeTile(
                        icon: Icons.notifications_active_outlined,
                        label: 'Alert Only',
                        color: Colors.indigo,
                        selected: ctrl.tempAutoRule == TempAutoRule.none,
                        onTap: () => ctrl.setTempAutoRule(TempAutoRule.none),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ProtectionModeTile(
                        icon: Icons.air,
                        label: 'Auto-Cool',
                        color: Colors.teal,
                        selected: ctrl.tempAutoRule == TempAutoRule.autoCool,
                        onTap: () => ctrl.setTempAutoRule(TempAutoRule.autoCool),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ProtectionModeTile(
                        icon: Icons.shield_outlined,
                        label: 'Safety Cut',
                        color: Colors.redAccent,
                        selected: ctrl.tempAutoRule == TempAutoRule.safetyCut,
                        onTap: () => ctrl.setTempAutoRule(TempAutoRule.safetyCut),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  _ruleHint(ctrl.tempAutoRule),
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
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
  final Color activeColor;
  final Color activeBg;
  final IconData iconOn;
  final IconData iconOff;
  final bool isOn;
  final bool syncing;
  final bool enabled;
  final String? timerText;
  final VoidCallback onToggle;
  final ValueChanged<bool> onChanged;
  final VoidCallback onTimerTap;

  const _ApplianceCard({
    required this.title,
    required this.activeColor,
    required this.activeBg,
    required this.iconOn,
    required this.iconOff,
    required this.isOn,
    required this.syncing,
    required this.enabled,
    required this.timerText,
    required this.onToggle,
    required this.onChanged,
    required this.onTimerTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: enabled ? onToggle : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.fromLTRB(14, 14, 10, 10),
        decoration: BoxDecoration(
          color: isOn ? activeBg : cs.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isOn ? activeColor : cs.outlineVariant,
            width: isOn ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AnimatedScale(
                  scale: isOn ? 1.15 : 1.0,
                  duration: const Duration(milliseconds: 180),
                  child: CircleAvatar(
                    backgroundColor: isOn ? activeColor : cs.surfaceContainerHighest,
                    child: Icon(
                      isOn ? iconOn : iconOff,
                      color: isOn ? Colors.white : cs.onSurfaceVariant,
                    ),
                  ),
                ),
                Switch(
                  value: isOn,
                  activeTrackColor: activeColor,
                  onChanged: enabled ? onChanged : null,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 2),
            Row(
              children: [
                Text(
                  isOn ? 'ON' : 'OFF',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: isOn ? activeColor : cs.onSurfaceVariant,
                  ),
                ),
                if (syncing) ...[
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 10,
                    height: 10,
                    child: CircularProgressIndicator(strokeWidth: 2, color: activeColor),
                  ),
                ],
                const Spacer(),
                if (timerText != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: activeColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      timerText!,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: activeColor,
                      ),
                    ),
                  ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Auto-off timer',
                  onPressed: enabled ? onTimerTap : null,
                  icon: Icon(
                    timerText != null ? Icons.timer : Icons.timer_outlined,
                    size: 19,
                    color: timerText != null ? activeColor : cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProtectionModeTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _ProtectionModeTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.14)
              : cs.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : cs.outlineVariant,
            width: selected ? 1.6 : 1.0,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: selected ? color : cs.onSurfaceVariant, size: 22),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? color : cs.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
