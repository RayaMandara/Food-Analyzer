import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/date_utils.dart';
import '../models/meal.dart';
import '../models/nutrition.dart';
import 'profile_provider.dart';
import 'repository_providers.dart';
import 'today_provider.dart';

/// One item in the chat list — a text message, a sent photo, or a nutrition
/// preview card (from photo analysis, not yet saved to the log).
class ChatItem {
  const ChatItem({
    required this.role,
    this.id,
    this.photoKey,
    this.text = '',
    this.time,
    this.analysis,
    this.portion = 1,
    this.mealType = 'snack',
    this.saved = false,
    this.saving = false,
    this.saveFailed = false,
    this.photoFailed = false,
    this.writingPhoto = false,
    this.imageBytes,
  });

  final String? id;
  final String? photoKey;

  /// `user` | `assistant`
  final String role;
  final String text;
  final DateTime? time;

  /// Non-null when this item is a nutrition preview card.
  final NutritionAnalysis? analysis;

  /// User-adjusted portion for an analysis card (base stays in [analysis]).
  final double portion;
  final String mealType;
  final bool saved, saving, saveFailed;
  final bool photoFailed, writingPhoto;

  /// In-memory photo bytes (hydrated from local file on restore).
  final Uint8List? imageBytes;

  bool get isUser => role == 'user';
  bool get isAnalysis => analysis != null;

  ChatItem copyWith({
    String? id,
    String? photoKey,
    double? portion,
    bool? saved,
    bool? saving,
    bool? saveFailed,
    bool? photoFailed,
    bool? writingPhoto,
    String? mealType,
  }) => ChatItem(
    id: id ?? this.id,
    photoKey: photoKey ?? this.photoKey,
    role: role,
    text: text,
    time: time,
    analysis: analysis,
    portion: portion ?? this.portion,
    mealType: mealType ?? this.mealType,
    saved: saved ?? this.saved,
    saving: saving ?? this.saving,
    saveFailed: saveFailed ?? this.saveFailed,
    photoFailed: photoFailed ?? this.photoFailed,
    writingPhoto: writingPhoto ?? this.writingPhoto,
    imageBytes: imageBytes,
  );
}

class ChatState {
  const ChatState({
    this.items = const [],
    this.loading = false,
    this.analyzingPhoto = false,
    this.historyCount = 0,
    this.historyLoaded = false,
    this.notice,
  });
  final int historyCount;
  final bool historyLoaded;
  final String? notice;

  final List<ChatItem> items;
  final bool loading, analyzingPhoto;

  ChatState copyWith({
    List<ChatItem>? items,
    bool? loading,
    bool? analyzingPhoto,
    int? historyCount,
    bool? historyLoaded,
    String? notice,
  }) => ChatState(
    historyCount: historyCount ?? this.historyCount,
    historyLoaded: historyLoaded ?? this.historyLoaded,
    notice: notice ?? this.notice,
    items: items ?? this.items,
    loading: loading ?? this.loading,
    analyzingPhoto: loading == false
        ? false
        : analyzingPhoto ?? this.analyzingPhoto,
  );
}

final chatProvider = NotifierProvider<ChatController, ChatState>(
  ChatController.new,
);

class ChatController extends Notifier<ChatState> {
  bool _disposed = false;
  Future<void>? _history;
  @override
  ChatState build() {
    ref.onDispose(() => _disposed = true);
    return const ChatState();
  }

