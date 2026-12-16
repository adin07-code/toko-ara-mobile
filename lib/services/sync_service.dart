import 'dart:convert';
import 'package:http/http.dart' as http;

class SyncResult {
  final bool success;
  final String message;
  final Map<String, dynamic>? payload;

  const SyncResult({
    required this.success,
    required this.message,
    this.payload,
  });
}

class SyncService {
  static const String defaultApiBaseUrl = 'https://adinnugraha.site/toko-ara/api';
  static const String defaultApiKey = 'GSI-TOKO-ARA-2026-KEY';
  static const Duration _timeout = Duration(seconds: 12);

  static String _normalizeBase(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return defaultApiBaseUrl;
    return trimmed.endsWith('/') ? trimmed.substring(0, trimmed.length - 1) : trimmed;
  }

  static Map<String, String> _headers(String apiKey) => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'X-API-Key': apiKey.trim(),
      };

  static Future<SyncResult> testConnection({
    required String baseUrl,
    required String apiKey,
  }) async {
    try {
      final uri = Uri.parse('${_normalizeBase(baseUrl)}/index.php?action=health');
      final res = await http.get(uri, headers: _headers(apiKey)).timeout(_timeout);
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final serverTime = json['server_time'] ?? '-';
        return SyncResult(
          success: true,
          message: 'Terhubung ke Hostinger ($serverTime)',
          payload: json,
        );
      }
      return SyncResult(
        success: false,
        message: 'Server merespons HTTP ${res.statusCode}',
      );
    } catch (e) {
      return SyncResult(
        success: false,
        message: 'Belum dapat terhubung ke server (mode offline aktif): $e',
      );
    }
  }

  static Future<SyncResult> pushSnapshot({
    required String baseUrl,
    required String apiKey,
    required String branchCode,
    required Map<String, dynamic> snapshot,
  }) async {
    try {
      final uri = Uri.parse('${_normalizeBase(baseUrl)}/index.php?action=sync_push');
      final res = await http
          .post(
            uri,
            headers: _headers(apiKey),
            body: jsonEncode({
              'branch_code': branchCode,
              'snapshot': snapshot,
              'client_updated_at': DateTime.now().toIso8601String(),
            }),
          )
          .timeout(_timeout);
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (json['ok'] == true) {
          return SyncResult(
            success: true,
            message: json['message'] as String? ?? 'Data berhasil diunggah ke Hostinger',
            payload: json,
          );
        }
        return SyncResult(
          success: false,
          message: json['error'] as String? ?? 'Gagal menyimpan ke server',
        );
      }
      return SyncResult(
        success: false,
        message: 'Upload gagal (HTTP ${res.statusCode})',
      );
    } catch (e) {
      return SyncResult(
        success: false,
        message: 'Gagal mengunggah (cek koneksi/server): $e',
      );
    }
  }

  static Future<SyncResult> pullSnapshot({
    required String baseUrl,
    required String apiKey,
  }) async {
    try {
      final uri = Uri.parse('${_normalizeBase(baseUrl)}/index.php?action=sync_pull');
      final res = await http.get(uri, headers: _headers(apiKey)).timeout(_timeout);
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (json['ok'] == true && json['snapshot'] is Map<String, dynamic>) {
          return SyncResult(
            success: true,
            message: 'Data terbaru berhasil diunduh dari Hostinger',
            payload: json['snapshot'] as Map<String, dynamic>,
          );
        }
        return SyncResult(
          success: false,
          message: json['message'] as String? ?? 'Belum ada data tersimpan di server',
        );
      }
      return SyncResult(
        success: false,
        message: 'Gagal mengunduh (HTTP ${res.statusCode})',
      );
    } catch (e) {
      return SyncResult(
        success: false,
        message: 'Gagal mengunduh dari server: $e',
      );
    }
  }
}
