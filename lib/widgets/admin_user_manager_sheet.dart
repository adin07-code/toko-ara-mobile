import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

Future<void> showAdminEditUserDialog(
  BuildContext context,
  StoreProvider store,
  AppUser user,
) async {
  final nameCtrl = TextEditingController(text: user.fullName);
  final emailCtrl = TextEditingController(text: user.email);
  final phoneCtrl = TextEditingController(text: user.phone);
  final addrCtrl = TextEditingController(text: user.address);
  final storeNameCtrl = TextEditingController(text: user.storeName);
  final storeAddrCtrl = TextEditingController(text: user.storeAddress);
  final gmapsCtrl = TextEditingController(text: user.storeGmapsUrl);
  final storePhoneCtrl = TextEditingController(text: user.storePhone);
  final bizCtrl = TextEditingController(text: user.businessType);
  final spentCtrl = TextEditingController(
    text: user.totalSpent.toStringAsFixed(0),
  );
  final maxDiscCtrl = TextEditingController(
    text: user.maxDiscountPercent.toStringAsFixed(0),
  );
  final creditLimitCtrl = TextEditingController(
    text: (user.creditLimit > 0 ? user.creditLimit : 5000000).toStringAsFixed(0),
  );
  final contractDiscCtrl = TextEditingController(
    text: (user.contractDiscountPercent > 0 ? user.contractDiscountPercent : 2)
        .toStringAsFixed(0),
  );
  final terminalCtrl = TextEditingController(text: user.terminalId);
  final newPassCtrl = TextEditingController();
  String selectedBranch = store.branches.any((b) => b.code == user.defaultBranch)
      ? user.defaultBranch
      : store.selectedBranchCode;
  bool canReceiving = user.canReceivingRestock;
  bool canOpname = user.canStockOpname;
  bool canRequestVoid = user.canRequestVoid;
  bool forcePassChange = user.forcePasswordChange;
  AccountTierPreset selectedTier = user.tierPreset;
  String? errorText;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final showStoreFields =
            selectedTier == AccountTierPreset.resellerB2B;
        final showKasirSodFields = selectedTier == AccountTierPreset.kasir;
        final showBranchBinding = selectedTier == AccountTierPreset.kasir ||
            selectedTier == AccountTierPreset.kepalaCabang ||
            selectedTier == AccountTierPreset.kurir;
        final allowedTiers = store.isAdmin
            ? AccountTierPreset.values
            : AccountTierPreset.values
                .where(
                  (t) =>
                      t != AccountTierPreset.admin &&
                      t != AccountTierPreset.kepalaCabang,
                )
                .toList();
        if (!allowedTiers.contains(selectedTier)) {
          selectedTier = allowedTiers.first;
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            14,
            18,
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
                const SizedBox(height: 12),
                Text(
                  'Edit Akun @${user.username}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Admin (Developer) dapat mengubah role/level akun, data profil, toko, hingga reset password.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<AccountTierPreset>(
                  initialValue: selectedTier,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Level / Jenis Akun',
                    prefixIcon: Icon(
                      Icons.manage_accounts_rounded,
                      color: AppTheme.primaryRed,
                    ),
                  ),
                  items: allowedTiers
                      .map(
                        (t) => DropdownMenuItem(
                          value: t,
                          child: Text(t.label),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setSheetState(() => selectedTier = v);
                  },
                ),
                if (showBranchBinding) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedBranch,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Cabang Utama (store_id Terkunci)',
                      prefixIcon: Icon(
                        Icons.store_mall_directory_outlined,
                        color: AppTheme.primaryRed,
                      ),
                    ),
                    items: store.branches
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.code,
                            child: Text('${b.code} • ${b.name}'),
                          ),
                        )
                        .toList(),
                    onChanged: store.isAdmin
                        ? (v) {
                            if (v != null) {
                              setSheetState(() => selectedBranch = v);
                            }
                          }
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: terminalCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ID Terminal POS (misal: POS-01)',
                      helperText: 'Dipakai untuk format nomor nota cabang',
                      prefixIcon: Icon(
                        Icons.point_of_sale_outlined,
                        color: AppTheme.primaryRed,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Lengkap',
                    prefixIcon: Icon(Icons.badge_outlined, color: AppTheme.primaryRed),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined, color: AppTheme.primaryRed),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'No. HP / WhatsApp',
                    prefixIcon: Icon(Icons.phone_outlined, color: AppTheme.primaryRed),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addrCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Alamat',
                    prefixIcon: Icon(
                      Icons.location_on_outlined,
                      color: AppTheme.primaryRed,
                    ),
                  ),
                ),
                if (showKasirSodFields) ...[
                  const Divider(height: 22),
                  const Text(
                    'Izin Shift Kasir Granular (Separation of Duties)',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Izin Terima Barang / Restok PO',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'Aktifkan hanya pada shift penerimaan barang',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    value: canReceiving,
                    onChanged: (v) => setSheetState(() => canReceiving = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Izin Stok Opname Fisik',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                      'Cegah kasir biasa memodifikasi stok rak tanpa tugas opname',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    value: canOpname,
                    onChanged: (v) => setSheetState(() => canOpname = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Izin Ajukan Void Nota ke Admin/Kacab',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    value: canRequestVoid,
                    onChanged: (v) => setSheetState(() => canRequestVoid = v),
                  ),
                  TextField(
                    controller: maxDiscCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Batas Diskon Langsung Kasir (%)',
                      helperText: 'Di atas batas ini wajib ajukan approval ke Admin',
                      suffixText: '%',
                      prefixIcon: Icon(
                        Icons.percent_rounded,
                        color: AppTheme.primaryRed,
                      ),
                    ),
                  ),
                ],
                if (showStoreFields) ...[
                  const Divider(height: 22),
                  const Text(
                    'Data Toko & Kontrak Reseller B2B',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: creditLimitCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Plafon Kredit Tempo B2B (Rp)',
                      prefixText: 'Rp ',
                      prefixIcon: Icon(
                        Icons.account_balance_wallet_outlined,
                        color: AppTheme.primaryRed,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: contractDiscCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Diskon Harga Kontrak Reseller (%)',
                      suffixText: '%',
                      prefixIcon: Icon(
                        Icons.handshake_outlined,
                        color: AppTheme.primaryRed,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: storeNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Toko / Warung',
                      prefixIcon: Icon(
                        Icons.storefront_outlined,
                        color: AppTheme.primaryRed,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bizCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Jenis Usaha',
                      prefixIcon: Icon(
                        Icons.category_outlined,
                        color: AppTheme.primaryRed,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: storeAddrCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Alamat Toko',
                      prefixIcon: Icon(
                        Icons.location_city_outlined,
                        color: AppTheme.primaryRed,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: gmapsCtrl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Link Google Maps (GMaps)',
                      prefixIcon: Icon(
                        Icons.map_outlined,
                        color: AppTheme.primaryRed,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: storePhoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'No. HP Toko',
                      prefixIcon: Icon(
                        Icons.phone_in_talk_outlined,
                        color: AppTheme.primaryRed,
                      ),
                    ),
                  ),
                ],
                if (selectedTier != AccountTierPreset.admin) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: spentCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Total Belanja Akumulasi (Rp)',
                      prefixText: 'Rp ',
                      prefixIcon: Icon(
                        Icons.shopping_bag_outlined,
                        color: AppTheme.primaryRed,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: newPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Reset Password Baru (kosongkan jika tetap)',
                    prefixIcon: Icon(
                      Icons.lock_reset_rounded,
                      color: AppTheme.primaryRed,
                    ),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Wajib Ganti Password saat Login Berikutnya',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  value: forcePassChange,
                  onChanged: (v) => setSheetState(() => forcePassChange = v),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorText!,
                    style: const TextStyle(
                      color: AppTheme.primaryRed,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('Simpan Perubahan Akun'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () async {
                    final res = await store.adminUpdateUser(
                      userId: user.id,
                      fullName: nameCtrl.text,
                      email: emailCtrl.text,
                      phone: phoneCtrl.text,
                      address: addrCtrl.text,
                      tier: selectedTier,
                      defaultBranch: selectedBranch,
                      terminalId: terminalCtrl.text,
                      forcePasswordChange: forcePassChange,
                      storeName: storeNameCtrl.text,
                      storeAddress: storeAddrCtrl.text,
                      storeGmapsUrl: gmapsCtrl.text,
                      storePhone: storePhoneCtrl.text,
                      businessType: bizCtrl.text,
                      newPassword: newPassCtrl.text,
                      totalSpent: double.tryParse(spentCtrl.text),
                      canReceivingRestock: canReceiving,
                      canStockOpname: canOpname,
                      canRequestVoid: canRequestVoid,
                      maxDiscountPercent: double.tryParse(maxDiscCtrl.text),
                      creditLimit: double.tryParse(creditLimitCtrl.text),
                      contractDiscountPercent:
                          double.tryParse(contractDiscCtrl.text),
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
                      setSheetState(() => errorText = res.message);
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

Future<void> confirmAdminDeleteUser(
  BuildContext context,
  StoreProvider store,
  AppUser user,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Hapus Akun Permanen?'),
      content: Text(
        'Apakah Anda yakin ingin menghapus akun @${user.username} (${user.fullName}) secara permanen?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Ya, Hapus'),
        ),
      ],
    ),
  );
  if (ok == true) {
    await store.deleteUser(user.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Akun @${user.username} berhasil dihapus.')),
      );
    }
  }
}

class AdminUserManagerSheet extends StatefulWidget {
  const AdminUserManagerSheet({super.key});

  @override
  State<AdminUserManagerSheet> createState() => _AdminUserManagerSheetState();
}

class _AdminUserManagerSheetState extends State<AdminUserManagerSheet> {
  String _query = '';
  String _filter = 'SEMUA';

  static const _filters = [
    'SEMUA',
    'ADMIN',
    'KEPALA CABANG',
    'KASIR',
    'KURIR',
    'RESELLER B2B',
    'MEMBER',
    'PEMBELI',
  ];

  bool _matchesFilter(AppUser u) {
    switch (_filter) {
      case 'ADMIN':
        return u.isAdmin;
      case 'KEPALA CABANG':
        return u.isKepalaCabang;
      case 'KASIR':
        return u.isKasir;
      case 'KURIR':
        return u.isKurir;
      case 'RESELLER B2B':
        return u.isResellerRole || u.isActiveReseller;
      case 'MEMBER':
        return u.isPelanggan && u.isMember && !u.isActiveReseller;
      case 'PEMBELI':
        return u.isPelanggan && !u.isMember;
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final users = store.users.where((u) {
      if (store.isKepalaCabang &&
          (u.isAdmin || !store.canManageBranch(u.defaultBranch))) {
        return false;
      }
      if (!_matchesFilter(u)) return false;
      if (_query.trim().isEmpty) return true;
      final q = _query.toLowerCase();
      return u.username.toLowerCase().contains(q) ||
          u.fullName.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q) ||
          u.storeName.toLowerCase().contains(q);
    }).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.84,
      maxChildSize: 0.95,
      builder: (_, scrollCtrl) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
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
            const SizedBox(height: 12),
            const Text(
              'Kelola Semua Akun (Admin / Developer)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              'Atur izin shift Kasir (Restok/Opname/Diskon), plafon kredit & kontrak Reseller B2B, akun Kurir, level Member, atau hapus akun.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 10),
            TextField(
              decoration: const InputDecoration(
                hintText: 'Cari nama, username, email, atau nama toko...',
                prefixIcon: Icon(Icons.search_rounded, color: AppTheme.primaryRed),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _filters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, idx) {
                  final f = _filters[idx];
                  return ChoiceChip(
                    label: Text(f, style: const TextStyle(fontSize: 11)),
                    selected: _filter == f,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _filter = f),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: users.isEmpty
                  ? const Center(
                      child: Text(
                        'Tidak ada akun sesuai filter.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      itemCount: users.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final u = users[idx];
                        final isSelf = u.id == store.currentUser?.id;
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 17,
                                      backgroundColor: u.isAdmin
                                          ? AppTheme.primaryRed
                                          : u.isKasir
                                              ? Colors.amber.shade800
                                              : u.isKurir
                                                  ? const Color(0xFF7C3AED)
                                                  : u.isActiveReseller
                                                      ? const Color(0xFF059669)
                                                      : u.isMember
                                                          ? const Color(0xFF2563EB)
                                                          : Colors.grey.shade600,
                                      child: Icon(
                                        u.isAdmin
                                            ? Icons.admin_panel_settings_rounded
                                            : u.isKasir
                                                ? Icons.point_of_sale_rounded
                                                : u.isKurir
                                                    ? Icons.local_shipping_rounded
                                                    : u.isActiveReseller
                                                        ? Icons.storefront_rounded
                                                        : Icons.person_rounded,
                                        size: 18,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${u.fullName} (@${u.username})',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                          Text(
                                            '${u.roleDisplay}'
                                            '${u.storeName.isNotEmpty ? " • Toko: ${u.storeName}" : ""}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: Colors.grey.shade700,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isSelf)
                                      const Chip(
                                        label: Text(
                                          'Anda',
                                          style: TextStyle(fontSize: 10),
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                  ],
                                ),
                                if (u.email.isNotEmpty ||
                                    u.phone.isNotEmpty ||
                                    u.totalSpent > 0) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    [
                                      if (u.email.isNotEmpty) 'Email: ${u.email}',
                                      if (u.phone.isNotEmpty) 'HP: ${u.phone}',
                                      if (!u.isAdmin)
                                        'Belanja: ${AppFormatters.rupiah(u.totalSpent)}',
                                    ].join(' • '),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    ActionChip(
                                      avatar: const Icon(
                                        Icons.edit_outlined,
                                        size: 15,
                                        color: AppTheme.primaryRed,
                                      ),
                                      label: const Text(
                                        'Edit / Ubah Level',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => showAdminEditUserDialog(
                                        context,
                                        store,
                                        u,
                                      ),
                                    ),
                                    if (!isSelf &&
                                        (u.isKasir ||
                                            u.isActiveReseller ||
                                            u.resellerStatus ==
                                                ResellerStatus.pending))
                                      ActionChip(
                                        avatar: Icon(
                                          Icons.arrow_downward_rounded,
                                          size: 15,
                                          color: Colors.orange.shade800,
                                        ),
                                        label: Text(
                                          u.isKasir || u.isActiveReseller
                                              ? 'Turunkan ke Member'
                                              : 'Batalkan Reseller',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () async {
                                          await store
                                              .adminCancelResellerStatus(u.id);
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Akun @${u.username} diturunkan dari Kasir Reseller ke Member.',
                                                ),
                                              ),
                                            );
                                          }
                                        },
                                      ),
                                    if (!isSelf &&
                                        !u.isAdmin &&
                                        (u.isMember ||
                                            u.isKasir ||
                                            u.memberStatus ==
                                                MemberStatus.pending))
                                      ActionChip(
                                        avatar: Icon(
                                          Icons.person_remove_outlined,
                                          size: 15,
                                          color: Colors.red.shade700,
                                        ),
                                        label: Text(
                                          u.isMember || u.isKasir
                                              ? 'Turunkan ke Pembeli'
                                              : 'Batalkan Member',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () async {
                                          await store
                                              .adminCancelMemberStatus(u.id);
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Status @${u.username} diubah menjadi Pelanggan Biasa.',
                                                ),
                                              ),
                                            );
                                          }
                                        },
                                      ),
                                    if (!isSelf)
                                      ActionChip(
                                        avatar: Icon(
                                          Icons.delete_outline_rounded,
                                          size: 15,
                                          color: Colors.red.shade700,
                                        ),
                                        label: Text(
                                          'Hapus',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.red.shade700,
                                          ),
                                        ),
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => confirmAdminDeleteUser(
                                          context,
                                          store,
                                          u,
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
          ],
        ),
      ),
    );
  }
}
