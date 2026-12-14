import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_classic/flutter_blue_classic.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DoorLogItem {
  final String time;
  final String state;

  DoorLogItem(this.time, this.state);

  Map<String, String> toMap() => {'time': time, 'state': state};

  factory DoorLogItem.fromMap(Map<String, dynamic> map) {
    return DoorLogItem(map['time'] ?? '', map['state'] ?? '');
  }
}

class TerminalLine {
  final String text;
  final bool isOutgoing;

  TerminalLine(this.text, this.isOutgoing);
}

// handles bluetooth connection, protocol lines, and door log
class BtController extends ChangeNotifier {
  static const String _logKey = 'door_log_items';

  final FlutterBlueClassic _bt = FlutterBlueClassic();
  BluetoothConnection? _conn;
  StreamSubscription<Uint8List>? _rxSub;
  Timer? _demoTimer;
  Timer? _ageTimer;

  bool connected = false;
  bool connecting = false;
  bool demoMode = false;
  String deviceName = '';

  bool lampOn = false;
  bool plugOn = false;
  bool lampPending = false;
  bool plugPending = false;

  String doorState = 'UNKNOWN';
  double? tempC;
  DateTime? lastTempAt;
  int tempLimit = 30;
  bool alarmOn = false;
  bool useCrLf = false;

  final List<DoorLogItem> doorLog = [];
  final List<TerminalLine> terminalLines = [];
  String _rxBuffer = '';
  double _demoTemp = 26.4;
  bool _disposed = false;

