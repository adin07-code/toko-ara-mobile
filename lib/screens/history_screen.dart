import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/partner.dart';
import '../models/product.dart';
import '../providers/store_provider.dart';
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
    final tabBarBg = Theme.of(context).cardColor;
    final tabColor = store.isDarkMode ? Colors.white : AppTheme.primaryRed;
    if (!isAdmin) {
      return ResponsiveContainer(
        maxWidth: 1000,
        child: DefaultTabController(
          length: 2,
          child: Column(
            children: [
              Container(
                color: tabBarBg,
                child: TabBar(
                  labelColor: tabColor,
                  indicatorColor: AppTheme.primaryRed,
                  tabs: const [
                    Tab(text: 'History Penjualan'),
                    Tab(text: 'Absensi Shift'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _SalesHistoryTab(store: store),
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
        length: 6,
        child: Column(
          children: [
            Container(
              color: tabBarBg,
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: tabColor,
                indicatorColor: AppTheme.primaryRed,
                tabs: const [
                  Tab(text: 'Penjualan'),
                  Tab(text: 'Pembelian & Retur'),
                  Tab(text: 'Pergerakan Stok'),
                  Tab(text: 'Piutang / Hutang'),
                  Tab(text: 'Absensi'),
                  Tab(text: 'Master & User'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _SalesHistoryTab(store: store),
                  _PurchasesReturnsTab(store: store),
                  _StockMovementsTab(store: store),
                  _DebtPaymentsTab(store: store),
                  _AttendanceHistoryTab(store: store),
                  _MasterDataTab(store: store),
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
                  child: Text(
                    s.invoiceNo,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                  ),
                ),
                Text(
                  AppFormatters.rupiah(s.total),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppTheme.posGreen,
                    fontSize: 14,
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
                  store.isAdmin
                      ? '${AppFormatters.dateTimeShort(s.date)} • ${s.items.length} item • ${s.paymentMethod} • Profit: ${AppFormatters.rupiah(s.profit)}'
                      : '${AppFormatters.dateTimeShort(s.date)} • ${s.items.length} item • ${s.paymentMethod}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
            trailing: IconButton(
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
          ),
        );
      },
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
    UserRole role = UserRole.kasir;
    PriceTier customerLevel = PriceTier.umum;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Tambah Akun User'),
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
                  decoration: const InputDecoration(labelText: 'Password'),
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
                    defaultBranch: store.selectedBranchCode,
                    customerLevel: customerLevel,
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

  Future<void> _showRestoreDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pulihkan Database dari Backup'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Tempel teks Backup JSON terverifikasi SHA-256 yang pernah Anda simpan:',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: '{"app":"GSI","checksum":"...","data":{...}}',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final res = await store.restoreFromVerifiedBackupJson(ctrl.text);
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(res.message),
                  backgroundColor:
                      res.ok ? AppTheme.posGreen : AppTheme.primaryRed,
                ),
              );
            },
            child: const Text('Verifikasi & Pulihkan'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmResetDemo(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kosongkan Database?'),
        content: const Text(
          'Tindakan ini akan menghapus seluruh data (barang, transaksi, customer, supplier, dan akun lain) serta hanya menyisakan akun Admin (Master). Pastikan Anda sudah Backup jika diperlukan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Kosongkan'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await store.resetDemoData();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Database dikosongkan — hanya menyisakan akun Admin')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Keamanan & Backup Database Anti-Hilang Card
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
                        'Keamanan & Backup Database',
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
                  'Database tetap aman saat update APK (Backup Ganda + Migrasi Skema v${StoreProvider.currentSchemaVersion} + Password SHA-256).',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                ),
                const Divider(height: 18),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Mode Anti-Screenshot (Layar Aman)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Mencegah tangkapan & rekam layar di HP Android',
                    style: TextStyle(fontSize: 11),
                  ),
                  value: store.screenShieldEnabled,
                  onChanged: (v) => store.setScreenShield(v),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.backup_rounded, size: 17),
                        label: const Text('Salin Backup'),
                        onPressed: () {
                          final jsonStr = store.exportVerifiedBackupJson();
                          Clipboard.setData(ClipboardData(text: jsonStr));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Backup JSON (SHA-256) disalin! Simpan di catatan/WA aman.',
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.restore_rounded, size: 17),
                        label: const Text('Pulihkan'),
                        onPressed: () => _showRestoreDialog(context),
                      ),
                    ),
                  ],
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
                    : u.isKasir
                        ? Colors.orange.shade700
                        : Colors.indigo,
                child: Icon(
                  u.isAdmin
                      ? Icons.admin_panel_settings
                      : u.isKasir
                          ? Icons.point_of_sale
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
            foregroundColor: Colors.red.shade700,
            side: BorderSide(color: Colors.red.shade200),
          ),
          icon: const Icon(Icons.delete_forever_outlined),
          label: const Text('Kosongkan Database (Sisakan Admin)'),
          onPressed: () => _confirmResetDemo(context),
        ),
      ],
    );
  }
}
