import 'dart:io';

Future<({bool ok, String message})> saveTextFileImpl({
  required String filename,
  required String content,
  required String mimeType,
}) async {
  try {
    final dir = Directory.systemTemp;
    final safeName = filename.replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '_');
    final file = File('${dir.path}${Platform.pathSeparator}$safeName');
    await file.writeAsString(content);
    return (
      ok: true,
      message: 'File $safeName berhasil dibuat di ${file.path}',
    );
  } catch (e) {
    return (ok: false, message: 'Gagal menyimpan file $filename: $e');
  }
}
