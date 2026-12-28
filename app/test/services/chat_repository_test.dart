import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/models/chat_message.dart';
import 'package:food_analyzer/services/chat_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test(
    'retry migration without duplicates; reopen offline and recall preferences',
    () async {
      final root = await Directory.systemTemp.createTemp('coach-db-');
      addTearDown(() => root.delete(recursive: true));
      final start = DateTime.utc(2026, 1, 1);
      final rows = List.generate(
        205,
        (i) => ChatMessage(
          id: 'legacy-$i',
          role: 'user',
          content: i == 0
              ? 'Aku suka tempe'
              : i == 1
              ? 'Ada ketoprak'
              : 'Pesan $i',
          createdAt: start.add(Duration(seconds: i)),
        ),
      );
      var offline = true;
      final path = '${root.path}/first.db';
      Future<Database> open() =>
          ChatRepository.openStore(databaseFactoryFfi, path);
      final repo = ChatRepository(open, (offset, count) async {
        if (offset > 0 && offline) throw StateError('offline');
        return rows.skip(offset).take(count).toList();
      });
      await expectLater(repo.importLegacy(), throwsStateError);
      expect(await repo.history(), hasLength(200));
      offline = false;
      await repo.importLegacy();
      await repo.saveTurn(
        'Halo',
        start.add(const Duration(days: 1)),
        'Hai!',
        start.add(const Duration(days: 1, seconds: 1)),
      );
      await repo.close();
      final next = ChatRepository(
        open,
        (_, _) async => throw StateError('unexpected cloud access'),
      );
      await next.importLegacy();
      final msgs = await next.history();
      expect(msgs, hasLength(207));
      expect(msgs.last.content, 'Hai!');
      final data = await next.memory('ketoprak');
      expect(data['recent'], hasLength(16));
      expect(data['quotes'].toString(), contains('tempe'));
      expect(data['quotes'].toString(), contains('ketoprak'));
      await next.close();
    },
  );

  test(
    'persists photo and analysis entries and updates saved status without polluting memory',
    () async {
      final root = await Directory.systemTemp.createTemp('coach-photo-db-');
      addTearDown(() => root.delete(recursive: true));
      final path = '${root.path}/chat.db';
      Future<Database> open() =>
          ChatRepository.openStore(databaseFactoryFfi, path);
      final repo = ChatRepository(open, (_, _) async => []);
      final now = DateTime.utc(2026, 12, 28, 1, 0);
      await repo.savePhotoMessage(
        id: 'p1',
        caption: 'Nasi padang',
        sent: now,
        photoKey: 'k1',
      );
      await repo.saveAnalysisMessage(
        id: 'a1',
        name: 'Nasi padang',
        time: now.add(const Duration(seconds: 2)),
        payload: {
          'name': 'Nasi padang',
          'portion': 1.0,
          'saved': false,
          'calories': 600,
          'photo_key': 'k1',
        },
      );
      await repo.updateAnalysisPayload('a1', {
        'name': 'Nasi padang',
        'portion': 1.5,
        'saved': true,
        'calories': 600,
        'photo_key': 'k1',
      });
      await repo.close();

      final reopened = ChatRepository(open, (_, _) async => []);
      final all = await reopened.entries();
      expect(all, hasLength(2));
      expect(all[0].kind, 'photo');
      expect(all[0].payload!['photo_key'], 'k1');
      expect(all[1].kind, 'analysis');
      expect(all[1].payload!['saved'], isTrue);
      expect(all[1].payload!['portion'], 1.5);
      final mem = await reopened.memory('padang');
      expect(mem['recent'], isEmpty);
      await reopened.close();
    },
  );
}
