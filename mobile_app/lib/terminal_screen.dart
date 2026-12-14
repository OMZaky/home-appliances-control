import 'package:flutter/material.dart';
import 'bt_controller.dart';

// raw bluetooth ascii terminal for sending commands and checking replies
class TerminalScreen extends StatefulWidget {
  final BtController ctrl;

  const TerminalScreen({super.key, required this.ctrl});

  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen> {
  final TextEditingController _input = TextEditingController();
  final List<String> _quickCmds = const [
    'LAMP:1',
    'LAMP:0',
    'PLUG:1',
    'PLUG:0',
    'LIMIT:25',
    'STATUS?',
  ];

  void _sendInput() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    widget.ctrl.sendLine(text);
    _input.clear();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.ctrl.terminalLines.reversed.toList();

    return Column(
      children: [
        // quick command buttons
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              ..._quickCmds.map(
                (cmd) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    label: Text(cmd),
                    onPressed: widget.ctrl.connected ? () => widget.ctrl.sendLine(cmd) : null,
                  ),
                ),
              ),
              FilterChip(
                label: Text(widget.ctrl.useCrLf ? r'\r\n' : r'\n'),
                selected: widget.ctrl.useCrLf,
                onSelected: (v) {
                  setState(() {
                    widget.ctrl.useCrLf = v;
                  });
                },
              ),
            ],
          ),
        ),

        // message log
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(12),
            ),
            child: lines.isEmpty
                ? const Center(
                    child: Text(
                      'No messages yet.',
                      style: TextStyle(color: Colors.white54),
                    ),
                  )
                : ListView.builder(
                    reverse: true,
                    itemCount: lines.length,
                    itemBuilder: (_, i) {
                      final line = lines[i];
                      return Text(
                        '${line.isOutgoing ? '→' : '←'} ${line.text}',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                          color: line.isOutgoing ? Colors.lightBlueAccent : Colors.greenAccent,
                        ),
                      );
                    },
                  ),
          ),
        ),

        // manual text box
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  decoration: const InputDecoration(
                    hintText: 'Send command (e.g. LAMP:1)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onSubmitted: (_) => _sendInput(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: widget.ctrl.connected ? _sendInput : null,
                child: const Text('Send'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
