import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/date_utils.dart';
import '../models/meal.dart';
import '../models/nutrition.dart';
import 'repository_providers.dart';

/// One item in the chat list — a text message, a sent photo, or a nutrition
/// preview card (from photo analysis, not yet saved to the log).
class ChatItem {
  const ChatItem({
    required this.role,
    this.text = '',
    this.analysis,
    this.portion = 1,
    this.mealType = 'snack',
    this.saved = false,
    this.photoPath,
    this.imageBytes,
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

  /// In-memory photo bytes (sent photo, not persisted in chat).
  final Uint8List? imageBytes;

  bool get isUser => role == 'user';
  bool get isAnalysis => analysis != null;

  ChatItem copyWith({
    double? portion,
    bool? saved,
    String? mealType,
  }) =>
      ChatItem(
        role: role,
        text: text,
        analysis: analysis,
        portion: portion ?? this.portion,
        mealType: mealType ?? this.mealType,
        saved: saved ?? this.saved,
        photoPath: photoPath,
        imageBytes: imageBytes,
      );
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
    try {
      final msgs = await ref.read(chatRepositoryProvider).listRecent();
      state = state.copyWith(
        items: msgs
            .map((m) => ChatItem(role: m.role, text: m.content))
            .toList(),
      );
    } catch (_) {
      // History load failure shouldn't crash the chat; start empty.
    }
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

  /// Photo → nutrition **preview** card. Does NOT save a meal (preview only).
  Future<void> sendPhoto(Uint8List bytes, String mimeType) async {
    if (state.loading) return;
    state = state.copyWith(loading: true);

    // Show the sent photo immediately.
    state = state.copyWith(
      items: [
        ...state.items,
        ChatItem(role: 'user', text: 'Foto makanan', imageBytes: bytes),
      ],
    );

    try {
      final photoPath = await ref
          .read(storageServiceProvider)
          .uploadMealPhoto(bytes, _extFromMime(mimeType));
      final analysis = await ref
          .read(mimoApiProvider)
          .analyze(imageBytes: bytes, mimeType: mimeType);

      state = state.copyWith(
        loading: false,
        items: [
          ...state.items,
          ChatItem(
            role: 'assistant',
            analysis: analysis,
            portion: analysis.portionEstimate,
            mealType: mealTypeFor(DateTime.now()),
            photoPath: photoPath,
          ),
        ],
      );
    } catch (_) {
      state = state.copyWith(
        loading: false,
        items: [
          ...state.items,
          const ChatItem(
            role: 'assistant',
            text: 'Gagal menganalisis foto. Coba lagi ya.',
          ),
        ],
      );
    }
  }

  /// Adjusts the portion on a preview card (client-side, before saving).
  void updateAnalysisPortion(int index, double portion) {
    if (portion <= 0) return;
    final items = [...state.items];
    if (index < 0 || index >= items.length || !items[index].isAnalysis) return;
    items[index] = items[index].copyWith(portion: portion);
    state = state.copyWith(items: items);
  }

  /// Saves an analysis card to the meal log (base nutrition × chosen portion).
  Future<void> saveAnalysis(int index) async {
    final items = [...state.items];
    if (index < 0 || index >= items.length) return;
    final item = items[index];
    final analysis = item.analysis;
    if (analysis == null || item.saved) return;

    final meal = Meal(
      id: '',
      name: analysis.name,
      mealType: item.mealType,
      portion: item.portion,
      perPortion: analysis.perPortion,
      loggedAt: DateTime.now(),
      photoUrl: item.photoPath,
      source: 'ai_photo',
    );

    try {
      await ref.read(mealRepositoryProvider).insert(meal);
      items[index] = item.copyWith(saved: true);
      state = state.copyWith(items: items);
    } catch (_) {
      // Leave unsaved; user can retry by tapping Simpan again.
    }
  }

  static String _extFromMime(String mime) {
    const map = <String, String>{
      'image/jpeg': 'jpg',
      'image/png': 'png',
      'image/webp': 'webp',
      'image/gif': 'gif',
      'image/bmp': 'bmp',
    };
    return map[mime] ?? 'jpg';
  }
}
