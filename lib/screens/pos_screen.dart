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
import '../widgets/receipt_dialog.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final TextEditingController _barcodeCtrl = TextEditingController();
  bool? _lastEanValid;

  @override
  void dispose() {
    _barcodeCtrl.dispose();
    super.dispose();
  }

  void _onBarcodeChanged(String val) {
    final trimmed = val.trim();
    if (trimmed.length == 13 && RegExp(r'^\d{13}$').hasMatch(trimmed)) {
      setState(() => _lastEanValid = RustPosEngine.verifyEan13(trimmed));
    } else if (_lastEanValid != null) {
      setState(() => _lastEanValid = null);
    }
  }

  void _handleBarcodeSubmit(StoreProvider store) {
    HapticFeedback.lightImpact();
    final code = _barcodeCtrl.text.trim();
    if (code.isEmpty) {
      _openProductPicker(context, store);
      return;
    }
    final added = store.addByBarcodeOrCode(code);
    if (added) {
      _barcodeCtrl.clear();
      setState(() => _lastEanValid = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Item $code masuk keranjang (Rust Engine)'),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                        color: Colors.grey.shade400,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Cari Produk',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryRed.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Harga: ${tier.label}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.primaryRed,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      autofocus: true,
                      controller: TextEditingController(text: query)
                        ..selection = TextSelection.collapsed(
                          offset: query.length,
                        ),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search_rounded),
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
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          prod.namaProduk,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        'Stok: ${prod.formatStockBreakdown()}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: prod.stockBase > 10
                                              ? AppTheme.posGreen
                                              : AppTheme.primaryRed,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: prod.units.map((unit) {
                                      final price = unit.priceForTier(tier);
                                      return ActionChip(
                                        label: Text(
                                          '${unit.satuan} (${unit.isiPacking}) • ${AppFormatters.rupiah(price)}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        avatar: const Icon(
                                          Icons.add_shopping_cart_rounded,
                                          size: 15,
                                          color: AppTheme.primaryRed,
                                        ),
                                        onPressed: () {
                                          HapticFeedback.lightImpact();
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
                  'Belum ada order masuk.',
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
                      '${ord.orderNo} • ${ord.customerName}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: Text(
                      '${ord.items.length} item • ${AppFormatters.rupiah(ord.total)} (${ord.status})',
                    ),
                    trailing: ElevatedButton(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        store.loadOrderToCart(ord);
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Order ${ord.orderNo} dimuat ke kasir'),
                          ),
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
          title: Text(
            item.namaProduk,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Ganti Satuan',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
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
                  hargaSatuan:
                      double.tryParse(priceCtrl.text) ?? item.hargaSatuan,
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

  Future<void> _openPaymentDialog(
    BuildContext context,
    StoreProvider store,
  ) async {
    if (store.cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Keranjang belanja masih kosong')),
      );
      return;
    }

    HapticFeedback.mediumImpact();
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
                const Row(
                  children: [
                    Icon(Icons.payments_rounded, color: AppTheme.primaryRed),
                    SizedBox(width: 8),
                    Text(
                      'SIMPAN / PAYMENT',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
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
                        'TOTAL TAGIHAN',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Colors.white70,
                        ),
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
                  children: ['TUNAI', 'TRANSFER', 'PIUTANG'].map((m) {
                    final selected = method == m;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ChoiceChip(
                          label: Center(child: Text(m)),
                          selected: selected,
                          onSelected: (_) {
                            HapticFeedback.selectionClick();
                            setSheetState(() {
                              method = m;
                              paidCtrl.text =
                                  m == 'PIUTANG' ? '0' : total.toStringAsFixed(0);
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
                      onPressed: () =>
                          setSheetState(() => paidCtrl.text = '50000'),
                    ),
                    ActionChip(
                      label: const Text('100.000'),
                      onPressed: () =>
                          setSheetState(() => paidCtrl.text = '100000'),
                    ),
                    ActionChip(
                      label: const Text('200.000'),
                      onPressed: () =>
                          setSheetState(() => paidCtrl.text = '200000'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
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
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: change >= 0
                            ? AppTheme.posGreen
                            : AppTheme.primaryRed,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryRed,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.check_circle_rounded),
                  label: const Text('PROSES & CETAK STRUK'),
                  onPressed: () async {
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
    final branch = store.activeBranch;
    final isDark = store.isDarkMode;
    final quickProducts = store.products.take(6).toList();

    return Column(
      children: [
        // Sleek Red Gradient POS Header
        Container(
          decoration: BoxDecoration(
            gradient: isDark
                ? AppTheme.darkRedHeroGradient
                : AppTheme.redHeroGradient,
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(22),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              branch.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.bolt_rounded,
                                    size: 11,
                                    color: Color(0xFFFDE047),
                                  ),
                                  Text(
                                    'Rust',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Text(
                          branch.address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'ITEM: ${store.cartItemCount} (${store.cartTotalQty} qty)',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryRed,
                          ),
                        ),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: store.cartTotal),
                          duration: const Duration(milliseconds: 300),
                          builder: (_, val, _) => Text(
                            AppFormatters.rupiah(val),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Compact Interactive Metadata Chips (Date, Sales, Customer)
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_today_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                AppFormatters.dateShort(
                                  store.posTransactionDate,
                                ),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          isDense: true,
                          dropdownColor: const Color(0xFF2B1014),
                          iconEnabledColor: Colors.white,
                          value: store.selectedSalesName,
                          items: SeedData.salesList
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(
                                    'Sales: $s',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    isDense: true,
                    dropdownColor: const Color(0xFF2B1014),
                    iconEnabledColor: Colors.white,
                    value: customer.id,
                    items: store.customers
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(
                              'Customer: ${c.nama} [${c.priceTier.label}]${c.piutang > 0 ? " • Piutang ${AppFormatters.number(c.piutang)}" : ""}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (id) {
                      if (id != null) {
                        HapticFeedback.selectionClick();
                        store.setActiveCustomer(id);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),

        // Barcode Input + Rust EAN-13 Validator + Quick Actions
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _barcodeCtrl,
                  onChanged: _onBarcodeChanged,
                  decoration: InputDecoration(
                    hintText: 'Scan / Ketik Barcode atau Nama...',
                    prefixIcon: const Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 20,
                      color: AppTheme.primaryRed,
                    ),
                    suffixIcon: _lastEanValid != null
                        ? Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Icon(
                              _lastEanValid!
                                  ? Icons.verified_rounded
                                  : Icons.info_outline_rounded,
                              color: _lastEanValid!
                                  ? AppTheme.posGreen
                                  : Colors.orange,
                              size: 20,
                            ),
                          )
                        : IconButton(
                            icon: const Icon(Icons.search_rounded),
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
                  backgroundColor: AppTheme.primaryRed,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                tooltip: 'Cari Produk',
                onPressed: () => _openProductPicker(context, store),
                icon: const Icon(
                  Icons.add_shopping_cart_rounded,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                style: IconButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                tooltip: 'Cari Order Customer',
                onPressed: () => _openOrderPicker(context, store),
                icon: Badge(
                  isLabelVisible: store.orders.any((o) => o.status == 'PENDING'),
                  backgroundColor: AppTheme.primaryRed,
                  label: Text(
                    '${store.orders.where((o) => o.status == 'PENDING').length}',
                  ),
                  child: const Icon(Icons.receipt_long_rounded),
                ),
              ),
            ],
          ),
        ),

        // 1-Tap Quick-Add Popular Products Strip (Interactive!)
        if (quickProducts.isNotEmpty)
          SizedBox(
            height: 36,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              itemCount: quickProducts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, idx) {
                final p = quickProducts[idx];
                return ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(
                    Icons.add_circle_rounded,
                    size: 15,
                    color: AppTheme.primaryRed,
                  ),
                  label: Text(
                    p.namaProduk,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    store.addToCart(p);
                  },
                );
              },
            ),
          ),

        // Cart List with Swipe-to-Delete
        Expanded(
          child: store.cart.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryRed.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.point_of_sale_rounded,
                            size: 40,
                            color: AppTheme.primaryRed,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Keranjang Kasir Siap',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Ketuk produk cepat di atas, scan barcode, atau tekan Cari Produk.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () => _openProductPicker(context, store),
                          icon: const Icon(Icons.search_rounded),
                          label: const Text('Cari Produk Sekarang'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  itemCount: store.cart.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final item = store.cart[idx];
                    return Dismissible(
                      key: ValueKey('${item.productId}-${item.satuan}-$idx'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 18),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryRed,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.white,
                        ),
                      ),
                      onDismissed: (_) {
                        HapticFeedback.mediumImpact();
                        store.removeCartItem(idx);
                      },
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.namaProduk,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13.5,
                                          ),
                                        ),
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
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 19,
                                      color: AppTheme.primaryRed,
                                    ),
                                    onPressed: () {
                                      HapticFeedback.lightImpact();
                                      store.removeCartItem(idx);
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      color: AppTheme.primaryRed.withValues(
                                        alpha: 0.08,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            store.updateCartQty(
                                              idx,
                                              item.qty - 1,
                                            );
                                          },
                                          child: const Padding(
                                            padding: EdgeInsets.all(6),
                                            child: Icon(
                                              Icons.remove_rounded,
                                              size: 16,
                                              color: AppTheme.primaryRed,
                                            ),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          child: Text(
                                            '${item.qty}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                        InkWell(
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            store.updateCartQty(
                                              idx,
                                              item.qty + 1,
                                            );
                                          },
                                          child: const Padding(
                                            padding: EdgeInsets.all(6),
                                            child: Icon(
                                              Icons.add_rounded,
                                              size: 16,
                                              color: AppTheme.primaryRed,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  InkWell(
                                    onTap: () => _openEditCartItemDialog(
                                      context,
                                      store,
                                      idx,
                                      item,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.primaryRed.withValues(
                                          alpha: 0.08,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${item.satuan} @ ${AppFormatters.number(item.hargaSatuan)}',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.primaryRed,
                                            ),
                                          ),
                                          if (item.discountPercent > 0)
                                            Text(
                                              ' -${item.discountPercent.toStringAsFixed(0)}%',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w900,
                                                color: AppTheme.posGreen,
                                              ),
                                            ),
                                          const SizedBox(width: 3),
                                          const Icon(
                                            Icons.edit_rounded,
                                            size: 12,
                                            color: AppTheme.primaryRed,
                                          ),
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
                                      color: AppTheme.primaryRed,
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
        ),

        // Modern Sticky Bottom Payment Bar
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
            color: isDark ? AppTheme.darkCardBg : Colors.white,
            border: Border(
              top: BorderSide(
                color: isDark ? AppTheme.darkCardBorder : AppTheme.cardBorder,
              ),
            ),
          ),
          child: Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Baru'),
                onPressed: store.cart.isEmpty
                    ? null
                    : () {
                        HapticFeedback.lightImpact();
                        store.clearCart();
                      },
              ),
              const SizedBox(width: 6),
              if (store.sales.isNotEmpty)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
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
                  child: const Icon(Icons.print_rounded, size: 20),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryRed,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  icon: const Icon(Icons.payments_rounded),
                  label: Text(
                    'BAYAR (${AppFormatters.number(store.cartTotal)})',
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
