import 'local_image_picker_stub.dart'
    if (dart.library.io) 'local_image_picker_io.dart';

/// Abre el selector nativo de imágenes del dispositivo, redimensiona la imagen
/// para que sea ligera y devuelve cadenas `data:image/png;base64,...` listas
/// para guardarse en Firestore y mostrarse en toda la app.
Future<List<String>> pickCompressedImages({
  bool allowMultiple = true,
  int maxDimension = 520,
}) => pickCompressedImagesImpl(
  allowMultiple: allowMultiple,
  maxDimension: maxDimension,
);
