import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:food_analyzer/screens/auth/login_screen.dart';

void main() {
  Future<void> pumpLogin(WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: LoginScreen())),
    );
  }

  testWidgets('login shows email + password fields and Masuk button', (
    tester,
  ) async {
    await pumpLogin(tester);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Belum punya akun? Daftar'), findsOneWidget);
  });

  testWidgets('tapping Daftar navigates to register screen', (tester) async {
    await pumpLogin(tester);
    await tester.tap(find.text('Belum punya akun? Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('Daftar'), findsWidgets);
    expect(find.text('Nama panggilan'), findsOneWidget);
    expect(find.text('Password (min. 6 karakter)'), findsOneWidget);
  });

  testWidgets('submitting empty does not crash', (tester) async {
    await pumpLogin(tester);
    await tester.tap(find.text('Masuk'));
    await tester.pump();
    // No exception thrown; UI still intact.
    expect(find.byType(TextField), findsNWidgets(2));
  });
}
