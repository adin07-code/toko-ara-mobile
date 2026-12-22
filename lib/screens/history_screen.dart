import 'package:flutter/material.dart';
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
import '../widgets/receipt_dialog.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();

    final isAdmin = store.isAdmin;
    final hasManager = store.hasBranchManagerAccess;
    final tabBarBg = Theme.of(context).cardColor;
    final tabColor = store.isDarkMode ? Colors.white : AppTheme.primaryRed;
    if (!hasManager) {
      return ResponsiveContainer(
        maxWidth: 1000,
        child: DefaultTabController(
          length: 3,
          child: Column(
            children: [
              Container(
                color: tabBarBg,
                child: TabBar(
                  labelColor: tabColor,
                  indicatorColor: AppTheme.primaryRed,
                  tabs: const [
                    Tab(text: 'Penjualan'),
                    Tab(text: 'Tutup Shift'),
                    Tab(text: 'Absensi'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _SalesHistoryTab(store: store),
                    _ShiftClosingsTab(store: store),
                    _AttendanceHistoryTab(store: store),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ResponsiveContainer(
      maxWidth: 1000,
      child: DefaultTabController(
        length: isAdmin ? 8 : 7,
        child: Column(
          children: [
            Container(
              color: tabBarBg,
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: tabColor,
                indicatorColor: AppTheme.primaryRed,
                tabs: [
                  const Tab(text: 'Penjualan'),
                  const Tab(text: 'Jurnal Audit'),
                  const Tab(text: 'Tutup Shift'),
                  const Tab(text: 'Pembelian & Retur'),
                  const Tab(text: 'Pergerakan Stok'),
                  const Tab(text: 'Piutang / Hutang'),
                  const Tab(text: 'Absensi'),
                  if (isAdmin) const Tab(text: 'Master & Pemulihan'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _SalesHistoryTab(store: store),
                  _AuditJournalTab(store: store),
                  _ShiftClosingsTab(store: store),
                  _PurchasesReturnsTab(store: store),
                  _StockMovementsTab(store: store),
                  _DebtPaymentsTab(store: store),
                  _AttendanceHistoryTab(store: store),
                  if (isAdmin) _MasterDataTab(store: store),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SalesHistoryTab extends StatelessWidget {
  final StoreProvider store;

  const _SalesHistoryTab({required this.store});

  Future<void> _showVoidDialog(BuildContext context, SaleTransaction s) async {
    final reasonCtrl = TextEditingController();
    String? err;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Void / Reversal Nota ${s.invoiceNo}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Nota tidak dihapus keras demi jejak audit. Void akan menandai nota batal, mengembalikan stok otomatis, dan membuat entri Jurnal Reversal.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Alasan Void / Pembatalan *',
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
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700),
              onPressed: () async {
                final res = await store.voidSaleTransaction(
                  saleId: s.id,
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
              child: const Text('Konfirmasi Void'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRequestVoidDialog(
    BuildContext context,
    SaleTransaction s,
  ) async {
    final reasonCtrl = TextEditingController();
    String? err;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Ajukan Void ke Admin (${s.invoiceNo})'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Kasir tidak dapat langsung membatalkan nota. Pengajuan ini akan masuk ke inbox Persetujuan Admin untuk diverifikasi & dieksekusi void/reversal.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Alasan Pengajuan Void *',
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
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade800,
              ),
              onPressed: () async {
                final res = await store.requestApproval(
                  type: 'VOID_SALE',
                  targetId: s.id,
                  targetRefNo: s.invoiceNo,
                  requestedValue: s.total,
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
              child: const Text('Kirim ke Admin'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (store.sales.isEmpty) {
      return const Center(child: Text('Belum ada history penjualan'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: store.sales.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final s = store.sales[idx];
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            title: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          s.invoiceNo,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            decoration:
                                s.isVoided ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ),
                      if (s.isVoided) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.shade100,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'VOID',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.red.shade800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Text(
                  AppFormatters.rupiah(s.total),
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: s.isVoided ? Colors.grey : AppTheme.posGreen,
                    fontSize: 14,
                    decoration: s.isVoided ? TextDecoration.lineThrough : null,
                  ),
                ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 3),
                Text(
                  '${s.customerName} (${s.priceTier}) • ${s.cabang}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                Text(
                  store.canViewCostAndMargin && !s.isVoided
                      ? '${AppFormatters.dateTimeShort(s.date)} • ${s.items.length} item • ${s.paymentMethod} • Profit: ${AppFormatters.rupiah(s.profit)}'
                      : '${AppFormatters.dateTimeShort(s.date)} • ${s.items.length} item • ${s.paymentMethod}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
                if (s.isVoided)
                  Text(
                    'Dibatalkan: ${s.voidReason} (${s.voidedBy})',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.red.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (store.hasBranchManagerAccess &&
                    store.canManageBranch(s.cabang) &&
                    !s.isVoided)
                  IconButton(
                    icon: Icon(Icons.undo_rounded, color: Colors.red.shade700),
                    tooltip: 'Void / Reversal Nota',
                    onPressed: () => _showVoidDialog(context, s),
                  )
                else if (store.isKasir && store.canRequestVoid && !s.isVoided)
                  IconButton(
                    icon: Icon(
                      Icons.approval_rounded,
                      color: Colors.orange.shade800,
                    ),
                    tooltip: 'Ajukan Void ke Admin/Kepala Cabang',
                    onPressed: () => _showRequestVoidDialog(context, s),
                  ),
                IconButton(
                  icon: const Icon(Icons.receipt_long, color: AppTheme.primaryNavy),
                  tooltip: 'Cetak Ulang Struk',
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => ReceiptDialog(
                        transaction: s,
                        branch: store.branches.firstWhere(
                          (b) => b.code == s.cabang,
                          orElse: () => store.activeBranch,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AuditJournalTab extends StatelessWidget {
  final StoreProvider store;

  const _AuditJournalTab({required this.store});

  @override
  Widget build(BuildContext context) {
    if (store.auditJournal.isEmpty) {
      return const Center(
        child: Text(
          'Jurnal audit immutable masih kosong.\nSetiap penjualan, void/reversal, pembelian, retur, dan tutup shift otomatis tercatat di sini.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: store.auditJournal.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final j = store.auditJournal[idx];
        return Card(
          child: ListTile(
            dense: true,
            leading: CircleAvatar(
              radius: 17,
              backgroundColor: j.isReversal
                  ? Colors.red.shade100
                  : AppTheme.primaryRed.withValues(alpha: 0.12),
              child: Icon(
                j.isReversal ? Icons.undo_rounded : Icons.menu_book_rounded,
                size: 17,
                color: j.isReversal ? Colors.red.shade800 : AppTheme.primaryRed,
              ),
            ),
            title: Text(
              '${j.journalNo} • ${j.type}${j.isReversal ? " (REVERSAL)" : ""}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
            ),
            subtitle: Text(
              'Ref: ${j.refNo} • ${AppFormatters.dateTimeShort(j.timestamp)} • ${j.actor}\n'
              'D: ${j.debitAccount}  |  K: ${j.creditAccount}\n'
              '${j.note}',
              style: const TextStyle(fontSize: 11),
            ),
            trailing: Text(
              AppFormatters.rupiah(j.amount),
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 12.5,
                color: j.isReversal ? Colors.red.shade700 : AppTheme.posGreen,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ShiftClosingsTab extends StatelessWidget {
  final StoreProvider store;

  const _ShiftClosingsTab({required this.store});

  @override
  Widget build(BuildContext context) {
    final hasShifts = store.shiftClosings.isNotEmpty;
    final hasCod = store.courierSettlements.isNotEmpty;
    if (!hasShifts && !hasCod) {
      return const Center(
        child: Text(
          'Belum ada rekap Tutup Kasir maupun Setoran COD Kurir.\nBuka tab Menu -> Tutup Kasir saat akhir shift.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text(
          'Rekap Tutup Laci Kasir (Blind Count)',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
        ),
        const SizedBox(height: 6),
        if (!hasShifts)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Belum ada rekap tutup shift kasir.',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          )
        else
          ...store.shiftClosings.map((s) {
            final isKlop = s.variance == 0;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${s.shiftNo} • ${s.cashierName}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            isKlop
                                ? 'KLOP'
                                : (s.variance > 0
                                    ? '+${AppFormatters.rupiah(s.variance)}'
                                    : '-${AppFormatters.rupiah(s.variance.abs())}'),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              color: isKlop
                                  ? const Color(0xFF047857)
                                  : Colors.orange.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${AppFormatters.dateTimeShort(s.closedAt)} • ${s.transactionCount} transaksi',
                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Modal Awal: ${AppFormatters.rupiah(s.openingCash)} • Tunai: ${AppFormatters.rupiah(s.cashSales)} • Transfer: ${AppFormatters.rupiah(s.transferSales)}\n'
                      'Target Kas: ${AppFormatters.rupiah(s.expectedCash)} • Fisik Laci: ${AppFormatters.rupiah(s.countedCash)}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    if (s.note.isNotEmpty)
                      Text(
                        'Catatan: ${s.note}',
                        style: TextStyle(
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                          color: Colors.grey.shade600,
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
        if (store.hasBranchManagerAccess) ...[
          const SizedBox(height: 14),
          const Text(
            'Rekap Setoran COD Kurir (Terpisah dari Laci Kasir)',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
          ),
          const SizedBox(height: 6),
          if (store.scopedCourierSettlements.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Belum ada riwayat setoran COD Kurir.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            )
          else
            ...store.scopedCourierSettlements.map((c) {
              final klop = c.variance == 0;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${c.settlementNo} • ${c.courierName}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              klop
                                  ? 'KLOP'
                                  : (c.variance > 0
                                      ? '+${AppFormatters.rupiah(c.variance)}'
                                      : '-${AppFormatters.rupiah(c.variance.abs())}'),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: klop
                                    ? const Color(0xFF047857)
                                    : Colors.orange.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${AppFormatters.dateTimeShort(c.settledAt)} • ${c.orderNos.length} paket COD • Diterima: ${c.receivedBy}',
                        style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Target COD: ${AppFormatters.rupiah(c.expectedCod)} • Disetor: ${AppFormatters.rupiah(c.depositedCod)}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ],
    );
  }
}

class _PurchasesReturnsTab extends StatelessWidget {
  final StoreProvider store;

  const _PurchasesReturnsTab({required this.store});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text(
          'History Pembelian',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 6),
        if (store.purchases.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('Belum ada history pembelian'),
            ),
          )
        else
          ...store.purchases.map(
            (p) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  '${p.invoiceNo} • ${p.supplierName}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                subtitle: Text(
                  '${AppFormatters.dateTimeShort(p.date)} • ${p.paymentMethod} • ${p.cabang}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: Text(
                  AppFormatters.rupiah(p.total),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primaryNavy,
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
        const Text(
          'History Retur & Stok Opname',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 6),
        if (store.returns.isEmpty && store.opnames.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('Belum ada data retur atau stok opname'),
            ),
          )
        else ...[
          ...store.returns.map(
            (r) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.assignment_return, color: Colors.orange),
                title: Text(
                  'RETUR ${r.type} • ${r.productName}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                subtitle: Text('${r.qty} ${r.satuan} • ${r.partnerName}\n${r.reason}'),
                trailing: Text(AppFormatters.rupiah(r.total)),
              ),
            ),
          ),
          ...store.opnames.map(
            (o) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.fact_check, color: AppTheme.primaryNavy),
                title: Text(
                  'OPNAME • ${o.productName}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                subtitle: Text(
                  'Sistem: ${o.systemStock} -> Fisik: ${o.actualStock} (${o.diff >= 0 ? '+${o.diff}' : '${o.diff}'})\n${o.note}',
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StockMovementsTab extends StatelessWidget {
  final StoreProvider store;

  const _StockMovementsTab({required this.store});

  @override
  Widget build(BuildContext context) {
    if (store.movements.isEmpty) {
      return const Center(child: Text('Belum ada pergerakan stok'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: store.movements.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final m = store.movements[idx];
        final isIn = m.deltaBase >= 0;
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor:
                  isIn ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
              child: Icon(
                isIn ? Icons.arrow_downward : Icons.arrow_upward,
                color: isIn ? AppTheme.posGreen : Colors.red.shade700,
                size: 18,
              ),
            ),
            title: Text(
              m.productName,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            subtitle: Text(
              '${m.type} (${m.refNo}) • ${AppFormatters.dateTimeShort(m.date)}',
              style: const TextStyle(fontSize: 11.5),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${isIn ? '+' : ''}${m.deltaBase}',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: isIn ? AppTheme.posGreen : Colors.red.shade700,
                  ),
                ),
                Text(
                  'Saldo: ${m.afterStock}',
                  style: const TextStyle(fontSize: 10.5, color: Colors.black54),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DebtPaymentsTab extends StatelessWidget {
  final StoreProvider store;

  const _DebtPaymentsTab({required this.store});

  @override
  Widget build(BuildContext context) {
    if (store.debtPayments.isEmpty) {
      return const Center(child: Text('Belum ada riwayat pembayaran piutang/hutang'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: store.debtPayments.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final d = store.debtPayments[idx];
        final isPiutang = d.type == 'PIUTANG';
        return Card(
          child: ListTile(
            leading: Icon(
              isPiutang ? Icons.call_received : Icons.call_made,
              color: isPiutang ? AppTheme.posGreen : Colors.red.shade700,
            ),
            title: Text(
              '${d.type} • ${d.partnerName}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            subtitle: Text(
              '${AppFormatters.dateTimeShort(d.date)} • ${d.method}\n${d.note}',
              style: const TextStyle(fontSize: 11.5),
            ),
            trailing: Text(
              AppFormatters.rupiah(d.amount),
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: isPiutang ? AppTheme.posGreen : Colors.red.shade700,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AttendanceHistoryTab extends StatelessWidget {
  final StoreProvider store;

  const _AttendanceHistoryTab({required this.store});

  @override
  Widget build(BuildContext context) {
    if (store.attendance.isEmpty) {
      return const Center(child: Text('Belum ada catatan absensi shift'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: store.attendance.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final a = store.attendance[idx];
        final isIn = a.action == 'MASUK';
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor:
                  isIn ? const Color(0xFFDCFCE7) : const Color(0xFFFFEDD5),
              child: Icon(
                isIn ? Icons.login : Icons.logout,
                color: isIn ? AppTheme.posGreen : Colors.orange.shade800,
                size: 18,
              ),
            ),
            title: Text(
              '${a.fullName} (${a.role})',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            subtitle: Text(
              '${AppFormatters.dateTimeShort(a.timestamp)} • ${a.cabang}\n${a.note}',
              style: const TextStyle(fontSize: 11.5),
            ),
            trailing: Chip(
              label: Text(
                a.action,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: isIn ? AppTheme.posGreen : Colors.orange.shade800,
                ),
              ),
              visualDensity: VisualDensity.compact,
            ),
          ),
        );
      },
    );
  }
}

class _MasterDataTab extends StatelessWidget {
  final StoreProvider store;

  const _MasterDataTab({required this.store});

  Future<void> _showAddCustomerDialog(BuildContext context) async {
    final namaCtrl = TextEditingController();
    final alamatCtrl = TextEditingController();
    final telpCtrl = TextEditingController();
    PriceTier tier = PriceTier.umum;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Tambah Customer'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: namaCtrl,
                decoration: const InputDecoration(labelText: 'Nama Customer'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: alamatCtrl,
                decoration: const InputDecoration(labelText: 'Alamat'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: telpCtrl,
                decoration: const InputDecoration(labelText: 'No. Telepon'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<PriceTier>(
                initialValue: tier,
                decoration: const InputDecoration(labelText: 'Level Harga'),
                items: PriceTier.values
                    .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => tier = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            ElevatedButton(
              onPressed: () async {
                if (namaCtrl.text.trim().isEmpty) return;
                await store.addCustomer(
                  Customer(
                    id: 'cust-${DateTime.now().millisecondsSinceEpoch}',
                    kode: 'CST-${store.customers.length + 1}',
                    nama: namaCtrl.text.trim().toUpperCase(),
                    alamat: alamatCtrl.text.trim().isEmpty ? '-' : alamatCtrl.text.trim(),
                    telepon: telpCtrl.text.trim().isEmpty ? '-' : telpCtrl.text.trim(),
                    priceTier: tier,
                  ),
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddSupplierDialog(BuildContext context) async {
    final namaCtrl = TextEditingController();
    final alamatCtrl = TextEditingController();
    final telpCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Supplier'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: namaCtrl,
              decoration: const InputDecoration(labelText: 'Nama Supplier'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: alamatCtrl,
              decoration: const InputDecoration(labelText: 'Alamat'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: telpCtrl,
              decoration: const InputDecoration(labelText: 'Telepon'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () async {
              if (namaCtrl.text.trim().isEmpty) return;
              await store.addSupplier(
                Supplier(
                  id: 'sup-${DateTime.now().millisecondsSinceEpoch}',
                  kode: 'SUP-${store.suppliers.length + 1}',
                  nama: namaCtrl.text.trim().toUpperCase(),
                  alamat: alamatCtrl.text.trim().isEmpty ? '-' : alamatCtrl.text.trim(),
                  telepon: telpCtrl.text.trim().isEmpty ? '-' : telpCtrl.text.trim(),
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddUserDialog(BuildContext context) async {
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final terminalCtrl = TextEditingController(text: 'POS-01');
    UserRole role = UserRole.kasir;
    String branchCode = store.selectedBranchCode;
    bool forcePass = true;
    PriceTier customerLevel = PriceTier.umum;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Tambah Akun User / Kasir per Toko'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: userCtrl,
                  decoration: const InputDecoration(labelText: 'Username Login'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: passCtrl,
                  decoration: const InputDecoration(labelText: 'Password Awal'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<UserRole>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'Peran / Role'),
                  items: UserRole.values
                      .map((r) => DropdownMenuItem(value: r, child: Text(r.label)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => role = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: branchCode,
                  decoration: const InputDecoration(
                    labelText: 'Cabang Utama (store_id)',
                  ),
                  items: store.branches
                      .map(
                        (b) => DropdownMenuItem(
                          value: b.code,
                          child: Text('${b.code} • ${b.name}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => branchCode = v);
                  },
                ),
                if (role == UserRole.kasir || role == UserRole.kepalaCabang) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: terminalCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ID Terminal POS (misal: POS-01)',
                    ),
                  ),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Wajib ganti password saat login pertama',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: forcePass,
                  onChanged: (v) => setState(() => forcePass = v),
                ),
                if (role == UserRole.pelanggan) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<PriceTier>(
                    initialValue: customerLevel,
                    decoration: const InputDecoration(labelText: 'Level Harga Pelanggan'),
                    items: PriceTier.values
                        .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => customerLevel = v);
                    },
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            ElevatedButton(
              onPressed: () async {
                if (userCtrl.text.trim().isEmpty || passCtrl.text.trim().isEmpty) {
                  return;
                }
                await store.addUser(
                  AppUser(
                    id: 'usr-${DateTime.now().millisecondsSinceEpoch}',
                    username: userCtrl.text.trim().toLowerCase(),
                    password: passCtrl.text.trim(),
                    fullName: nameCtrl.text.trim().isEmpty
                        ? userCtrl.text.trim().toUpperCase()
                        : nameCtrl.text.trim().toUpperCase(),
                    role: role,
                    defaultBranch: branchCode,
                    storeName: branchCode,
                    terminalId: terminalCtrl.text.trim().isEmpty
                        ? 'POS-01'
                        : terminalCtrl.text.trim().toUpperCase(),
                    forcePasswordChange: forcePass,
                    customerLevel: customerLevel,
                    canReceivingRestock: role == UserRole.admin || role == UserRole.kepalaCabang,
                    canStockOpname: role == UserRole.admin || role == UserRole.kepalaCabang,
                    maxDiscountPercent: role == UserRole.admin
                        ? 100
                        : (role == UserRole.kepalaCabang ? 25 : 5),
                  ),
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEncryptedExportDialog(BuildContext context) async {
    final passCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ekspor File Backup Terenkripsi (.gsienc)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Backup diekspor sebagai file terenkripsi + MAC + checksum SHA-256 (bukan JSON mentah, aman dari kebocoran kredensial).',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Kata Sandi Enkripsi Backup (Opsional)',
                hintText: 'Kosongkan untuk kunci master internal GSI',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.enhanced_encryption_rounded, size: 17),
            label: const Text('Ekspor File .gsienc'),
            onPressed: () async {
              final encoded = store.exportEncryptedBackup(
                passphrase: passCtrl.text,
              );
              final stamp =
                  '${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, '0')}${DateTime.now().day.toString().padLeft(2, '0')}';
              final res = await ExportService.saveTextFile(
                filename: 'GSI_Backup_$stamp.gsienc',
                content: encoded,
                mimeType: 'application/octet-stream',
              );
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(res.message)),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showDryRunRestoreDialog(
    BuildContext context, {
    String? prefilledEnvelope,
    String? slotLabel,
  }) async {
    final envCtrl = TextEditingController(text: prefilledEnvelope ?? '');
    final passCtrl = TextEditingController();
    String? statusMsg;
    bool dryRunPassed = false;
    int prevProducts = 0;
    int prevSales = 0;
    int prevUsers = 0;
    int prevJournals = 0;
    int prevSchema = 0;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            slotLabel != null
                ? 'Dry-Run Restore: $slotLabel'
                : 'Dry-Run & Pulihkan Backup (.gsienc)',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Langkah 1: Jalankan Dry-Run untuk memverifikasi enkripsi, MAC, dan SHA-256 sebelum menimpa database aktif.',
                  style: TextStyle(fontSize: 12),
                ),
                if (prefilledEnvelope == null) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: envCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Isi File Terenkripsi (GSIENC-V1....)',
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Kata Sandi Backup (kosongkan jika default)',
                  ),
                ),
                if (statusMsg != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: dryRunPassed
                          ? const Color(0xFFECFDF5)
                          : const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      dryRunPassed
                          ? '$statusMsg\nSkema v$prevSchema • $prevProducts barang • $prevSales nota • $prevUsers akun • $prevJournals jurnal'
                          : statusMsg!,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: dryRunPassed
                            ? const Color(0xFF047857)
                            : Colors.red.shade800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
            OutlinedButton(
              onPressed: () {
                final dry = store.dryRunEncryptedBackup(
                  encodedEnvelope: envCtrl.text,
                  passphrase: passCtrl.text,
                );
                setDialogState(() {
                  dryRunPassed = dry.ok;
                  statusMsg = dry.message;
                  prevProducts = dry.productsCount;
                  prevSales = dry.salesCount;
                  prevUsers = dry.usersCount;
                  prevJournals = dry.journalsCount;
                  prevSchema = dry.schemaVersion;
                });
              },
              child: const Text('Jalankan Dry-Run'),
            ),
            if (dryRunPassed)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                ),
                onPressed: () async {
                  final res = await store.commitEncryptedBackupRestore(
                    encodedEnvelope: envCtrl.text,
                    passphrase: passCtrl.text,
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(res.message),
                        backgroundColor:
                            res.ok ? AppTheme.posGreen : AppTheme.primaryRed,
                      ),
                    );
                  }
                },
                child: const Text('Konfirmasi Pulihkan'),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMaintenanceResetDialog(BuildContext context) async {
    final passCtrl = TextEditingController();
    final phraseCtrl = TextEditingController();
    String? err;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Mode Maintenance — Reset Database'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Tindakan sensitif! Sebelum reset, sistem otomatis menyimpan Auto-Backup Terenkripsi terlebih dahulu. Masukkan password Admin & ketik KONFIRMASI RESET.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password Admin Master',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phraseCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ketik: KONFIRMASI RESET',
                  ),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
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
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700),
              onPressed: () async {
                final res = await store.maintenanceWipeDatabase(
                  adminPassword: passCtrl.text,
                  confirmationPhrase: phraseCtrl.text,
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
              child: const Text('Backup & Reset'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Keamanan, Auto-Backup Terenkripsi & Dry-Run Restore Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.verified_user_rounded, color: AppTheme.primaryRed),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Backup Terenkripsi & Dry-Run Restore',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  store.dbIntegrityStatus,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.posGreen,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'RBAC ketat + Password SHA-256 + Auto-Backup Terjadwal Terenkripsi (.gsienc) + Verifikasi Dry-Run sebelum restore.',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.enhanced_encryption_rounded, size: 17),
                        label: const Text('Ekspor .gsienc'),
                        onPressed: () => _showEncryptedExportDialog(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.fact_check_outlined, size: 17),
                        label: const Text('Dry-Run Restore'),
                        onPressed: () => _showDryRunRestoreDialog(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Auto-Backup Terjadwal (Terenkripsi)',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.add_circle_outline, size: 16),
                      label: const Text('Backup Sekarang'),
                      onPressed: () async {
                        await store.createScheduledAutoBackup(
                          label: 'Auto-Backup Manual',
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Snapshot terenkripsi tersimpan ke slot auto-backup!'),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
                ...store.scheduledBackups.map(
                  (slot) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.lock_clock_rounded,
                      color: AppTheme.posGreen,
                      size: 19,
                    ),
                    title: Text(
                      slot.label,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${AppFormatters.dateTimeShort(slot.createdAt)} • ${slot.itemCountSummary} data',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: TextButton(
                      onPressed: () => _showDryRunRestoreDialog(
                        context,
                        prefilledEnvelope: slot.encryptedPayload,
                        slotLabel: slot.label,
                      ),
                      child: const Text('Dry-Run'),
                    ),
                  ),
                ),
                if (store.securityLogs.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Log Keamanan Terbaru',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  ...store.securityLogs.take(4).map(
                        (log) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Icon(
                                log.severity == 'CRITICAL'
                                    ? Icons.gpp_bad_rounded
                                    : log.severity == 'WARN'
                                        ? Icons.warning_amber_rounded
                                        : Icons.shield_outlined,
                                size: 15,
                                color: log.severity == 'CRITICAL'
                                    ? AppTheme.primaryRed
                                    : log.severity == 'WARN'
                                        ? Colors.orange.shade700
                                        : AppTheme.posGreen,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '[${log.event}] ${log.actor}: ${log.detail}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Master User / Operator',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.manage_accounts_rounded, size: 17),
              label: const Text('Kelola Semua'),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                builder: (_) => const AdminUserManagerSheet(),
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.person_add_outlined, size: 17),
              label: const Text('Tambah'),
              onPressed: () => _showAddUserDialog(context),
            ),
          ],
        ),
        ...store.users.map(
          (u) => Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              dense: true,
              leading: CircleAvatar(
                radius: 16,
                backgroundColor: u.isAdmin
                    ? AppTheme.primaryRed
                    : u.isKepalaCabang
                        ? const Color(0xFF0284C7)
                        : u.isKasir
                            ? Colors.orange.shade700
                            : u.isKurir
                                ? const Color(0xFF7C3AED)
                                : u.isResellerRole
                                    ? const Color(0xFF059669)
                                    : Colors.indigo,
                child: Icon(
                  u.isAdmin
                      ? Icons.admin_panel_settings
                      : u.isKepalaCabang
                          ? Icons.supervisor_account_rounded
                          : u.isKasir
                              ? Icons.point_of_sale
                              : u.isKurir
                                  ? Icons.local_shipping_rounded
                                  : u.isResellerRole
                                      ? Icons.storefront_rounded
                                      : Icons.workspace_premium,
                  size: 16,
                  color: Colors.white,
                ),
              ),
              title: Text(
                '${u.username} • ${u.fullName}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Role: ${u.roleDisplay}'
                '${u.storeName.isNotEmpty ? " • Toko: ${u.storeName}" : ""}',
              ),
              trailing: u.id == store.currentUser?.id
                  ? const Chip(
                      label: Text('Aktif', style: TextStyle(fontSize: 10)),
                      visualDensity: VisualDensity.compact,
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Edit / Ubah Level',
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: AppTheme.primaryRed,
                            size: 19,
                          ),
                          onPressed: () =>
                              showAdminEditUserDialog(context, store, u),
                        ),
                        IconButton(
                          tooltip: 'Hapus Akun',
                          icon: Icon(
                            Icons.delete_outline,
                            color: Colors.red.shade600,
                            size: 19,
                          ),
                          onPressed: () =>
                              confirmAdminDeleteUser(context, store, u),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Master Customer',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.person_add_alt_1, size: 17),
              label: const Text('Tambah'),
              onPressed: () => _showAddCustomerDialog(context),
            ),
          ],
        ),
        ...store.customers.map(
          (c) => Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              dense: true,
              title: Text(c.nama, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${c.kode} • ${c.alamat}'),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(c.priceTier.label, style: const TextStyle(fontSize: 10)),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Master Supplier',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.add_business, size: 17),
              label: const Text('Tambah'),
              onPressed: () => _showAddSupplierDialog(context),
            ),
          ],
        ),
        ...store.suppliers.map(
          (s) => Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              dense: true,
              title: Text(s.nama, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${s.kode} • ${s.alamat} • ${s.telepon}'),
              trailing: Text(
                s.hutang > 0 ? 'Hutang\n${AppFormatters.number(s.hutang)}' : 'Lunas',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: s.hutang > 0 ? Colors.red.shade700 : AppTheme.posGreen,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.grey.shade700,
            side: BorderSide(color: Colors.grey.shade300),
          ),
          icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
          label: const Text('Mode Maintenance (Terbatas • Wajib Password)'),
          onPressed: () => _showMaintenanceResetDialog(context),
        ),
      ],
    );
  }
}
