import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/data/session_controller.dart';
import '../domain/photo_resize.dart';

/// Fotos de perfil no servidor (bucket `avatars`). Precisa de internet; toda
/// falha vira exceção.
abstract interface class ProfileGateway {
  /// Caminho da foto de quem está dentro; null sem foto.
  Future<String?> myAvatarPath();

  /// Bytes da foto em [path].
  Future<Uint8List> download(String path);

  /// Envia a foto (JPEG já reduzido) e grava o caminho no perfil.
  Future<String> upload(String userId, Uint8List jpeg);
}

class UnconfiguredProfileGateway implements ProfileGateway {
  const UnconfiguredProfileGateway();

  static Future<T> _fail<T>() =>
      Future.error(StateError('App gerado sem a configuração do servidor.'));

  @override
  Future<String?> myAvatarPath() => _fail();
  @override
  Future<Uint8List> download(String path) => _fail();
  @override
  Future<String> upload(String userId, Uint8List jpeg) => _fail();
}

class SupabaseProfileGateway implements ProfileGateway {
  SupabaseProfileGateway(this._client);

  final SupabaseClient _client;
  static const _timeout = Duration(seconds: 30);

  @override
  Future<String?> myAvatarPath() async {
    final id = _client.auth.currentUser?.id;
    if (id == null) return null;
    final row = await _client
        .from('profiles')
        .select('avatar_path')
        .eq('id', id)
        .maybeSingle()
        .timeout(_timeout);
    return row?['avatar_path'] as String?;
  }

  @override
  Future<Uint8List> download(String path) =>
      _client.storage.from('avatars').download(path).timeout(_timeout);

  @override
  Future<String> upload(String userId, Uint8List jpeg) async {
    final path = avatarPathFor(userId, DateTime.now());
    await _client.storage
        .from('avatars')
        .uploadBinary(
          path,
          jpeg,
          fileOptions: const FileOptions(contentType: 'image/jpeg'),
        )
        .timeout(_timeout);
    await _client
        .rpc<void>('set_my_avatar', params: {'p_path': path})
        .timeout(_timeout);
    return path;
  }
}

final profileGatewayProvider = Provider<ProfileGateway>(
  (ref) => const UnconfiguredProfileGateway(),
);

/// Caminho da minha foto (relido depois de trocar).
final myAvatarPathProvider = FutureProvider<String?>((ref) {
  final session = ref.watch(sessionProvider).value;
  if (session is! SignedIn) return null;
  return ref.watch(profileGatewayProvider).myAvatarPath();
});

/// Bytes de uma foto, guardados enquanto o app está aberto (o caminho muda a
/// cada troca, então o guardado nunca fica velho). Falha (sem internet) vira
/// null e não é guardada: a tela mostra as iniciais e tenta de novo na
/// próxima vez que abrir.
final avatarBytesProvider = FutureProvider.autoDispose
    .family<Uint8List?, String>((ref, path) async {
      try {
        final bytes = await ref.watch(profileGatewayProvider).download(path);
        ref.keepAlive();
        return bytes;
      } catch (_) {
        return null;
      }
    });
