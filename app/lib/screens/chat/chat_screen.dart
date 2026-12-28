import '../../providers/profile_provider.dart';
import 'widgets/coach_intro.dart';

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../food_theme.dart';
import '../../portrait.dart';
import 'widgets/coach_reply.dart';
import '../../providers/chat_provider.dart';
import '../scan/manual_entry_screen.dart';

import 'widgets/nutrition_card.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, this.openSummary});
  final VoidCallback? openSummary;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _openedAt = DateTime.now();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _preparing = false;
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(chatProvider.notifier).loadHistory());
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final text = _input.text;
    if (_preparing || ref.read(chatProvider).loading || text.trim().isEmpty) {
      return;
    }
    _input.clear();
    ref.read(chatProvider.notifier).sendText(text);
  }

  Future<void> _pickAndAnalyze() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Ambil Foto'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Pilih dari Galeri'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null ||
        !mounted ||
        _preparing ||
        ref.read(chatProvider).loading) {
      return;
    }

    try {
      setState(() => _preparing = true);
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (!mounted) return;
      if (file == null) {
        setState(() => _preparing = false);
        return;
      }
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => _preparing = false);
      final mime =
          file.mimeType ??
          (bytes.length > 3 && bytes[0] == 0x89
              ? 'image/png'
              : bytes.length > 12 && bytes[0] == 0x52
              ? 'image/webp'
              : 'image/jpeg');
      var caption = _input.text;
      final result = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (ctx) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            MediaQuery.viewInsetsOf(ctx).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(
                  bytes,
                  height: MediaQuery.sizeOf(ctx).height * .28,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                initialValue: caption,
                maxLength: 300,
                maxLines: 3,
                minLines: 1,
                onChanged: (v) => caption = v,
                decoration: const InputDecoration(
                  labelText: 'Keterangan foto (opsional)',
                  hintText: 'Misalnya, nasinya setengah porsi',
                ),
              ),
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, caption.trim()),
                icon: const Icon(Icons.send_rounded),
                label: const Text('Kirim ke Coach'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || result == null) return;
      _input.clear();
      await ref
          .read(chatProvider.notifier)
          .sendPhoto(bytes, mime, caption: result);
    } catch (_) {
      if (mounted) {
        setState(() => _preparing = false);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto belum bisa dibuka. Coba pilih foto lain.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatProvider);
    final name = ref.watch(nicknameProvider);
    final hello = name == 'Kamu' ? 'Halo!' : 'Halo, $name!';
    final goal = widget.openSummary == null
        ? null
        : ref.watch(profileProvider).valueOrNull?.goal;
    final note = switch (goal) {
      'lose_weight' => 'Aku sudah baca tujuanmu soal berat badan. Aku bisa bantu kamu memilih makanan yang beragam dan cukup untuk aktivitasmu.',
      'gain_muscle' => 'Kamu ingin membangun otot. Yuk, kita cari menu yang mendukung latihan dan pemulihanmu.',
      'maintain' => 'Aku sudah lihat tujuanmu untuk menjaga berat badan. Kita bisa mulai dari pola makan yang nyaman buatmu.',
      'regular' => 'Kamu ingin makan lebih teratur. Kita bisa cari jadwal yang cocok dengan rutinitasmu.',
      'variety' => 'Kamu ingin menu yang lebih beragam. Aku bisa bantu cari kombinasi baru dari bahan favoritmu.',
      'fitness' => 'Kamu ingin menjaga kebugaran. Aku bisa bantu cari menu yang cocok dengan aktivitasmu.',
      _ =>
        'Aku bisa bantu mencatat makanan dan mencari ide menu untuk hari ini.',
    };
    final greeting = ChatItem(
      role: 'assistant',
      time: _openedAt,
      text: '$hello Aku Coach.',
    );
    final intro = widget.openSummary == null
        ? _Greeting(greeting)
        : CoachIntro(
            greeting: _Greeting(greeting),
            note: note,
            started: _openedAt,
          );
    ref.listen(chatProvider, (_, next) {
      if (next.items.length > state.items.length) _scrollToBottom();
    });

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Row(
          children: [
            Portrait(coach: true, radius: 20),
            SizedBox(width: 12),
            Text(
              'Coach',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Saran makan',
            icon: const Icon(Icons.restaurant_menu_rounded),
            onPressed: _showIdeas,
          ),
          IconButton(
            tooltip: 'Memori Coach',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (_) => const SafeArea(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(22, 0, 22, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Memori Coach',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Chat baru dan memori Coach disimpan di HP ini. Chat lama disalin dari akunmu saat pertama kali dibuka. Chat baru tidak ikut pindah ke HP lain dan hilang jika data aplikasi dihapus.',
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Coba tulis “Tolong ingat, aku suka tempe.” Kalau seleramu berubah, beri tahu Coach lagi.',
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Untuk menjawab, Coach mengirim cuplikan chat, nama, usia, jenis kelamin, tinggi, berat, tujuan, batas harian, jurnal hari ini, dan riwayat olahraga ke MiMo. Foto profilmu tetap privat.',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: !state.historyLoaded
                ? const Center(child: CircularProgressIndicator())
                : state.items.isEmpty
                ? _EmptyChat(
                    onChoice: _choose,
                    onIdeas: _showIdeas,
                    greeting: intro,
                  )
                : ListView.builder(
                    controller: _scroll,
                    reverse: true,
                    padding: const EdgeInsets.all(12),
                    itemCount: state.historyCount == 0
                        ? state.items.length + 1
                        : state.items.length,
                    itemBuilder: (_, i) {
                      final showIntro = state.historyCount == 0;
                      final position = state.items.length - i;
                      if (showIntro && position == 0) {
                        return intro;
                      }
                      final index = position - 1;
                      return _ChatBubble(
                        index: index,
                        item: state.items[index],
                      );
                    },
                  ),
          ),
          if (state.notice != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                state.notice!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (_preparing || state.loading)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: state.analyzingPhoto
                          ? const _PhotoWait()
                          : Text(
                              _preparing
                                  ? 'Menyiapkan foto…'
                                  : 'Coach sedang mengetik…',
                            ),
                    ),
                  ],
                ),
              ),
            ),
          _InputBar(
            controller: _input,
            onSend: _send,
            onAdd: (_preparing || state.loading) ? null : _showAddSheet,
          ),
        ],
      ),
    );
  }

  Future<void> _showIdeas() async {
    final question = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  'Apa yang kamu butuhkan?',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
              ),
              for (final option in const [
                (
                  Icons.menu_book_outlined,
                  'Tinjau jurnal hari ini',
                  'Coach, lihat jurnal hari ini. Apa yang bisa melengkapi menuku?',
                ),
                (
                  Icons.lunch_dining_rounded,
                  'Aku masih lapar',
                  'Aku masih lapar. Ada ide tambahan makanan yang cocok dengan menu terakhirku?',
                ),
                (
                  Icons.inventory_2_outlined,
                  'Aku sudah kenyang',
                  'Aku sudah kenyang tapi makananku masih tersisa. Sebaiknya bagaimana?',
                ),
                (
                  Icons.schedule_rounded,
                  'Atur waktu makan',
                  'Tolong ingat, aku ingin makan lebih teratur. Bantu aku menyusun jadwal yang cocok dengan kegiatanku.',
                ),
                (
                  Icons.eco_outlined,
                  'Cari variasi menu',
                  'Tolong ingat, aku ingin menu yang lebih beragam. Ada ide berdasarkan makanan yang biasa kumakan?',
                ),
              ])
                ListTile(
                  leading: Icon(option.$1),
                  title: Text(option.$2),
                  onTap: () => Navigator.pop(ctx, option.$3),
                ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 18),
                child: Text(
                  'Kamu bisa mengubah pertanyaannya sebelum mengirim.',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || question == null) return;
    final draft = _input.text.trim();
    final value = draft.isEmpty ? question : '$draft\n$question';
    _input.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  Future<void> _showAddSheet() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Foto makanan'),
              onTap: () => Navigator.pop(ctx, 'photo'),
            ),

            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Isi manual'),
              onTap: () => Navigator.pop(ctx, 'manual'),
            ),
          ],
        ),
      ),
    );

    if (mounted) await _choose(choice);
  }

  Future<void> _choose(String? choice) async {
    if (choice == 'photo') {
      await _pickAndAnalyze();
    } else if (choice == 'manual') {
      if (!mounted) return;
      final saved = await Navigator.of(context).push(
        MaterialPageRoute<String>(builder: (_) => const ManualEntryScreen()),
      );
      if (mounted && saved != null) {
        ref
            .read(chatProvider.notifier)
            .sendText(
              'Aku baru mencatat $saved. Apa pendapatmu tentang menu ini?',
            );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Makanan tersimpan di jurnal')),
        );
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({
    required this.onChoice,
    required this.onIdeas,
    required this.greeting,
  });
  final VoidCallback onIdeas;
  final Widget greeting;
  final ValueChanged<String> onChoice;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              greeting,
              FilledButton.icon(
                onPressed: onIdeas,
                icon: const Icon(Icons.restaurant_menu_rounded),
                label: const Text('Pilih fokus bersama Coach'),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () => onChoice('photo'),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Pilih foto makanan'),
              ),
              const SizedBox(height: 10),
              Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      onPressed: () => onChoice('manual'),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Isi manual'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting(this.item);
  final ChatItem item;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    curve: Curves.easeOutBack,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 420),
    builder: (_, v, child) => Transform.scale(
      scale: .88 + .12 * v,
      alignment: Alignment.topLeft,
      child: child,
    ),
    child: _ChatBubble(index: -1, item: item),
  );
}

