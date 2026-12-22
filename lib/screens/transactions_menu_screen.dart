import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/partner.dart';
import '../models/product.dart';
import '../models/transaction.dart';
import '../providers/store_provider.dart';
import '../services/export_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/responsive.dart';
import '../widgets/admin_user_manager_sheet.dart';
import '../widgets/order_tracking_sheet.dart';

class TransactionsMenuScreen extends StatelessWidget {
  final VoidCallback onGoToPos;

  const TransactionsMenuScreen({super.key, required this.onGoToPos});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();

    final isAdmin = store.isAdmin;
    final hasManager = store.hasBranchManagerAccess;
    final pendingApprovals = store.pendingMemberApplications.length +
        (isAdmin ? store.pendingResellerApplications.length : 0);
    final items = [
      _MenuAction(
        title: 'Tutup Kasir (Blind Count)',
        subtitle:
            'Rekonsiliasi fisik uang laci per shift (${store.shiftClosings.length} rekap)',
        icon: Icons.point_of_sale_rounded,
        color: const Color(0xFF059669),
        onTap: () => _openBlindCountShiftSheet(context, store),
      ),
      _MenuAction(
        title: 'Ekspor Laporan CSV / Excel',
        subtitle: hasManager
            ? 'Ekspor Penjualan, Jurnal Audit, Tutup Shift, & Stok (.csv)'
            : 'Ekspor Penjualan & Rekap Shift (.csv)',
        icon: Icons.table_view_rounded,
        color: const Color(0xFF0F766E),
        onTap: () => _openCsvExportSheet(context, store),
      ),
      _MenuAction(
        title: 'Pesanan & Lacak Pengiriman',
        subtitle:
            '${store.orders.where((o) => o.normalizedStatus != 'SELESAI' && !o.isCancelled).length} pesanan aktif • Update status & resi',
        icon: Icons.local_shipping_rounded,
        color: Colors.indigo,
        onTap: () => _openOrderManagerSheet(context, store),
      ),
      if (hasManager)
        _MenuAction(
          title: 'Transfer Stok Antar Cabang',
          subtitle: store.pendingStockTransfersCount > 0
              ? '${store.pendingStockTransfersCount} transfer aktif • DRAFT → IN_TRANSIT → RECEIVED'
              : 'Kirim & terima stok antar cabang (${store.branches.length} toko)',
          icon: Icons.swap_horiz_rounded,
          color: const Color(0xFF0284C7),
          onTap: () => _openStockTransferSheet(context, store),
        ),
      if (hasManager)
        _MenuAction(
          title: isAdmin ? 'Kelola Akun & Verifikasi' : 'Kelola Akun Cabang',
          subtitle: pendingApprovals > 0
              ? '${store.users.length} akun • $pendingApprovals verifikasi menunggu'
              : (isAdmin
                  ? '${store.users.length} akun • Edit level, SoD, & verifikasi'
                  : 'Kelola kasir/kurir cabang ${store.selectedBranchCode}'),
          icon: Icons.manage_accounts_rounded,
          color: AppTheme.primaryRed,
          onTap: () => _openAccountHubSheet(context, store),
        )
      else
        _MenuAction(
          title: 'Verifikasi Member Toko',
          subtitle:
              '${store.pendingMemberApplications.length} pengajuan menunggu persetujuan',
          icon: Icons.card_membership_rounded,
          color: const Color(0xFF2563EB),
          onTap: () => _openMemberReviewSheet(context, store),
        ),
      if (hasManager)
        _MenuAction(
          title: 'Persetujuan Void & Diskon',
          subtitle: store.pendingApprovalRequests.isEmpty
              ? 'Tidak ada permintaan approval Kasir menunggu'
              : '${store.pendingApprovalRequests.length} permintaan Void/Diskon menunggu persetujuan',
          icon: Icons.approval_rounded,
          color: Colors.deepOrange.shade700,
          onTap: () => _openApprovalInboxSheet(context, store),
        ),
      if (hasManager)
        _MenuAction(
          title: 'Rekonsiliasi Setoran COD Kurir',
          subtitle: store.unsettledCodOrders.isEmpty
              ? 'Kas COD terpisah dari laci Kasir (${store.scopedCourierSettlements.length} riwayat)'
              : '${store.unsettledCodOrders.length} paket COD belum disetor kurir',
          icon: Icons.delivery_dining_rounded,
          color: const Color(0xFF7C3AED),
          onTap: () => _openAdminCodReconciliationSheet(context, store),
        ),
      if (store.canReceivingRestock)
        _MenuAction(
          title: 'Restok Barang (Pembelian)',
          subtitle: hasManager
              ? 'Tambah stok barang masuk di ${store.selectedBranchCode}'
              : 'Izin Shift Kasir (Receiving / PO Aktif)',
          icon: Icons.add_business_rounded,
          color: const Color(0xFF059669),
          onTap: () => _openPurchaseSheet(context, store),
        ),
      _MenuAction(
        title: 'Barang Kembali (Retur)',
        subtitle: 'Catat barang yang dikembalikan pembeli',
        icon: Icons.assignment_return_rounded,
        color: Colors.orange.shade700,
        onTap: () => _openReturnSheet(context, store, 'PENJUALAN'),
      ),
      if (hasManager)
        _MenuAction(
          title: 'Retur ke Supplier',
          subtitle: 'Kembalikan barang rusak ke pemasok',
          icon: Icons.keyboard_return_rounded,
          color: Colors.deepOrange.shade700,
          onTap: () => _openReturnSheet(context, store, 'PEMBELIAN'),
        ),
      if (store.canStockOpname)
        _MenuAction(
          title: 'Cek Stok Fisik (Opname)',
          subtitle: hasManager
              ? 'Sesuaikan jumlah barang rak di ${store.selectedBranchCode}'
              : 'Izin Shift Kasir (Stok Opname Aktif)',
          icon: Icons.fact_check_rounded,
          color: AppTheme.primaryRed,
          onTap: () => _openStockOpnameSheet(context, store),
        ),
      if (hasManager)
        _MenuAction(
          title: 'Kasbon / Piutang Pembeli',
          subtitle: 'Total kasbon: ${AppFormatters.rupiah(store.totalReceivables)}',
          icon: Icons.account_balance_wallet_rounded,
          color: Colors.amber.shade800,
          onTap: () => _openReceivablesSheet(context, store),
        ),
      if (hasManager)
        _MenuAction(
          title: 'Tagihan / Hutang Supplier',
          subtitle: 'Total tagihan: ${AppFormatters.rupiah(store.totalPayables)}',
          icon: Icons.payments_rounded,
          color: Colors.red.shade700,
          onTap: () => _openPayablesSheet(context, store),
        ),
      _MenuAction(
        title: 'Label Harga & Barcode',
        subtitle: 'Lihat stiker harga untuk dipasang di rak toko',
        icon: Icons.qr_code_2_rounded,
        color: Colors.teal.shade700,
        onTap: () => _openPriceTagPreview(context, store),
      ),
      _MenuAction(
        title: 'Absen Masuk / Pulang',
        subtitle: 'Catat jam kerja shift (${store.attendance.length} catatan)',
        icon: Icons.fingerprint_rounded,
        color: const Color(0xFF7C3AED),
        onTap: () => _openAttendanceSheet(context, store),
      ),
    ];

