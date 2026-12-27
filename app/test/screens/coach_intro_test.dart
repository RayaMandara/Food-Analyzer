import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/screens/chat/widgets/coach_intro.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('CoachIntro shows greeting and goal note without daily intake card', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: CoachIntro(
              greeting: const Text('Halo, Raya!'),
              note: 'Kamu ingin makan lebih teratur.',
              started: DateTime.now(),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Halo, Raya!'), findsOneWidget);
    expect(find.text('Coach sedang mengetik…'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Kamu ingin makan lebih teratur.'), findsOneWidget);
    expect(find.text('Asupan hari ini'), findsNothing);
    expect(find.text('Mulai catat makanan'), findsNothing);
    expect(find.text('Lihat statistik'), findsNothing);
  });
}
