import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/food_theme.dart';
import 'package:food_analyzer/screens/chat/chat_screen.dart';
import 'package:food_analyzer/screens/auth/login_screen.dart';

void main() {
  testWidgets('Opening reveals its child and respects reduced motion', (
    tester,
  ) async {
    for (final reduced in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: foodTheme(),
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: const Opening(child: Scaffold(body: Text('Home'))),
          ),
        ),
      );
      expect(find.byType(AppLogo), reduced ? findsNothing : findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(AppLogo), findsNothing);
      expect(find.text('Home'), findsOneWidget);
    }
  });
  testWidgets('Compact screen keeps sign-in and photo options accessible', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Future<void> show(Widget home) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(theme: foodTheme(), home: home),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await show(const LoginScreen());
    await tester.ensureVisible(find.text('Masuk'));
    expect(find.text('Masuk').hitTestable(), findsOneWidget);
    await show(const ChatScreen());
    expect(find.text('Isi manual'), findsOneWidget);
    expect(find.text('Pindai barcode'), findsNothing);
    await tester.tap(find.byTooltip('Saran makan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aku masih lapar'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      contains('tambahan makanan'),
    );
    expect(find.text('Coach sedang mengetik…'), findsNothing);
    final photo = find.text('Pilih foto makanan');
    await tester.ensureVisible(photo);
    await tester.tap(photo);
    await tester.pumpAndSettle();
    expect(find.text('Ambil Foto'), findsOneWidget);
    expect(find.text('Pilih dari Galeri'), findsOneWidget);
  });
}
