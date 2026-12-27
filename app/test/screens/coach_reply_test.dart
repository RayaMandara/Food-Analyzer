import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/screens/chat/widgets/coach_reply.dart';

void main() {
  testWidgets('old reply keeps nutrition values without raw markdown', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 232,
            child: CoachReply(
              '[2026-12-27T06:34:58.644076+00:00]\nSarapan **hari ini**\n\n| Gizi | Jumlah |\n|---|---|\n| Protein | 21 g |\n| Karbo | 38 g |',
            ),
          ),
        ),
      ),
    );
    expect(find.text('Sarapan hari ini', findRichText: true), findsOneWidget);
    expect(find.text('21 g', findRichText: true), findsOneWidget);
    expect(find.text('38 g', findRichText: true), findsOneWidget);
    expect(find.textContaining('|', findRichText: true), findsNothing);
  });
}
