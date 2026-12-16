import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/store_provider.dart';
import '../services/app_update_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'update_dialog.dart';

class CloudSyncSheet extends StatefulWidget {
  const CloudSyncSheet({super.key});

  @override
  State<CloudSyncSheet> createState() => _CloudSyncSheetState();
}

class _CloudSyncSheetState extends State<CloudSyncSheet> {
  late TextEditingController _urlCtrl;
  late TextEditingController _keyCtrl;
  late bool _autoSync;

  @override
  void initState() {
    super.initState();
    final store = context.read<StoreProvider>();
    _urlCtrl = TextEditingController(text: store.apiBaseUrl);
    _keyCtrl = TextEditingController(text: store.apiKey);
    _autoSync = store.autoSync;
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSettings(StoreProvider store) async {
    await store.updateCloudSettings(
      apiBaseUrl: _urlCtrl.text,
      apiKey: _keyCtrl.text,
      autoSync: _autoSync,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.cloud_sync, color: AppTheme.primaryNavy, size: 24),
                const SizedBox(width: 8),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sinkronisasi Server Hostinger',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'toko.adinnugraha.site • GitHub adin07-code',
                        style: TextStyle(fontSize: 11.5, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    store.lastSyncMessage,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  if (store.lastSyncTime != null)
                    Text(
                      'Terakhir sinkron: ${AppFormatters.dateTimeShort(store.lastSyncTime!)}',
                      style: const TextStyle(fontSize: 11, color: Colors.black54),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _urlCtrl,
              decoration: const InputDecoration(
                labelText: 'URL API Hostinger (HTTPS)',
                hintText: 'https://toko.adinnugraha.site/api',
                prefixIcon: Icon(Icons.link, size: 18),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _keyCtrl,
              decoration: const InputDecoration(
                labelText: 'API Key Keamanan',
                prefixIcon: Icon(Icons.vpn_key_outlined, size: 18),
              ),
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Auto-Sync setelah transaksi',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Otomatis unggah snapshot ke server saat online (tetap aman offline)',
                style: TextStyle(fontSize: 11),
              ),
              value: _autoSync,
              onChanged: (v) async {
                setState(() => _autoSync = v);
                await _saveSettings(store);
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.wifi_tethering, size: 18),
                    label: const Text('Tes Koneksi'),
                    onPressed: store.isSyncing
                        ? null
                        : () async {
                            await _saveSettings(store);
                            final res = await store.testCloudConnection();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(res.message),
                                backgroundColor:
                                    res.success ? AppTheme.posGreen : Colors.orange.shade800,
                              ),
                            );
                          },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.cloud_download_outlined, size: 18),
                    label: const Text('Tarik Data'),
                    onPressed: store.isSyncing
                        ? null
                        : () async {
                            await _saveSettings(store);
                            final res = await store.pullFromCloud();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(res.message),
                                backgroundColor:
                                    res.success ? AppTheme.posGreen : Colors.orange.shade800,
                              ),
                            );
                          },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryNavy,
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              icon: store.isSyncing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.cloud_upload_outlined),
              label: Text(
                store.isSyncing ? 'Menyinkronkan...' : 'Simpan & Unggah Data ke Hostinger',
              ),
              onPressed: store.isSyncing
                  ? null
                  : () async {
                      await _saveSettings(store);
                      final res = await store.pushToCloud();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(res.message),
                          backgroundColor:
                              res.success ? AppTheme.posGreen : Colors.orange.shade800,
                        ),
                      );
                    },
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.system_update_rounded, size: 18),
              label: const Text('Cek Pembaruan Aplikasi (Auto-Update APK)'),
              onPressed: () async {
                final info = await AppUpdateService.checkForUpdate();
                if (!context.mounted) return;
                if (info == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Versi Web selalu otomatis terbaru!'),
                    ),
                  );
                  return;
                }
                if (info.hasUpdate) {
                  Navigator.pop(context);
                  await showDialog<void>(
                    context: context,
                    builder: (_) => UpdateDialog(info: info),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'TokoAra sudah versi terbaru (v${info.currentVersionName})',
                      ),
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
