import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:home_appliances_app/bt_controller.dart';
import 'package:home_appliances_app/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('protocol parser updates state and door log', () {
    SharedPreferences.setMockInitialValues({});
    final ctrl = BtController();

    ctrl.handleIncomingLine('TEMP:27.5');
    expect(ctrl.tempC, 27.5);

    ctrl.handleIncomingLine('ACK:LAMP:1');
    expect(ctrl.lampOn, true);

    ctrl.handleIncomingLine('ACK:PLUG:1');
    expect(ctrl.plugOn, true);

    ctrl.handleIncomingLine('ALARM:1');
    expect(ctrl.alarmOn, true);

    ctrl.handleIncomingLine('DOOR:OPEN');
    expect(ctrl.doorState, 'OPEN');
    expect(ctrl.doorLog.length, 1);
    expect(ctrl.doorLog.first.state, 'OPEN');

    ctrl.handleIncomingLine('DOOR:CLOSED');
    expect(ctrl.doorState, 'CLOSED');
    expect(ctrl.doorLog.length, 2);
    expect(ctrl.doorLog.first.state, 'CLOSED');

    ctrl.dispose();
  });

  testWidgets('home control app renders dashboard', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const HomeControlApp());

    expect(find.text('Home Appliances Control'), findsOneWidget);
    expect(find.text('Room Temperature'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Door Event Log'), 200);
    expect(find.text('Door Event Log'), findsOneWidget);
  });
}
