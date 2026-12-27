import 'package:food_analyzer/services/chat_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

ChatRepository testChat() => ChatRepository(
  () => ChatRepository.openStore(databaseFactoryFfi, inMemoryDatabasePath),
  (_, _) async => [],
);
