import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/partner.dart';
import '../models/product.dart';
import '../models/transaction.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class TransactionsMenuScreen extends StatelessWidget {
  final VoidCallback onGoToPos;

  const TransactionsMenuScreen({super.key, required this.onGoToPos});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();

    final isAdmin = store.isAdmin;
    final items = [
      _MenuAction(
        title: 'Penjualan (Kasir)',
        subtitle: 'Transaksi kasir POS utama',
        icon: Icons.point_of_sale,
        color: AppTheme.kpiSalesTeal,
        onTap: onGoToPos,
      ),
      if (isAdmin)
        _MenuAction(
          title: 'Pembelian',
          subtitle: 'Restok barang dari supplier',
          icon: Icons.add_business,
          color: AppTheme.kpiPurchaseGreen,
          onTap: () => _openPurchaseSheet(context, store),
        ),
      _MenuAction(
        title: 'Retur Penjualan',
        subtitle: 'Pengembalian barang customer',
        icon: Icons.assignment_return_outlined,
        color: Colors.orange.shade700,
        onTap: () => _openReturnSheet(context, store, 'PENJUALAN'),
      ),
      if (isAdmin)
        _MenuAction(
          title: 'Retur Pembelian',
          subtitle: 'Pengembalian barang ke supplier',
          icon: Icons.keyboard_return,
          color: Colors.deepOrange.shade700,
          onTap: () => _openReturnSheet(context, store, 'PEMBELIAN'),
        ),
      if (isAdmin)
        _MenuAction(
          title: 'Stok Opname',
          subtitle: 'Penyesuaian stok fisik & sistem',
          icon: Icons.fact_check_outlined,
          color: AppTheme.primaryNavy,
          onTap: () => _openStockOpnameSheet(context, store),
        ),
      if (isAdmin)
        _MenuAction(
          title: 'Piutang Customer',
          subtitle: AppFormatters.rupiah(store.totalReceivables),
          icon: Icons.account_balance_wallet_outlined,
          color: Colors.amber.shade800,
          onTap: () => _openReceivablesSheet(context, store),
        ),
      if (isAdmin)
        _MenuAction(
          title: 'Hutang Supplier',
          subtitle: AppFormatters.rupiah(store.totalPayables),
          icon: Icons.payments_outlined,
          color: Colors.red.shade700,
          onTap: () => _openPayablesSheet(context, store),
        ),
      _MenuAction(
        title: 'Order Customer',
        subtitle: '${store.orders.where((o) => o.status == 'PENDING').length} order menunggu',
        icon: Icons.shopping_bag_outlined,
        color: Colors.indigo,
        onTap: () => _openCreateOrderSheet(context, store),
      ),
      _MenuAction(
        title: 'Barcode & Price Tag',
        subtitle: 'Preview label harga produk',
        icon: Icons.qr_code_2,
        color: Colors.teal.shade700,
        onTap: () => _openPriceTagPreview(context, store),
      ),
      _MenuAction(
        title: 'Absensi Shift',
        subtitle: '${store.attendance.length} log absensi',
        icon: Icons.fingerprint,
        color: const Color(0xFF7C3AED),
        onTap: () => _openAttendanceSheet(context, store),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(Icons.swap_horiz_rounded, color: AppTheme.primaryNavy, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Modul Transaksi Toko',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Cabang aktif: ${store.activeBranch.name} (${store.activeBranch.code})',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.25,
          ),
          itemBuilder: (_, idx) {
            final item = items[idx];
            return Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: item.onTap,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: item.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(item.icon, color: item.color, size: 24),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Future<void> _openPurchaseSheet(BuildContext context, StoreProvider store) async {
    if (store.products.isEmpty || store.suppliers.isEmpty) return;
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
    if (store.products.isEmpty) return;
    Product selectedProduct = store.products.first;
    ProductUnit selectedUnit = selectedProduct.defaultUnit;
    String partner = type == 'PENJUALAN'
        ? store.customers.first.nama
        : store.suppliers.first.nama;
    final qtyCtrl = TextEditingController(text: '1');
    final reasonCtrl = TextEditingController(text: 'Kemasan rusak / kadaluarsa');

    final partnerList = type == 'PENJUALAN'
        ? store.customers.map((c) => c.nama).toList()
        : store.suppliers.map((s) => s.nama).toList();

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
    if (store.products.isEmpty) return;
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

  Future<void> _openCreateOrderSheet(BuildContext context, StoreProvider store) async {
    if (store.customers.isEmpty || store.products.isEmpty) return;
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
                  hintText: 'Contoh: Shift pagi / serah terima kas',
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
