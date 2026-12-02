import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

Future<List<String>> pickCompressedImagesImpl({
  required bool allowMultiple,
  required int maxDimension,
}) async {
  final paths = await _pickFilePaths(allowMultiple: allowMultiple);
  if (paths.isEmpty) return const <String>[];

  final results = <String>[];
  for (final path in paths) {
    final file = File(path);
    if (!await file.exists()) continue;
    final rawBytes = await file.readAsBytes();
    final encoded = await _resizeToDataUrl(
      rawBytes,
      maxDimension: maxDimension,
    );
    if (encoded != null) {
      results.add(encoded);
    }
  }
  return results;
}

Future<List<String>> _pickFilePaths({required bool allowMultiple}) async {
  if (Platform.isWindows) {
    final multi = allowMultiple ? r'$true' : r'$false';
    final script = '''
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Add-Type -AssemblyName System.Windows.Forms
\$dialog = New-Object System.Windows.Forms.OpenFileDialog
\$dialog.Title = 'Seleccionar imagen'
\$dialog.Filter = 'Imágenes (*.jpg;*.jpeg;*.png;*.webp;*.bmp)|*.jpg;*.jpeg;*.png;*.webp;*.bmp'
\$dialog.Multiselect = $multi
\$owner = New-Object System.Windows.Forms.Form
\$owner.TopMost = \$true
if (\$dialog.ShowDialog(\$owner) -eq [System.Windows.Forms.DialogResult]::OK) {
  \$dialog.FileNames | ForEach-Object { Write-Output \$_ }
}
\$owner.Dispose()
''';
    final result = await Process.run(
      'powershell',
      ['-NoProfile', '-Sta', '-Command', script],
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
    if (result.exitCode != 0) return const <String>[];
    return (result.stdout as String)
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  if (Platform.isMacOS) {
    final multiClause = allowMultiple ? 'with multiple selections allowed' : '';
    final result = await Process.run('osascript', [
      '-e',
      'set chosen to choose file of type {"public.image"} $multiClause',
      '-e',
      allowMultiple
          ? 'set out to ""\nrepeat with f in chosen\nset out to out & POSIX path of f & "\\n"\nend repeat\nreturn out'
          : 'return POSIX path of chosen',
    ]);
    if (result.exitCode != 0) return const <String>[];
    return (result.stdout as String)
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  if (Platform.isLinux) {
    final args = [
      '--file-selection',
      '--file-filter=Imágenes | *.jpg *.jpeg *.png *.webp',
      if (allowMultiple) '--multiple',
      if (allowMultiple) '--separator=\n',
    ];
    final result = await Process.run('zenity', args);
    if (result.exitCode != 0) return const <String>[];
    return (result.stdout as String)
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  return const <String>[];
}

Future<String?> _resizeToDataUrl(
  Uint8List bytes, {
  required int maxDimension,
}) async {
  var target = maxDimension;
  // Reducimos progresivamente si la imagen en PNG supera ~210 KB en base64
  // para que varias fotos quepan cómodamente en un documento de Firestore (<1 MB).
  for (var attempt = 0; attempt < 4; attempt++) {
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: target,
    );
    final frame = await codec.getNextFrame();
    final byteData = await frame.image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    frame.image.dispose();
    codec.dispose();
    if (byteData == null) return null;

    final pngBytes = byteData.buffer.asUint8List();
    final b64 = base64Encode(pngBytes);
    if (b64.length <= 220000 || target <= 180) {
      return 'data:image/png;base64,$b64';
    }
    target = (target * 0.72).round();
  }
  return null;
}
