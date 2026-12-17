import 'package:flutter/material.dart';
import 'app_log.dart';
import 'bt_controller.dart';

// dedicated logs page with category filters for every system event
class LogsScreen extends StatefulWidget {
  final BtController ctrl;

  const LogsScreen({super.key, required this.ctrl});

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  LogCategory? _selected;

  String _label(LogCategory? cat) {
    switch (cat) {
      case null:
        return 'All';
      case LogCategory.door:
        return 'Door';
      case LogCategory.lamp:
        return 'Lamp';
      case LogCategory.plug:
        return 'Plug';
      case LogCategory.alarm:
        return 'Alarm';
      case LogCategory.system:
        return 'System';
    }
  }

  IconData _icon(LogCategory? cat) {
    switch (cat) {
      case null:
        return Icons.list_alt;
      case LogCategory.door:
        return Icons.door_front_door;
      case LogCategory.lamp:
        return Icons.lightbulb;
      case LogCategory.plug:
        return Icons.bolt;
      case LogCategory.alarm:
        return Icons.warning_amber_rounded;
      case LogCategory.system:
        return Icons.bluetooth;
    }
  }

  Color _color(LogCategory? cat) {
    switch (cat) {
      case null:
        return Colors.indigo;
      case LogCategory.door:
        return Colors.deepPurple;
      case LogCategory.lamp:
        return Colors.amber.shade800;
      case LogCategory.plug:
        return Colors.teal;
      case LogCategory.alarm:
        return Colors.red;
      case LogCategory.system:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = widget.ctrl.filteredLogs(_selected);
    final filters = <LogCategory?>[null, ...LogCategory.values];

    return Column(
      children: [
        // horizontal filter chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: Row(
            children: filters.map((cat) {
              final active = _selected == cat;
              final color = _color(cat);
              final count = widget.ctrl.countFor(cat);
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  selected: active,
                  selectedColor: color.withValues(alpha: 0.18),
                  checkmarkColor: color,
                  avatar: Icon(_icon(cat), size: 17, color: color),
                  label: Text('${_label(cat)} ($count)'),
                  onSelected: (_) => setState(() => _selected = cat),
                ),
              );
            }).toList(),
          ),
        ),

        // summary and clear row
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${items.length} event${items.length == 1 ? '' : 's'}',
                style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
              ),
              TextButton.icon(
                onPressed: items.isEmpty
                    ? null
                    : () => widget.ctrl.clearLogs(category: _selected),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(_selected == null ? 'Clear All' : 'Clear ${_label(_selected)}'),
              ),
            ],
          ),
        ),

        // event list
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_icon(_selected), size: 52, color: cs.outline),
                      const SizedBox(height: 10),
                      Text(
                        'No ${_selected == null ? '' : '${_label(_selected).toLowerCase()} '}events yet.',
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final entry = items[i];
                    final color = _color(entry.category);
                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.7)),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: color.withValues(alpha: 0.15),
                          child: Icon(_icon(entry.category), color: color, size: 20),
                        ),
                        title: Text(
                          entry.title,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                        subtitle: Text(
                          '${entry.detail}\n${widget.ctrl.formatNiceTime(entry.time, withSeconds: true)}',
                          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                        ),
                        isThreeLine: true,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
