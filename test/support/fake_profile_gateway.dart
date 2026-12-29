import 'dart:typed_data';

import 'package:rebel_sales/features/profile/data/profile_gateway.dart';

/// Servidor de fotos em memória.
class FakeProfileGateway implements ProfileGateway {
  final files = <String, Uint8List>{};
  final paths = <String, String>{};
  String? me;
  Object? failNext;
  int _counter = 0;

  void _maybeFail() {
    final error = failNext;
    if (error != null) {
      failNext = null;
      throw error;
    }
  }

  @override
  Future<String?> myAvatarPath() async {
    _maybeFail();
    return paths[me];
  }

  @override
  Future<Uint8List> download(String path) async {
    _maybeFail();
    final bytes = files[path];
    if (bytes == null) throw StateError('sem arquivo $path');
    return bytes;
  }

  @override
  Future<String> upload(String userId, Uint8List jpeg) async {
    _maybeFail();
    final path = '$userId/avatar-${++_counter}.jpg';
    files[path] = jpeg;
    paths[userId] = path;
    return path;
  }
}
