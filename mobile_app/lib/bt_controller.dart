import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_classic/flutter_blue_classic.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_log.dart';

// automation mode when temperature crosses above the limit
enum TempAutoRule { none, autoCool, safetyCut }

class TerminalLine {
  final String text;
  final bool isOutgoing;

  TerminalLine(this.text, this.isOutgoing);
}

// manages bluetooth connection, fast relay switching, logs, and settings
class BtController extends ChangeNotifier {
  static const String _logKey = 'app_log_entries';
  static const String _darkKey = 'set_dark_mode';
  static const String _fahrKey = 'set_fahrenheit';
  static const String _hapticKey = 'set_haptics';
  static const String _crlfKey = 'set_crlf';
  static const String _ruleKey = 'set_temp_auto_rule';
  static const String _notifyKey = 'set_notifications';
  static const MethodChannel _notifyChannel = MethodChannel('home_control/notify');

  final FlutterBlueClassic _bt = FlutterBlueClassic();
  BluetoothConnection? _conn;
  StreamSubscription<Uint8List>? _rxSub;
  Timer? _demoTimer;
  Timer? _ageTimer;
  Timer? _lampAckTimer;
  Timer? _plugAckTimer;
  Timer? _limitTimer;

  bool connected = false;
  bool connecting = false;
  bool demoMode = false;
  String deviceName = '';

  bool lampOn = false;
  bool plugOn = false;
  bool lampSyncing = false;
  bool plugSyncing = false;
  bool _lampTarget = false;
  bool _plugTarget = false;

  String doorState = 'UNKNOWN';
  double? tempC;
  final List<double> tempHistory = [];
  DateTime? lastTempAt;
  int tempLimit = 30;
  bool alarmOn = false;
  TempAutoRule tempAutoRule = TempAutoRule.none;
  bool _autoCoolActive = false;

  bool get autoCoolActive => _autoCoolActive;

  int? lampTimerSecs;
  int? plugTimerSecs;

  // user settings persisted locally
  bool darkMode = false;
  bool useFahrenheit = false;
  bool hapticsEnabled = true;
  bool notificationsEnabled = true;
  bool useCrLf = false;

  final List<AppLogEntry> logs = [];
  final List<TerminalLine> terminalLines = [];
  String _rxBuffer = '';
  double _demoTemp = 26.4;
  int _demoTicks = 0;
  bool _demoRising = true;
  bool _demoLamp = false;
  bool _demoPlug = false;
  String _demoDoor = 'CLOSED';
  bool _disposed = false;

