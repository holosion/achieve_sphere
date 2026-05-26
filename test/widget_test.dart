import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:achieve_sphere/screens/auth/login_screen.dart';

void main() {
  testWidgets('Login screen shows app name', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    expect(find.text('AchieveSphere'), findsOneWidget);
  });
}