  BtController() {
    _loadDoorLog();
    _ageTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (lastTempAt != null) {
        notifyListeners();
      }
    });
  }

  String get tempAgeText {
    if (lastTempAt == null) return 'never';
    final secs = DateTime.now().difference(lastTempAt!).inSeconds;
    if (secs < 2) return 'just now';
    return '$secs s ago';
  }

  Future<bool> _askPermissions() async {
    final statuses = await [
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
      Permission.locationWhenInUse,
    ].request();
    final btOk = statuses[Permission.bluetoothConnect]?.isGranted ?? false;
    final legacyOk = statuses[Permission.locationWhenInUse]?.isGranted ?? false;
    return btOk || legacyOk;
  }

  Future<List<BluetoothDevice>> getPairedDevices() async {
    await _askPermissions();
    final enabled = await _bt.isEnabled;
    if (!enabled) {
      _bt.turnOn();
      return [];
    }
    return await _bt.bondedDevices ?? [];
  }

  Future<String?> connectToDevice(BluetoothDevice device) async {
    await disconnect();
    demoMode = false;
    connecting = true;
    notifyListeners();

    try {
      final conn = await _bt.connect(device.address);
      if (conn == null) {
        connecting = false;
        notifyListeners();
        return 'could not open connection';
      }

      _conn = conn;
      connected = true;
      connecting = false;
      deviceName = device.name ?? device.address;
      _rxBuffer = '';

      _rxSub = conn.input?.listen(
        (bytes) {
          _onBytesReceived(ascii.decode(bytes, allowInvalid: true));
        },
        onDone: () {
          disconnect();
        },
      );

      notifyListeners();
      // ask board for current state right after connecting
      Future.delayed(const Duration(milliseconds: 250), () {
        if (connected && !demoMode) {
          sendLine('STATUS?');
        }
      });
      return null;
    } catch (e) {
      connecting = false;
      connected = false;
      notifyListeners();
      return e.toString();
    }
  }

  void toggleDemoMode(bool enable) {
    disconnect();
    if (!enable) return;

    demoMode = true;
    connected = true;
    deviceName = 'Demo Board';
    tempC = _demoTemp;
    lastTempAt = DateTime.now();
    doorState = 'CLOSED';
    alarmOn = _demoTemp > tempLimit;
    _addTerminal('connected to demo simulator', false);
    notifyListeners();

    // simulate 1-second lm35 readings
    _demoTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!demoMode) return;
      _demoTemp += 0.2;
      if (_demoTemp > 33.0) _demoTemp = 25.0;
      handleIncomingLine('TEMP:${_demoTemp.toStringAsFixed(1)}');
    });
  }

  void toggleDemoDoor() {
    if (!demoMode) return;
    handleIncomingLine(doorState == 'OPEN' ? 'DOOR:CLOSED' : 'DOOR:OPEN');
  }

  Future<void> disconnect() async {
    _demoTimer?.cancel();
    _demoTimer = null;
    demoMode = false;

    await _rxSub?.cancel();
    _rxSub = null;
    await _conn?.close();
    _conn = null;

    connected = false;
    connecting = false;
    deviceName = '';
    lampPending = false;
    plugPending = false;
    notifyListeners();
  }

  void sendLine(String text) {
    final clean = text.trim();
    if (clean.isEmpty || !connected) return;

    _addTerminal(clean, true);

    if (demoMode) {
      _handleDemoCommand(clean);
      return;
    }

    final ending = useCrLf ? '\r\n' : '\n';
    _conn?.writeString('$clean$ending');
  }

  void setLamp(bool on) {
    if (!connected) return;
    lampPending = true;
    notifyListeners();
    sendLine(on ? 'LAMP:1' : 'LAMP:0');
  }

  void setPlug(bool on) {
    if (!connected) return;
    plugPending = true;
    notifyListeners();
    sendLine(on ? 'PLUG:1' : 'PLUG:0');
  }

  void changeLimitStep(int delta) {
    tempLimit += delta;
    notifyListeners();
  }

  void sendLimit() {
    if (!connected) return;
    sendLine('LIMIT:$tempLimit');
  }

  void clearDoorLog() async {
    doorLog.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_logKey);
  }

  void _onBytesReceived(String chunk) {
    _rxBuffer += chunk;
    while (_rxBuffer.contains('\n')) {
      final idx = _rxBuffer.indexOf('\n');
      final line = _rxBuffer.substring(0, idx).replaceAll('\r', '').trim();
      _rxBuffer = _rxBuffer.substring(idx + 1);
      if (line.isNotEmpty) {
        handleIncomingLine(line);
      }
    }
  }

  // parses one complete line from the board
  void handleIncomingLine(String line) {
    _addTerminal(line, false);

    if (line.startsWith('TEMP:')) {
      final val = double.tryParse(line.substring(5));
      if (val != null) {
        tempC = val;
        lastTempAt = DateTime.now();
        if (demoMode) {
          final nextAlarm = val > tempLimit;
          if (nextAlarm != alarmOn) {
            alarmOn = nextAlarm;
            _addTerminal(alarmOn ? 'ALARM:1' : 'ALARM:0', false);
          }
        }
      }
    } else if (line == 'DOOR:OPEN' || line == 'DOOR:CLOSED') {
      final nextDoor = line.substring(5);
      if (doorState != nextDoor || doorLog.isEmpty) {
        doorLog.insert(0, DoorLogItem(_formatNow(), nextDoor));
        if (doorLog.length > 50) {
          doorLog.removeLast();
        }
        _saveDoorLog();
      }
      doorState = nextDoor;
    } else if (line == 'ALARM:1' || line == 'ALARM:0') {
      alarmOn = line.endsWith('1');
    } else if (line == 'ACK:LAMP:1' || line == 'LAMP:1') {
      lampOn = true;
      lampPending = false;
    } else if (line == 'ACK:LAMP:0' || line == 'LAMP:0') {
      lampOn = false;
      lampPending = false;
    } else if (line == 'ACK:PLUG:1' || line == 'PLUG:1') {
      plugOn = true;
      plugPending = false;
    } else if (line == 'ACK:PLUG:0' || line == 'PLUG:0') {
      plugOn = false;
      plugPending = false;
    } else if (line.startsWith('ACK:LIMIT:')) {
      final val = int.tryParse(line.substring(10));
      if (val != null) {
        tempLimit = val;
      }
    }

    notifyListeners();
  }

  void _handleDemoCommand(String cmd) {
    Future.delayed(const Duration(milliseconds: 120), () {
      if (!demoMode) return;
      if (cmd == 'LAMP:1' || cmd == 'LAMP:0') {
        handleIncomingLine('ACK:$cmd');
      } else if (cmd == 'PLUG:1' || cmd == 'PLUG:0') {
        handleIncomingLine('ACK:$cmd');
      } else if (cmd.startsWith('LIMIT:')) {
        final v = int.tryParse(cmd.substring(6));
        if (v != null) {
          handleIncomingLine('ACK:$cmd');
          final nextAlarm = (tempC ?? 0) > v;
          if (nextAlarm != alarmOn) {
            handleIncomingLine(nextAlarm ? 'ALARM:1' : 'ALARM:0');
          }
        } else {
          handleIncomingLine('ERR:$cmd');
        }
      } else if (cmd == 'STATUS?') {
        handleIncomingLine(lampOn ? 'LAMP:1' : 'LAMP:0');
        handleIncomingLine(plugOn ? 'PLUG:1' : 'PLUG:0');
        handleIncomingLine('DOOR:$doorState');
        handleIncomingLine('TEMP:${(tempC ?? 25.0).toStringAsFixed(1)}');
        handleIncomingLine(alarmOn ? 'ALARM:1' : 'ALARM:0');
      } else {
        handleIncomingLine('ERR:$cmd');
      }
    });
  }

  void _addTerminal(String text, bool isOutgoing) {
    terminalLines.add(TerminalLine(text, isOutgoing));
    if (terminalLines.length > 200) {
      terminalLines.removeAt(0);
    }
  }

  String _formatNow() {
    final d = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
  }

  Future<void> _loadDoorLog() async {
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;
    final raw = prefs.getString(_logKey);
    if (raw == null) return;
    final list = jsonDecode(raw) as List<dynamic>;
    doorLog.clear();
    for (final item in list) {
      doorLog.add(DoorLogItem.fromMap(Map<String, dynamic>.from(item)));
    }
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> _saveDoorLog() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(doorLog.map((e) => e.toMap()).toList());
    await prefs.setString(_logKey, encoded);
  }

  @override
  void dispose() {
    _disposed = true;
    _demoTimer?.cancel();
    _ageTimer?.cancel();
    _rxSub?.cancel();
    _conn?.close();
    super.dispose();
  }
}
