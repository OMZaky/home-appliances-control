import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:home_appliances_app/app_log.dart';
import 'package:home_appliances_app/bt_controller.dart';
import 'package:home_appliances_app/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('optimistic lamp and plug switching ignores stale ack', () {
    SharedPreferences.setMockInitialValues({});
    final ctrl = BtController();
    ctrl.toggleDemoMode(true);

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

  test('logs record every category and filter properly', () {
    SharedPreferences.setMockInitialValues({});
    final ctrl = BtController();
    ctrl.toggleDemoMode(true);

    ctrl.setLamp(true);
    ctrl.setPlug(true);
    ctrl.handleIncomingLine('DOOR:OPEN');
    ctrl.handleIncomingLine('ALARM:1');

    expect(ctrl.countFor(LogCategory.door), 1);
    expect(ctrl.countFor(LogCategory.lamp), 1);
    expect(ctrl.countFor(LogCategory.plug), 1);
    expect(ctrl.countFor(LogCategory.alarm), 1);
    expect(ctrl.countFor(LogCategory.system), 1);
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

  testWidgets('app switches between home, logs, terminal, and settings tabs', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const HomeControlApp());

    expect(find.text('Home Appliances'), findsOneWidget);
    expect(find.text('Room Temperature'), findsOneWidget);

    await tester.tap(find.text('Logs'));
    await tester.pumpAndSettle();
    expect(find.text('All (0)'), findsOneWidget);

    await tester.tap(find.text('Terminal'));
    await tester.pumpAndSettle();
    expect(find.text('STATUS?'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Demo Mode (no hardware)'), findsOneWidget);
    expect(find.byType(Switch), findsWidgets);
  });
}
