import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/transaction.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/responsive.dart';
import '../widgets/order_tracking_sheet.dart';

class CourierScreen extends StatefulWidget {
  const CourierScreen({super.key});

  @override
  State<CourierScreen> createState() => _CourierScreenState();
}

class _CourierScreenState extends State<CourierScreen> {
  int _tabIndex = 0;

  Future<void> _confirmLogout(BuildContext context, StoreProvider store) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun Kurir?'),
        content: Text(
          'Kurir ${store.currentUser?.fullName ?? store.operatorName} akan dicatat pulang shift dan kembali ke halaman Masuk.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Keluar'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await store.logout();
    }
  }

  Future<void> _openPodDialog(
    BuildContext context,
    StoreProvider store,
    CustomerOrder order,
  ) async {
    final recipientCtrl = TextEditingController(text: order.customerName);
    final photoRefCtrl = TextEditingController(
      text: 'POD-${DateTime.now().millisecondsSinceEpoch % 100000}',
    );
    final noteCtrl = TextEditingController();
    bool codCollected = order.isCod;
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Serah Terima (POD) ${order.orderNo}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: recipientCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Penerima Paket *',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: photoRefCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Kode / Referensi Foto Bukti *',
                    hintText: 'Misal: FOTO-PINTU-01 / Ref Kamera',
                    prefixIcon: Icon(Icons.camera_alt_outlined),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Catatan Pengiriman (Opsional)',
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
                if (order.isCod) ...[
                  const SizedBox(height: 10),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: codCollected,
                    title: Text(
                      'Uang COD ${AppFormatters.rupiah(order.codAmount)} sudah diterima tunai',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onChanged: (v) =>
                        setDialogState(() => codCollected = v ?? false),
                  ),
                ],
                if (err != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    err!,
                    style: const TextStyle(
                      color: AppTheme.primaryRed,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
              ),
              icon: const Icon(Icons.verified_rounded, size: 18),
              label: const Text('Simpan POD'),
              onPressed: () async {
                final res = await store.courierConfirmDelivery(
                  orderId: order.id,
                  recipientName: recipientCtrl.text,
                  proofPhotoNote: photoRefCtrl.text,
                  codCollected: codCollected,
                  note: noteCtrl.text,
                );
                if (!ctx.mounted) return;
                if (res.ok) {
                  Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(res.message)),
                    );
                  }
                } else {
                  setDialogState(() => err = res.message);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openIssueDialog(
    BuildContext context,
    StoreProvider store,
    CustomerOrder order, {
    required bool isFieldReturn,
  }) async {
    final reasonCtrl = TextEditingController();
    String? err;
    final presets = isFieldReturn
        ? const [
            'Pembeli menolak paket saat diterima',
            'Barang rusak/bocor di perjalanan',
            'Salah alamat & tidak dapat dihubungi',
          ]
        : const [
            'Penerima tidak ada di lokasi',
            'Alamat tidak ditemukan / kurang lengkap',
            'Pembeli minta kirim ulang besok',
          ];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            isFieldReturn
                ? 'Retur Barang ke Toko (${order.orderNo})'
                : 'Laporkan Gagal Kirim (${order.orderNo})',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isFieldReturn
                      ? 'Barang akan dikembalikan ke gudang toko, stok & kredit B2B otomatis dipulihkan dan dicatat ke Jurnal Audit.'
                      : 'Status pesanan akan ditandai GAGAL KIRIM sehingga bisa dijadwalkan kirim ulang.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: presets
                      .map(
                        (p) => ActionChip(
                          label: Text(p, style: const TextStyle(fontSize: 11)),
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              setDialogState(() => reasonCtrl.text = p),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alasan Lengkap *',
                  ),
                ),
                if (err != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    err!,
                    style: const TextStyle(
                      color: AppTheme.primaryRed,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    isFieldReturn ? Colors.red.shade700 : Colors.orange.shade800,
              ),
              onPressed: () async {
                final res = isFieldReturn
                    ? await store.courierReportFieldReturn(
                        orderId: order.id,
                        reason: reasonCtrl.text,
                      )
                    : await store.courierReportFailedDelivery(
                        orderId: order.id,
                        reason: reasonCtrl.text,
                      );
                if (!ctx.mounted) return;
                if (res.ok) {
                  Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(res.message)),
                    );
                  }
                } else {
                  setDialogState(() => err = res.message);
                }
              },
              child: Text(isFieldReturn ? 'Konfirmasi Retur' : 'Catat Gagal Kirim'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCodSettlementSheet(
    BuildContext context,
    StoreProvider store,
  ) async {
    final depositedCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    CourierSettlementRecord? result;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            14,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Setoran COD Kurir (Terpisah dari Laci Kasir)',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  result == null
                      ? 'Masukkan total uang COD tunai yang Anda setor ke Kas Pusat. Rekap ini dipisahkan dari laci Kasir agar selisih tidak saling menutupi.'
                      : 'Setoran ${result!.settlementNo} tercatat ke Jurnal COD.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 14),
                if (result == null) ...[
                  Text(
                    'Paket COD siap setor: ${store.unsettledCodOrders.length} paket',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('cod_deposited_field'),
                    controller: depositedCtrl,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Jumlah Uang COD Tunai Disetor (Rp)',
                      prefixText: 'Rp ',
                      prefixIcon: Icon(Icons.payments_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Catatan Setoran (Opsional)',
                      prefixIcon: Icon(Icons.notes_rounded),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    key: const Key('cod_settle_submit_button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.check_circle_rounded),
                    label: const Text('Konfirmasi Setoran COD'),
                    onPressed: () async {
                      final amount = double.tryParse(depositedCtrl.text.trim());
                      if (amount == null || amount < 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Masukkan nominal uang COD yang valid.'),
                          ),
                        );
                        return;
                      }
                      final res = await store.settleCourierCod(
                        depositedCod: amount,
                        note: noteCtrl.text,
                      );
                      if (!ctx.mounted) return;
                      if (res.ok && res.record != null) {
                        setSheetState(() => result = res.record);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(res.message)),
                        );
                      }
                    },
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: result!.variance == 0
                          ? const Color(0xFFECFDF5)
                          : const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: result!.variance == 0
                            ? const Color(0xFF10B981)
                            : const Color(0xFFF59E0B),
                      ),
                    ),
                    child: Text(
                      'No. Setoran : ${result!.settlementNo}\n'
                      'Jumlah Paket: ${result!.orderNos.length} paket\n'
                      'Target COD  : ${AppFormatters.rupiah(result!.expectedCod)}\n'
                      'Disetor     : ${AppFormatters.rupiah(result!.depositedCod)}\n'
                      'Selisih     : ${result!.variance == 0 ? "KLOP (Rp 0)" : AppFormatters.rupiah(result!.variance)}',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12.5,
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Selesai'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final isDark = store.isDarkMode;
    final activeTasks = store.orders
        .where(
          (o) =>
              !o.isCancelled &&
              !o.isFieldReturned &&
              o.normalizedStatus != 'SELESAI',
        )
        .toList();
    final unsettledCod = store.unsettledCodOrders;
    final unsettledTotal =
        unsettledCod.fold<double>(0, (s, o) => s + o.codAmount);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient:
                isDark ? AppTheme.darkRedHeroGradient : AppTheme.redHeroGradient,
          ),
        ),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white30, width: 1.2),
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/logo_gsi.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'GSI • Kurir & COD',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                  Text(
                    '${store.currentUser?.fullName ?? store.operatorName} • POD & Setoran Terpisah',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              store.toggleDarkMode();
            },
          ),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => _confirmLogout(context, store),
          ),
        ],
      ),
      body: ResponsiveContainer(
        maxWidth: 880,
        child: _tabIndex == 0
            ? _buildDeliveryTasksTab(context, store, activeTasks)
            : _buildCodTab(context, store, unsettledCod, unsettledTotal),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: activeTasks.isNotEmpty,
              label: Text('${activeTasks.length}'),
              child: const Icon(Icons.local_shipping_outlined),
            ),
            selectedIcon: const Icon(Icons.local_shipping_rounded),
            label: 'Tugas Kirim',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: unsettledCod.isNotEmpty,
              label: Text('${unsettledCod.length}'),
              child: const Icon(Icons.payments_outlined),
            ),
            selectedIcon: const Icon(Icons.payments_rounded),
            label: 'Setoran COD',
          ),
        ],
      ),
    );
  }

  Widget _buildDeliveryTasksTab(
    BuildContext context,
    StoreProvider store,
    List<CustomerOrder> tasks,
  ) {
    if (tasks.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Tidak ada paket aktif yang perlu dikirim saat ini.\nSemua pengiriman sudah selesai atau belum ada pesanan masuk.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: tasks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final ord = tasks[idx];
        final stColor = orderStatusColor(ord.normalizedStatus);
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${ord.orderNo} • ${ord.customerName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: stColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        ord.statusLabel,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          color: stColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Alamat: ${ord.deliveryAddress}\n'
                  'HP: ${ord.recipientPhone} • Resi: ${ord.trackingNumber.isEmpty ? "-" : ord.trackingNumber}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '${ord.items.length} item • ${AppFormatters.rupiah(ord.total)}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (ord.isCod)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: Colors.amber.shade100,
                        label: Text(
                          ord.codCollected
                              ? 'COD TERIMA ${AppFormatters.rupiah(ord.codAmount)}'
                              : 'TAGIH COD ${AppFormatters.rupiah(ord.codAmount)}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: Colors.amber.shade900,
                          ),
                        ),
                      )
                    else
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          'Bayar: ${ord.paymentMethod}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (ord.normalizedStatus == 'PENDING' ||
                        ord.normalizedStatus == 'DIKEMAS' ||
                        ord.normalizedStatus == 'GAGAL_KIRIM')
                      ElevatedButton.icon(
                        icon: const Icon(Icons.local_shipping_rounded, size: 16),
                        label: const Text('Mulai Kirim'),
                        onPressed: () async {
                          final res = await store.updateOrderTracking(
                            orderId: ord.id,
                            status: 'DIKIRIM',
                            note: 'Kurir membawa paket menuju alamat penerima.',
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(res.message)),
                            );
                          }
                        },
                      ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                      ),
                      icon: const Icon(Icons.verified_rounded, size: 16),
                      label: const Text('Serah Terima (POD)'),
                      onPressed: () => _openPodDialog(context, store, ord),
                    ),
                    OutlinedButton.icon(
                      icon: Icon(
                        Icons.warning_amber_rounded,
                        size: 16,
                        color: Colors.orange.shade800,
                      ),
                      label: Text(
                        'Gagal Kirim',
                        style: TextStyle(color: Colors.orange.shade900),
                      ),
                      onPressed: () => _openIssueDialog(
                        context,
                        store,
                        ord,
                        isFieldReturn: false,
                      ),
                    ),
                    OutlinedButton.icon(
                      icon: Icon(
                        Icons.assignment_return_rounded,
                        size: 16,
                        color: Colors.red.shade700,
                      ),
                      label: Text(
                        'Retur ke Toko',
                        style: TextStyle(color: Colors.red.shade700),
                      ),
                      onPressed: () => _openIssueDialog(
                        context,
                        store,
                        ord,
                        isFieldReturn: true,
                      ),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.timeline_rounded, size: 16),
                      label: const Text('Timeline'),
                      onPressed: () => showOrderTrackingSheet(
                        context,
                        orderId: ord.id,
                        isStaff: true,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCodTab(
    BuildContext context,
    StoreProvider store,
    List<CustomerOrder> unsettled,
    double unsettledTotal,
  ) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: AppTheme.redHeroGradient,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kas COD Kurir Belum Disetor (Terpisah dari Kasir)',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                AppFormatters.rupiah(unsettledTotal),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${unsettled.length} paket COD sudah diserahkan ke pembeli & menunggu setoran',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.primaryRed,
                ),
                icon: const Icon(Icons.account_balance_wallet_rounded),
                label: const Text('Setor Uang COD Sekarang'),
                onPressed: unsettled.isEmpty
                    ? null
                    : () => _openCodSettlementSheet(context, store),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (unsettled.isNotEmpty) ...[
          const Text(
            'Daftar Paket COD Belum Disetor',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
          ),
          const SizedBox(height: 6),
          ...unsettled.map(
            (o) => Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.payments_rounded, color: Colors.amber),
                title: Text(
                  '${o.orderNo} • ${o.customerName}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'Penerima POD: ${o.proofRecipientName} • Foto: ${o.proofPhotoNote}',
                ),
                trailing: Text(
                  AppFormatters.rupiah(o.codAmount),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppTheme.primaryRed,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        const Text(
          'Riwayat Setoran COD Kurir',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
        ),
        const SizedBox(height: 6),
        if (store.courierSettlements.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Belum ada riwayat setoran COD.',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          )
        else
          ...store.courierSettlements.map((s) {
            final klop = s.variance == 0;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  '${s.settlementNo} • ${s.courierName}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                subtitle: Text(
                  '${AppFormatters.dateTimeShort(s.settledAt)} • ${s.orderNos.length} paket\n'
                  'Target: ${AppFormatters.rupiah(s.expectedCod)} • Disetor: ${AppFormatters.rupiah(s.depositedCod)}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    klop
                        ? 'KLOP'
                        : (s.variance > 0
                            ? '+${AppFormatters.rupiah(s.variance)}'
                            : '-${AppFormatters.rupiah(s.variance.abs())}'),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      color: klop
                          ? const Color(0xFF047857)
                          : Colors.orange.shade900,
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
