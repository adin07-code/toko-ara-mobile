import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class AppUpdateInfo {
  final String currentVersionName;
  final int currentVersionCode;
  final String latestVersionName;
  final int latestVersionCode;
  final String apkUrl;
  final String apkSha256;
  final String changelog;

  const AppUpdateInfo({
    required this.currentVersionName,
    required this.currentVersionCode,
    required this.latestVersionName,
    required this.latestVersionCode,
    required this.apkUrl,
    required this.apkSha256,
    required this.changelog,
  });

  bool get hasUpdate =>
      latestVersionCode > currentVersionCode && apkUrl.isNotEmpty;
}

class AppUpdateService {
  static const MethodChannel _channel =
      MethodChannel('com.gsipos.toko_ara_mobile/updater');

  static const String updateManifestUrl =
      'https://adinnugraha.site/toko-ara/app_update.json';

  static Future<void> setScreenSecure(bool enabled) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<bool>('setScreenSecure', {'enabled': enabled});
    } catch (_) {}
  }

  static Future<({String versionName, int versionCode})> getLocalVersion() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return (versionName: '1.3.2', versionCode: 7);
    }
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('getAppVersion');
      return (
        versionName: res?['versionName'] as String? ?? '1.3.2',
        versionCode: (res?['versionCode'] as num?)?.toInt() ?? 7,
      );
    } catch (_) {
      return (versionName: '1.3.2', versionCode: 7);
    }
  }

  static Future<AppUpdateInfo?> checkForUpdate() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      final local = await getLocalVersion();
      final uri = Uri.parse(
        '$updateManifestUrl?ts=${DateTime.now().millisecondsSinceEpoch}',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return AppUpdateInfo(
        currentVersionName: local.versionName,
        currentVersionCode: local.versionCode,
        latestVersionName: data['versionName'] as String? ?? local.versionName,
        latestVersionCode:
            (data['versionCode'] as num?)?.toInt() ?? local.versionCode,
        apkUrl: data['apkUrl'] as String? ?? '',
        apkSha256: data['apkSha256'] as String? ?? '',
        changelog: data['changelog'] as String? ??
            'Pembaruan keamanan & fitur TokoAra.',
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> downloadAndInstall({
    required String apkUrl,
    required String apkSha256,
    required ValueChanged<int> onProgress,
  }) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onDownloadProgress') {
        final pct = (call.arguments as num?)?.toInt() ?? 0;
        onProgress(pct);
      }
    });
    try {
      await _channel.invokeMethod<bool>('downloadAndInstallApk', {
        'url': apkUrl,
        'sha256': apkSha256,
      });
    } finally {
      _channel.setMethodCallHandler(null);
    }
  }
}