  Future<void> loadHistory() => _history ??= _restore();
  Future<void> _restore() async {
    try {
      final repo = ref.read(chatRepositoryProvider);
      final storage = ref.read(storageServiceProvider);
      String? notice;
      try {
        await repo.importLegacy();
      } catch (_) {
        notice = 'Impor chat lama belum selesai. Akan dicoba lagi saat aplikasi dibuka.';
      }
      final entries = await repo.entries();
      final restored = <ChatItem>[];
      for (final e in entries) {
        if (e.kind == 'photo' && e.payload != null) {
          final photoKey = e.payload!['photo_key'] as String?;
          Uint8List? bytes;
          if (photoKey != null && photoKey.isNotEmpty) {
            try {
              bytes = await storage.readChatPhoto(photoKey);
            } catch (_) {
              bytes = null;
            }
          }
          restored.add(
            ChatItem(
              id: e.id,
              photoKey: photoKey,
              role: e.role,
              text: e.content,
              time: e.createdAt,
              imageBytes: bytes,
            ),
          );
        } else if (e.kind == 'analysis' && e.payload != null) {
          final p = e.payload!;
          final photoKey = p['photo_key'] as String?;
          Uint8List? bytes;
          if (photoKey != null && photoKey.isNotEmpty) {
            try {
              bytes = await storage.readChatPhoto(photoKey);
            } catch (_) {
              bytes = null;
            }
          }
          restored.add(
            ChatItem(
              id: e.id,
              photoKey: photoKey,
              role: e.role,
              time: e.createdAt,
              analysis: NutritionAnalysis.fromJson(p),
              portion: (p['portion'] as num?)?.toDouble() ?? 1,
              mealType: (p['meal_type'] as String?) ?? 'snack',
              saved: p['saved'] == true,
              photoFailed: p['photo_failed'] == true,
              imageBytes: bytes,
            ),
          );
        } else {
          restored.add(
            ChatItem(
              id: e.id,
              role: e.role,
              text: e.content,
              time: e.createdAt,
            ),
          );
        }
      }
      if (_disposed) return;
      state = state.copyWith(
        historyCount: restored.length,
        historyLoaded: true,
        notice: notice,
        items: [...restored, ...state.items],
      );
    } catch (_) {
      if (!_disposed) {
        state = state.copyWith(
          historyLoaded: true,
          notice: 'Riwayat lokal tidak bisa dibuka.',
        );
      }
    }
  }

