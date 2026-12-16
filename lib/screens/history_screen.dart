import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/partner.dart';
import '../models/product.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/receipt_dialog.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();

    return DefaultTabController(
      length: 5,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: const TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: AppTheme.primaryNavy,
              indicatorColor: AppTheme.primaryNavy,
              tabs: [
                Tab(text: 'Penjualan'),
                Tab(text: 'Pembelian & Retur'),
                Tab(text: 'Pergerakan Stok'),
                Tab(text: 'Piutang / Hutang'),
                Tab(text: 'Master & Data'),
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
                _MasterDataTab(store: store),
              ],
            ),
          ),
        ],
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
                  '${AppFormatters.dateTimeShort(s.date)} • ${s.items.length} item • ${s.paymentMethod} • Profit: ${AppFormatters.rupiah(s.profit)}',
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

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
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
          icon: const Icon(Icons.restart_alt),
          label: const Text('Reset Data Demo ke Awal'),
          onPressed: () async {
            await store.resetDemoData();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Data demo berhasil dikembalikan ke awal')),
              );
            }
          },
        ),
      ],
    );
  }
}
