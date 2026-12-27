import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/services/storage_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Client extends Mock implements SupabaseClient {}

class _Auth extends Mock implements GoTrueClient {}

class _User extends Mock implements User {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('meal photos persist in separate private account directories', () async {
    final root = await Directory.systemTemp.createTemp('fa-photos-');
    addTearDown(() => root.delete(recursive: true));
    const channel = MethodChannel('food_analyzer/photos');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'directory');
      return root.path;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final client = _Client();
    final auth = _Auth();
    final user = _User();
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentUser).thenReturn(user);
    when(() => user.id).thenReturn('first');
    final store = StorageService(client: client);
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    await store.saveMealPhoto('meal-1', bytes);
    expect(await StorageService(client: client).readMealPhoto('meal-1'), bytes);
    when(() => user.id).thenReturn('second');
    expect(await store.readMealPhoto('meal-1'), isNull);
    await expectLater(store.readMealPhoto('../meal-1'), throwsArgumentError);
    verifyNever(() => client.storage);
  });
}
