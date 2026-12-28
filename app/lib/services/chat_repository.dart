import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../models/chat_message.dart';
import 'storage_service.dart';

class ChatEntry {
  const ChatEntry({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    this.kind = 'text',
    this.payload,
  });

  final String id;
  final String role;
  final String content;
  final DateTime createdAt;

  /// `text` | `photo` | `analysis`
  final String kind;
  final Map<String, dynamic>? payload;
}

typedef LegacyPage = Future<List<ChatMessage>> Function(int offset, int count);

class ChatRepository {
  ChatRepository(this._open, this._page);
  final Future<Database> Function() _open;
  final LegacyPage _page;
  Future<Database>? _db;
  Future<Database> get database => _db ??= _open();

  factory ChatRepository.forAccount(String uid) {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(uid)) {
      throw ArgumentError('Invalid account');
    }
    return ChatRepository(
      () async {
        final root = await StorageService.privateDirectory();
        return openStore(databaseFactory, '$root/coach-$uid.db');
      },
      (offset, count) async {
        final client = Supabase.instance.client;
        if (client.auth.currentUser?.id != uid) {
          throw StateError('Account changed');
        }
        final rows = await client
            .from('chat_messages')
            .select('id,role,content,created_at')
            .eq('user_id', uid)
            .order('created_at')
            .order('id')
            .range(offset, offset + count - 1)
            .timeout(const Duration(seconds: 8));
        return rows.map(ChatMessage.fromJson).toList();
      },
    );
  }

  static Future<Database> openStore(DatabaseFactory factory, String path) =>
      factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          singleInstance: false,
          onCreate: (db, _) async {
            await db.execute(
              "CREATE TABLE messages(id TEXT PRIMARY KEY DEFAULT (lower(hex(randomblob(16)))), role TEXT NOT NULL CHECK(role IN ('user','assistant')),content TEXT NOT NULL,created_at INTEGER NOT NULL,kind TEXT NOT NULL DEFAULT 'text',payload TEXT)",
            );
            await db.execute('CREATE INDEX timeline ON messages(created_at)');
            await db.execute(
              'CREATE TABLE migration(done INTEGER PRIMARY KEY)',
            );
          },
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 2) {
              await db.execute(
                "ALTER TABLE messages ADD COLUMN kind TEXT NOT NULL DEFAULT 'text'",
              );
              await db.execute('ALTER TABLE messages ADD COLUMN payload TEXT');
            }
          },
        ),
      );

  Future<void> close() async {
    final opened = _db;
    if (opened != null) {
      try {
        await (await opened).close();
      } catch (_) {
        /* Opening failed. */
      }
    }
  }

  Future<void> importLegacy() async {
    final db = await database;
    if ((await db.query('migration')).isNotEmpty) return;
    var offset = 0;
    while (true) {
      final rows = await _page(offset, 200);
      final batch = db.batch();
      for (final m in rows) {
        if (!['assistant', 'user'].contains(m.role)) continue;
        batch.insert('messages', {
          'id': m.id,
          'role': m.role,
          'content': m.content,
          'created_at': m.createdAt.microsecondsSinceEpoch,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      if (rows.isEmpty) {
        batch.insert('migration', {
          'done': 1,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      await batch.commit(noResult: true);
      if (rows.isEmpty) return;
      offset += rows.length;
    }
  }

  Future<List<ChatEntry>> entries() async {
    final rows = await (await database).query(
      'messages',
      orderBy: 'created_at, rowid',
    );
    return rows.map((r) {
      Map<String, dynamic>? payload;
      final raw = r['payload'] as String?;
      if (raw != null && raw.isNotEmpty) {
        try {
          payload = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        } catch (_) {
          payload = null;
        }
      }
      return ChatEntry(
        id: r['id'] as String,
        role: r['role'] as String,
        content: r['content'] as String,
        createdAt: DateTime.fromMicrosecondsSinceEpoch(
          r['created_at'] as int,
          isUtc: true,
        ),
        kind: (r['kind'] as String?) ?? 'text',
        payload: payload,
      );
    }).toList();
  }

  Future<List<ChatMessage>> history() async {
    final all = await entries();
    return all
        .map(
          (e) => ChatMessage(
            id: e.id,
            role: e.role,
            content: e.content,
            createdAt: e.createdAt,
          ),
        )
        .toList();
  }

  Future<void> savePhotoMessage({
    required String id,
    required String caption,
    required DateTime sent,
    required String photoKey,
  }) async {
    await (await database).insert('messages', {
      'id': id,
      'role': 'user',
      'content': caption,
      'created_at': sent.microsecondsSinceEpoch,
      'kind': 'photo',
      'payload': jsonEncode({'photo_key': photoKey}),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> saveAnalysisMessage({
    required String id,
    required String name,
    required DateTime time,
    required Map<String, dynamic> payload,
  }) async {
    await (await database).insert('messages', {
      'id': id,
      'role': 'assistant',
      'content': name,
      'created_at': time.microsecondsSinceEpoch,
      'kind': 'analysis',
      'payload': jsonEncode(payload),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateAnalysisPayload(
    String id,
    Map<String, dynamic> payload,
  ) async {
    await (await database).update(
      'messages',
      {'payload': jsonEncode(payload)},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> saveTurn(
    String text,
    DateTime sent,
    String reply,
    DateTime received,
  ) async {
    final batch = (await database).batch();
    batch.insert('messages', {
      'role': 'user',
      'content': text,
      'created_at': sent.microsecondsSinceEpoch,
    });
    batch.insert('messages', {
      'role': 'assistant',
      'content': reply,
      'created_at': received.microsecondsSinceEpoch,
    });
    await batch.commit(noResult: true);
  }

  Future<Map<String, dynamic>> memory(String text) async {
    final db = await database;
    final recent = await db.query(
      'messages',
      columns: ['role', 'content', 'created_at'],
      where: "kind = 'text'",
      orderBy: 'created_at DESC,rowid DESC',
      limit: 16,
    );
    final older = <Map<String, Object?>>[];
    if (recent.length == 16) {
      const stop = {
        'yang',
        'saya',
        'kamu',
        'bisa',
        'sudah',
        'ingin',
        'lagi',
        'untuk',
        'dari',
        'makan',
        'suka',
        'aku',
        'coach',
        'tolong',
        'ingat',
        'masih',
        'pernah',
      };
      final words = RegExp('[a-z0-9]{4,}')
          .allMatches(text.toLowerCase())
          .map((m) => m[0]!)
          .where((w) => !stop.contains(w))
          .toSet()
          .take(5)
          .toList();
      Future<void> find(List<String> patterns, int limit) async {
        if (patterns.isEmpty) return;
        older.addAll(
          await db.query(
            'messages',
            columns: ['id', 'content', 'created_at'],
            where:
                "kind = 'text' AND role='user' AND created_at < ? AND (${patterns.map((_) => 'content LIKE ?').join(' OR ')})",
            whereArgs: [
              recent.last['created_at'],
              ...patterns.map((p) => '%$p%'),
            ],
            orderBy: 'created_at DESC',
            limit: limit,
          ),
        );
      }

      await find([
        'ingat ',
        'ingat,',
        'aku suka',
        'aku alergi',
        'aku nggak suka',
        'aku tidak suka',
        'aku vegetarian',
        'aku lebih suka',
      ], 10);
      await find(words, 5);
    }
    final quotes = {for (final row in older) row['id']: row}.values.toList()
      ..sort(
        (a, b) => (a['created_at'] as int).compareTo(b['created_at'] as int),
      );
    String clip(Object? value, int n) =>
        String.fromCharCodes((value as String).runes.take(n));
    return {
      'recent': [
        for (final m in recent.reversed)
          {'role': m['role'], 'content': clip(m['content'], 1500)},
      ],
      'quotes': [
        for (final m in quotes)
          {
            'date': DateTime.fromMicrosecondsSinceEpoch(
              m['created_at'] as int,
              isUtc: true,
            ).toIso8601String(),
            'text': clip(m['content'], 450),
          },
      ],
    };
  }
}
