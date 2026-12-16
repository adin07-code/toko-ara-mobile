import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/product.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/responsive.dart';
import 'product_form_screen.dart';

class ProductsScreen extends StatefulWidget {
  final VoidCallback onGoToPos;

  const ProductsScreen({super.key, required this.onGoToPos});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  String _searchQuery = '';
  String _selectedGroup = 'SEMUA';

  Future<void> _showQuickEditPriceDialog(
    BuildContext context,
    StoreProvider store,
    Product product,
    ProductUnit unit,
  ) async {
    final umumCtrl = TextEditingController(
      text: unit.hargaUmum.toStringAsFixed(0),
    );
    final reselerCtrl = TextEditingController(
      text: unit.hargaReseler.toStringAsFixed(0),
    );
    final khususCtrl = TextEditingController(
      text: unit.hargaKhusus.toStringAsFixed(0),
    );

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Ubah Harga (${unit.satuan})',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                product.namaProduk,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: umumCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Harga Umum',
                  prefixText: 'Rp ',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reselerCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Harga Reseller',
                  prefixText: 'Rp ',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: khususCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Harga Khusus / Grosir',
                  prefixText: 'Rp ',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              await store.quickUpdateUnitPrice(
                productId: product.id,
                satuan: unit.satuan,
                hargaUmum: double.tryParse(umumCtrl.text) ?? unit.hargaUmum,
                hargaReseler:
                    double.tryParse(reselerCtrl.text) ?? unit.hargaReseler,
                hargaKhusus:
                    double.tryParse(khususCtrl.text) ?? unit.hargaKhusus,
              );
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Harga barang berhasil disimpan')),
                );
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _openProductDetailSheet(
    BuildContext context,
    StoreProvider store,
    Product product,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        child: SingleChildScrollView(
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
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.namaProduk,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${product.produkGroup} • Stok: ${product.formatStockBreakdown()}',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (store.isAdmin)
                    IconButton(
                      tooltip: 'Edit Barang Lengkap',
                      icon: const Icon(Icons.edit_note_rounded, color: AppTheme.primaryRed),
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => ProductFormScreen(
                              existingProduct: product,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Daftar Harga & Satuan',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              ...product.units.map(
                (unit) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${unit.satuan} (Isi ${unit.isiPacking})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            if (store.isAdmin)
                              TextButton.icon(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  _showQuickEditPriceDialog(
                                    context,
                                    store,
                                    product,
                                    unit,
                                  );
                                },
                                icon: const Icon(Icons.edit_rounded, size: 15),
                                label: const Text('Ubah Harga'),
                              ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                              onPressed: () {
                                HapticFeedback.lightImpact();
                                store.addToCart(product, unit: unit);
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '${product.namaProduk} (${unit.satuan}) masuk kasir',
                                    ),
                                    action: SnackBarAction(
                                      label: 'Buka Kasir',
                                      onPressed: widget.onGoToPos,
                                    ),
                                  ),
                                );
                              },
                              child: const Text('+ Jual'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 14,
                          runSpacing: 8,
                          children: [
                            _SimplePriceItem(
                              label: 'Pelanggan Biasa',
                              value: unit.hargaUmum,
                            ),
                            _SimplePriceItem(
                              label: 'Member Biasa',
                              value: unit.priceForMemberTier(MemberTier.biasa),
                            ),
                            _SimplePriceItem(
                              label: 'Bronze',
                              value: unit.priceForMemberTier(MemberTier.bronze),
                            ),
                            _SimplePriceItem(
                              label: 'Silver',
                              value: unit.priceForMemberTier(MemberTier.silver),
                            ),
                            _SimplePriceItem(
                              label: 'Gold',
                              value: unit.priceForMemberTier(MemberTier.gold),
                            ),
                            _SimplePriceItem(
                              label: 'Platinum',
                              value: unit.priceForMemberTier(MemberTier.platinum),
                            ),
                            _SimplePriceItem(
                              label: 'Reseller (Termurah)',
                              value: unit.lowestResellerPrice,
                              highlight: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (store.isAdmin) ...[
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const Text('Hapus Barang Ini'),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await store.deleteProduct(product.id);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('${product.namaProduk} dihapus'),
                        ),
                      );
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final activeTier = store.activeCustomer.priceTier;
    final groups = [
      'SEMUA',
      ...{for (final p in store.products) p.produkGroup},
    ];

    final filtered = store.products.where((p) {
      final matchesGroup =
          _selectedGroup == 'SEMUA' || p.produkGroup == _selectedGroup;
      if (!matchesGroup) return false;
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return p.namaProduk.toLowerCase().contains(q) ||
          p.namaLain.toLowerCase().contains(q) ||
          p.units.any((u) => u.barcode.toLowerCase().contains(q));
    }).toList();

    return Scaffold(
      floatingActionButton: store.isAdmin
          ? FloatingActionButton.extended(
              backgroundColor: AppTheme.primaryRed,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah Barang'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const ProductFormScreen(),
                  ),
                );
              },
            )
          : null,
      body: ResponsiveContainer(
        maxWidth: 1120,
        child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Cari nama barang atau barcode...',
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: AppTheme.primaryRed,
                    ),
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: groups.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (_, idx) {
                      final g = groups[idx];
                      return ChoiceChip(
                        label: Text(g, style: const TextStyle(fontSize: 11.5)),
                        selected: _selectedGroup == g,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedGroup = g);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        store.products.isEmpty
                            ? 'Belum ada barang di database.\nTekan "+ Tambah Barang" untuk mulai menambahkan produk.'
                            : 'Barang tidak ditemukan',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                : LayoutBuilder(
                    builder: (_, constraints) {
                      final wideGrid = constraints.maxWidth >= 720;
                      if (wideGrid) {
                        return GridView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 84),
                          itemCount: filtered.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            mainAxisExtent: 124,
                          ),
                          itemBuilder: (_, idx) => _buildProductCard(
                            context,
                            store,
                            filtered[idx],
                            activeTier,
                          ),
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 84),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) => _buildProductCard(
                          context,
                          store,
                          filtered[idx],
                          activeTier,
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildProductCard(
    BuildContext context,
    StoreProvider store,
    Product product,
    PriceTier activeTier,
  ) {
    final mainUnit = product.defaultUnit;
    final mainPrice = store.priceForCurrentAccount(mainUnit);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openProductDetailSheet(context, store, product),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      product.namaProduk,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          AppFormatters.rupiah(mainPrice),
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.primaryRed,
                          ),
                        ),
                        Text(
                          ' / ${mainUnit.satuan}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          'Stok: ${product.formatStockBreakdown()}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: product.stockBase > 10
                                ? AppTheme.posGreen
                                : AppTheme.primaryRed,
                          ),
                        ),
                        if (product.units.length > 1)
                          Text(
                            '• ${product.units.length} pilihan satuan',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.grey.shade600,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  store.addToCart(product, unit: mainUnit);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '${product.namaProduk} masuk ke Kasir',
                      ),
                      action: SnackBarAction(
                        label: 'Buka Kasir',
                        onPressed: widget.onGoToPos,
                      ),
                    ),
                  );
                },
                child: const Text('+ Jual'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SimplePriceItem extends StatelessWidget {
  final String label;
  final double value;
  final bool highlight;

  const _SimplePriceItem({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            color: highlight ? AppTheme.posGreen : Colors.grey.shade600,
            fontWeight: highlight ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
        Text(
          AppFormatters.rupiah(value),
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
            color: highlight ? AppTheme.posGreen : null,
          ),
        ),
      ],
    );
  }
}
