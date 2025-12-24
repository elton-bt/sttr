// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';

import 'package:ping_pong_bot_app/main.dart';

void main() {
  testWidgets('App renders header and controls', (WidgetTester tester) async {
    await tester.pumpWidget(const PingPongBotApp());

    expect(find.text('NSTTR Bot'), findsOneWidget);
    expect(find.text('Conexão Bluetooth'), findsOneWidget);
    expect(find.text('Conectar'), findsWidgets);
  });
}