  Future<void> sendText(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.loading) return;
    final sent = DateTime.now();
    state = state.copyWith(
      loading: true,
      items: [
        ...state.items,
        ChatItem(role: 'user', text: trimmed, time: sent),
      ],
    );
    try {
      await loadHistory();
      if (_disposed) return;
      final repo = ref.read(chatRepositoryProvider);
      final memory = await repo.memory(trimmed);
      if (_disposed) return;
      final response = await ref
          .read(mimoApiProvider)
          .chat(text: trimmed, memory: memory);
      if (_disposed) return;
      final reply = response.text;
      final received = DateTime.now();
      String? notice;
      try {
        if (response.remember) {
          await repo.saveTurn(trimmed, sent, reply, received);
        }
      } catch (_) {
        notice = 'Pesan terakhir belum tersimpan. Periksa ruang di HP.';
      }
      if (_disposed) return;
      if (response.targetsUpdated) {
        ref.invalidate(profileProvider);
        ref.invalidate(todayProvider);
      }
      state = state.copyWith(
        loading: false,
        notice: notice,
        items: [
          ...state.items,
          ChatItem(role: 'assistant', text: reply, time: received),
        ],
      );
    } catch (_) {
      if (_disposed) return;
      state = state.copyWith(
        loading: false,
        items: [
          ...state.items,
          const ChatItem(
            role: 'assistant',
            text: 'Aku belum bisa menjawab. Coba kirim lagi sebentar, ya.',
          ),
        ],
      );
    }
  }

  Map<String, dynamic> _analysisPayload(ChatItem item) {
    final analysis = item.analysis!;
    return {
      'name': analysis.name,
      'portion_estimate': analysis.portionEstimate,
      'portion': item.portion,
      'meal_type': item.mealType,
      'saved': item.saved,
      'photo_failed': item.photoFailed,
      'photo_key': item.photoKey,
      'coach_note': analysis.coachNote,
      ...analysis.perPortion.toJson(),
    };
  }

  /// Photo → nutrition **preview** card. Does NOT save a meal (preview only).
  Future<void> sendPhoto(
    Uint8List bytes,
    String mimeType, {
    String caption = '',
  }) async {
    if (state.loading) return;
    final sent = DateTime.now();
    final photoKey = 'p_${sent.microsecondsSinceEpoch}';
    final photoId = 'msg_$photoKey';
    state = state.copyWith(loading: true, analyzingPhoto: true);

    await loadHistory();
    if (_disposed) return;

    // Show the sent photo immediately.
    state = state.copyWith(
      items: [
        ...state.items,
        ChatItem(
          id: photoId,
          photoKey: photoKey,
          role: 'user',
          text: caption,
          imageBytes: bytes,
          time: sent,
        ),
      ],
    );

    try {
      await ref.read(storageServiceProvider).saveChatPhoto(photoKey, bytes);
    } catch (_) {
      /* Continue analyzing even if local chat photo cache fails. */
    }
    try {
      await ref
          .read(chatRepositoryProvider)
          .savePhotoMessage(
            id: photoId,
            caption: caption,
            sent: sent,
            photoKey: photoKey,
          );
    } catch (_) {
      /* Best-effort local persistence. */
    }

    try {
      final analysis = await ref
          .read(mimoApiProvider)
          .analyze(imageBytes: bytes, mimeType: mimeType, caption: caption);
      if (_disposed) return;

      final analyzedAt = DateTime.now();
      final analysisId = 'an_${analyzedAt.microsecondsSinceEpoch}';
      final card = ChatItem(
        id: analysisId,
        photoKey: photoKey,
        role: 'assistant',
        time: analyzedAt,
        analysis: analysis,
        portion: analysis.portionEstimate,
        mealType: mealTypeFor(analyzedAt),
        imageBytes: bytes,
      );
      try {
        await ref
            .read(chatRepositoryProvider)
            .saveAnalysisMessage(
              id: analysisId,
              name: analysis.name,
              time: analyzedAt,
              payload: _analysisPayload(card),
            );
      } catch (_) {
        /* Best-effort local persistence. */
      }

      if (_disposed) return;
      state = state.copyWith(
        loading: false,
        items: [...state.items, card],
      );
    } catch (_) {
      if (_disposed) return;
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
    if (items[index].saved || items[index].saving) return;
    final updated = items[index].copyWith(portion: portion);
    items[index] = updated;
    state = state.copyWith(items: items);
    final id = updated.id;
    if (id != null) {
      ref
          .read(chatRepositoryProvider)
          .updateAnalysisPayload(id, _analysisPayload(updated))
          .catchError((_) {});
    }
  }

  /// Saves an analysis card to the meal log (base nutrition × chosen portion).
  Future<void> saveAnalysis(int index) async {
    final items = [...state.items];
    if (index < 0 || index >= items.length) return;
    final item = items[index];
    final analysis = item.analysis;
    if (analysis == null || item.saved || item.saving) return;

    final meal = Meal(
      id: '',
      name: analysis.name,
      mealType: item.mealType,
      portion: item.portion,
      perPortion: analysis.perPortion,
      loggedAt: DateTime.now(),

      source: 'ai_photo',
    );

    final pending = item.copyWith(saving: true, saveFailed: false);
    items[index] = pending;
    state = state.copyWith(items: items);
    void replace(ChatItem before, ChatItem after) {
      final current = [...state.items];
      final position = current.indexOf(before);
      if (position < 0) return;
      current[position] = after;
      state = state.copyWith(items: current);
    }

    final Meal saved;
    try {
      saved = await ref.read(mealRepositoryProvider).insert(meal);
    } catch (_) {
      replace(pending, item.copyWith(saveFailed: true));
      return;
    }
    // A failed local write must never trigger a duplicate journal insert.
    final writing = pending.copyWith(writingPhoto: true);
    replace(pending, writing);
    var photoFailed = false;
    try {
      await ref
          .read(storageServiceProvider)
          .saveMealPhoto(saved.id, item.imageBytes!);
    } catch (_) {
      photoFailed = true;
    }
    final done = item.copyWith(
      saved: true,
      saveFailed: false,
      photoFailed: photoFailed,
    );
    replace(writing, done);
    final id = done.id;
    if (id != null) {
      try {
        await ref
            .read(chatRepositoryProvider)
            .updateAnalysisPayload(id, _analysisPayload(done));
      } catch (_) {
        /* Meal is already saved; chat card update is best-effort. */
      }
    }
    ref.invalidate(todayProvider);
  }
}
