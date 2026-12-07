import 'dart:io';

import 'package:flutter/services.dart';

/// Carrega as fontes reais do Android. A fonte padrão dos testes é bem mais
/// larga e acusa estouros que não existem no aparelho.
Future<void> loadAndroidFonts() async {
  final folder =
      '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('$folder/$name').readAsBytes());

  await (FontLoader('Roboto')
        ..addFont(read('roboto-regular.ttf'))
        ..addFont(read('roboto-medium.ttf'))
        ..addFont(read('roboto-bold.ttf')))
      .load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(read('materialicons-regular.otf'))).load();
}
