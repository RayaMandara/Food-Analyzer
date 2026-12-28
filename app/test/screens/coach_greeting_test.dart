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
          historyLoaded: true,
          historyCount: 1,
          items: [ChatItem(role: 'assistant', text: 'Pesan lama')],
        )
      : const ChatState(historyLoaded: true);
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
  testWidgets('Coach greets only when there is no history', (tester) async {
    final controller = _Session(false);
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

  testWidgets('Coach greeting is hidden when chat history already exists', (
    tester,
  ) async {
    final controller = _Session(true);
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
    expect(find.textContaining('Halo, Raya!', findRichText: true), findsNothing);
    expect(find.text('Pesan lama', findRichText: true), findsOneWidget);
    controller.reply();
    await tester.pumpAndSettle();
    expect(find.textContaining('Halo, Raya!', findRichText: true), findsNothing);
    expect(find.text('Pesan baru', findRichText: true), findsOneWidget);
  });
}
