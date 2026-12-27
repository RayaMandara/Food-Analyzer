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
}
