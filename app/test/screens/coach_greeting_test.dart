import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/portrait.dart';
import 'package:food_analyzer/providers/chat_provider.dart';
import 'package:food_analyzer/screens/chat/chat_screen.dart';
import 'package:material_ui/material_ui.dart';

class _Session extends ChatController {
  _Session(this.history);
  final bool history;
  @override
  ChatState build() => history
      ? const ChatState(
          historyCount: 1,
          items: [ChatItem(role: 'assistant', text: 'Pesan lama')],
        )
      : const ChatState();
  @override
  Future<void> loadHistory() async {}
  void reply() => state = state.copyWith(
    items: [
      ...state.items,
      const ChatItem(role: 'assistant', text: 'Pesan baru'),
    ],
  );
}

void main() {
  for (final history in [false, true]) {
    testWidgets('Coach greets by name once with history = $history', (
      tester,
    ) async {
      final controller = _Session(history);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            nicknameProvider.overrideWithValue('Raya'),
            chatProvider.overrideWith(() => controller),
          ],
          child: const MaterialApp(home: ChatScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final hello = find.textContaining('Halo, Raya!', findRichText: true);
      expect(hello, findsOneWidget);
      if (history) {
        expect(
          tester.getTopLeft(find.text('Pesan lama', findRichText: true)).dy,
          lessThan(tester.getTopLeft(hello).dy),
        );
      }
      controller.reply();
      await tester.pumpAndSettle();
      expect(hello, findsOneWidget);
      expect(
        tester.getTopLeft(hello).dy,
        lessThan(
          tester.getTopLeft(find.text('Pesan baru', findRichText: true)).dy,
        ),
      );
    });
  }
}
