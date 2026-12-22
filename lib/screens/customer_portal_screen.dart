import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/product.dart';
import '../models/transaction.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/responsive.dart';
import '../widgets/order_tracking_sheet.dart';

class CustomerPortalScreen extends StatefulWidget {
  final ValueNotifier<int>? tabNotifier;

  const CustomerPortalScreen({super.key, this.tabNotifier});

  @override
  State<CustomerPortalScreen> createState() => _CustomerPortalScreenState();
}

class _CustomerPortalScreenState extends State<CustomerPortalScreen> {
  static const List<String> _businessTypes = [
    'Warung Sembako',
    'Toko Kelontong',
    'Kantin / Kafe',
    'Online Shop',
    'Agen / Grosir',
    'Lainnya',
  ];

  int _tabIndex = 0;
  String _search = '';
  String _selectedGroup = 'SEMUA';
  String _orderStatusFilter = 'SEMUA';

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.tabNotifier?.value ?? 0;
    widget.tabNotifier?.addListener(_onExternalTabChanged);
  }

  @override
  void dispose() {
    widget.tabNotifier?.removeListener(_onExternalTabChanged);
    super.dispose();
  }

  void _onExternalTabChanged() {
    final next = widget.tabNotifier?.value ?? 0;
    if (mounted && _tabIndex != next) {
      setState(() => _tabIndex = next);
    }
  }

  void _setTab(int index) {
    if (_tabIndex == index) return;
    setState(() => _tabIndex = index);
    if (widget.tabNotifier != null && widget.tabNotifier!.value != index) {
      widget.tabNotifier!.value = index;
    }
  }

  Color _accountBadgeColor(AppUser user) {
    if (user.isActiveReseller) return const Color(0xFF059669);
    if (!user.isMember) return const Color(0xFF2563EB);
    switch (user.memberTier) {
      case MemberTier.biasa:
        return const Color(0xFF2563EB);
      case MemberTier.bronze:
        return const Color(0xFFB45309);
      case MemberTier.silver:
        return const Color(0xFF475569);
      case MemberTier.gold:
        return const Color(0xFFD97706);
      case MemberTier.platinum:
        return const Color(0xFF7C3AED);
    }
  }

  String _accountDescription(AppUser user) {
    if (user.isActiveReseller) {
      return 'Akun Reseller • Harga Barang Paling Murah';
    }
    if (user.isMember) {
      final next = user.memberTier.nextTier;
      if (next == null) {
        return 'Member ${user.memberTier.label} (Tertinggi) • Bisa mengajukan jadi Reseller';
      }
      final remain = (next.minSpent - user.totalSpent).clamp(0.0, next.minSpent);
      return 'Member ${user.memberTier.label} • Belanja ${AppFormatters.rupiah(remain)} lagi ke ${next.label}';
    }
    if (user.memberStatus == MemberStatus.pending) {
      return 'Pengajuan Member menunggu persetujuan Admin/Kasir';
    }
    return 'Akun Pelanggan Biasa • Ajukan Member di tab Akun untuk harga lebih hemat';
  }

  Future<void> _confirmLogout(BuildContext context, StoreProvider store) async {
    HapticFeedback.lightImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: Text(
          'Apakah Anda yakin ingin keluar dari akun ${store.currentUser?.fullName ?? 'GSI'}? Data pesanan dan keranjang Anda tetap aman.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            key: const Key('confirm_logout_yes_button'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await store.logout();
    }
  }

  Future<void> _openJoinMemberSheet(
    BuildContext context,
    StoreProvider store,
    AppUser user,
  ) async {
    HapticFeedback.selectionClick();
    final customer = store.activeCustomer;
    final emailCtrl = TextEditingController(text: user.email);
    final phoneCtrl = TextEditingController(
      text: user.phone.isNotEmpty
          ? user.phone
          : (customer.telepon == '-' ? '' : customer.telepon),
    );
    final addressCtrl = TextEditingController(
      text: user.address.isNotEmpty
          ? user.address
          : (customer.alamat == '-' ? '' : customer.alamat),
    );
    String? err;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Ajukan Daftar Member GSI',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  'Lengkapi data berikut. Pendaftaran Member akan ditinjau & disetujui oleh Admin atau Kasir.',
                  style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const Key('member_email_field'),
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(
                      Icons.email_outlined,
                      color: AppTheme.primaryRed,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('member_phone_field'),
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'No. HP / WhatsApp Aktif',
                    prefixIcon: Icon(
                      Icons.phone_outlined,
                      color: AppTheme.primaryRed,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('member_address_field'),
                  controller: addressCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alamat Lengkap',
                    prefixIcon: Icon(
                      Icons.location_on_outlined,
                      color: AppTheme.primaryRed,
                    ),
                  ),
                ),
                if (err != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    err!,
                    style: const TextStyle(
                      color: AppTheme.primaryRed,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  key: const Key('member_confirm_button'),
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('Kirim Pengajuan Member'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () async {
                    final res = await store.requestMembership(
                      email: emailCtrl.text,
                      phone: phoneCtrl.text,
                      address: addressCtrl.text,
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
                      setSheetState(() => err = res.message);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openEditEmailDialog(
    BuildContext context,
    StoreProvider store,
    AppUser user,
  ) async {
    final emailCtrl = TextEditingController(text: user.email);
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(user.email.isEmpty ? 'Tambah Email' : 'Ubah Email'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('edit_email_field'),
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(
                    Icons.email_outlined,
                    color: AppTheme.primaryRed,
                  ),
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
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: const Key('save_email_button'),
              onPressed: () async {
                final res = await store.updateCurrentUserEmail(emailCtrl.text);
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
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openResellerRegisterSheet(
    BuildContext context,
    StoreProvider store,
    AppUser user,
  ) async {
    HapticFeedback.selectionClick();
    final storeNameCtrl = TextEditingController(text: user.storeName);
    final storeAddrCtrl = TextEditingController(
      text: user.storeAddress.isNotEmpty ? user.storeAddress : user.address,
    );
    final storeGmapsCtrl = TextEditingController(text: user.storeGmapsUrl);
    final storePhoneCtrl = TextEditingController(
      text: user.storePhone.isNotEmpty ? user.storePhone : user.phone,
    );
    final noteCtrl = TextEditingController(text: user.resellerNote);
    String selectedType = _businessTypes.contains(user.businessType)
        ? user.businessType
        : _businessTypes.first;
    String? err;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Registrasi Pengajuan Reseller',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pengajuan Reseller wajib disetujui Admin. Setelah disetujui, akun Anda otomatis naik ke Portal Reseller B2B (harga kontrak termurah, order grosir +5, & plafon kredit tempo).',
                  style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const Key('reseller_store_name_field'),
                  controller: storeNameCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Nama Toko / Warung',
                    prefixIcon: Icon(
                      Icons.storefront_outlined,
                      color: AppTheme.primaryRed,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Jenis Usaha',
                    prefixIcon: Icon(
                      Icons.category_outlined,
                      color: AppTheme.primaryRed,
                    ),
                  ),
                  items: _businessTypes
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setSheetState(() => selectedType = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('reseller_store_address_field'),
                  controller: storeAddrCtrl,
                  maxLines: 2,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Alamat Lengkap Toko',
                    prefixIcon: Icon(
                      Icons.location_on_outlined,
                      color: AppTheme.primaryRed,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('reseller_store_gmaps_field'),
                  controller: storeGmapsCtrl,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Link / Lokasi Google Maps (GMaps)',
                    prefixIcon: Icon(
                      Icons.map_outlined,
                      color: AppTheme.primaryRed,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('reseller_store_phone_field'),
                  controller: storePhoneCtrl,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'No. HP / WhatsApp Toko',
                    prefixIcon: Icon(
                      Icons.phone_outlined,
                      color: AppTheme.primaryRed,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('reseller_note_field'),
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Catatan Tambahan (Opsional)',
                    hintText: 'Estimasi belanja mingguan / info usaha',
                    prefixIcon: Icon(
                      Icons.notes_rounded,
                      color: AppTheme.primaryRed,
                    ),
                  ),
                ),
                if (err != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    err!,
                    style: const TextStyle(
                      color: AppTheme.primaryRed,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  key: const Key('reseller_submit_button'),
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('Kirim Pengajuan Reseller'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () async {
                    final res = await store.submitResellerApplication(
                      storeName: storeNameCtrl.text,
                      storeAddress: storeAddrCtrl.text,
                      storeGmapsUrl: storeGmapsCtrl.text,
                      storePhone: storePhoneCtrl.text,
                      businessType: selectedType,
                      note: noteCtrl.text,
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
                      setSheetState(() => err = res.message);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickProductUnit(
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
              'Pilih satuan (${store.activePriceLabel}):',
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            ...product.units.map((u) {
              final levelPrice = store.priceForCurrentAccount(u);
              final showStrike = u.hargaUmum > levelPrice;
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
    String selectedCourier = CustomerOrder.courierOptions.first;
    final isReseller = store.currentUser?.isActiveReseller ?? false;
    final paymentOptions = isReseller
        ? const ['TRANSFER', 'TUNAI', 'COD', 'TEMPO_B2B']
        : const ['TRANSFER', 'TUNAI', 'COD'];
    String selectedPayment = isReseller ? 'TEMPO_B2B' : 'COD';
    final addrCtrl = TextEditingController(
      text: (store.currentUser?.address.isNotEmpty ?? false)
          ? store.currentUser!.address
          : (store.activeCustomer.alamat == '-'
              ? ''
              : store.activeCustomer.alamat),
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Consumer<StoreProvider>(
          builder: (_, st, _) {
            if (st.cart.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child:
                    Text('Keranjang belanja kosong.', textAlign: TextAlign.center),
              );
            }
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.82,
              maxChildSize: 0.94,
              builder: (_, scrollCtrl) => Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  MediaQuery.of(ctx).viewInsets.bottom + 18,
                ),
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
                      child: ListView(
                        controller: scrollCtrl,
                        children: [
                          ...List.generate(st.cart.length, (idx) {
                            final item = st.cart[idx];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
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
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                        color: AppTheme.primaryRed,
                                      ),
                                      onPressed: () =>
                                          st.updateCartQty(idx, item.qty - 1),
                                    ),
                                    Text(
                                      '${item.qty}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(
                                        Icons.add_circle_outline,
                                        color: AppTheme.primaryRed,
                                      ),
                                      onPressed: () =>
                                          st.updateCartQty(idx, item.qty + 1),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            initialValue: selectedCourier,
                            decoration: const InputDecoration(
                              labelText: 'Pilih Pengiriman / Kurir',
                              prefixIcon: Icon(
                                Icons.local_shipping_outlined,
                                color: AppTheme.primaryRed,
                              ),
                            ),
                            items: CustomerOrder.courierOptions
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(c),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setSheetState(() => selectedCourier = v);
                              }
                            },
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            initialValue: selectedPayment,
                            decoration: const InputDecoration(
                              labelText: 'Metode Pembayaran',
                              prefixIcon: Icon(
                                Icons.payments_outlined,
                                color: AppTheme.primaryRed,
                              ),
                            ),
                            items: paymentOptions.map((m) {
                              final label = switch (m) {
                                'COD' => 'COD (Bayar Tunai di Kurir)',
                                'TEMPO_B2B' =>
                                  'Tempo B2B (Sisa Plafon ${AppFormatters.rupiah(st.currentUser?.remainingCredit ?? 0)})',
                                'TRANSFER' => 'Transfer Bank / QRIS',
                                _ => 'Tunai',
                              };
                              return DropdownMenuItem(value: m, child: Text(label));
                            }).toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setSheetState(() => selectedPayment = v);
                              }
                            },
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: addrCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Alamat Pengiriman',
                              prefixIcon: Icon(
                                Icons.location_on_outlined,
                                color: AppTheme.primaryRed,
                              ),
                            ),
                          ),
                        ],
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
                      label: const Text('Kirim Pesanan ke GSI'),
                      onPressed: () async {
                        final check = st.validateSelfOrderCheckout(selectedPayment);
                        if (!check.ok) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(check.message)),
                            );
                          }
                          return;
                        }
                        HapticFeedback.heavyImpact();
                        final order = await st.submitCustomerSelfOrder(
                          courierName: selectedCourier,
                          deliveryAddress: addrCtrl.text,
                          paymentMethod: selectedPayment,
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        _setTab(1);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Pesanan ${order.orderNo} (${order.paymentMethod}) dibuat! Resi: ${order.trackingNumber}',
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final user = store.currentUser!;
    final isDark = store.isDarkMode;
    final badgeColor = _accountBadgeColor(user);

    final pages = [
      _buildShopTab(context, store, user, badgeColor),
      _buildOrdersTab(store),
      _buildProfileTab(context, store, user, badgeColor),
    ];

    final isWide = Responsive.isWide(context);
    final navEntries = [
      (
        icon: Icons.storefront_outlined,
        activeIcon: Icons.storefront_rounded,
        label: 'Belanja',
        badge: store.cartItemCount,
      ),
      (
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long_rounded,
        label: 'Pesanan Saya',
        badge: 0,
      ),
      (
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        label: 'Akun',
        badge: 0,
      ),
    ];

    return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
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
                    const Text(
                      'GSI',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                    Text(
                      '${user.fullName} • ${user.roleDisplay}',
                      overflow: TextOverflow.ellipsis,
                      style:
                          const TextStyle(fontSize: 11, color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
              icon: Icon(
                isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              ),
              onPressed: () => store.toggleDarkMode(),
            ),
            IconButton(
              key: const Key('customer_logout_icon'),
              tooltip: 'Keluar',
              icon: const Icon(Icons.logout_rounded),
              onPressed: () => _confirmLogout(context, store),
            ),
          ],
        ),
        body: isWide
            ? Row(
                children: [
                  Container(
                    width: 214,
                    decoration: BoxDecoration(
                      color: isDark ? AppTheme.darkCardBg : Colors.white,
                      border: Border(
                        right: BorderSide(
                          color: isDark
                              ? AppTheme.darkCardBorder
                              : AppTheme.cardBorder,
                        ),
                      ),
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 14),
                        ...List.generate(navEntries.length, (idx) {
                          final item = navEntries[idx];
                          final selected = _tabIndex == idx;
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            child: InkWell(
                              onTap: () => _setTab(idx),
                              borderRadius: BorderRadius.circular(14),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppTheme.primaryRed.withValues(
                                          alpha: isDark ? 0.28 : 0.12,
                                        )
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    Badge(
                                      isLabelVisible: item.badge > 0,
                                      backgroundColor: AppTheme.primaryRed,
                                      label: Text('${item.badge}'),
                                      child: Icon(
                                        selected ? item.activeIcon : item.icon,
                                        size: 21,
                                        color: selected
                                            ? AppTheme.primaryRed
                                            : Colors.grey.shade600,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        item.label,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: selected
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                          color: selected
                                              ? AppTheme.primaryRed
                                              : (isDark
                                                  ? Colors.grey.shade300
                                                  : const Color(0xFF334155)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _tabIndex,
                      children: pages,
                    ),
                  ),
                ],
              )
            : IndexedStack(
                index: _tabIndex,
                children: pages,
              ),
        bottomNavigationBar: isWide
            ? null
            : SafeArea(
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
                  onTap: () => _setTab(0),
                ),
                _CustomerNavButton(
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long_rounded,
                  label: 'Pesanan Saya',
                  selected: _tabIndex == 1,
                  onTap: () => _setTab(1),
                ),
                _CustomerNavButton(
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  label: 'Akun',
                  selected: _tabIndex == 2,
                  onTap: () => _setTab(2),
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
    AppUser user,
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

    final bannerTitle = user.isActiveReseller
        ? 'Portal Reseller B2B • ${user.storeName.isNotEmpty ? user.storeName : "Harga Kontrak Termurah"}'
        : (user.isMember
            ? 'Member ${user.memberTier.label} • Harga Khusus Member'
            : 'Akun Pelanggan Biasa');

    return ResponsiveContainer(
      maxWidth: 1120,
      child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            children: [
              // Member / Account Status Banner
              InkWell(
                onTap: () => _setTab(2),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border:
                        Border.all(color: badgeColor.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        user.isMember
                            ? Icons.workspace_premium_rounded
                            : Icons.person_rounded,
                        color: badgeColor,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bannerTitle,
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13.5,
                                color: badgeColor,
                              ),
                            ),
                            Text(
                              _accountDescription(user),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (user.isActiveReseller)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF059669),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            'Plafon ${AppFormatters.compactRupiah(user.remainingCredit)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      else if (!user.isMember)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryRed,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text(
                            'Jadi Member',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Cari barang kebutuhan Anda...',
                  prefixIcon:
                      Icon(Icons.search_rounded, color: AppTheme.primaryRed),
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
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      store.products.isEmpty
                          ? 'Belum ada produk di katalog GSI saat ini.'
                          : 'Produk tidak ditemukan.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey, fontSize: 14),
                    ),
                  ),
                )
              : LayoutBuilder(
            builder: (_, constraints) {
              final cols = Responsive.productGridColumns(constraints.maxWidth);
              return GridView.builder(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                itemCount: filtered.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  mainAxisExtent: 162,
                ),
                itemBuilder: (_, idx) {
              final prod = filtered[idx];
              final unit = prod.defaultUnit;
              final price = store.priceForCurrentAccount(unit);
              final showStrike = unit.hargaUmum > price;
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
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'per ${unit.satuan}${prod.units.length > 1 ? " • ${prod.units.length} satuan" : ""}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                                if (user.isActiveReseller && prod.stockBase > 0)
                                  InkWell(
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      store.addToCart(prod, unit: unit, qty: 5);
                                    },
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF059669)
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        '+5',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF047857),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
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
        if (store.cart.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: InkWell(
              onTap: () => _openCustomerCartSheet(context, store),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  gradient: AppTheme.redHeroGradient,
                  borderRadius: BorderRadius.circular(18),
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
    ),
    );
  }

  Widget _buildOrdersTab(StoreProvider store) {
    final custId = store.currentUser?.linkedCustomerId ??
        store.currentUser?.id ??
        store.activeCustomer.id;
    final allMyOrders =
        store.orders.where((o) => o.customerId == custId).toList();

    const statusTabs = [
      (code: 'SEMUA', label: 'Semua'),
      (code: 'PENDING', label: 'Menunggu'),
      (code: 'DIKEMAS', label: 'Dikemas'),
      (code: 'DIKIRIM', label: 'Dikirim'),
      (code: 'SELESAI', label: 'Selesai'),
      (code: 'DIBATALKAN', label: 'Batal'),
    ];

    final filteredOrders = allMyOrders.where((o) {
      if (_orderStatusFilter == 'SEMUA') return true;
      if (_orderStatusFilter == 'DIKIRIM') {
        return o.normalizedStatus == 'DIKIRIM' ||
            o.normalizedStatus == 'SAMPAI';
      }
      return o.normalizedStatus == _orderStatusFilter;
    }).toList();

    return ResponsiveContainer(
      maxWidth: 760,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: statusTabs.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, idx) {
                  final tab = statusTabs[idx];
                  final count = tab.code == 'SEMUA'
                      ? allMyOrders.length
                      : tab.code == 'DIKIRIM'
                          ? allMyOrders
                              .where(
                                (o) =>
                                    o.normalizedStatus == 'DIKIRIM' ||
                                    o.normalizedStatus == 'SAMPAI',
                              )
                              .length
                          : allMyOrders
                              .where((o) => o.normalizedStatus == tab.code)
                              .length;
                  return ChoiceChip(
                    label: Text(
                      count > 0 ? '${tab.label} ($count)' : tab.label,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: _orderStatusFilter == tab.code,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) =>
                        setState(() => _orderStatusFilter = tab.code),
                  );
                },
              ),
            ),
          ),
          Expanded(
            child: filteredOrders.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        allMyOrders.isEmpty
                            ? 'Belum ada pesanan.\nPilih barang di tab Belanja lalu kirim pesanan ke GSI.'
                            : 'Tidak ada pesanan pada status ini.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: filteredOrders.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final ord = filteredOrders[idx];
                      final stColor = orderStatusColor(ord.normalizedStatus);
                      final latest = ord.latestEvent;
                      final canConfirm = ord.normalizedStatus == 'DIKIRIM' ||
                          ord.normalizedStatus == 'SAMPAI';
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
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: stColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      ord.statusLabel,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                        color: stColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${AppFormatters.dateTimeShort(ord.date)} • ${ord.courierName} • ${ord.paymentMethod}'
                                '${ord.trackingNumber.isNotEmpty ? " • Resi: ${ord.trackingNumber}" : ""}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              if (ord.proofRecipientName.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'POD diterima: ${ord.proofRecipientName} (${ord.proofPhotoNote})',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF047857),
                                  ),
                                ),
                              ],
                              if (latest != null) ...[
                                const SizedBox(height: 10),
                                InkWell(
                                  onTap: () => showOrderTrackingSheet(
                                    context,
                                    orderId: ord.id,
                                    isStaff: false,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: stColor.withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: stColor.withValues(alpha: 0.25),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          orderStatusIcon(ord.normalizedStatus),
                                          size: 18,
                                          color: stColor,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                latest.title,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 12,
                                                  color: stColor,
                                                ),
                                              ),
                                              Text(
                                                '${latest.location} • ${AppFormatters.dateTimeShort(latest.timestamp)}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.grey.shade700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          color: stColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              const Divider(height: 16),
                              ...ord.items.map(
                                (i) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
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
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Total',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w800),
                                  ),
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
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      key: Key('track_order_btn_${ord.id}'),
                                      icon: const Icon(
                                        Icons.local_shipping_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Lacak'),
                                      onPressed: () => showOrderTrackingSheet(
                                        context,
                                        orderId: ord.id,
                                        isStaff: false,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      key: Key('repeat_order_btn_${ord.id}'),
                                      icon: const Icon(
                                        Icons.replay_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Pesan Lagi'),
                                      onPressed: () {
                                        final count = store.repeatOrderToCart(ord);
                                        if (count > 0) {
                                          _setTab(0);
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                '$count item dari ${ord.orderNo} dimasukkan ke keranjang.',
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                    ),
                                  ),
                                  if (canConfirm) ...[
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              const Color(0xFF059669),
                                        ),
                                        icon: const Icon(
                                          Icons.check_rounded,
                                          size: 16,
                                        ),
                                        label: const Text('Diterima'),
                                        onPressed: () async {
                                          final res = await store
                                              .buyerConfirmOrderReceived(
                                            ord.id,
                                          );
                                          if (mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(res.message),
                                              ),
                                            );
                                          }
                                        },
                                      ),
                                    ),
                                  ],
                                ],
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

  Widget _buildProfileTab(
    BuildContext context,
    StoreProvider store,
    AppUser user,
    Color badgeColor,
  ) {
    final customer = store.activeCustomer;
    final statusBadgeLabel = user.isActiveReseller
        ? 'RESELLER'
        : (user.isMember
            ? 'MEMBER ${user.memberTier.label.toUpperCase()}'
            : (user.memberStatus == MemberStatus.pending
                ? 'MENUNGGU'
                : 'PELANGGAN'));
    final nextTier = user.memberTier.nextTier;
    final tierProgress = nextTier == null
        ? 1.0
        : ((user.totalSpent - user.memberTier.minSpent) /
                (nextTier.minSpent - user.memberTier.minSpent))
            .clamp(0.0, 1.0);

    return ResponsiveContainer(
      maxWidth: 760,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
        // Digital Account / Member Card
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
                  Image.asset(
                    'assets/images/logo_gsi.png',
                    width: 42,
                    height: 42,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.isMember
                              ? 'KARTU MEMBER GSI'
                              : 'AKUN PEMBELI GSI',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        Text(
                          user.memberNo ?? 'Griya Sarana Informatika',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      statusBadgeLabel,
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
                _accountDescription(user),
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
              if (user.isMember && user.memberApprovedBy.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Disetujui oleh: ${user.memberApprovedBy}'
                    '${user.memberApprovedByStore.isNotEmpty ? " • Toko: ${user.memberApprovedByStore}" : ""}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _CardMetric(
                      label: 'Total Belanja',
                      value: AppFormatters.rupiah(user.totalSpent),
                    ),
                  ),
                  Expanded(
                    child: _CardMetric(
                      label: 'Deposit Saldo',
                      value: AppFormatters.rupiah(customer.deposit),
                    ),
                  ),
                  Expanded(
                    child: _CardMetric(
                      label: 'Kasbon',
                      value: AppFormatters.rupiah(customer.piutang),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Member Tier Progress Card (Biasa -> Bronze -> Silver -> Gold -> Platinum)
        if (user.isMember && !user.isActiveReseller) ...[
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: badgeColor.withValues(alpha: 0.35)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.military_tech_rounded, color: badgeColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Tingkatan Member: ${user.memberTier.label}',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14.5,
                            color: badgeColor,
                          ),
                        ),
                      ),
                      Text(
                        AppFormatters.rupiah(user.totalSpent),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: tierProgress,
                      minHeight: 8,
                      backgroundColor: badgeColor.withValues(alpha: 0.14),
                      valueColor: AlwaysStoppedAnimation<Color>(badgeColor),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    nextTier == null
                        ? 'Selamat! Anda sudah di tingkat tertinggi Member Platinum. Upgrade jadi Reseller untuk harga termurah & Akun Kasir Toko.'
                        : 'Belanja ${AppFormatters.rupiah((nextTier.minSpent - user.totalSpent).clamp(0, nextTier.minSpent))} lagi untuk naik otomatis ke Member ${nextTier.label} (min. ${AppFormatters.rupiah(nextTier.minSpent)}).',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: MemberTier.values.map((mt) {
                      final active = mt == user.memberTier;
                      final reached = user.memberTier.index >= mt.index;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? badgeColor
                              : (reached
                                  ? badgeColor.withValues(alpha: 0.14)
                                  : Colors.grey.withValues(alpha: 0.12)),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          mt.minSpent == 0
                              ? mt.label
                              : '${mt.label} (${AppFormatters.compactRupiah(mt.minSpent)})',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: active
                                ? Colors.white
                                : (reached ? badgeColor : Colors.grey.shade600),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // STEP 1: Join Member (requires Admin/Kasir approval!)
        if (!user.isMember) ...[
          if (user.memberStatus == MemberStatus.pending)
            Card(
              color: const Color(0xFFFFFBEB),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: Color(0xFFF59E0B)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.hourglass_top_rounded,
                          color: Color(0xFFD97706),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Pengajuan Member Menunggu Persetujuan',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14.5,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Pengajuan Member Anda sedang ditinjau oleh Admin atau Kasir. Setelah disetujui, Kartu Member & fitur Pengajuan Reseller otomatis aktif.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: Color(0xFF78350F),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: AppTheme.primaryRed.withValues(alpha: 0.35),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryRed.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.card_membership_rounded,
                            color: AppTheme.primaryRed,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Daftar Jadi Member GSI',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user.memberStatus == MemberStatus.rejected
                                    ? 'Pengajuan sebelumnya ditolak (${user.memberApprovedBy}). Perbarui data lalu ajukan ulang.'
                                    : 'Ajukan jadi Member (disetujui Admin/Kasir) untuk membuka akses pendaftaran Reseller.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: user.memberStatus == MemberStatus.rejected
                                      ? AppTheme.primaryRed
                                      : Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      key: const Key('member_join_button'),
                      icon: const Icon(Icons.workspace_premium_rounded),
                      label: Text(
                        user.memberStatus == MemberStatus.rejected
                            ? 'Ajukan Ulang Member'
                            : 'Daftar Jadi Member',
                      ),
                      onPressed: () => _openJoinMemberSheet(context, store, user),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
        ],

        // STEP 2: Reseller Application / Status (unlocked after Member approved!)
        if (user.isMember) ...[
          if (user.isActiveReseller)
            Card(
              color: const Color(0xFFECFDF5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: Color(0xFF10B981)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.verified_rounded,
                          color: Color(0xFF059669),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Mitra Reseller GSI Aktif',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14.5,
                              color: Color(0xFF065F46),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      user.storeName.isNotEmpty
                          ? '${user.storeName} (${user.businessType.isEmpty ? "Mitra B2B" : user.businessType}) • ${user.storeAddress}'
                          : 'Harga Kontrak Reseller B2B otomatis aktif saat Anda belanja.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF047857),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'Plafon Kredit B2B : ${AppFormatters.rupiah(user.creditLimit)}\n'
                        'Terpakai (Tempo)  : ${AppFormatters.rupiah(user.usedCredit)}\n'
                        'Sisa Plafon       : ${AppFormatters.rupiah(user.remainingCredit)}\n'
                        'Diskon Kontrak    : -${user.contractDiscountPercent.toStringAsFixed(0)}% dari Harga Reseller',
                        style: const TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          height: 1.45,
                          color: Color(0xFF065F46),
                        ),
                      ),
                    ),
                    if (user.storeGmapsUrl.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'GMaps: ${user.storeGmapsUrl}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF047857),
                        ),
                      ),
                    ],
                    if (user.generatedKasirUsername.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFF10B981).withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Akun Kasir Toko Anda (Aktif):',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF065F46),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Nama Toko : ${user.storeName}\n'
                              'Username  : ${user.generatedKasirUsername}\n'
                              'Password  : ${user.generatedKasirPassword}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontFamily: 'monospace',
                                color: Color(0xFF18181B),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                icon: const Icon(Icons.copy_rounded, size: 16),
                                label: const Text('Salin Akun Kasir'),
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(
                                      text:
                                          'Akun Kasir ${user.storeName}\nUsername: ${user.generatedKasirUsername}\nPassword: ${user.generatedKasirPassword}',
                                    ),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Info akun Kasir disalin!'),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else if (user.resellerStatus == ResellerStatus.pending)
            Card(
              color: const Color(0xFFFFFBEB),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: Color(0xFFF59E0B)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.hourglass_top_rounded,
                          color: Color(0xFFD97706),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Pengajuan Reseller Menunggu Persetujuan Admin',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Toko: ${user.storeName}\n'
                      'Jenis Usaha: ${user.businessType}\n'
                      'Alamat: ${user.storeAddress}\n'
                      'GMaps: ${user.storeGmapsUrl}\n'
                      'No. WA: ${user.storePhone}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: Color(0xFF78350F),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: Colors.amber.shade700.withValues(alpha: 0.45),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.storefront_rounded,
                            color: Colors.amber.shade800,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Ajukan Jadi Reseller',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user.resellerStatus == ResellerStatus.rejected
                                    ? 'Pengajuan sebelumnya ditolak. Perbarui data toko lalu ajukan ulang.'
                                    : 'Sudah jadi Member! Daftar data toko & GMaps untuk dapat harga termurah dan akun otomatis jadi Akun Kasir bertuliskan nama toko Anda.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: user.resellerStatus ==
                                          ResellerStatus.rejected
                                      ? AppTheme.primaryRed
                                      : Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      key: const Key('reseller_apply_button'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber.shade800,
                      ),
                      icon: const Icon(Icons.store_mall_directory_rounded),
                      label: Text(
                        user.resellerStatus == ResellerStatus.rejected
                            ? 'Ajukan Ulang Reseller'
                            : 'Daftar / Ajukan Jadi Reseller',
                      ),
                      onPressed: () =>
                          _openResellerRegisterSheet(context, store, user),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
        ],

        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.alternate_email_rounded,
                  color: AppTheme.primaryRed,
                ),
                title: const Text('Username Akun'),
                subtitle: Text(user.username),
              ),
              const Divider(height: 1),
              ListTile(
                key: const Key('profile_email_tile'),
                leading: const Icon(
                  Icons.email_outlined,
                  color: AppTheme.primaryRed,
                ),
                title: const Text('Email'),
                subtitle: Text(
                  user.email.isNotEmpty
                      ? user.email
                      : 'Belum diisi (ketuk untuk menambah)',
                  style: user.email.isEmpty
                      ? TextStyle(
                          color: Colors.grey.shade500,
                          fontStyle: FontStyle.italic,
                        )
                      : null,
                ),
                trailing: const Icon(
                  Icons.edit_outlined,
                  size: 19,
                  color: AppTheme.primaryRed,
                ),
                onTap: () => _openEditEmailDialog(context, store, user),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.location_on_outlined,
                  color: AppTheme.primaryRed,
                ),
                title: const Text('Alamat Terdaftar'),
                subtitle: Text(
                  user.address.isNotEmpty ? user.address : customer.alamat,
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.phone_outlined,
                  color: AppTheme.primaryRed,
                ),
                title: const Text('Nomor Telepon'),
                subtitle: Text(
                  user.phone.isNotEmpty ? user.phone : customer.telepon,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          key: const Key('customer_logout_button'),
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Keluar / Ganti Akun'),
          onPressed: () => _confirmLogout(context, store),
        ),
      ],
    ),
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
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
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
