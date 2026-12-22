import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/seed_data.dart';
import '../models/product.dart';
import '../models/transaction.dart';
import '../providers/store_provider.dart';
import '../services/rust_pos_engine.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/responsive.dart';
import '../widgets/receipt_dialog.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchSubmitted(StoreProvider store) {
    final code = _searchCtrl.text.trim();
    if (code.isEmpty) return;
    if (store.addByBarcodeOrCode(code)) {
      HapticFeedback.lightImpact();
      _searchCtrl.clear();
      setState(() => _query = '');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Barang masuk ke keranjang'),
          duration: Duration(milliseconds: 800),
        ),
      );
    }
  }

  Future<void> _openCustomerPicker(
    BuildContext context,
    StoreProvider store,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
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
              'Pilih Pembeli',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Harga barang otomatis menyesuaikan jenis pembeli (Umum / Reseller / Khusus).',
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            if (store.customers.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Belum ada data pembeli terdaftar. Transaksi otomatis menggunakan Pelanggan Umum.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              )
            else
              ...store.customers.map((c) {
              final active = c.id == store.activeCustomer.id;
              return ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                tileColor: active
                    ? AppTheme.primaryRed.withValues(alpha: 0.08)
                    : null,
                leading: CircleAvatar(
                  backgroundColor: active
                      ? AppTheme.primaryRed
                      : Colors.grey.shade200,
                  child: Icon(
                    Icons.person_rounded,
                    color: active ? Colors.white : Colors.grey.shade700,
                    size: 20,
                  ),
                ),
                title: Text(
                  c.nama,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'Harga ${c.priceTier.label}${c.piutang > 0 ? ' • Kasbon ${AppFormatters.rupiah(c.piutang)}' : ''}',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: active
                    ? const Icon(
                        Icons.check_circle_rounded,
                        color: AppTheme.primaryRed,
                      )
                    : null,
                onTap: () {
                  HapticFeedback.selectionClick();
                  store.setActiveCustomer(c.id);
                  Navigator.pop(ctx);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _openMoreOptions(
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
              'Opsi Tambahan Kasir',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.calendar_today_rounded, color: AppTheme.primaryRed),
              title: const Text('Tanggal Transaksi'),
              subtitle: Text(AppFormatters.dateIndoFull(store.posTransactionDate)),
              trailing: const Text('Ubah', style: TextStyle(color: AppTheme.primaryRed, fontWeight: FontWeight.w700)),
              onTap: () async {
                Navigator.pop(ctx);
                final picked = await showDatePicker(
                  context: context,
                  initialDate: store.posTransactionDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2030),
                );
                if (picked != null) store.setPosDate(picked);
              },
            ),
            ListTile(
              leading: const Icon(Icons.badge_outlined, color: AppTheme.primaryRed),
              title: const Text('Sales / Petugas'),
              subtitle: Text(store.selectedSalesName),
              trailing: DropdownButton<String>(
                underline: const SizedBox.shrink(),
                value: store.selectedSalesName,
                items: SeedData.salesList
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    store.setSalesPerson(v);
                    Navigator.pop(ctx);
                  }
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.shopping_bag_outlined, color: AppTheme.primaryRed),
              title: const Text('Muat Pesanan Masuk (Order)'),
              subtitle: Text(
                '${store.orders.where((o) => o.status != "SELESAI").length} pesanan menunggu',
              ),
              onTap: () {
                Navigator.pop(ctx);
                _openOrderPicker(context, store);
              },
            ),
            if (store.sales.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.print_rounded, color: AppTheme.primaryRed),
                title: const Text('Cetak Ulang Struk Terakhir'),
                subtitle: Text(store.sales.first.invoiceNo),
                onTap: () {
                  Navigator.pop(ctx);
                  showDialog<void>(
                    context: context,
                    builder: (_) => ReceiptDialog(
                      transaction: store.sales.first,
                      branch: store.activeBranch,
                    ),
                  );
                },
              ),
            if (store.cart.isNotEmpty)
              ListTile(
                leading: Icon(Icons.delete_sweep_rounded, color: Colors.red.shade700),
                title: Text(
                  'Kosongkan Keranjang',
                  style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w700),
                ),
                onTap: () {
                  store.clearCart();
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openOrderPicker(
    BuildContext context,
    StoreProvider store,
  ) async {
    final pendingOrders =
        store.orders.where((o) => o.status != 'SELESAI').toList();
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Pesanan Pelanggan',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (pendingOrders.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'Belum ada pesanan masuk.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              )
            else
              ...pendingOrders.map(
                (ord) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      ord.customerName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${ord.items.length} barang • ${AppFormatters.rupiah(ord.total)}',
                    ),
                    trailing: ElevatedButton(
                      onPressed: () {
                        final loaded = store.loadOrderToCart(ord);
                        Navigator.pop(ctx);
                        if (!loaded) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Pesanan ini sudah pernah dipotong stoknya (dicegah double-deduction).',
                              ),
                            ),
                          );
                          return;
                        }
                        _openCartAndPaySheet(context, store);
                      },
                      child: const Text('Buka'),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickUnitIfMultiple(
    BuildContext context,
    StoreProvider store,
    Product product,
  ) async {
    HapticFeedback.lightImpact();
    if (product.units.length == 1) {
      store.addToCart(product, unit: product.defaultUnit);
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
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
            Text(
              product.namaProduk,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Pilih satuan yang dibeli (${store.activePriceLabel}):',
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            ...product.units.map((u) {
              final price = store.priceForCurrentAccount(u);
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    '1 ${u.satuan} (Isi ${u.isiPacking})',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    AppFormatters.rupiah(price),
                    style: const TextStyle(
                      color: AppTheme.primaryRed,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  trailing: ElevatedButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      store.addToCart(product, unit: u);
                      Navigator.pop(ctx);
                    },
                    child: const Text('+ Tambah'),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _openEditCartItemDialog(
    BuildContext context,
    StoreProvider store,
    int index,
    CartItem item,
  ) async {
    final product = store.products.firstWhere((p) => p.id == item.productId);
    ProductUnit selectedUnit = product.units.firstWhere(
      (u) => u.satuan == item.satuan,
      orElse: () => product.defaultUnit,
    );
    final priceCtrl = TextEditingController(
      text: item.hargaSatuan.toStringAsFixed(0),
    );
    final discCtrl = TextEditingController(
      text: item.discountPercent.toStringAsFixed(0),
    );
    final reasonCtrl = TextEditingController();
    String? errMsg;
    bool needsApproval = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(item.namaProduk, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (product.units.length > 1) ...[
                  const Text('Satuan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: product.units.map((u) {
                      return ChoiceChip(
                        label: Text(u.satuan),
                        selected: u.satuan == selectedUnit.satuan,
                        onSelected: (_) {
                          setDialogState(() {
                            selectedUnit = u;
                            priceCtrl.text = u
                                .priceForTier(store.activeCustomer.priceTier)
                                .toStringAsFixed(0);
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  readOnly: !store.isAdmin,
                  decoration: InputDecoration(
                    labelText: store.isAdmin
                        ? 'Harga per barang'
                        : 'Harga per barang (Terkunci RBAC)',
                    prefixText: 'Rp ',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: discCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Diskon (%)',
                    helperText: store.isAdmin
                        ? 'Admin bebas menentukan diskon'
                        : 'Batas langsung Kasir: maks ${store.maxAllowedDiscountPercent.toStringAsFixed(0)}% (lebih dari ini butuh approval Admin)',
                    suffixText: '%',
                  ),
                  onChanged: (v) {
                    final parsed = double.tryParse(v) ?? 0;
                    setDialogState(() {
                      needsApproval =
                          !store.isAdmin && parsed > store.maxAllowedDiscountPercent;
                      errMsg = null;
                    });
                  },
                ),
                if (needsApproval) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Alasan Pengajuan Diskon Khusus *',
                      hintText: 'Misal: Promo langganan / kemasan penyok',
                    ),
                  ),
                ],
                if (errMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errMsg!,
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
            if (needsApproval)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade800,
                ),
                icon: const Icon(Icons.approval_rounded, size: 17),
                label: const Text('Ajukan ke Admin'),
                onPressed: () async {
                  final requestedDisc = double.tryParse(discCtrl.text) ?? 0;
                  final res = await store.requestApproval(
                    type: 'DISCOUNT_OVERRIDE',
                    targetId: item.productId,
                    targetRefNo: '${item.namaProduk} (${item.satuan})',
                    requestedValue: requestedDisc,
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
                    setDialogState(() => errMsg = res.message);
                  }
                },
              )
            else
              ElevatedButton(
                onPressed: () {
                  final enteredDisc = double.tryParse(discCtrl.text) ?? 0;
                  if (!store.isAdmin &&
                      enteredDisc > store.maxAllowedDiscountPercent) {
                    setDialogState(() {
                      needsApproval = true;
                      errMsg =
                          'Diskon melebihi batas Kasir (${store.maxAllowedDiscountPercent.toStringAsFixed(0)}%). Isi alasan lalu ajukan ke Admin.';
                    });
                    return;
                  }
                  if (selectedUnit.satuan != item.satuan) {
                    store.updateCartUnit(index, selectedUnit);
                  }
                  store.updateCartItemPriceAndDiscount(
                    index,
                    hargaSatuan: store.isAdmin
                        ? (double.tryParse(priceCtrl.text) ?? item.hargaSatuan)
                        : item.hargaSatuan,
                    discountPercent: enteredDisc,
                  );
                  Navigator.pop(ctx);
                },
                child: const Text('Simpan'),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCartAndPaySheet(
    BuildContext context,
    StoreProvider store,
  ) async {
    if (store.cart.isEmpty) return;
    HapticFeedback.mediumImpact();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Consumer<StoreProvider>(
        builder: (_, st, _) {
          if (st.cart.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Keranjang kosong.',
                textAlign: TextAlign.center,
              ),
            );
          }
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            maxChildSize: 0.92,
            builder: (_, scrollCtrl) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
              child: Column(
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
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Keranjang Belanja',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          st.clearCart();
                          Navigator.pop(ctx);
                        },
                        child: const Text(
                          'Hapus Semua',
                          style: TextStyle(color: AppTheme.primaryRed),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollCtrl,
                      itemCount: st.cart.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final item = st.cart[idx];
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () => _openEditCartItemDialog(
                                      context,
                                      st,
                                      idx,
                                      item,
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.namaProduk,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${AppFormatters.rupiah(item.hargaSatuan)} / ${item.satuan}${item.discountPercent > 0 ? " (-${item.discountPercent.toStringAsFixed(0)}%)" : ""} • Ketuk untuk ubah',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          AppFormatters.rupiah(item.subtotal),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            color: AppTheme.primaryRed,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryRed.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(
                                          Icons.remove_rounded,
                                          size: 18,
                                          color: AppTheme.primaryRed,
                                        ),
                                        onPressed: () {
                                          HapticFeedback.selectionClick();
                                          st.updateCartQty(idx, item.qty - 1);
                                        },
                                      ),
                                      Text(
                                        '${item.qty}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 15,
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(
                                          Icons.add_rounded,
                                          size: 18,
                                          color: AppTheme.primaryRed,
                                        ),
                                        onPressed: () {
                                          HapticFeedback.selectionClick();
                                          st.updateCartQty(idx, item.qty + 1);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryRed.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total (${st.cartTotalQty} barang)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          AppFormatters.rupiah(st.cartTotal),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                            color: AppTheme.primaryRed,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                    icon: const Icon(Icons.payments_rounded),
                    label: const Text('Lanjut ke Pembayaran'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openPaymentDialog(context, st);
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

  Future<void> _openPaymentDialog(
    BuildContext context,
    StoreProvider store,
  ) async {
    if (store.cart.isEmpty) return;
    final total = store.cartTotal;
    String method = 'TUNAI';
    final paidCtrl = TextEditingController(text: total.toStringAsFixed(0));

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final paid = double.tryParse(paidCtrl.text) ?? 0;
          final change = RustPosEngine.calcChange(total, paid);
          return Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              16,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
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
                  'Pembayaran',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: AppTheme.redHeroGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Belanja',
                        style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        AppFormatters.rupiah(total),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ('TUNAI', 'Tunai'),
                    ('TRANSFER', 'Transfer'),
                    ('PIUTANG', 'Kasbon'),
                  ].map((pair) {
                    final selected = method == pair.$1;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ChoiceChip(
                          label: Center(child: Text(pair.$2)),
                          selected: selected,
                          onSelected: (_) {
                            HapticFeedback.selectionClick();
                            setSheetState(() {
                              method = pair.$1;
                              paidCtrl.text = pair.$1 == 'PIUTANG'
                                  ? '0'
                                  : total.toStringAsFixed(0);
                            });
                          },
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: paidCtrl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  decoration: const InputDecoration(
                    labelText: 'Uang Diterima',
                    prefixText: 'Rp ',
                  ),
                  onChanged: (_) => setSheetState(() {}),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    ActionChip(
                      label: const Text('Uang Pas'),
                      onPressed: () => setSheetState(
                        () => paidCtrl.text = total.toStringAsFixed(0),
                      ),
                    ),
                    ActionChip(
                      label: const Text('Rp 50.000'),
                      onPressed: () => setSheetState(() => paidCtrl.text = '50000'),
                    ),
                    ActionChip(
                      label: const Text('Rp 100.000'),
                      onPressed: () => setSheetState(() => paidCtrl.text = '100000'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      change >= 0 ? 'Kembalian' : 'Masuk Kasbon',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    Text(
                      AppFormatters.rupiah(change.abs()),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: change >= 0 ? AppTheme.posGreen : AppTheme.primaryRed,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  icon: const Icon(Icons.check_circle_rounded),
                  label: Text(
                    store.isCheckoutLocked
                        ? 'Mengunci Stok & Memproses...'
                        : 'Selesai & Lihat Struk',
                  ),
                  onPressed: store.isCheckoutLocked
                      ? null
                      : () async {
                          final stockCheck = store.validateCheckoutStock();
                          if (!stockCheck.ok) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(stockCheck.message),
                                  backgroundColor: AppTheme.primaryRed,
                                ),
                              );
                            }
                            return;
                          }
                          HapticFeedback.heavyImpact();
                          final tx = await store.completeSale(
                            paymentMethod: method,
                            paidAmount: paid,
                          );
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          if (!context.mounted) return;
                          await showDialog<void>(
                            context: context,
                            builder: (_) => ReceiptDialog(
                              transaction: tx,
                              branch: store.activeBranch,
                            ),
                          );
                        },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final customer = store.activeCustomer;
    final tier = customer.priceTier;

    final filtered = store.products.where((p) {
      if (_query.trim().isEmpty) return true;
      final q = _query.toLowerCase();
      return p.namaProduk.toLowerCase().contains(q) ||
          p.units.any((u) => u.barcode.toLowerCase().contains(q));
    }).toList();

    return ResponsiveContainer(
      maxWidth: 1120,
      child: Column(
      children: [
        // 1 Simple Clean Header Strip: Pembeli + Opsi Lain
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _openCustomerPicker(context, store),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryRed.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.person_rounded,
                              size: 18,
                              color: AppTheme.primaryRed,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                store.isKasir
                                    ? '${(store.currentUser?.storeName.isNotEmpty ?? false) ? store.currentUser!.storeName : customer.nama} (Harga Reseller)'
                                    : '${customer.nama} (${tier.label})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: AppTheme.primaryRed,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Opsi Lain (Tanggal, Sales, Order, Cetak Ulang)',
                    style: IconButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => _openMoreOptions(context, store),
                    icon: const Icon(Icons.more_vert_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // 1 Big Clear Search / Scan Bar
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                onSubmitted: (_) => _onSearchSubmitted(store),
                decoration: InputDecoration(
                  hintText: 'Cari nama barang atau scan barcode...',
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppTheme.primaryRed,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
              ),
            ],
          ),
        ),

        // Responsive Product Tap Grid (2 cols HP, 3 cols Tablet, 4 cols Laptop)
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      store.products.isEmpty
                          ? 'Belum ada barang di database.\nTambahkan barang terlebih dahulu di menu Barang.'
                          : 'Barang tidak ditemukan',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey, fontSize: 14),
                    ),
                  ),
                )
              : LayoutBuilder(
                  builder: (_, constraints) {
                    final cols = Responsive.productGridColumns(
                      constraints.maxWidth,
                    );
                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                      itemCount: filtered.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        mainAxisExtent: 154,
                      ),
                      itemBuilder: (_, idx) {
                    final prod = filtered[idx];
                    final defaultPrice =
                        store.priceForCurrentAccount(prod.defaultUnit);
                    final qtyInCart = store.cart
                        .where((c) => c.productId == prod.id)
                        .fold<int>(0, (s, c) => s + c.qty);

                    return Card(
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(
                          color: qtyInCart > 0
                              ? AppTheme.primaryRed
                              : Theme.of(context).dividerColor.withValues(alpha: 0.25),
                          width: qtyInCart > 0 ? 1.8 : 1,
                        ),
                      ),
                      child: InkWell(
                        onTap: () => _pickUnitIfMultiple(context, store, prod),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: prod.stockBase > 10
                                          ? AppTheme.posGreen.withValues(alpha: 0.12)
                                          : AppTheme.primaryRed.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Stok ${prod.stockBase}',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: prod.stockBase > 10
                                            ? AppTheme.posGreen
                                            : AppTheme.primaryRed,
                                      ),
                                    ),
                                  ),
                                  if (qtyInCart > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.primaryRed,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        '${qtyInCart}x',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              Text(
                                prod.namaProduk,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  height: 1.25,
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppFormatters.rupiah(defaultPrice),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                      color: AppTheme.primaryRed,
                                    ),
                                  ),
                                  Text(
                                    prod.units.length > 1
                                        ? 'per ${prod.defaultUnit.satuan} • ${prod.units.length} satuan'
                                        : 'per ${prod.defaultUnit.satuan}',
                                    style: TextStyle(
                                      fontSize: 10.5,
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
                );
              },
            ),
        ),

        // Floating Red Checkout Bar (Appears cleanly when cart has items!)
        if (store.cart.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _openCartAndPaySheet(context, store),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    gradient: AppTheme.redHeroGradient,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryRed.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${store.cartTotalQty} Barang',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          AppFormatters.rupiah(store.cartTotal),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const Row(
                        children: [
                          Text(
                            'Bayar',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
    );
  }
}
