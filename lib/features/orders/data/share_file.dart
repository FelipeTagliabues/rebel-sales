import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

typedef SharePdf = Future<void> Function(Uint8List bytes, String fileName);

/// Abre o compartilhamento do sistema, onde se escolhe o WhatsApp.
/// Nos testes é substituído, porque depende do aparelho.
final sharePdfProvider = Provider<SharePdf>(
  (ref) => (bytes, fileName) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/pdf')],
        fileNameOverrides: [fileName],
      ),
    );
  },
);
