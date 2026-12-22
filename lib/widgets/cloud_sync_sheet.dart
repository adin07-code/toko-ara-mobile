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
  bool _obscureApiKey = true;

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

    if (!store.canManageCloudSync) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'Akses dibatasi (RBAC): hanya Admin yang boleh mengelola sinkronisasi server & API Key.',
          textAlign: TextAlign.center,
        ),
      );
    }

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
                const Icon(Icons.cloud_sync_rounded, color: AppTheme.primaryRed, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Sinkronisasi Server Hostinger',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                      ),
                      Text(
                        'Rev #${store.syncRevision} • Device ${store.deviceId} • Idempotent',
                        style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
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
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.primaryRed.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    store.lastSyncMessage,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Antrean Retry: ${store.pendingSyncCount} item'
                    '${store.lastSyncTime != null ? " • Terakhir: ${AppFormatters.dateTimeShort(store.lastSyncTime!)}" : ""}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),

            // Resolusi Konflik Banner (muncul otomatis jika terjadi bentrok revisi)
            if (store.hasSyncConflict) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.merge_type_rounded, color: Color(0xFFD97706)),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Resolusi Konflik Sinkronisasi',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Terdapat ${store.pendingSyncCount} perubahan lokal belum diunggah (Lokal Rev #${store.syncRevision} vs Server Rev #${store.pendingConflictRevision ?? 0}). Pilih cara penggabungan:',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF78350F)),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          onPressed: () async {
                            final r = await store.resolveSyncConflict('MERGE');
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(r.message)),
                              );
                            }
                          },
                          child: const Text('Gabung Aman (Merge)'),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            final r = await store.resolveSyncConflict('USE_SERVER');
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(r.message)),
                              );
                            }
                          },
                          child: const Text('Pakai Server'),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            final r = await store.resolveSyncConflict('KEEP_LOCAL');
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(r.message)),
                              );
                            }
                          },
                          child: const Text('Pakai Lokal'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),
            TextField(
              controller: _urlCtrl,
              decoration: const InputDecoration(
                labelText: 'URL API Hostinger (HTTPS)',
                prefixIcon: Icon(Icons.link, size: 18),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _keyCtrl,
              obscureText: _obscureApiKey,
              decoration: InputDecoration(
                labelText: 'API Key Keamanan (Tersamar)',
                prefixIcon: const Icon(Icons.vpn_key_outlined, size: 18),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureApiKey
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 19,
                  ),
                  onPressed: () => setState(() => _obscureApiKey = !_obscureApiKey),
                ),
              ),
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Auto-Sync Idempotent setelah transaksi',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Anti nota ganda dengan Idempotency Key & antrean retry otomatis saat offline',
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
                                backgroundColor: res.success
                                    ? AppTheme.posGreen
                                    : Colors.orange.shade800,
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
                                backgroundColor: res.success
                                    ? AppTheme.posGreen
                                    : Colors.orange.shade800,
                              ),
                            );
                          },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              icon: store.isSyncing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.cloud_upload_rounded, size: 18),
              label: Text(
                store.pendingSyncCount > 0
                    ? 'Proses Antrean Retry (${store.pendingSyncCount}) & Unggah'
                    : 'Unggah ke Server (Idempotent Push)',
              ),
              onPressed: store.isSyncing
                  ? null
                  : () async {
                      await _saveSettings(store);
                      final res = store.pendingSyncCount > 0
                          ? await store.processSyncRetryQueue()
                          : await store.pushToCloud();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(res.message),
                          backgroundColor: res.success
                              ? AppTheme.posGreen
                              : Colors.orange.shade800,
                        ),
                      );
                    },
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.system_update_rounded, size: 18),
              label: const Text('Cek Update Aplikasi GSI'),
              onPressed: () async {
                final info = await AppUpdateService.checkForUpdate();
                if (!context.mounted) return;
                if (info == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Web/PWA selalu otomatis versi terbaru (cukup refresh).',
                      ),
                    ),
                  );
                } else if (info.hasUpdate) {
                  await showDialog<void>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => UpdateDialog(info: info),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Aplikasi GSI sudah versi terbaru (v${info.currentVersionName}).',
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
