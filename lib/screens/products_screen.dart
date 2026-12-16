import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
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
        titlePadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        title: Row(
          children: [
            const Icon(Icons.price_change, color: AppTheme.primaryNavy),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Edit Item Barang',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Nama Barang',
                            style: TextStyle(fontSize: 10.5, color: Colors.black54),
                          ),
                          Text(
                            product.namaProduk,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Chip(
                      label: Text(
                        unit.satuan,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.primaryNavy,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'HARGA JUAL',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: umumCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: '(1) UMUM',
                  prefixText: 'Rp ',
                  fillColor: AppTheme.umumHighlight,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reselerCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: '(2) RESELER',
                  prefixText: 'Rp ',
                  fillColor: AppTheme.reselerHighlight,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: khususCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: '(3) KHUSUS',
                  prefixText: 'Rp ',
                  fillColor: AppTheme.khususHighlight,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('BATAL'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.posGreen),
            onPressed: () async {
              await store.quickUpdateUnitPrice(
                productId: product.id,
                satuan: unit.satuan,
                hargaUmum: double.tryParse(umumCtrl.text) ?? unit.hargaUmum,
                hargaReseler: double.tryParse(reselerCtrl.text) ?? unit.hargaReseler,
                hargaKhusus: double.tryParse(khususCtrl.text) ?? unit.hargaKhusus,
              );
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Harga ${product.namaProduk} (${unit.satuan}) diperbarui',
                    ),
                  ),
                );
              }
            },
            child: const Text('SIMPAN'),
          ),
        ],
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
              backgroundColor: AppTheme.primaryNavy,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Produk Baru'),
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
      body: Column(
        children: [
          // Top Banner matching "Daftar Product" + "Customer Ini Menggunakan Harga: UMUM"
          Container(
            color: Theme.of(context).colorScheme.surface,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: 'Cari kode barcode / nama produk...',
                          prefixIcon: Icon(Icons.search, size: 20),
                        ),
                        onChanged: (v) => setState(() => _searchQuery = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: activeTier == PriceTier.umum
                            ? AppTheme.umumHighlight
                            : activeTier == PriceTier.reseler
                                ? AppTheme.reselerHighlight
                                : AppTheme.khususHighlight,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.cardBorder),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'Harga Aktif',
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            activeTier.label,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.primaryNavy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 32,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: groups.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (_, idx) {
                      final g = groups[idx];
                      final selected = _selectedGroup == g;
                      return ChoiceChip(
                        label: Text(g, style: const TextStyle(fontSize: 11)),
                        selected: selected,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _selectedGroup = g),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // Product List
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('Produk tidak ditemukan'))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 84),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final product = filtered[idx];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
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
                                        Row(
                                          children: [
                                            if (product.flagPenting)
                                              const Padding(
                                                padding: EdgeInsets.only(right: 4),
                                                child: Icon(
                                                  Icons.star,
                                                  size: 15,
                                                  color: AppTheme.accentOrange,
                                                ),
                                              ),
                                            Expanded(
                                              child: Text(
                                                product.namaProduk,
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${product.produkGroup} • Rak ${product.rak} • ${product.supplier}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: product.stockBase > 10
                                          ? const Color(0xFFDCFCE7)
                                          : const Color(0xFFFEE2E2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Stok: ${product.formatStockBreakdown()}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: product.stockBase > 10
                                            ? AppTheme.posGreen
                                            : Colors.red.shade700,
                                      ),
                                    ),
                                  ),
                                  if (store.isAdmin)
                                    PopupMenuButton<String>(
                                      padding: EdgeInsets.zero,
                                      onSelected: (val) {
                                        if (val == 'edit') {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute<void>(
                                              builder: (_) => ProductFormScreen(
                                                existingProduct: product,
                                              ),
                                            ),
                                          );
                                        } else if (val == 'delete') {
                                          store.deleteProduct(product.id);
                                        }
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Text('Edit Produk Lengkap'),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Text(
                                            'Hapus Produk',
                                            style: TextStyle(color: Colors.red),
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),

                              // Multi-unit pricing rows matching screenshot columns:
                              // Kode | Satuan | Isi | (1) UMUM | (2) RESELER | (3) KHUSUS
                              ...product.units.map(
                                (unit) => Container(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppTheme.cardBorder),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${unit.barcode} • ${unit.satuan} (Isi ${unit.isiPacking})',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          if (store.isAdmin) ...[
                                            InkWell(
                                              onTap: () => _showQuickEditPriceDialog(
                                                context,
                                                store,
                                                product,
                                                unit,
                                              ),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 7,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius: BorderRadius.circular(6),
                                                  border: Border.all(color: AppTheme.cardBorder),
                                                ),
                                                child: const Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(Icons.edit, size: 12, color: AppTheme.primaryNavy),
                                                    SizedBox(width: 3),
                                                    Text(
                                                      'Harga',
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight: FontWeight.w700,
                                                        color: AppTheme.primaryNavy,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                          ],
                                          InkWell(
                                            onTap: () {
                                              store.addToCart(product, unit: unit);
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    '${product.namaProduk} (${unit.satuan}) masuk keranjang',
                                                  ),
                                                  action: SnackBarAction(
                                                    label: 'KASIR',
                                                    onPressed: widget.onGoToPos,
                                                  ),
                                                ),
                                              );
                                            },
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppTheme.posGreen,
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.add_shopping_cart, size: 12, color: Colors.white),
                                                  SizedBox(width: 3),
                                                  Text(
                                                    'Jual',
                                                    style: TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.w700,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: _PriceTierBox(
                                              label: '(1) UMUM',
                                              price: unit.hargaUmum,
                                              bgColor: AppTheme.umumHighlight,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: _PriceTierBox(
                                              label: '(2) RESELER',
                                              price: unit.hargaReseler,
                                              bgColor: AppTheme.reselerHighlight,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: _PriceTierBox(
                                              label: '(3) KHUSUS',
                                              price: unit.hargaKhusus,
                                              bgColor: AppTheme.khususHighlight,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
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
    );
  }
}

class _PriceTierBox extends StatelessWidget {
  final String label;
  final double price;
  final Color bgColor;

  const _PriceTierBox({
    required this.label,
    required this.price,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1E293B),
            ),
          ),
          Text(
            AppFormatters.number(price),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }
}
