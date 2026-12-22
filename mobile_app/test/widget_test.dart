import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:home_appliances_app/app_log.dart';
import 'package:home_appliances_app/bt_controller.dart';
import 'package:home_appliances_app/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('optimistic lamp and plug switching ignores stale ack', () async {
    SharedPreferences.setMockInitialValues({});
    final ctrl = BtController();
    await ctrl.toggleDemoMode(true);
    expect(ctrl.connected, true);

    // tap lamp on then immediately off before first ack returns
    ctrl.setLamp(true);
    expect(ctrl.lampOn, true);
    expect(ctrl.lampSyncing, true);

    ctrl.setLamp(false);
    expect(ctrl.lampOn, false);
    expect(ctrl.lampSyncing, true);

    // stale ack from first tap should not flip lamp back on
    ctrl.handleIncomingLine('ACK:LAMP:1');
    expect(ctrl.lampOn, false);
    expect(ctrl.lampSyncing, true);

    // matching ack clears syncing
    ctrl.handleIncomingLine('ACK:LAMP:0');
    expect(ctrl.lampOn, false);
    expect(ctrl.lampSyncing, false);

    ctrl.setPlug(true);
    expect(ctrl.plugOn, true);
    ctrl.handleIncomingLine('ACK:PLUG:1');
    expect(ctrl.plugSyncing, false);

    ctrl.dispose();
  });

  test('overheat auto-cool and safety cut rules control plug', () async {
    SharedPreferences.setMockInitialValues({});
    final ctrl = BtController();
    await ctrl.toggleDemoMode(true);

    // auto-cool turns plug on when alarm triggers and off when normal
    await ctrl.setTempAutoRule(TempAutoRule.autoCool);
    ctrl.handleIncomingLine('ALARM:1');
    expect(ctrl.plugOn, true);
    expect(ctrl.autoCoolActive, true);

    ctrl.handleIncomingLine('ALARM:0');
    expect(ctrl.plugOn, false);
    expect(ctrl.autoCoolActive, false);

    // safety cut turns plug off when alarm triggers
    ctrl.setPlug(true);
    await ctrl.setTempAutoRule(TempAutoRule.safetyCut);
    ctrl.handleIncomingLine('ALARM:1');
    expect(ctrl.plugOn, false);

    ctrl.dispose();
  });

  test('auto-off timer starts lamp and cancels on manual off', () async {
    SharedPreferences.setMockInitialValues({});
    final ctrl = BtController();
    await ctrl.toggleDemoMode(true);

    ctrl.startLampTimer(10);
    expect(ctrl.lampOn, true);
    expect(ctrl.lampTimerSecs, 10);

    ctrl.setLamp(false);
    expect(ctrl.lampTimerSecs, null);

    ctrl.dispose();
  });

  test('logs record every category and filter properly', () async {
    SharedPreferences.setMockInitialValues({});
    final ctrl = BtController();
    await ctrl.toggleDemoMode(true);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    ctrl.setLamp(true);
    ctrl.setPlug(true);
    ctrl.handleIncomingLine('DOOR:OPEN');
    ctrl.handleIncomingLine('ALARM:1');

    expect(ctrl.countFor(LogCategory.door), 2);
    expect(ctrl.countFor(LogCategory.lamp), 1);
    expect(ctrl.countFor(LogCategory.plug), 1);
    expect(ctrl.countFor(LogCategory.alarm), 1);
    expect(ctrl.countFor(LogCategory.system), 2);
    expect(ctrl.filteredLogs(LogCategory.door).first.title, 'Door opened');

    ctrl.dispose();
  });

  test('settings update display units and theme', () async {
    SharedPreferences.setMockInitialValues({});
    final ctrl = BtController();

    expect(ctrl.formatTemp(25.0), '25.0 °C');
    await ctrl.setUseFahrenheit(true);
    expect(ctrl.formatTemp(25.0), '77.0 °F');

    await ctrl.setDarkMode(true);
    expect(ctrl.darkMode, true);

    ctrl.dispose();
  });

  test('notifications fire on temp alarm and door open unless disabled', () async {
    SharedPreferences.setMockInitialValues({});
    final calls = <MethodCall>[];
    const channel = MethodChannel('home_control/notify');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });

    final ctrl = BtController();
    await ctrl.toggleDemoMode(true);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    ctrl.handleIncomingLine('ALARM:1');
    ctrl.handleIncomingLine('DOOR:OPEN');
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(calls.length, 2);
    expect(calls[0].method, 'show');
    expect((calls[0].arguments as Map)['id'], 1);
    expect((calls[0].arguments as Map)['title'], 'High Temperature Alert');
    expect((calls[1].arguments as Map)['id'], 2);
    expect((calls[1].arguments as Map)['title'], 'Door Opened');

    // repeated open status should not spam duplicate alert
    ctrl.handleIncomingLine('DOOR:OPEN');
    expect(calls.length, 2);

    // disabling notifications suppresses alerts
    await ctrl.setNotificationsEnabled(false);
    ctrl.handleIncomingLine('DOOR:CLOSED');
    ctrl.handleIncomingLine('DOOR:OPEN');
    ctrl.handleIncomingLine('ALARM:0');
    ctrl.handleIncomingLine('ALARM:1');
    expect(calls.length, 2);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    ctrl.dispose();
  });

  testWidgets('app switches between home, logs, terminal, and settings tabs', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const HomeControlApp());

    expect(find.text('Home Appliances'), findsOneWidget);
    expect(find.text('Room Temperature'), findsOneWidget);
    expect(find.text('Live Temperature Graph'), findsOneWidget);

    await tester.tap(find.text('Logs'));
    await tester.pumpAndSettle();
    expect(find.text('All (0)'), findsOneWidget);

    await tester.tap(find.text('Terminal'));
    await tester.pumpAndSettle();
    expect(find.text('STATUS?'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Demo Mode'), findsOneWidget);
    expect(find.byType(Switch), findsWidgets);
  });
}
