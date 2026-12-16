import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class CustomerPortalScreen extends StatefulWidget {
  const CustomerPortalScreen({super.key});

  @override
  State<CustomerPortalScreen> createState() => _CustomerPortalScreenState();
}

class _CustomerPortalScreenState extends State<CustomerPortalScreen> {
  int _tabIndex = 0;
  String _search = '';
  String _selectedGroup = 'SEMUA';

  Color _levelBadgeColor(PriceTier tier) {
    switch (tier) {
      case PriceTier.umum:
        return const Color(0xFF2563EB);
      case PriceTier.reseler:
        return const Color(0xFFD97706);
      case PriceTier.khusus:
        return const Color(0xFF7C3AED);
    }
  }

  String _levelDescription(PriceTier tier) {
    switch (tier) {
      case PriceTier.umum:
        return 'Level Reguler • Harga Eceran TokoAra';
      case PriceTier.reseler:
        return 'Level Reseller • Harga Khusus Mitra Warung';
      case PriceTier.khusus:
        return 'Level VIP Khusus • Harga Grosir Terbaik';
    }
  }

  Future<void> _pickProductUnit(
    BuildContext context,
    StoreProvider store,
    Product product,
  ) async {
    HapticFeedback.lightImpact();
    final tier = store.activeCustomerLevel;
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
              'Pilih satuan (Harga ${tier.label}):',
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            ...product.units.map((u) {
              final levelPrice = u.priceForTier(tier);
              final showStrike = tier != PriceTier.umum && u.hargaUmum > levelPrice;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    '1 ${u.satuan} (Isi ${u.isiPacking})',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Row(
                    children: [
                      Text(
                        AppFormatters.rupiah(levelPrice),
                        style: const TextStyle(
                          color: AppTheme.primaryRed,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                      if (showStrike) ...[
                        const SizedBox(width: 6),
                        Text(
                          AppFormatters.rupiah(u.hargaUmum),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Colors.grey,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ],
                    ],
                  ),
                  trailing: ElevatedButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      store.addToCart(product, unit: u);
                      Navigator.pop(ctx);
                    },
                    child: const Text('+ Beli'),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _openCustomerCartSheet(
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
              child: Text('Keranjang belanja kosong.', textAlign: TextAlign.center),
            );
          }
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            maxChildSize: 0.9,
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
                  const Text(
                    'Keranjang Pesanan Anda',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.separated(
                      controller: scrollCtrl,
                      itemCount: st.cart.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final item = st.cart[idx];
                        return Card(
                          child: ListTile(
                            title: Text(
                              item.namaProduk,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: Text(
                              '${AppFormatters.rupiah(item.hargaSatuan)} / ${item.satuan} • Subtotal ${AppFormatters.rupiah(item.subtotal)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.remove_circle_outline, color: AppTheme.primaryRed),
                                  onPressed: () => st.updateCartQty(idx, item.qty - 1),
                                ),
                                Text(
                                  '${item.qty}',
                                  style: const TextStyle(fontWeight: FontWeight.w900),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.add_circle_outline, color: AppTheme.primaryRed),
                                  onPressed: () => st.updateCartQty(idx, item.qty + 1),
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
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          AppFormatters.rupiah(st.cartTotal),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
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
                    icon: const Icon(Icons.send_rounded),
                    label: const Text('Kirim Pesanan ke TokoAra'),
                    onPressed: () async {
                      HapticFeedback.heavyImpact();
                      final order = await st.submitCustomerSelfOrder();
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      setState(() => _tabIndex = 1);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Pesanan ${order.orderNo} terkirim ke kasir TokoAra!',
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final user = store.currentUser!;
    final tier = store.activeCustomerLevel;
    final isDark = store.isDarkMode;
    final badgeColor = _levelBadgeColor(tier);

    final pages = [
      _buildShopTab(context, store, tier, badgeColor),
      _buildOrdersTab(store),
      _buildProfileTab(context, store, tier, badgeColor),
    ];

    return Scaffold(
      appBar: AppBar(
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: isDark
                ? AppTheme.darkRedHeroGradient
                : AppTheme.redHeroGradient,
          ),
        ),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white30, width: 1.2),
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/logo_gsi.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('TokoAra', style: TextStyle(fontWeight: FontWeight.w900)),
                  Text(
                    '${user.fullName} • Level ${tier.label}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
            icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
            onPressed: () => store.toggleDarkMode(),
          ),
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => store.logout(),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: pages,
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: isDark ? AppTheme.darkCardBg : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isDark ? AppTheme.darkCardBorder : AppTheme.cardBorder,
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryRed.withValues(alpha: 0.12),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              _CustomerNavButton(
                icon: Icons.storefront_outlined,
                activeIcon: Icons.storefront_rounded,
                label: 'Belanja',
                selected: _tabIndex == 0,
                badge: store.cartItemCount,
                onTap: () => setState(() => _tabIndex = 0),
              ),
              _CustomerNavButton(
                icon: Icons.receipt_long_outlined,
                activeIcon: Icons.receipt_long_rounded,
                label: 'Pesanan Saya',
                selected: _tabIndex == 1,
                onTap: () => setState(() => _tabIndex = 1),
              ),
              _CustomerNavButton(
                icon: Icons.person_outline_rounded,
                activeIcon: Icons.person_rounded,
                label: 'Member',
                selected: _tabIndex == 2,
                onTap: () => setState(() => _tabIndex = 2),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShopTab(
    BuildContext context,
    StoreProvider store,
    PriceTier tier,
    Color badgeColor,
  ) {
    final groups = [
      'SEMUA',
      ...{for (final p in store.products) p.produkGroup},
    ];
    final filtered = store.products.where((p) {
      if (_selectedGroup != 'SEMUA' && p.produkGroup != _selectedGroup) {
        return false;
      }
      if (_search.trim().isEmpty) return true;
      return p.namaProduk.toLowerCase().contains(_search.toLowerCase());
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            children: [
              // Member Level Banner
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.workspace_premium_rounded, color: badgeColor, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Member Level ${tier.label}',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13.5,
                              color: badgeColor,
                            ),
                          ),
                          Text(
                            _levelDescription(tier),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Cari barang kebutuhan Anda...',
                  prefixIcon: Icon(Icons.search_rounded, color: AppTheme.primaryRed),
                ),
                onChanged: (v) => setState(() => _search = v),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: groups.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, idx) {
                    final g = groups[idx];
                    return ChoiceChip(
                      label: Text(g, style: const TextStyle(fontSize: 11)),
                      selected: _selectedGroup == g,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _selectedGroup = g),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
            itemCount: filtered.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.98,
            ),
            itemBuilder: (_, idx) {
              final prod = filtered[idx];
              final unit = prod.defaultUnit;
              final price = unit.priceForTier(tier);
              final showStrike = tier != PriceTier.umum && unit.hargaUmum > price;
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
                  onTap: () => _pickProductUnit(context, store, prod),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              prod.stockBase > 0 ? 'Tersedia' : 'Habis',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: prod.stockBase > 0
                                    ? AppTheme.posGreen
                                    : AppTheme.primaryRed,
                              ),
                            ),
                            if (qtyInCart > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryRed,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '${qtyInCart}x',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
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
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showStrike)
                              Text(
                                AppFormatters.rupiah(unit.hargaUmum),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: Colors.grey,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            Text(
                              AppFormatters.rupiah(price),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                color: AppTheme.primaryRed,
                              ),
                            ),
                            Text(
                              'per ${unit.satuan}${prod.units.length > 1 ? " • ${prod.units.length} satuan" : ""}',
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
          ),
        ),
        if (store.cart.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: InkWell(
              onTap: () => _openCustomerCartSheet(context, store),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  gradient: AppTheme.redHeroGradient,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                    const Text(
                      'Pesan →',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildOrdersTab(StoreProvider store) {
    final custId = store.activeCustomer.id;
    final myOrders = store.orders
        .where((o) => o.customerId == custId)
        .toList();

    if (myOrders.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Belum ada pesanan.\nPilih barang di tab Belanja lalu kirim pesanan ke TokoAra.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: myOrders.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final ord = myOrders[idx];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ord.orderNo,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        ord.status,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  AppFormatters.dateTimeShort(ord.date),
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                ),
                const Divider(height: 16),
                ...ord.items.map(
                  (i) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${i.qty} ${i.satuan} • ${i.namaProduk}',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        Text(
                          AppFormatters.rupiah(i.subtotal),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total', style: TextStyle(fontWeight: FontWeight.w800)),
                    Text(
                      AppFormatters.rupiah(ord.total),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: AppTheme.primaryRed,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildProfileTab(
    BuildContext context,
    StoreProvider store,
    PriceTier tier,
    Color badgeColor,
  ) {
    final user = store.currentUser!;
    final customer = store.activeCustomer;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Digital Member Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: AppTheme.redHeroGradient,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryRed.withValues(alpha: 0.3),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Image.asset('assets/images/logo_gsi.png', width: 42, height: 42),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'KARTU MEMBER TOKOARA',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        Text(
                          'TOKO ARA 1 • Tasikmalaya',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      tier.label,
                      style: TextStyle(
                        color: badgeColor,
                        fontWeight: FontWeight.w900,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                user.fullName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _levelDescription(tier),
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _CardMetric(
                      label: 'Deposit Saldo',
                      value: AppFormatters.rupiah(customer.deposit),
                    ),
                  ),
                  Expanded(
                    child: _CardMetric(
                      label: 'Tagihan / Kasbon',
                      value: AppFormatters.rupiah(customer.piutang),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.location_on_outlined, color: AppTheme.primaryRed),
                title: const Text('Alamat Terdaftar'),
                subtitle: Text(customer.alamat),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.phone_outlined, color: AppTheme.primaryRed),
                title: const Text('Nomor Telepon'),
                subtitle: Text(customer.telepon),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Keluar / Ganti Akun'),
          onPressed: () => store.logout(),
        ),
      ],
    );
  }
}

class _CardMetric extends StatelessWidget {
  final String label;
  final String value;

  const _CardMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _CustomerNavButton extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  const _CustomerNavButton({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.primaryRed.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Badge(
                isLabelVisible: badge > 0,
                backgroundColor: AppTheme.primaryRed,
                label: Text('$badge'),
                child: Icon(
                  selected ? activeIcon : icon,
                  size: 22,
                  color: selected ? AppTheme.primaryRed : Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? AppTheme.primaryRed : Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
