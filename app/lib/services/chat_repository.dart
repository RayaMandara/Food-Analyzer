import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chat_message.dart';

class ChatRepository {
  ChatRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get _uid => _client.auth.currentUser!.id;

  /// Most recent [limit] messages, oldest-first (ready to render).
  Future<List<ChatMessage>> listRecent({int limit = 20}) async {
    final rows = await _client
        .from('chat_messages')
        .select()
        .order('created_at', ascending: false)
        .limit(limit);
    final msgs = (rows as List)
        .map((r) => ChatMessage.fromJson(r as Map<String, dynamic>))
        .toList();
    return msgs.reversed.toList();
  }

  Future<ChatMessage> insert(ChatMessage message) async {
    final json = message.toJson()..['user_id'] = _uid;
    final row = await _client.from('chat_messages').insert(json).select().single();
    return ChatMessage.fromJson(row);
  }
}
