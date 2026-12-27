import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'food_theme.dart';
import 'providers/profile_provider.dart';
import 'providers/repository_providers.dart';
import 'providers/auth_provider.dart';

final nicknameProvider = Provider<String>(nickname);
String nickname(Ref ref) {
  final name =
      ref.watch(profileProvider).valueOrNull?.displayName ??
      ref.watch(currentUserProvider)?.userMetadata?['display_name'];
  return name is String && name.trim().isNotEmpty ? name.trim() : 'Kamu';
}

final avatarProvider = FutureProvider<Uint8List?>((ref) async {
  if (ref.watch(currentUserProvider) == null) return null;
  return ref.read(storageServiceProvider).avatar();
});

class Portrait extends ConsumerWidget {
  const Portrait({super.key, this.coach = false, this.radius = 17});
  final bool coach;
  final double radius;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photo = coach ? null : ref.watch(avatarProvider).valueOrNull;
    final name = coach ? 'Coach' : ref.watch(nicknameProvider);
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: radius,
        backgroundColor: coach ? paper : tint,
        foregroundImage: photo == null ? null : MemoryImage(photo),
        child: coach
            ? AppLogo(width: radius * 1.86)
            : Text(
                name.characters.first.toUpperCase(),
                style: TextStyle(
                  color: forest,
                  fontSize: radius * .95,
                  fontWeight: FontWeight.w900,
                ),
              ),
      ),
    );
  }
}