  BtController() {
    _loadSavedData();
    _ageTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      bool changed = lastTempAt != null;

      // tick down active auto-off timers
      if (connected && lampTimerSecs != null) {
        if (lampTimerSecs! <= 1) {
          lampTimerSecs = null;
          setLamp(false);
          _addLog(LogCategory.lamp, 'Lamp auto-off finished', 'Timer reached 00:00');
        } else {
          lampTimerSecs = lampTimerSecs! - 1;
        }
        changed = true;
      }

      if (connected && plugTimerSecs != null) {
        if (plugTimerSecs! <= 1) {
          plugTimerSecs = null;
          setPlug(false);
          _addLog(LogCategory.plug, 'Plug auto-off finished', 'Timer reached 00:00');
        } else {
          plugTimerSecs = plugTimerSecs! - 1;
        }
        changed = true;
      }

      if (changed) {
        _safeNotify();
      }
    });
  }

  String get tempAgeText {
    if (lastTempAt == null) return 'never';
    final secs = DateTime.now().difference(lastTempAt!).inSeconds;
    if (secs < 2) return 'just now';
    return '$secs s ago';
  }

  String formatTemp(double c) {
    if (useFahrenheit) {
      final f = (c * 9.0 / 5.0) + 32.0;
      return '${f.toStringAsFixed(1)} °F';
    }
    return '${c.toStringAsFixed(1)} °C';
  }

  String get tempUnit => useFahrenheit ? '°F' : '°C';

  String formatCountdown(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  String formatTempShort(double c) {
    if (useFahrenheit) {
      final f = (c * 9.0 / 5.0) + 32.0;
      return '${f.toStringAsFixed(1)}°';
    }
    return '${c.toStringAsFixed(1)}°';
  }

  // formats stored timestamp as today or month day with 12-hour clock
  String formatNiceTime(String raw, {bool withSeconds = false}) {
    final dt = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
    if (dt == null) return raw;

    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final now = DateTime.now();
    final sameDay = dt.year == now.year && dt.month == now.month && dt.day == now.day;
    final datePart = sameDay ? 'Today' : '${months[dt.month - 1]} ${dt.day}';

    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final sec = dt.second.toString().padLeft(2, '0');
    final amPm = dt.hour >= 12 ? 'PM' : 'AM';
    final timePart = withSeconds ? '$hour12:$min:$sec $amPm' : '$hour12:$min $amPm';
    return '$datePart · $timePart';
  }

  String? get lastDoorTime {
    for (final entry in logs) {
      if (entry.category == LogCategory.door) {
        return entry.time;
      }
    }
    return null;
  }

  String? get lastDoorTimeNice => lastDoorTime == null ? null : formatNiceTime(lastDoorTime!);

  List<AppLogEntry> filteredLogs(LogCategory? category) {
    if (category == null) return List.unmodifiable(logs);
    return logs.where((e) => e.category == category).toList();
  }

  int countFor(LogCategory? category) {
    if (category == null) return logs.length;
    return logs.where((e) => e.category == category).length;
  }

  Future<bool> _askPermissions() async {
    final statuses = await [
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
      Permission.locationWhenInUse,
      Permission.notification,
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
    await disconnect(quiet: true);
    demoMode = false;
    connecting = true;
    _safeNotify();

    try {
      final conn = await _bt.connect(device.address);
      if (conn == null) {
        connecting = false;
        _addLog(LogCategory.system, 'Connection failed', device.name ?? device.address);
        _safeNotify();
        return 'could not open connection';
      }

      _conn = conn;
      connected = true;
      connecting = false;
      deviceName = device.name ?? device.address;
      _rxBuffer = '';
      _addLog(LogCategory.system, 'Connected', deviceName);

      _rxSub = conn.input?.listen(
        (bytes) {
          _onBytesReceived(ascii.decode(bytes, allowInvalid: true));
        },
        onDone: () {
          disconnect();
        },
      );

      _safeNotify();
      Future.delayed(const Duration(milliseconds: 200), () {
        if (connected && !demoMode) {
          sendLine('STATUS?');
        }
      });
      return null;
    } catch (e) {
      connecting = false;
      connected = false;
      _addLog(LogCategory.system, 'Connection error', e.toString());
      _safeNotify();
      return e.toString();
    }
  }

  Future<void> toggleDemoMode(bool enable) async {
    await disconnect(quiet: true);
    if (_disposed) return;

    if (!enable) {
      _addLog(LogCategory.system, 'Demo mode off', 'Switched to live Bluetooth');
      _safeNotify();
      return;
    }

    demoMode = true;
    connected = true;
    deviceName = 'Demo Board';
    _demoTemp = 26.4;
    _demoTicks = 0;
    tempHistory.clear();
    _demoRising = true;
    _demoLamp = false;
    _demoPlug = false;
    _demoDoor = 'CLOSED';
    _addTerminal('connected to demo simulator', false);
    _addLog(LogCategory.system, 'Demo mode on', 'Simulated board active');

    // load initial state through the normal protocol
    sendLine('STATUS?');
    _safeNotify();

    // simulate 1-second lm35 sweep and door sensor changes every 10 s
    _demoTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!demoMode) return;
      _demoTicks++;
      if (_demoRising) {
        _demoTemp += 0.6;
        if (_demoTemp >= 33.0) _demoRising = false;
      } else {
        _demoTemp -= 0.6;
        if (_demoTemp <= 25.0) _demoRising = true;
      }
      handleIncomingLine('TEMP:${_demoTemp.toStringAsFixed(1)}');

      if (_demoTicks % 10 == 0) {
        _demoDoor = _demoDoor == 'CLOSED' ? 'OPEN' : 'CLOSED';
        handleIncomingLine('DOOR:$_demoDoor');
      }
    });
  }

  Future<void> disconnect({bool quiet = false}) async {
    final wasConnected = connected;
    final prevName = deviceName;

    _demoTimer?.cancel();
    _demoTimer = null;
    _lampAckTimer?.cancel();
    _plugAckTimer?.cancel();
    demoMode = false;
    _autoCoolActive = false;

    await _rxSub?.cancel();
    _rxSub = null;
    await _conn?.close();
    _conn = null;

    connected = false;
    connecting = false;
    deviceName = '';
    lampSyncing = false;
    plugSyncing = false;
    lampTimerSecs = null;
    plugTimerSecs = null;
    tempHistory.clear();

    if (!quiet && wasConnected) {
      _addLog(LogCategory.system, 'Disconnected', prevName);
    }
    _safeNotify();
  }

  void sendLine(String text) {
    final clean = text.trim();
    if (clean.isEmpty || !connected) return;

    _addTerminal(clean, true);
    if (clean == 'STATUS?') {
      _addLog(LogCategory.system, 'Requested status', 'Sent STATUS?');
    }

    if (demoMode) {
      _handleDemoCommand(clean);
      return;
    }

    final ending = useCrLf ? '\r\n' : '\n';
    _conn?.output.add(Uint8List.fromList(ascii.encode('$clean$ending')));
    _safeNotify();
  }

  // optimistic instant toggle so rapid taps never feel laggy
  void setLamp(bool on) {
    if (!connected) return;
    _buzz();
    lampOn = on;
    _lampTarget = on;
    if (!on) lampTimerSecs = null;
    _lampAckTimer?.cancel();
    lampSyncing = true;
    _addLog(LogCategory.lamp, on ? 'Lamp turned ON' : 'Lamp turned OFF', 'Sent LAMP:${on ? 1 : 0}');
    _safeNotify();

    _lampAckTimer = Timer(const Duration(milliseconds: 1500), () {
      if (lampSyncing && !_disposed) {
        lampSyncing = false;
        if (connected) sendLine('STATUS?');
        _safeNotify();
      }
    });
    sendLine(on ? 'LAMP:1' : 'LAMP:0');
  }

  // optimistic instant toggle so rapid taps never feel laggy
  void setPlug(bool on) {
    if (!connected) return;
    _buzz();
    plugOn = on;
    _plugTarget = on;
    if (!on) {
      plugTimerSecs = null;
      _autoCoolActive = false;
    }
    _plugAckTimer?.cancel();
    plugSyncing = true;
    _addLog(LogCategory.plug, on ? 'Plug turned ON' : 'Plug turned OFF', 'Sent PLUG:${on ? 1 : 0}');
    _safeNotify();

    _plugAckTimer = Timer(const Duration(milliseconds: 1500), () {
      if (plugSyncing && !_disposed) {
        plugSyncing = false;
        if (connected) sendLine('STATUS?');
        _safeNotify();
      }
    });
    sendLine(on ? 'PLUG:1' : 'PLUG:0');
  }

  void startLampTimer(int seconds) {
    if (!connected || seconds <= 0) return;
    if (!lampOn) setLamp(true);
    lampTimerSecs = seconds;
    _addLog(LogCategory.lamp, 'Lamp timer started', 'Auto-off in ${formatCountdown(seconds)}');
    _safeNotify();
  }

  void cancelLampTimer() {
    if (lampTimerSecs == null) return;
    lampTimerSecs = null;
    _addLog(LogCategory.lamp, 'Lamp timer cancelled', 'Manual control kept');
    _safeNotify();
  }

  void startPlugTimer(int seconds) {
    if (!connected || seconds <= 0) return;
    if (!plugOn) setPlug(true);
    plugTimerSecs = seconds;
    _addLog(LogCategory.plug, 'Plug timer started', 'Auto-off in ${formatCountdown(seconds)}');
    _safeNotify();
  }

  void cancelPlugTimer() {
    if (plugTimerSecs == null) return;
    plugTimerSecs = null;
    _addLog(LogCategory.plug, 'Plug timer cancelled', 'Manual control kept');
    _safeNotify();
  }

  void changeLimitStep(int delta) {
    setLimitDraft(tempLimit + delta);
    _limitTimer?.cancel();
    _limitTimer = Timer(const Duration(milliseconds: 300), () {
      if (!_disposed) {
        sendLimit();
      }
    });
  }

  void setLimitDraft(int value) {
    final clamped = value.clamp(-10, 80);
    if (clamped == tempLimit) return;
    tempLimit = clamped;
    _safeNotify();
  }

  void commitLimit(int value) {
    _limitTimer?.cancel();
    setLimitDraft(value);
    sendLimit();
  }

  void sendLimit() {
    if (!connected) return;
    _buzz();
    _addLog(LogCategory.alarm, 'Limit set to $tempLimit °C', 'Sent LIMIT:$tempLimit');
    sendLine('LIMIT:$tempLimit');
  }

  void clearTerminal() {
    terminalLines.clear();
    _safeNotify();
  }

  Future<void> clearLogs({LogCategory? category}) async {
    if (category == null) {
      logs.clear();
    } else {
      logs.removeWhere((e) => e.category == category);
    }
    _safeNotify();
    await _saveLogs();
  }

  Future<void> setDarkMode(bool value) async {
    darkMode = value;
    _safeNotify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_darkKey, value);
  }

  Future<void> setUseFahrenheit(bool value) async {
    useFahrenheit = value;
    _safeNotify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_fahrKey, value);
  }

  Future<void> setHapticsEnabled(bool value) async {
    hapticsEnabled = value;
    _safeNotify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hapticKey, value);
  }

  Future<void> setNotificationsEnabled(bool value) async {
    notificationsEnabled = value;
    if (value) {
      try {
        await Permission.notification.request();
      } catch (_) {}
    }
    _safeNotify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_notifyKey, value);
  }

  Future<void> setUseCrLf(bool value) async {
    useCrLf = value;
    _safeNotify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_crlfKey, value);
  }

  Future<void> setTempAutoRule(TempAutoRule rule) async {
    tempAutoRule = rule;
    if (rule != TempAutoRule.autoCool) {
      _autoCoolActive = false;
    }
    final label = rule == TempAutoRule.autoCool
        ? 'Auto-Cool'
        : rule == TempAutoRule.safetyCut
            ? 'Safety Cut'
            : 'Alert Only';
    _addLog(LogCategory.alarm, 'Overheat mode updated', label);

    if (connected && alarmOn) {
      if (rule == TempAutoRule.autoCool && !plugOn) {
        _autoCoolActive = true;
        setPlug(true);
      } else if (rule == TempAutoRule.safetyCut && plugOn) {
        setPlug(false);
      }
    }

    _safeNotify();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ruleKey, rule.name);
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
        tempHistory.add(val);
        if (tempHistory.length > 45) {
          tempHistory.removeAt(0);
        }
        lastTempAt = DateTime.now();
        if (demoMode) {
          final nextAlarm = val > tempLimit;
          if (nextAlarm != alarmOn) {
            _applyAlarmState(nextAlarm, emitToTerminal: true);
          }
        }
      }
    } else if (line == 'DOOR:OPEN' || line == 'DOOR:CLOSED') {
      final nextDoor = line.substring(5);
      final hasDoorEntry = logs.any((e) => e.category == LogCategory.door);
      final wasOpen = doorState == 'OPEN';
      if (doorState != nextDoor || !hasDoorEntry) {
        _addLog(
          LogCategory.door,
          nextDoor == 'OPEN' ? 'Door opened' : 'Door closed',
          'State changed to $nextDoor',
        );
      }
      if (nextDoor == 'OPEN' && !wasOpen) {
        _sendNotification(2, 'Door Opened', 'Door was opened (${formatNiceTime(_formatNow())})');
      }
      doorState = nextDoor;
    } else if (line == 'ALARM:1' || line == 'ALARM:0') {
      _applyAlarmState(line.endsWith('1'), emitToTerminal: false);
    } else if (line == 'ACK:LAMP:1' || line == 'ACK:LAMP:0') {
      final ackVal = line.endsWith('1');
      if (!lampSyncing || ackVal == _lampTarget) {
        lampOn = ackVal;
        lampSyncing = false;
        _lampAckTimer?.cancel();
      }
    } else if (line == 'LAMP:1' || line == 'LAMP:0') {
      lampOn = line.endsWith('1');
      lampSyncing = false;
      _lampAckTimer?.cancel();
    } else if (line == 'ACK:PLUG:1' || line == 'ACK:PLUG:0') {
      final ackVal = line.endsWith('1');
      if (!plugSyncing || ackVal == _plugTarget) {
        plugOn = ackVal;
        plugSyncing = false;
        _plugAckTimer?.cancel();
      }
    } else if (line == 'PLUG:1' || line == 'PLUG:0') {
      plugOn = line.endsWith('1');
      plugSyncing = false;
      _plugAckTimer?.cancel();
    } else if (line.startsWith('ACK:LIMIT:')) {
      final val = int.tryParse(line.substring(10));
      if (val != null) {
        tempLimit = val;
      }
    } else if (line.startsWith('ERR:')) {
      _addLog(LogCategory.system, 'Board error', line);
    }

    _safeNotify();
  }

  void _applyAlarmState(bool active, {required bool emitToTerminal}) {
    if (emitToTerminal) {
      _addTerminal(active ? 'ALARM:1' : 'ALARM:0', false);
    }
    if (alarmOn != active) {
      if (active) {
        _buzz();
        final alertBody = tempC == null
            ? 'Room temperature exceeded $tempLimit °C'
            : 'Room reached ${formatTemp(tempC!)} (limit $tempLimit °C)';
        _sendNotification(1, 'High Temperature Alert', alertBody);
      }
      final tText = tempC == null ? '--' : '${tempC!.toStringAsFixed(1)} °C';
      _addLog(
        LogCategory.alarm,
        active ? 'High temperature alert' : 'Temperature normal',
        active ? 'Temp $tText exceeded $tempLimit °C' : 'Temp $tText back within $tempLimit °C',
      );
      if (connected) {
        if (active) {
          if (tempAutoRule == TempAutoRule.autoCool && !plugOn) {
            _autoCoolActive = true;
            _addLog(LogCategory.alarm, 'Auto-Cool started', 'Socket ON to cool room');
            setPlug(true);
          } else if (tempAutoRule == TempAutoRule.safetyCut && plugOn) {
            _addLog(LogCategory.alarm, 'Safety cutoff triggered', 'Socket OFF on overheat');
            setPlug(false);
          }
        } else if (_autoCoolActive) {
          _autoCoolActive = false;
          if (plugOn) {
            _addLog(LogCategory.alarm, 'Auto-Cool finished', 'Temp normal, socket OFF');
            setPlug(false);
          }
        }
      }
    }
    alarmOn = active;
  }

  void _handleDemoCommand(String cmd) {
    // fast 25ms reply so demo controls feel immediate
    Future.delayed(const Duration(milliseconds: 25), () {
      if (!demoMode || _disposed) return;
      if (cmd == 'LAMP:1' || cmd == 'LAMP:0') {
        _demoLamp = cmd.endsWith('1');
        handleIncomingLine('ACK:$cmd');
      } else if (cmd == 'PLUG:1' || cmd == 'PLUG:0') {
        _demoPlug = cmd.endsWith('1');
        handleIncomingLine('ACK:$cmd');
      } else if (cmd.startsWith('LIMIT:')) {
        final v = int.tryParse(cmd.substring(6));
        if (v != null) {
          handleIncomingLine('ACK:$cmd');
          final nextAlarm = _demoTemp > v;
          if (nextAlarm != alarmOn) {
            handleIncomingLine(nextAlarm ? 'ALARM:1' : 'ALARM:0');
          }
        } else {
          handleIncomingLine('ERR:$cmd');
        }
      } else if (cmd == 'STATUS?') {
        handleIncomingLine(_demoLamp ? 'LAMP:1' : 'LAMP:0');
        handleIncomingLine(_demoPlug ? 'PLUG:1' : 'PLUG:0');
        handleIncomingLine('DOOR:$_demoDoor');
        handleIncomingLine('TEMP:${_demoTemp.toStringAsFixed(1)}');
        handleIncomingLine(_demoTemp > tempLimit ? 'ALARM:1' : 'ALARM:0');
      } else {
        handleIncomingLine('ERR:$cmd');
      }
    });
  }

  void _buzz() {
    if (hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
  }

  Future<void> _sendNotification(int id, String title, String body) async {
    if (!notificationsEnabled) return;
    try {
      await _notifyChannel.invokeMethod<void>('show', {
        'id': id,
        'title': title,
        'body': body,
      });
    } catch (_) {}
  }

  void _addTerminal(String text, bool isOutgoing) {
    terminalLines.add(TerminalLine(text, isOutgoing));
    if (terminalLines.length > 200) {
      terminalLines.removeAt(0);
    }
  }

  void _addLog(LogCategory category, String title, String detail) {
    logs.insert(
      0,
      AppLogEntry(
        time: _formatNow(),
        category: category,
        title: title,
        detail: detail,
      ),
    );
    if (logs.length > 150) {
      logs.removeLast();
    }
    _saveLogs();
  }

  String _formatNow() {
    final d = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
  }

  Future<void> _loadSavedData() async {
    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;

    darkMode = prefs.getBool(_darkKey) ?? false;
    useFahrenheit = prefs.getBool(_fahrKey) ?? false;
    hapticsEnabled = prefs.getBool(_hapticKey) ?? true;
    notificationsEnabled = prefs.getBool(_notifyKey) ?? true;
    useCrLf = prefs.getBool(_crlfKey) ?? false;
    final rawRule = prefs.getString(_ruleKey) ?? TempAutoRule.none.name;
    tempAutoRule = TempAutoRule.values.firstWhere(
      (e) => e.name == rawRule,
      orElse: () => TempAutoRule.none,
    );

    final raw = prefs.getString(_logKey);
    if (raw != null) {
      final list = jsonDecode(raw) as List<dynamic>;
      logs.clear();
      for (final item in list) {
        logs.add(AppLogEntry.fromMap(Map<String, dynamic>.from(item)));
      }
    }
    _safeNotify();
  }

  Future<void> _saveLogs() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(logs.map((e) => e.toMap()).toList());
    await prefs.setString(_logKey, encoded);
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _demoTimer?.cancel();
    _ageTimer?.cancel();
    _lampAckTimer?.cancel();
    _plugAckTimer?.cancel();
    _limitTimer?.cancel();
    _rxSub?.cancel();
    _conn?.close();
    super.dispose();
  }
}