    return ResponsiveContainer(
      maxWidth: 1120,
      child: LayoutBuilder(
        builder: (_, constraints) {
          final cols = Responsive.menuColumns(constraints.maxWidth);
          if (cols > 1) {
            return GridView.builder(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
              itemCount: items.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 88,
              ),
              itemBuilder: (_, idx) => _buildMenuCard(items[idx]),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, idx) => _buildMenuCard(items[idx]),
          );
        },
      ),
    );
  }

  Widget _buildMenuCard(_MenuAction item) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Center(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 6,
          ),
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: item.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(item.icon, color: item.color, size: 24),
          ),
          title: Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
          ),
          subtitle: Text(
            item.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: Colors.grey.shade400,
          ),
          onTap: item.onTap,
        ),
      ),
    );
  }

  Future<void> _openAccountHubSheet(
    BuildContext context,
    StoreProvider store,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Kelola Akun & Verifikasi',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            ListTile(
              leading: const Icon(Icons.manage_accounts_rounded, color: AppTheme.primaryRed),
              title: const Text('Kelola Semua Akun (Admin)', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${store.users.length} akun terdaftar • Edit level, password, & hapus'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(ctx);
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  builder: (_) => const AdminUserManagerSheet(),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.card_membership_rounded, color: Color(0xFF2563EB)),
              title: const Text('Verifikasi Member', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${store.pendingMemberApplications.length} pengajuan menunggu'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(ctx);
                _openMemberReviewSheet(context, store);
              },
            ),
            ListTile(
              leading: Icon(Icons.storefront_rounded, color: Colors.amber.shade800),
              title: const Text('Verifikasi Reseller B2B (Plafon & Kontrak)', style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${store.pendingResellerApplications.length} pengajuan menunggu'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(ctx);
                _openResellerReviewSheet(context, store);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openApprovalInboxSheet(
    BuildContext context,
    StoreProvider store,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Consumer<StoreProvider>(
        builder: (_, st, _) {
          final list = st.scopedApprovalRequests;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.78,
            maxChildSize: 0.94,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: Column(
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
                    'Persetujuan Void & Diskon Berjenjang',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Menyetujui VOID_SALE otomatis membatalkan nota, mengembalikan stok, & mencatat Jurnal Reversal.',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: list.isEmpty
                        ? const Center(
                            child: Text(
                              'Belum ada permintaan approval dari Kasir.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: list.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final r = list[idx];
                              final isPending = r.status == 'PENDING';
                              final isApproved = r.status == 'APPROVED';
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${r.type == "VOID_SALE" ? "VOID NOTA" : "DISKON KHUSUS"} • ${r.targetRefNo}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 13.5,
                                              ),
                                            ),
                                          ),
                                          Chip(
                                            visualDensity:
                                                VisualDensity.compact,
                                            label: Text(
                                              r.status,
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w900,
                                                color: isPending
                                                    ? Colors.orange.shade900
                                                    : isApproved
                                                        ? const Color(0xFF047857)
                                                        : Colors.red.shade800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        'Diajukan: ${r.requestedBy} • ${AppFormatters.dateTimeShort(r.requestedAt)}\n'
                                        'Nilai: ${r.type == "VOID_SALE" ? AppFormatters.rupiah(r.requestedValue) : "${r.requestedValue.toStringAsFixed(0)}%"}\n'
                                        'Alasan: ${r.reason}',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      if (r.reviewedBy.isNotEmpty)
                                        Text(
                                          'Keputusan oleh: ${r.reviewedBy}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                      if (isPending) ...[
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: OutlinedButton(
                                                onPressed: () async {
                                                  final res = await st
                                                      .reviewApprovalRequest(
                                                    requestId: r.id,
                                                    approve: false,
                                                  );
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(context)
                                                        .showSnackBar(
                                                      SnackBar(
                                                        content:
                                                            Text(res.message),
                                                      ),
                                                    );
                                                  }
                                                },
                                                child: const Text('Tolak'),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: ElevatedButton(
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      const Color(0xFF059669),
                                                ),
                                                onPressed: () async {
                                                  final res = await st
                                                      .reviewApprovalRequest(
                                                    requestId: r.id,
                                                    approve: true,
                                                  );
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(context)
                                                        .showSnackBar(
                                                      SnackBar(
                                                        content:
                                                            Text(res.message),
                                                      ),
                                                    );
                                                  }
                                                },
                                                child: const Text('Setujui'),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openAdminCodReconciliationSheet(
    BuildContext context,
    StoreProvider store,
  ) async {
    final depositedCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Consumer<StoreProvider>(
        builder: (_, st, _) {
          final unsettled = st.unsettledCodOrders;
          final expected =
              unsettled.fold<double>(0, (s, o) => s + o.codAmount);
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.82,
            maxChildSize: 0.94,
            builder: (_, scrollCtrl) => Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 18,
              ),
              child: ListView(
                controller: scrollCtrl,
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
                    'Rekonsiliasi Setoran COD Kurir',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Alur kas COD Kurir dipisahkan dari laci Kasir agar selisih tunai tidak saling menutupi.',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'Paket COD belum disetor: ${unsettled.length} paket\n'
                      'Total Target COD Kurir : ${AppFormatters.rupiah(expected)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  if (unsettled.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...unsettled.map(
                      (o) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${o.orderNo} • ${o.customerName}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          'POD: ${o.proofRecipientName} (${o.proofPhotoNote})',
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
                    const SizedBox(height: 10),
                    TextField(
                      controller: depositedCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Uang Tunai COD Diterima dari Kurir (Rp)',
                        prefixText: 'Rp ',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Catatan Rekonsiliasi (Opsional)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                      ),
                      icon: const Icon(Icons.check_circle_rounded),
                      label: const Text('Terima & Tutup Setoran COD'),
                      onPressed: () async {
                        final val = double.tryParse(depositedCtrl.text.trim());
                        if (val == null || val < 0) return;
                        final res = await st.settleCourierCod(
                          depositedCod: val,
                          note: noteCtrl.text,
                        );
                        depositedCtrl.clear();
                        noteCtrl.clear();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(res.message)),
                          );
                        }
                      },
                    ),
                  ],
                  const Divider(height: 24),
                  const Text(
                    'Riwayat Setoran COD',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  if (st.scopedCourierSettlements.isEmpty)
                    const Text(
                      'Belum ada riwayat setoran COD.',
                      style: TextStyle(color: Colors.grey),
                    )
                  else
                    ...st.scopedCourierSettlements.map(
                      (c) => Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: ListTile(
                          dense: true,
                          title: Text(
                            '${c.settlementNo} • ${c.courierName}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            '${AppFormatters.dateTimeShort(c.settledAt)} • ${c.orderNos.length} paket\n'
                            'Target: ${AppFormatters.rupiah(c.expectedCod)} • Disetor: ${AppFormatters.rupiah(c.depositedCod)}',
                          ),
                          trailing: Text(
                            c.variance == 0
                                ? 'KLOP'
                                : AppFormatters.rupiah(c.variance),
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: c.variance == 0
                                  ? const Color(0xFF047857)
                                  : Colors.orange.shade900,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openStockTransferSheet(
    BuildContext context,
    StoreProvider store,
  ) async {
    Future<void> showCreateTransferDialog() async {
      if (store.products.isEmpty || store.branches.length < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Minimal 1 barang dan 2 cabang dibutuhkan untuk membuat Transfer Stok.',
            ),
          ),
        );
        return;
      }
      String fromBranch = store.selectedBranchCode;
      String toBranch = store.branches
          .firstWhere(
            (b) => b.code != fromBranch,
            orElse: () => store.branches.last,
          )
          .code;
      Product selectedProduct = store.products.first;
      ProductUnit selectedUnit = selectedProduct.defaultUnit;
      final qtyCtrl = TextEditingController(text: '5');
      final noteCtrl = TextEditingController();
      String? err;

      await showDialog<void>(
        context: context,
        builder: (dCtx) => StatefulBuilder(
          builder: (dCtx, setDialogState) => AlertDialog(
            title: const Text('Buat Draft Transfer Stok'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: fromBranch,
                    decoration: const InputDecoration(labelText: 'Cabang Asal'),
                    items: store.branches
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.code,
                            child: Text('${b.code} (${b.name})'),
                          ),
                        )
                        .toList(),
                    onChanged: store.isAdmin
                        ? (v) {
                            if (v != null) setDialogState(() => fromBranch = v);
                          }
                        : null,
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: toBranch,
                    decoration: const InputDecoration(labelText: 'Cabang Tujuan'),
                    items: store.branches
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.code,
                            child: Text('${b.code} (${b.name})'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => toBranch = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<Product>(
                    initialValue: selectedProduct,
                    decoration: const InputDecoration(labelText: 'Produk'),
                    items: store.products
                        .map(
                          (p) => DropdownMenuItem(
                            value: p,
                            child: Text(
                              '${p.namaProduk} (Sedia $fromBranch: ${p.availableAt(fromBranch)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setDialogState(() {
                          selectedProduct = v;
                          selectedUnit = v.defaultUnit;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Jumlah Kirim (${selectedUnit.satuan})',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (Opsional)',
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
                onPressed: () => Navigator.pop(dCtx),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final res = await store.createStockTransfer(
                    fromBranch: fromBranch,
                    toBranch: toBranch,
                    product: selectedProduct,
                    unit: selectedUnit,
                    qty: int.tryParse(qtyCtrl.text) ?? 0,
                    note: noteCtrl.text,
                  );
                  if (!dCtx.mounted) return;
                  if (res.ok) {
                    Navigator.pop(dCtx);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(res.message)),
                      );
                    }
                  } else {
                    setDialogState(() => err = res.message);
                  }
                },
                child: const Text('Simpan Draft'),
              ),
            ],
          ),
        ),
      );
    }

    Future<void> showReceiveDialog(StockTransfer t) async {
      final recCtrl = TextEditingController(text: '${t.qtySent}');
      final dmgCtrl = TextEditingController(text: '0');
      final noteCtrl = TextEditingController();
      String? err;
      await showDialog<void>(
        context: context,
        builder: (dCtx) => StatefulBuilder(
          builder: (dCtx, setDialogState) => AlertDialog(
            title: Text('Terima Transfer ${t.transferNo}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${t.productName} • Dikirim: ${t.qtySent} ${t.satuan} (${t.fromBranch} → ${t.toBranch})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: recCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Jumlah Diterima Baik (qty_received)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: dmgCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Jumlah Rusak/Pecah (qty_damaged)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Catatan Penerimaan',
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
                onPressed: () => Navigator.pop(dCtx),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                ),
                onPressed: () async {
                  final res = await store.receiveStockTransfer(
                    transferId: t.id,
                    qtyReceived: int.tryParse(recCtrl.text) ?? 0,
                    qtyDamaged: int.tryParse(dmgCtrl.text) ?? 0,
                    note: noteCtrl.text,
                  );
                  if (!dCtx.mounted) return;
                  if (res.ok) {
                    Navigator.pop(dCtx);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(res.message)),
                      );
                    }
                  } else {
                    setDialogState(() => err = res.message);
                  }
                },
                child: const Text('Konfirmasi Terima'),
              ),
            ],
          ),
        ),
      );
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Consumer<StoreProvider>(
        builder: (_, st, _) {
          final transfers = st.scopedStockTransfers;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.84,
            maxChildSize: 0.95,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: Column(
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
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Transfer Stok Antar Cabang',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('Buat'),
                        onPressed: showCreateTransferDialog,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Alur: DRAFT → APPROVED → IN_TRANSIT → RECEIVED_FULL / RECEIVED_PARTIAL (catat rusak & selisih).',
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: transfers.isEmpty
                        ? const Center(
                            child: Text(
                              'Belum ada transaksi transfer stok antar cabang.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: transfers.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final t = transfers[idx];
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${t.transferNo} • ${t.fromBranch} → ${t.toBranch}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                          Chip(
                                            visualDensity:
                                                VisualDensity.compact,
                                            label: Text(
                                              t.status,
                                              style: const TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        '${t.productName} • Minta: ${t.qtyRequested} ${t.satuan}'
                                        '${t.qtySent > 0 ? " • Kirim: ${t.qtySent}" : ""}'
                                        '${t.isFinalized && t.status != "CANCELLED" ? " • Baik: ${t.qtyReceived}, Rusak: ${t.qtyDamaged}" : ""}',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [
                                          if (t.status == 'DRAFT' &&
                                              st.canManageBranch(t.fromBranch))
                                            ElevatedButton(
                                              onPressed: () async {
                                                final r = await st
                                                    .approveStockTransfer(t.id);
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content: Text(r.message),
                                                    ),
                                                  );
                                                }
                                              },
                                              child: const Text('Setujui'),
                                            ),
                                          if (t.status == 'APPROVED' &&
                                              st.canManageBranch(t.fromBranch))
                                            ElevatedButton(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    const Color(0xFF0284C7),
                                              ),
                                              onPressed: () async {
                                                final r = await st
                                                    .dispatchStockTransfer(t.id);
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content: Text(r.message),
                                                    ),
                                                  );
                                                }
                                              },
                                              child: const Text('Kirim (IN_TRANSIT)'),
                                            ),
                                          if (t.status == 'IN_TRANSIT' &&
                                              st.canManageBranch(t.toBranch))
                                            ElevatedButton(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    const Color(0xFF059669),
                                              ),
                                              onPressed: () =>
                                                  showReceiveDialog(t),
                                              child: const Text('Terima Barang'),
                                            ),
                                          if (t.status == 'DRAFT' ||
                                              t.status == 'APPROVED')
                                            OutlinedButton(
                                              onPressed: () async {
                                                final r = await st
                                                    .cancelStockTransfer(t.id);
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content: Text(r.message),
                                                    ),
                                                  );
                                                }
                                              },
                                              child: const Text('Batal'),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openBlindCountShiftSheet(
    BuildContext context,
    StoreProvider store,
  ) async {
    final openingCtrl = TextEditingController(text: '0');
    final countedCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    ShiftClosingRecord? result;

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
                  'Tutup Kasir (Blind Count)',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  result == null
                      ? 'Hitung uang fisik di laci lalu masukkan angkanya. Target kas sistem sengaja disembunyikan hingga Anda menekan tombol tutup shift.'
                      : 'Rekonsiliasi shift ${result!.shiftNo} selesai & dicatat ke Jurnal Audit.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 14),
                if (result == null) ...[
                  TextField(
                    key: const Key('shift_opening_cash_field'),
                    controller: openingCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Modal Awal Uang Laci (Rp)',
                      prefixText: 'Rp ',
                      prefixIcon: Icon(Icons.savings_outlined, color: AppTheme.primaryRed),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('shift_counted_cash_field'),
                    controller: countedCtrl,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Total Uang Tunai Fisik di Laci (Rp)',
                      prefixText: 'Rp ',
                      prefixIcon: Icon(Icons.payments_outlined, color: AppTheme.primaryRed),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Catatan Shift (Opsional)',
                      prefixIcon: Icon(Icons.notes_rounded, color: AppTheme.primaryRed),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    key: const Key('shift_close_submit_button'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.lock_clock_rounded),
                    label: const Text('Hitung Selisih & Tutup Shift'),
                    onPressed: () async {
                      final openVal = double.tryParse(openingCtrl.text.trim()) ?? 0;
                      final countVal = double.tryParse(countedCtrl.text.trim());
                      if (countVal == null || countVal < 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Masukkan jumlah uang tunai fisik yang valid.'),
                          ),
                        );
                        return;
                      }
                      final rec = await store.closeCashierShift(
                        openingCash: openVal,
                        countedCash: countVal,
                        note: noteCtrl.text,
                      );
                      setSheetState(() => result = rec);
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          result!.variance == 0
                              ? 'KLOP (Selisih Rp 0)'
                              : result!.variance > 0
                                  ? 'LEBIH +${AppFormatters.rupiah(result!.variance)}'
                                  : 'KURANG -${AppFormatters.rupiah(result!.variance.abs())}',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: result!.variance == 0
                                ? const Color(0xFF047857)
                                : Colors.orange.shade900,
                          ),
                        ),
                        const Divider(height: 16),
                        Text(
                          'Modal Awal       : ${AppFormatters.rupiah(result!.openingCash)}\n'
                          'Penjualan Tunai  : ${AppFormatters.rupiah(result!.cashSales)}\n'
                          'Transfer         : ${AppFormatters.rupiah(result!.transferSales)}\n'
                          'Piutang / Kasbon : ${AppFormatters.rupiah(result!.receivableSales)}\n'
                          'Target Kas Sistem: ${AppFormatters.rupiah(result!.expectedCash)}\n'
                          'Hitung Fisik     : ${AppFormatters.rupiah(result!.countedCash)}\n'
                          'Jumlah Transaksi : ${result!.transactionCount} nota',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            height: 1.45,
                          ),
                        ),
                      ],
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

  Future<void> _openCsvExportSheet(
    BuildContext context,
    StoreProvider store,
  ) async {
    final stamp =
        '${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, '0')}${DateTime.now().day.toString().padLeft(2, '0')}';

    Future<void> runExport(String filename, String csv) async {
      final res = await ExportService.saveTextFile(
        filename: filename,
        content: csv,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res.message)),
        );
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Ekspor Laporan CSV / Excel',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              store.canViewCostAndMargin
                  ? 'Format UTF-8 BOM siap buka langsung di Microsoft Excel / Google Sheets.'
                  : 'Mode Kasir: kolom HPP/Modal & Profit otomatis disembunyikan (RBAC).',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 10),
            ListTile(
              leading: const Icon(Icons.receipt_long_rounded, color: AppTheme.primaryRed),
              title: const Text('Laporan Penjualan (.csv)', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${store.sales.length} nota (termasuk status VOID)'),
              trailing: const Icon(Icons.download_rounded),
              onTap: () async {
                Navigator.pop(ctx);
                await runExport(
                  'GSI_Penjualan_$stamp.csv',
                  ExportService.buildSalesCsv(
                    store.sales,
                    includeCostAndProfit: store.canViewCostAndMargin,
                  ),
                );
              },
            ),
            if (store.isAdmin)
              ListTile(
                leading: const Icon(Icons.menu_book_rounded, color: Colors.indigo),
                title: const Text('Jurnal Audit Immutable (.csv)', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${store.auditJournal.length} entri jurnal debit/kredit'),
                trailing: const Icon(Icons.download_rounded),
                onTap: () async {
                  Navigator.pop(ctx);
                  await runExport(
                    'GSI_Jurnal_Audit_$stamp.csv',
                    ExportService.buildAuditJournalCsv(store.auditJournal),
                  );
                },
              ),
            ListTile(
              leading: const Icon(Icons.point_of_sale_rounded, color: Color(0xFF059669)),
              title: const Text('Rekap Tutup Kasir / Shift (.csv)', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${store.shiftClosings.length} catatan blind count'),
              trailing: const Icon(Icons.download_rounded),
              onTap: () async {
                Navigator.pop(ctx);
                await runExport(
                  'GSI_Tutup_Shift_$stamp.csv',
                  ExportService.buildShiftClosingCsv(store.shiftClosings),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.inventory_2_rounded, color: Colors.amber.shade800),
              title: const Text('Daftar Stok & Harga Barang (.csv)', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${store.products.length} barang'),
              trailing: const Icon(Icons.download_rounded),
              onTap: () async {
                Navigator.pop(ctx);
                await runExport(
                  'GSI_Stok_Barang_$stamp.csv',
                  ExportService.buildProductsCsv(
                    store.products,
                    includeCost: store.canViewCostAndMargin,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPurchaseSheet(BuildContext context, StoreProvider store) async {
    if (store.products.isEmpty || store.suppliers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tambahkan data Barang (menu Barang) dan Supplier (menu Riwayat -> Master) terlebih dahulu.',
          ),
        ),
      );
      return;
    }
    Supplier selectedSupplier = store.suppliers.first;
    Product selectedProduct = store.products.first;
    ProductUnit selectedUnit = selectedProduct.defaultUnit;
    String method = 'TUNAI';
    final qtyCtrl = TextEditingController(text: '10');
    final costCtrl = TextEditingController(
      text: (selectedUnit.beliBersih > 0
              ? selectedUnit.beliBersih
              : selectedUnit.hargaReseler * 0.85)
          .toStringAsFixed(0),
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final qty = int.tryParse(qtyCtrl.text) ?? 0;
          final cost = double.tryParse(costCtrl.text) ?? 0;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Transaksi Pembelian (Restok)',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<Supplier>(
                    initialValue: selectedSupplier,
                    decoration: const InputDecoration(labelText: 'Supplier'),
                    items: store.suppliers
                        .map((s) => DropdownMenuItem(value: s, child: Text(s.nama)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setSheetState(() => selectedSupplier = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<Product>(
                    initialValue: selectedProduct,
                    decoration: const InputDecoration(labelText: 'Produk'),
                    items: store.products
                        .map((p) => DropdownMenuItem(value: p, child: Text(p.namaProduk)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setSheetState(() {
                          selectedProduct = v;
                          selectedUnit = v.defaultUnit;
                          costCtrl.text = (selectedUnit.beliBersih > 0
                                  ? selectedUnit.beliBersih
                                  : selectedUnit.hargaReseler * 0.85)
                              .toStringAsFixed(0);
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<ProductUnit>(
                          initialValue: selectedUnit,
                          decoration: const InputDecoration(labelText: 'Satuan'),
                          items: selectedProduct.units
                              .map(
                                (u) => DropdownMenuItem(
                                  value: u,
                                  child: Text('${u.satuan} (${u.isiPacking})'),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setSheetState(() {
                                selectedUnit = v;
                                costCtrl.text = (v.beliBersih > 0
                                        ? v.beliBersih
                                        : v.hargaReseler * 0.85)
                                    .toStringAsFixed(0);
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Qty Beli'),
                          onChanged: (_) => setSheetState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: costCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Harga Beli Satuan (Rp)',
                      prefixText: 'Rp ',
                    ),
                    onChanged: (_) => setSheetState(() {}),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: ['TUNAI', 'TRANSFER', 'HUTANG'].map((m) {
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: ChoiceChip(
                            label: Center(child: Text(m)),
                            selected: method == m,
                            onSelected: (_) => setSheetState(() => method = m),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total Pembelian', style: TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        AppFormatters.rupiah(qty * cost),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.kpiPurchaseGreen,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: AppTheme.kpiPurchaseGreen),
                    icon: const Icon(Icons.save),
                    label: const Text('Simpan Pembelian & Tambah Stok'),
                    onPressed: qty <= 0
                        ? null
                        : () async {
                            await store.recordPurchase(
                              supplier: selectedSupplier,
                              product: selectedProduct,
                              unit: selectedUnit,
                              qty: qty,
                              unitCost: cost,
                              paymentMethod: method,
                            );
                            if (ctx.mounted) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Pembelian ${selectedProduct.namaProduk} (+${qty * selectedUnit.isiPacking} base) tersimpan',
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
        },
      ),
    );
  }

  Future<void> _openReturnSheet(
    BuildContext context,
    StoreProvider store,
    String type,
  ) async {
    if (store.products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada data barang. Tambahkan barang terlebih dahulu.')),
      );
      return;
    }
    Product selectedProduct = store.products.first;
    ProductUnit selectedUnit = selectedProduct.defaultUnit;
    final partnerList = type == 'PENJUALAN'
        ? (store.customers.isEmpty
            ? ['PELANGGAN UMUM']
            : store.customers.map((c) => c.nama).toList())
        : (store.suppliers.isEmpty
            ? ['SUPPLIER UMUM']
            : store.suppliers.map((s) => s.nama).toList());
    String partner = partnerList.first;
    final qtyCtrl = TextEditingController(text: '1');
    final reasonCtrl = TextEditingController(text: 'Kemasan rusak / kadaluarsa');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Retur $type',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: partner,
                decoration: InputDecoration(
                  labelText: type == 'PENJUALAN' ? 'Customer' : 'Supplier',
                ),
                items: partnerList
                    .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setSheetState(() => partner = v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<Product>(
                initialValue: selectedProduct,
                decoration: const InputDecoration(labelText: 'Produk'),
                items: store.products
                    .map((p) => DropdownMenuItem(value: p, child: Text(p.namaProduk)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setSheetState(() {
                      selectedProduct = v;
                      selectedUnit = v.defaultUnit;
                    });
                  }
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<ProductUnit>(
                      initialValue: selectedUnit,
                      decoration: const InputDecoration(labelText: 'Satuan'),
                      items: selectedProduct.units
                          .map((u) => DropdownMenuItem(value: u, child: Text(u.satuan)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setSheetState(() => selectedUnit = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Qty Retur'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(labelText: 'Alasan Retur'),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () async {
                  final qty = int.tryParse(qtyCtrl.text) ?? 1;
                  await store.recordReturn(
                    type: type,
                    partnerName: partner,
                    product: selectedProduct,
                    unit: selectedUnit,
                    qty: qty,
                    reason: reasonCtrl.text.trim(),
                  );
                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Retur $type berhasil dicatat')),
                    );
                  }
                },
                child: const Text('Simpan Retur'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openStockOpnameSheet(BuildContext context, StoreProvider store) async {
    if (store.products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada data barang untuk dicek stok fisiknya.')),
      );
      return;
    }
    Product selected = store.products.first;
    final actualCtrl = TextEditingController(text: selected.stockBase.toString());
    final noteCtrl = TextEditingController(text: 'Penyesuaian stok opname berkala');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final actual = int.tryParse(actualCtrl.text) ?? selected.stockBase;
          final diff = actual - selected.stockBase;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Stok Opname',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<Product>(
                  initialValue: selected,
                  decoration: const InputDecoration(labelText: 'Pilih Produk'),
                  items: store.products
                      .map((p) => DropdownMenuItem(value: p, child: Text(p.namaProduk)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setSheetState(() {
                        selected = v;
                        actualCtrl.text = v.stockBase.toString();
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Stok Sistem', style: TextStyle(fontSize: 11)),
                            Text(
                              '${selected.stockBase} base',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: actualCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Stok Fisik'),
                        onChanged: (_) => setSheetState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Selisih: ${diff >= 0 ? '+$diff' : '$diff'} unit dasar',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: diff == 0
                        ? Colors.black54
                        : diff > 0
                            ? AppTheme.posGreen
                            : Colors.red.shade700,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Catatan Opname'),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: () async {
                    await store.recordStockOpname(
                      product: selected,
                      actualStockBase: actual,
                      note: noteCtrl.text.trim(),
                    );
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Stok opname berhasil disimpan')),
                      );
                    }
                  },
                  child: const Text('Simpan Penyesuaian Stok'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openReceivablesSheet(BuildContext context, StoreProvider store) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer<StoreProvider>(
        builder: (_, st, _) {
          final debtors = st.customers.where((c) => c.piutang > 0).toList();
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Piutang Customer',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                if (debtors.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text('Tidak ada piutang beredar.', textAlign: TextAlign.center),
                  )
                else
                  ...debtors.map(
                    (c) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(c.nama, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('Sisa Piutang: ${AppFormatters.rupiah(c.piutang)}'),
                        trailing: ElevatedButton(
                          onPressed: () => _openPayDialog(
                            context,
                            title: 'Bayar Piutang - ${c.nama}',
                            maxAmount: c.piutang,
                            onConfirm: (amt, method) => st.payCustomerReceivable(
                              customer: c,
                              amount: amt,
                              method: method,
                            ),
                          ),
                          child: const Text('Bayar'),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openPayablesSheet(BuildContext context, StoreProvider store) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer<StoreProvider>(
        builder: (_, st, _) {
          final creditors = st.suppliers.where((s) => s.hutang > 0).toList();
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Hutang Supplier',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                if (creditors.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text('Tidak ada hutang supplier.', textAlign: TextAlign.center),
                  )
                else
                  ...creditors.map(
                    (s) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(s.nama, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('Sisa Hutang: ${AppFormatters.rupiah(s.hutang)}'),
                        trailing: ElevatedButton(
                          onPressed: () => _openPayDialog(
                            context,
                            title: 'Bayar Hutang - ${s.nama}',
                            maxAmount: s.hutang,
                            onConfirm: (amt, method) => st.paySupplierPayable(
                              supplier: s,
                              amount: amt,
                              method: method,
                            ),
                          ),
                          child: const Text('Bayar'),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openPayDialog(
    BuildContext context, {
    required String title,
    required double maxAmount,
    required Future<void> Function(double amount, String method) onConfirm,
  }) async {
    final ctrl = TextEditingController(text: maxAmount.toStringAsFixed(0));
    String method = 'TUNAI';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Nominal Bayar', prefixText: 'Rp '),
              ),
              const SizedBox(height: 10),
              Row(
                children: ['TUNAI', 'TRANSFER'].map((m) {
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: ChoiceChip(
                        label: Center(child: Text(m)),
                        selected: method == m,
                        onSelected: (_) => setState(() => method = m),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('BATAL')),
            ElevatedButton(
              onPressed: () async {
                final amt = double.tryParse(ctrl.text) ?? 0;
                if (amt > 0) {
                  await onConfirm(amt, method);
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('SIMPAN'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openOrderManagerSheet(
    BuildContext context,
    StoreProvider store,
  ) async {
    String filter = 'SEMUA';
    const filters = [
      (code: 'SEMUA', label: 'Semua'),
      (code: 'PENDING', label: 'Menunggu'),
      (code: 'DIKEMAS', label: 'Dikemas'),
      (code: 'DIKIRIM', label: 'Dikirim'),
      (code: 'SELESAI', label: 'Selesai'),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Consumer<StoreProvider>(
          builder: (_, st, _) {
            final orders = st.orders.where((o) {
              if (filter == 'SEMUA') return true;
              if (filter == 'DIKIRIM') {
                return o.normalizedStatus == 'DIKIRIM' ||
                    o.normalizedStatus == 'SAMPAI';
              }
              return o.normalizedStatus == filter;
            }).toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.82,
              maxChildSize: 0.94,
              builder: (_, scrollCtrl) => Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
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
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Kelola & Lacak Pesanan',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('Buat Order'),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openCreateOrderSheet(context, st);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: filters.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 6),
                        itemBuilder: (_, idx) {
                          final f = filters[idx];
                          return ChoiceChip(
                            label: Text(
                              f.label,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            selected: filter == f.code,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) =>
                                setSheetState(() => filter = f.code),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: orders.isEmpty
                          ? const Center(
                              child: Text(
                                'Belum ada pesanan pada kategori ini.',
                                style: TextStyle(color: Colors.grey),
                              ),
                            )
                          : ListView.separated(
                              controller: scrollCtrl,
                              itemCount: orders.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, idx) {
                                final ord = orders[idx];
                                final stColor =
                                    orderStatusColor(ord.normalizedStatus);
                                return Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${ord.orderNo} • ${ord.customerName}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: stColor.withValues(
                                                  alpha: 0.12,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(99),
                                              ),
                                              child: Text(
                                                ord.statusLabel,
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w900,
                                                  color: stColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${ord.courierName}'
                                          '${ord.trackingNumber.isNotEmpty ? " • Resi: ${ord.trackingNumber}" : ""}\n'
                                          '${ord.items.length} barang • Total ${AppFormatters.rupiah(ord.total)}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.grey.shade700,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: ElevatedButton.icon(
                                                icon: const Icon(
                                                  Icons.local_shipping_rounded,
                                                  size: 16,
                                                ),
                                                label: const Text(
                                                  'Lacak & Update',
                                                ),
                                                onPressed: () =>
                                                    showOrderTrackingSheet(
                                                  context,
                                                  orderId: ord.id,
                                                  isStaff: true,
                                                ),
                                              ),
                                            ),
                                            if (ord.normalizedStatus ==
                                                    'PENDING' ||
                                                ord.normalizedStatus ==
                                                    'DIKEMAS') ...[
                                              const SizedBox(width: 8),
                                              OutlinedButton.icon(
                                                icon: const Icon(
                                                  Icons.point_of_sale_rounded,
                                                  size: 16,
                                                ),
                                                label: const Text('Kasir'),
                                                onPressed: () {
                                                  st.loadOrderToCart(ord);
                                                  Navigator.pop(ctx);
                                                  onGoToPos();
                                                },
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openCreateOrderSheet(BuildContext context, StoreProvider store) async {
    if (store.customers.isEmpty || store.products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tambahkan data Barang dan Customer terlebih dahulu sebelum membuat pesanan.',
          ),
        ),
      );
      return;
    }
    Customer customer = store.customers.length > 1 ? store.customers[1] : store.customers.first;
    Product product = store.products.first;
    ProductUnit unit = product.defaultUnit;
    final qtyCtrl = TextEditingController(text: '3');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Order Customer / Online Order',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<Customer>(
                initialValue: customer,
                decoration: const InputDecoration(labelText: 'Customer'),
                items: store.customers
                    .map((c) => DropdownMenuItem(value: c, child: Text('${c.nama} (${c.priceTier.label})')))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setSheetState(() => customer = v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<Product>(
                initialValue: product,
                decoration: const InputDecoration(labelText: 'Produk'),
                items: store.products
                    .map((p) => DropdownMenuItem(value: p, child: Text(p.namaProduk)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setSheetState(() {
                      product = v;
                      unit = v.defaultUnit;
                    });
                  }
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<ProductUnit>(
                      initialValue: unit,
                      decoration: const InputDecoration(labelText: 'Satuan'),
                      items: product.units
                          .map((u) => DropdownMenuItem(value: u, child: Text(u.satuan)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setSheetState(() => unit = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Qty'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () async {
                  final qty = int.tryParse(qtyCtrl.text) ?? 1;
                  final price = unit.priceForTier(customer.priceTier);
                  await store.addCustomerOrder(
                    customer: customer,
                    items: [
                      CartItem(
                        productId: product.id,
                        cabang: store.selectedBranchCode,
                        barcode: unit.barcode,
                        namaProduk: product.namaProduk,
                        satuan: unit.satuan,
                        isiPacking: unit.isiPacking,
                        qty: qty,
                        hargaSatuan: price,
                        hargaPokok: unit.beliBersih,
                      ),
                    ],
                  );
                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Order customer dibuat (bisa dimuat di layar Kasir)'),
                      ),
                    );
                  }
                },
                child: const Text('Buat Order Customer'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openPriceTagPreview(BuildContext context, StoreProvider store) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        builder: (_, ctrl) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Cetak Barcode & Price Tag',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: GridView.builder(
                  controller: ctrl,
                  itemCount: store.products.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 1.35,
                  ),
                  itemBuilder: (_, idx) {
                    final p = store.products[idx];
                    final u = p.defaultUnit;
                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: Colors.black87, width: 1.4),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            p.namaProduk,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
                          ),
                          Text(
                            AppFormatters.rupiah(u.hargaUmum),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 17,
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  u.barcode,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 9.5, fontFamily: 'monospace'),
                                ),
                              ),
                              Text(
                                '/${u.satuan}',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  Future<void> _openAttendanceSheet(
    BuildContext context,
    StoreProvider store,
  ) async {
    final noteCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer<StoreProvider>(
        builder: (_, st, _) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Absensi Shift Operator',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                '${st.currentUser?.fullName ?? st.operatorName} • ${st.activeBranch.name}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Catatan Shift (opsional)',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.posGreen,
                      ),
                      icon: const Icon(Icons.login),
                      label: const Text('Absen Masuk'),
                      onPressed: () async {
                        await st.recordAttendance(
                          action: 'MASUK',
                          note: noteCtrl.text.trim(),
                        );
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Absen MASUK tercatat')),
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange.shade800,
                      ),
                      icon: const Icon(Icons.logout),
                      label: const Text('Absen Pulang'),
                      onPressed: () async {
                        await st.recordAttendance(
                          action: 'PULANG',
                          note: noteCtrl.text.trim(),
                        );
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Absen PULANG tercatat')),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
              if (st.attendance.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Log Absensi Terbaru',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                const SizedBox(height: 6),
                ...st.attendance.take(4).map(
                      (a) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          a.action == 'MASUK' ? Icons.login : Icons.logout,
                          color: a.action == 'MASUK'
                              ? AppTheme.posGreen
                              : Colors.orange.shade800,
                          size: 18,
                        ),
                        title: Text(
                          '${a.username.toUpperCase()} (${a.role}) • ${a.action}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${AppFormatters.dateTimeShort(a.timestamp)} • ${a.cabang} • ${a.note}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
              ],
            ],
          ),
        ),
      ),
    );
  }
  Future<void> _openMemberReviewSheet(
    BuildContext context,
    StoreProvider store,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Consumer<StoreProvider>(
        builder: (_, st, _) {
          final apps = st.allMemberApplications;
          final approverInfo = st.currentUser != null
              ? '${st.currentUser!.fullName} (@${st.currentUser!.username})'
                  '${st.currentUser!.storeName.isNotEmpty ? " • ${st.currentUser!.storeName}" : ""}'
              : 'ADMIN';
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            maxChildSize: 0.92,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: Column(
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
                    'Persetujuan Pengajuan Member',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Persetujuan akan dicatat atas nama: $approverInfo',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: apps.isEmpty
                        ? const Center(
                            child: Text(
                              'Belum ada pengajuan Member.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: apps.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, idx) {
                              final u = apps[idx];
                              final isPending =
                                  u.memberStatus == MemberStatus.pending;
                              final isApproved =
                                  u.memberStatus == MemberStatus.approved;
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${u.fullName} (@${u.username})',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                          Chip(
                                            visualDensity:
                                                VisualDensity.compact,
                                            label: Text(
                                              u.memberStatus.label,
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: isApproved
                                                    ? const Color(0xFF047857)
                                                    : (isPending
                                                        ? Colors.amber.shade900
                                                        : AppTheme.primaryRed),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${u.memberNo != null ? "No. Member: ${u.memberNo}\n" : ""}'
                                        '${u.email.isNotEmpty ? "Email: ${u.email}\n" : ""}'
                                        'Alamat: ${u.address.isEmpty ? "-" : u.address}\n'
                                        'No. HP: ${u.phone.isEmpty ? "-" : u.phone}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                      if (u.memberApprovedBy.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF2563EB)
                                                .withValues(alpha: 0.08),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            '${isApproved ? "Disetujui" : "Diproses"} oleh: ${u.memberApprovedBy}'
                                            '${u.memberApprovedByStore.isNotEmpty ? " • Toko: ${u.memberApprovedByStore}" : ""}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF1D4ED8),
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (isPending) ...[
                                        const SizedBox(height: 10),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: OutlinedButton(
                                                onPressed: () async {
                                                  await st
                                                      .reviewMemberApplication(
                                                    userId: u.id,
                                                    approve: false,
                                                  );
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          'Pengajuan Member ${u.fullName} ditolak.',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                },
                                                child: const Text('Tolak'),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: ElevatedButton.icon(
                                                icon: const Icon(
                                                  Icons.check_rounded,
                                                  size: 18,
                                                ),
                                                label: const Text('Setujui'),
                                                onPressed: () async {
                                                  await st
                                                      .reviewMemberApplication(
                                                    userId: u.id,
                                                    approve: true,
                                                  );
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          'Member ${u.fullName} disetujui ($approverInfo)!',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                },
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                      if (st.isAdmin && !isPending) ...[
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          children: [
                                            OutlinedButton.icon(
                                              icon: const Icon(Icons.edit_outlined, size: 15),
                                              label: const Text('Edit'),
                                              onPressed: () => showAdminEditUserDialog(
                                                context,
                                                st,
                                                u,
                                              ),
                                            ),
                                            if (isApproved)
                                              OutlinedButton.icon(
                                                icon: const Icon(Icons.undo_rounded, size: 15),
                                                label: const Text('Turunkan ke Pembeli'),
                                                onPressed: () async {
                                                  await st.adminCancelMemberStatus(u.id);
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          'Member @${u.username} diturunkan ke Pembeli Biasa.',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                },
                                              ),
                                            TextButton.icon(
                                              style: TextButton.styleFrom(
                                                foregroundColor: Colors.red.shade700,
                                              ),
                                              icon: const Icon(Icons.delete_outline, size: 16),
                                              label: const Text('Hapus'),
                                              onPressed: () => confirmAdminDeleteUser(
                                                context,
                                                st,
                                                u,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openResellerReviewSheet(
    BuildContext context,
    StoreProvider store,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Consumer<StoreProvider>(
        builder: (_, st, _) {
          final apps = st.allResellerApplications;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            maxChildSize: 0.92,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: Column(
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
                    'Pengajuan Reseller Member',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Persetujuan Admin otomatis mengubah akun Member menjadi Akun Kasir (Reseller) bertuliskan nama toko dengan harga barang termurah.',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: apps.isEmpty
                        ? const Center(
                            child: Text(
                              'Belum ada pengajuan Reseller.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: apps.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, idx) {
                              final u = apps[idx];
                              final isPending =
                                  u.resellerStatus == ResellerStatus.pending;
                              final isApproved =
                                  u.resellerStatus == ResellerStatus.approved;
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              u.storeName.isNotEmpty
                                                  ? u.storeName
                                                  : u.fullName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 14.5,
                                              ),
                                            ),
                                          ),
                                          Chip(
                                            visualDensity:
                                                VisualDensity.compact,
                                            label: Text(
                                              u.resellerStatus.label,
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: isApproved
                                                    ? const Color(0xFF047857)
                                                    : (isPending
                                                        ? Colors.amber.shade900
                                                        : AppTheme.primaryRed),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Pemilik: ${u.fullName} (@${u.username})${u.memberNo != null ? " • ${u.memberNo}" : ""}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        'Usaha: ${u.businessType.isEmpty ? "-" : u.businessType}\n'
                                        '${u.email.isNotEmpty ? "Email: ${u.email}\n" : ""}'
                                        'Alamat: ${u.storeAddress.isEmpty ? u.address : u.storeAddress}\n'
                                        'GMaps: ${u.storeGmapsUrl.isEmpty ? "-" : u.storeGmapsUrl}\n'
                                        'No. HP: ${u.storePhone.isEmpty ? u.phone : u.storePhone}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                      if (u.storeGmapsUrl.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: TextButton.icon(
                                            style: TextButton.styleFrom(
                                              padding: EdgeInsets.zero,
                                              visualDensity:
                                                  VisualDensity.compact,
                                            ),
                                            icon: const Icon(
                                              Icons.map_outlined,
                                              size: 16,
                                            ),
                                            label: const Text(
                                              'Salin Link Google Maps',
                                              style: TextStyle(fontSize: 12),
                                            ),
                                            onPressed: () {
                                              Clipboard.setData(
                                                ClipboardData(
                                                  text: u.storeGmapsUrl,
                                                ),
                                              );
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Link Google Maps disalin!',
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ],
                                      if (u.memberApprovedBy.isNotEmpty)
                                        Text(
                                          'Member disetujui oleh: ${u.memberApprovedBy}'
                                          '${u.memberApprovedByStore.isNotEmpty ? " (${u.memberApprovedByStore})" : ""}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.blue.shade800,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      if (isApproved) ...[
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFECFDF5),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            'Akun Kasir Reseller Aktif • @${u.username} • Toko: ${u.storeName}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF065F46),
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (u.resellerNote.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'Catatan: ${u.resellerNote}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontStyle: FontStyle.italic,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                      ],
                                      if (isPending) ...[
                                        const SizedBox(height: 10),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: OutlinedButton(
                                                onPressed: () async {
                                                  await st
                                                      .reviewResellerApplication(
                                                    userId: u.id,
                                                    approve: false,
                                                  );
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          'Pengajuan ${u.storeName} ditolak.',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                },
                                                child: const Text('Tolak'),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: ElevatedButton.icon(
                                                icon: const Icon(
                                                  Icons.check_rounded,
                                                  size: 18,
                                                ),
                                                label: const Text('Setujui'),
                                                onPressed: () async {
                                                  final approved = await st
                                                      .reviewResellerApplication(
                                                    userId: u.id,
                                                    approve: true,
                                                  );
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          approved != null
                                                              ? '${approved.storeName} disetujui! Akun @${approved.username} otomatis berubah menjadi Akun Kasir Reseller.'
                                                              : '${u.storeName} resmi aktif sebagai Kasir Reseller!',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                },
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                      if (st.isAdmin && !isPending) ...[
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          children: [
                                            OutlinedButton.icon(
                                              icon: const Icon(Icons.edit_outlined, size: 15),
                                              label: const Text('Edit'),
                                              onPressed: () => showAdminEditUserDialog(
                                                context,
                                                st,
                                                u,
                                              ),
                                            ),
                                            if (isApproved)
                                              OutlinedButton.icon(
                                                icon: const Icon(Icons.undo_rounded, size: 15),
                                                label: const Text('Turunkan ke Member'),
                                                onPressed: () async {
                                                  await st.adminCancelResellerStatus(u.id);
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          'Reseller @${u.username} diturunkan ke Member (akun Kasir dicabut).',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                },
                                              ),
                                            TextButton.icon(
                                              style: TextButton.styleFrom(
                                                foregroundColor: Colors.red.shade700,
                                              ),
                                              icon: const Icon(Icons.delete_outline, size: 16),
                                              label: const Text('Hapus'),
                                              onPressed: () => confirmAdminDeleteUser(
                                                context,
                                                st,
                                                u,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MenuAction {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _MenuAction({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}
