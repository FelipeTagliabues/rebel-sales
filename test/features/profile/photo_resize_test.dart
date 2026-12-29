import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:rebel_sales/features/profile/domain/photo_resize.dart';

void main() {
  test('recorta em quadrado de 256 px e grava JPEG pequeno', () {
    final photo = img.Image(width: 1600, height: 900);
    img.fill(photo, color: img.ColorRgb8(200, 160, 40));
    final out = resizeAvatar(img.encodePng(photo))!;

    final decoded = img.decodeJpg(out)!;
    expect(decoded.width, avatarSide);
    expect(decoded.height, avatarSide);
    expect(out.length, lessThan(512 * 1024));
  });

  test('bytes que não são imagem: null', () {
    expect(resizeAvatar(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });

  test('caminho na pasta do usuário, novo a cada troca', () {
    expect(
      avatarPathFor('u1', DateTime.fromMillisecondsSinceEpoch(42)),
      'u1/avatar-42.jpg',
    );
  });
}
