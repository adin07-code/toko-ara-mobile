import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/seed_data.dart';
import '../models/product.dart';
import '../models/transaction.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/receipt_dialog.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final TextEditingController _barcodeCtrl = TextEditingController();

  @override
  void dispose() {
    _barcodeCtrl.dispose();
    super.dispose();
  }

  void _handleBarcodeSubmit(StoreProvider store) {
    final code = _barcodeCtrl.text.trim();
    if (code.isEmpty) {
      _openProductPicker(context, store);
      return;
    }
    final added = store.addByBarcodeOrCode(code);
    if (added) {
      _barcodeCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Item $code ditambahkan ke keranjang'),
          duration: const Duration(milliseconds: 900),
        ),
      );
    } else {
      _openProductPicker(context, store, initialQuery: code);
    }
  }

  Future<void> _openProductPicker(
    BuildContext context,
    StoreProvider store, {
    String initialQuery = '',
  }) async {
    String query = initialQuery;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final tier = store.activeCustomer.priceTier;
            final filtered = store.products.where((p) {
              if (query.isEmpty) return true;
              final q = query.toLowerCase();
              return p.namaProduk.toLowerCase().contains(q) ||
                  p.units.any((u) => u.barcode.toLowerCase().contains(q));
            }).toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.85,
              maxChildSize: 0.95,
              builder: (_, scrollCtrl) => Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Cari Produk',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: tier == PriceTier.umum
                                ? AppTheme.umumHighlight
                                : tier == PriceTier.reseler
                                    ? AppTheme.reselerHighlight
                                    : AppTheme.khususHighlight,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Harga: ${tier.label}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      autofocus: true,
                      controller: TextEditingController(text: query)
                        ..selection = TextSelection.collapsed(offset: query.length),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Ketik kode barcode atau nama produk...',
                      ),
                      onChanged: (v) => setModalState(() => query = v),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView.separated(
                        controller: scrollCtrl,
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final prod = filtered[idx];
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          prod.namaProduk,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        'Stok: ${prod.formatStockBreakdown()}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: prod.stockBase > 10
                                              ? AppTheme.posGreen
                                              : Colors.red.shade700,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: prod.units.map((unit) {
                                      final price = unit.priceForTier(tier);
                                      return ActionChip(
                                        backgroundColor: const Color(0xFFF1F5F9),
                                        label: Text(
                                          '${unit.satuan} (Isi ${unit.isiPacking}) • ${AppFormatters.rupiah(price)}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        avatar: const Icon(Icons.add_shopping_cart, size: 15),
                                        onPressed: () {
                                          store.addToCart(prod, unit: unit);
                                          Navigator.pop(ctx);
                                        },
                                      );
                                    }).toList(),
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
        );
      },
    );
  }

  Future<void> _openOrderPicker(BuildContext context, StoreProvider store) async {
    final pendingOrders =
        store.orders.where((o) => o.status != 'SELESAI').toList();
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Cari Order Customer / Online',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (pendingOrders.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  '<No data to display>\nBelum ada order masuk.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54),
                ),
              )
            else
              ...pendingOrders.map(
                (ord) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      '${ord.orderNo} • ${ord.customerName}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    subtitle: Text(
                      '${ord.items.length} item • ${AppFormatters.rupiah(ord.total)} (${ord.status})',
                    ),
                    trailing: ElevatedButton(
                      onPressed: () {
                        store.loadOrderToCart(ord);
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Order ${ord.orderNo} dimuat ke kasir')),
                        );
                      },
                      child: const Text('Muat'),
                    ),
                  ),
                ),
              ),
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

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(item.namaProduk, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Ganti Satuan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: product.units.map((u) {
                  final active = u.satuan == selectedUnit.satuan;
                  return ChoiceChip(
                    label: Text('${u.satuan} (${u.isiPacking})'),
                    selected: active,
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
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Rubah Harga @ (Rp)',
                  prefixText: 'Rp ',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: discCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Disc 1 (%)',
                  suffixText: '%',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('BATAL'),
            ),
            ElevatedButton(
              onPressed: () {
                if (selectedUnit.satuan != item.satuan) {
                  store.updateCartUnit(index, selectedUnit);
                }
                store.updateCartItemPriceAndDiscount(
                  index,
                  hargaSatuan: double.tryParse(priceCtrl.text) ?? item.hargaSatuan,
                  discountPercent: double.tryParse(discCtrl.text) ?? 0,
                );
                Navigator.pop(ctx);
              },
              child: const Text('SIMPAN'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPaymentDialog(BuildContext context, StoreProvider store) async {
    if (store.cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Keranjang belanja masih kosong')),
      );
      return;
    }

    final total = store.cartTotal;
    String method = 'TUNAI';
    final paidCtrl = TextEditingController(text: total.toStringAsFixed(0));

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final paid = double.tryParse(paidCtrl.text) ?? 0;
          final change = paid - total;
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
                  'SIMPAN / PAYMENT',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primaryNavy,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.posGreen.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'TOTAL TAGIHAN',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        AppFormatters.rupiah(total),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.posGreen,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Metode Pembayaran',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Row(
                  children: ['TUNAI', 'TRANSFER', 'PIUTANG'].map((m) {
                    final selected = method == m;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ChoiceChip(
                          label: Center(child: Text(m)),
                          selected: selected,
                          onSelected: (_) {
                            setSheetState(() {
                              method = m;
                              if (m == 'PIUTANG') {
                                paidCtrl.text = '0';
                              } else {
                                paidCtrl.text = total.toStringAsFixed(0);
                              }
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
                  decoration: const InputDecoration(
                    labelText: 'Nominal Bayar (Rp)',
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
                      label: const Text('50.000'),
                      onPressed: () => setSheetState(() => paidCtrl.text = '50000'),
                    ),
                    ActionChip(
                      label: const Text('100.000'),
                      onPressed: () => setSheetState(() => paidCtrl.text = '100000'),
                    ),
                    ActionChip(
                      label: const Text('200.000'),
                      onPressed: () => setSheetState(() => paidCtrl.text = '200000'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      change >= 0 ? 'Kembalian' : 'Sisa Masuk Piutang',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      AppFormatters.rupiah(change.abs()),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: change >= 0 ? AppTheme.posGreen : Colors.red.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.posGreen,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('PROSES & CETAK STRUK'),
                  onPressed: () async {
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
    final branch = store.activeBranch;

    return Column(
      children: [
        // Top POS Header matching TOKO ARA 1 + ITEM + Big Green Rp Total
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryNavy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.shopping_cart_checkout,
                  color: AppTheme.primaryNavy,
                  size: 24,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      branch.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: AppTheme.posOrange,
                      ),
                    ),
                    Text(
                      branch.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.posGreen.withValues(alpha: 0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'ITEM: ${store.cartItemCount} (${store.cartTotalQty} qty)',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.posOrange,
                      ),
                    ),
                    Text(
                      AppFormatters.rupiah(store.cartTotal),
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.posGreen,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Orange Info Bar matching GSI POS Header
        Container(
          color: AppTheme.posOrange,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: store.posTransactionDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                        );
                        if (picked != null) store.setPosDate(picked);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today, size: 13, color: AppTheme.primaryNavy),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                AppFormatters.dateIndoFull(store.posTransactionDate),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          isDense: true,
                          value: store.selectedSalesName,
                          items: SeedData.salesList
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(
                                    'Sales: $s',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) store.setSalesPerson(v);
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          isDense: true,
                          value: customer.id,
                          items: store.customers
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c.id,
                                  child: Text(
                                    'Cust: ${c.nama} [${c.priceTier.label}]',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (id) {
                            if (id != null) store.setActiveCustomer(id);
                          },
                        ),
                      ),
                    ),
                  ),
                  if (customer.piutang > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Piutang: ${AppFormatters.number(customer.piutang)}',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.red.shade800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),

        // Barcode Key-In + Cari Produk + Cari Order
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _barcodeCtrl,
                  decoration: InputDecoration(
                    hintText: 'KEY IN Barcode / Nama Produk...',
                    prefixIcon: const Icon(Icons.qr_code_scanner, size: 20),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.search),
                      tooltip: 'Cari Produk',
                      onPressed: () => _handleBarcodeSubmit(store),
                    ),
                  ),
                  onSubmitted: (_) => _handleBarcodeSubmit(store),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: AppTheme.primaryNavy,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                tooltip: 'Cari Produk',
                onPressed: () => _openProductPicker(context, store),
                icon: const Icon(Icons.add_shopping_cart, color: Colors.white),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                style: IconButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                tooltip: 'Cari Order Customer',
                onPressed: () => _openOrderPicker(context, store),
                icon: Badge(
                  isLabelVisible: store.orders.any((o) => o.status == 'PENDING'),
                  label: Text(
                    '${store.orders.where((o) => o.status == 'PENDING').length}',
                  ),
                  child: const Icon(Icons.receipt_outlined),
                ),
              ),
            ],
          ),
        ),

        // Cart List
        Expanded(
          child: store.cart.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.point_of_sale_outlined,
                          size: 48,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Belum ada item transaksi',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Ketik barcode atau tekan tombol + untuk memilih barang dari Daftar Produk.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () => _openProductPicker(context, store),
                          icon: const Icon(Icons.search),
                          label: const Text('Cari Produk Sekarang'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  itemCount: store.cart.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final item = store.cart[idx];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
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
                                        '${item.cabang} • ${item.barcode}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(Icons.delete_outline, color: Colors.red.shade600, size: 20),
                                  onPressed: () => store.removeCartItem(idx),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                // Qty Stepper
                                Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(color: AppTheme.cardBorder),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      InkWell(
                                        onTap: () => store.updateCartQty(idx, item.qty - 1),
                                        child: const Padding(
                                          padding: EdgeInsets.all(6),
                                          child: Icon(Icons.remove, size: 16),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 10),
                                        child: Text(
                                          '${item.qty}',
                                          style: const TextStyle(fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () => store.updateCartQty(idx, item.qty + 1),
                                        child: const Padding(
                                          padding: EdgeInsets.all(6),
                                          child: Icon(Icons.add, size: 16),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                InkWell(
                                  onTap: () => _openEditCartItemDialog(context, store, idx, item),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEFF6FF),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.blue.shade200),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '${item.satuan} @ ${AppFormatters.number(item.hargaSatuan)}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.primaryNavy,
                                          ),
                                        ),
                                        if (item.discountPercent > 0)
                                          Text(
                                            ' -${item.discountPercent.toStringAsFixed(0)}%',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.red.shade700,
                                            ),
                                          ),
                                        const SizedBox(width: 3),
                                        const Icon(Icons.edit, size: 12, color: AppTheme.primaryNavy),
                                      ],
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  AppFormatters.rupiah(item.subtotal),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14,
                                    color: AppTheme.posGreen,
                                  ),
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

        // Bottom Sticky POS Action Bar
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppTheme.cardBorder)),
          ),
          child: Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade200),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Baru'),
                onPressed: store.cart.isEmpty
                    ? null
                    : () {
                        store.clearCart();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Transaksi baru dimulai')),
                        );
                      },
              ),
              const SizedBox(width: 8),
              if (store.sales.isNotEmpty)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  ),
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => ReceiptDialog(
                        transaction: store.sales.first,
                        branch: store.activeBranch,
                      ),
                    );
                  },
                  child: const Icon(Icons.print_outlined, size: 20),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.posGreen,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  icon: const Icon(Icons.payments_outlined),
                  label: Text(
                    'SIMPAN / PAYMENT (${AppFormatters.number(store.cartTotal)})',
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: () => _openPaymentDialog(context, store),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