class _ChatBubble extends ConsumerWidget {
  const _ChatBubble({required this.index, required this.item});

  final int index;
  final ChatItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = item.isUser;
    final name = mine ? ref.watch(nicknameProvider) : 'Coach';
    final time = item.time?.toLocal();
    final clock = time == null
        ? ''
        : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    final controller = ref.read(chatProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!mine)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Portrait(coach: true),
            ),
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .79,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: mine
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: name,
                            style: const TextStyle(
                              color: forest,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          TextSpan(
                            text: '   $clock',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (item.isAnalysis)
                    NutritionCard(
                      item: item,
                      onSave: () => controller.saveAnalysis(index),
                      onPortionChanged: (p) =>
                          controller.updateAnalysisPortion(index, p),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: mine ? forest : Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(mine ? 18 : 4),
                          topRight: Radius.circular(mine ? 4 : 18),
                          bottomLeft: const Radius.circular(18),
                          bottomRight: const Radius.circular(18),
                        ),
                      ),
                      child: item.imageBytes != null
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.memory(
                                    item.imageBytes!,
                                    width: 200,
                                    height: 200,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                if (item.text.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      item.text,
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            )
                          : mine
                          ? Text(
                              item.text,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                height: 1.4,
                              ),
                            )
                          : CoachReply(item.text),
                    ),
                ],
              ),
            ),
          ),
          if (mine)
            const Padding(padding: EdgeInsets.only(left: 8), child: Portrait()),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.onSend,
    required this.onAdd,
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Row(
          children: [
            IconButton(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              tooltip: 'Tambah makanan',
            ),
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: const InputDecoration(
                  hintText: 'Tulis pesan…',

                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: onSend,
              icon: const Icon(Icons.arrow_upward_rounded),
              tooltip: 'Kirim',
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoWait extends StatefulWidget {
  const _PhotoWait();
  @override
  State<_PhotoWait> createState() => _PhotoWaitState();
}

class _PhotoWaitState extends State<_PhotoWait> {
  final _watch = Stopwatch()..start();
  final _ticks = Stream<int>.periodic(const Duration(seconds: 1), (n) => n);
  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
    stream: _ticks,
    builder: (_, snapshot) {
      final seconds = _watch.elapsed.inSeconds;
      return Text(
        'Mengirim foto dan menunggu analisis Coach · $seconds dtk',
        semanticsLabel: 'Menunggu hasil analisis foto dari Coach',
      );
    },
  );
}
