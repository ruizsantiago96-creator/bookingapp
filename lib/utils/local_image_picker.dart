import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';

// Utilidad para seleccionar fotos de la galería, redimensionarlas y convertirlas a base64 ligero.
Future<List<String>> pickCompressedImages({
  bool allowMultiple = true,
  int maxDimension = 520,
  int? limit,
}) async {
  final picker = ImagePicker();
  final List<XFile> files;
  if (allowMultiple) {
    files = await picker.pickMultiImage(limit: limit);
  } else {
    final file = await picker.pickImage(source: ImageSource.gallery);
    files = [?file];
  }

  final photos = <String>[];
  for (final file in files.take(limit ?? files.length)) {
    try {
      final photo = await _resizeToDataUrl(
        await file.readAsBytes(),
        maxDimension,
      );
      if (photo != null) photos.add(photo);
    } on Exception {
      // A corrupt file should not discard the other selected photos.
    }
  }
  if (files.isNotEmpty && photos.isEmpty) {
    throw const FormatException('No usable images were selected');
  }
  return photos;
}

Future<String?> _resizeToDataUrl(Uint8List bytes, int maxDimension) async {
  // Leave space for four photos and the listing fields in a Firestore document.
  const maxPngBytes = 165000;
  var target = maxDimension;
  for (var attempt = 0; attempt < 6; attempt++) {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(bytes),
      getTargetSize: (width, height) {
        final longestSide = math.max(width, height);
        if (longestSide <= target) {
          return const ui.TargetImageSize();
        }
        final scale = target / longestSide;
        return ui.TargetImageSize(
          width: math.max(1, (width * scale).round()),
          height: math.max(1, (height * scale).round()),
        );
      },
    );
    try {
      final frame = await codec.getNextFrame();
      try {
        final png = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        if (png != null && png.lengthInBytes <= maxPngBytes) {
          final encoded = base64Encode(
            png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
          );
          return 'data:image/png;base64,$encoded';
        }
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
    target = (target * 0.72).round();
  }
  return null;
}
