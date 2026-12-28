import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Lado da foto de perfil enviada, em pixels.
const avatarSide = 256;

/// Recorta o centro em quadrado, reduz para [avatarSide] e grava em JPEG
/// (qualidade 80): poucos KB, bem abaixo do limite do servidor (512 KB).
/// Null se os bytes não forem uma imagem.
Uint8List? resizeAvatar(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final oriented = img.bakeOrientation(decoded);
  final square = img.copyResizeCropSquare(
    oriented,
    size: avatarSide,
    interpolation: img.Interpolation.average,
  );
  return img.encodeJpg(square, quality: 80);
}

/// Caminho novo a cada troca (o nome muda, então ninguém vê a foto antiga em
/// cache): `<id do usuário>/avatar-<milissegundos>.jpg`.
String avatarPathFor(String userId, DateTime now) =>
    '$userId/avatar-${now.millisecondsSinceEpoch}.jpg';
