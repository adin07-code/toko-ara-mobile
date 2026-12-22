import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

Future<({bool ok, String message})> saveTextFileImpl({
  required String filename,
  required String content,
  required String mimeType,
}) async {
  try {
    final bytes = Uint8List.fromList(utf8.encode(content));
    final blob = web.Blob(
      [bytes.toJS].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
    anchor.href = url;
    anchor.download = filename;
    anchor.style.display = 'none';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
    return (ok: true, message: 'File $filename berhasil diunduh!');
  } catch (e) {
    return (ok: false, message: 'Gagal mengunduh $filename: $e');
  }
}
