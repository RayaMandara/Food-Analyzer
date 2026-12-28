import 'dart:io';

import 'package:flutter/services.dart' show MethodChannel;

import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Meal photos stay on this device. Profile photos sync via private storage.
class StorageService {
  StorageService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const _photos = MethodChannel('food_analyzer/photos');
  static Future<String> privateDirectory() async {
    final root = await _photos.invokeMethod<String>('directory');
    if (root == null || root.isEmpty) throw StateError('Storage unavailable');
    return root;
  }

  Future<File> _mealFile(String id) async {
    final uid = _client.auth.currentUser!.id;
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id)) {
      throw ArgumentError.value(id);
    }
    final root = await privateDirectory();

    return File('$root/meals/$uid/$id.img');
  }

  Future<void> saveMealPhoto(String id, Uint8List bytes) async {
    final file = await _mealFile(id);
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    try {
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(file.path);
    } finally {
      if (await tmp.exists()) await tmp.delete();
    }
  }

  Future<Uint8List?> readMealPhoto(String id) async {
    final file = await _mealFile(id);
    return await file.exists() ? file.readAsBytes() : null;
  }

  Future<File> _chatPhotoFile(String id) async {
    final uid = _client.auth.currentUser!.id;
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id)) {
      throw ArgumentError.value(id);
    }
    final root = await privateDirectory();
    return File('$root/chat/$uid/$id.img');
  }

  Future<void> saveChatPhoto(String id, Uint8List bytes) async {
    final file = await _chatPhotoFile(id);
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    try {
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(file.path);
    } finally {
      if (await tmp.exists()) await tmp.delete();
    }
  }

  Future<Uint8List?> readChatPhoto(String id) async {
    final file = await _chatPhotoFile(id);
    return await file.exists() ? file.readAsBytes() : null;
  }

  Future<Uint8List?> avatar() async {
    final folder = '${_client.auth.currentUser!.id}/avatar';
    final bucket = _client.storage.from('meal-photos');
    final files = await bucket.list(path: folder);
    if (files.isEmpty) return null;
    files.sort((a, b) => b.name.compareTo(a.name));
    return bucket.download('$folder/${files.first.name}');
  }

  Future<void> changeAvatar(Uint8List bytes, String mime) async {
    final folder = '${_client.auth.currentUser!.id}/avatar';
    final bucket = _client.storage.from('meal-photos');
    final old = await bucket.list(path: folder);
    await bucket.uploadBinary(
      '$folder/${DateTime.now().microsecondsSinceEpoch}',
      bytes,
      fileOptions: FileOptions(contentType: mime),
    );
    if (old.isNotEmpty) {
      try {
        await bucket.remove(old.map((f) => '$folder/${f.name}').toList());
      } catch (_) {
        /* Newest photo remains active. */
      }
    }
  }

  /// Public-ish URL for a stored path (still access-controlled by RLS).
  String getPublicUrl(String path) =>
      _client.storage.from('meal-photos').getPublicUrl(path);
}
