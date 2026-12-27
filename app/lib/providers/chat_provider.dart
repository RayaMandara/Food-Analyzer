import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_message.dart';
import '../models/nutrition.dart';
import 'repository_providers.dart';

/// One item in the chat list — either a text message or a nutrition preview
/// card (from a photo analysis, not yet saved to the log).
class ChatItem {
  const ChatItem({
    required this.role,
    this.text = '',
    this.analysis,
    this.portion = 1,
    this.mealType = 'snack',
    this.saved = false,
    this.photoPath,
  });

  /// `user` | `assistant`
  final String role;
  final String text;

  /// Non-null when this item is a nutrition preview card.
  final NutritionAnalysis? analysis;

  /// User-adjusted portion for an analysis card (base stays in [analysis]).
  final double portion;
  final String mealType;
  final bool saved;
  final String? photoPath;

  bool get isUser => role == 'user';
  bool get isAnalysis => analysis != null;
}

class ChatState {
  const ChatState({this.items = const [], this.loading = false});

  final List<ChatItem> items;
  final bool loading;

  ChatState copyWith({List<ChatItem>? items, bool? loading}) => ChatState(
        items: items ?? this.items,
        loading: loading ?? this.loading,
      );
}

final chatProvider =
    NotifierProvider<ChatController, ChatState>(ChatController.new);

class ChatController extends Notifier<ChatState> {
  @override
  ChatState build() => const ChatState();

  Future<void> loadHistory() async {
    final msgs = await ref.read(chatRepositoryProvider).listRecent();
    state = state.copyWith(
      items: msgs
          .map((m) => ChatItem(role: m.role, text: m.content))
          .toList(),
    );
  }

  /// Sends text to the coach. The Edge Function persists both messages, so the
  /// client only appends them locally for immediate display.
  Future<void> sendText(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.loading) return;

    state = state.copyWith(
      loading: true,
      items: [...state.items, ChatItem(role: 'user', text: trimmed)],
    );
    try {
      final reply = await ref.read(mimoApiProvider).chat(text: trimmed);
      state = state.copyWith(
        loading: false,
        items: [...state.items, ChatItem(role: 'assistant', text: reply)],
      );
    } catch (_) {
      state = state.copyWith(
        loading: false,
        items: [
          ...state.items,
          const ChatItem(
            role: 'assistant',
            text: 'Maaf, terjadi gangguan. Coba lagi ya.',
          ),
        ],
      );
    }
  }
}
