import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// Escolhe uma foto (galeria ou câmera) e devolve os bytes; null se a pessoa
/// desistir. Trocado nos testes.
typedef PhotoPicker = Future<Uint8List?> Function({required bool camera});

/// A câmera só existe no celular.
bool get canUseCamera =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Future<Uint8List?> _pickWithImagePicker({required bool camera}) async {
  final file = await ImagePicker().pickImage(
    source: camera ? ImageSource.camera : ImageSource.gallery,
    // Já chega menor; o recorte final é feito no app antes do envio.
    maxWidth: 1024,
    maxHeight: 1024,
    preferredCameraDevice: CameraDevice.front,
  );
  return file?.readAsBytes();
}

final photoPickerProvider = Provider<PhotoPicker>(
  (ref) => _pickWithImagePicker,
);
