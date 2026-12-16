import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/store_provider.dart';
import '../services/app_update_service.dart';
import '../services/exit_guard_service.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/cloud_sync_sheet.dart';
import '../widgets/update_dialog.dart';
import 'customer_portal_screen.dart';
import 'dashboard_screen.dart';
import 'history_screen.dart';
import 'login_screen.dart';
import 'pos_screen.dart';
import 'products_screen.dart';
import 'transactions_menu_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _NavItemMeta {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badgeCount;

  const _NavItemMeta({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount = 0,
  });
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;
  final ValueNotifier<int> _customerTabNotifier = ValueNotifier<int>(0);
  bool _exitDialogOpen = false;

  @override
  void initState() {
    super.initState();
    ExitGuardService.registerBackHandler(_handleBackPressed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ExitGuardService.ensureGuard();
      _checkAutoUpdate();
    });
  }

  @override
  void dispose() {
    _customerTabNotifier.dispose();
    super.dispose();
  }

  Future<void> _handleBackPressed() async {
    if (!mounted || _exitDialogOpen) return;

    // 1. Jika ada dialog / bottom sheet / halaman detail yang sedang terbuka, tutup dulu
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
      ExitGuardService.ensureGuard();
      return;
    }

    final store = context.read<StoreProvider>();

    // 2. Jika di portal pembeli tab > 0, kembali ke tab Belanja dulu
    if (store.isLoggedIn && store.isPelanggan && _customerTabNotifier.value != 0) {
      _customerTabNotifier.value = 0;
      ExitGuardService.ensureGuard();
      return;
    }

    // 3. Jika di Admin/Kasir tab > 0, kembali ke Beranda / Kasir dulu
    if (store.isLoggedIn && !store.isPelanggan && _currentIndex != 0) {
      _navigateTo(0);
      ExitGuardService.ensureGuard();
      return;
    }

    // 4. Sudah di halaman utama (Beranda / Belanja / Login) -> tampilkan popup keluar
    _exitDialogOpen = true;
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar Aplikasi?'),
        content: Text(
          store.isLoggedIn
              ? 'Semua data tersimpan otomatis. Jika keluar, Anda wajib login lagi saat membuka GSI kembali.'
              : 'Apakah Anda yakin ingin keluar dari aplikasi GSI?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            key: const Key('exit_app_confirm_button'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Keluar'),
          ),
        ],
      ),
    );
    _exitDialogOpen = false;

    if (shouldExit == true) {
      if (store.isLoggedIn) {
        if (mounted) {
          setState(() => _currentIndex = 0);
        }
        _customerTabNotifier.value = 0;
        await store.logout();
      }
      await ExitGuardService.exitApp();
    } else {
      ExitGuardService.ensureGuard();
    }
  }

  Future<void> _checkAutoUpdate() async {
    final info = await AppUpdateService.checkForUpdate();
    if (!mounted || info == null || !info.hasUpdate) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => UpdateDialog(info: info),
    );
  }

  void _navigateTo(int index) {
    if (_currentIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() => _currentIndex = index);
  }

  Future<void> _showBranchSwitcher(
    BuildContext context,
    StoreProvider store,
  ) async {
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
              'Pilih Cabang / Gudang Aktif',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            ...store.branches.map((b) {
              final selected = b.code == store.selectedBranchCode;
              return ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                tileColor: selected
                    ? AppTheme.primaryRed.withValues(alpha: 0.08)
                    : null,
                leading: Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: selected ? AppTheme.primaryRed : Colors.grey,
                ),
                title: Text(
                  '${b.name} (${b.code})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                subtitle: Text(
                  b.address,
                  style: const TextStyle(fontSize: 11.5),
                ),
                onTap: () {
                  HapticFeedback.selectionClick();
                  store.setBranch(b.code);
                  Navigator.pop(ctx);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, StoreProvider store) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: Text(
          'Apakah Anda yakin ingin keluar? Operator ${store.currentUser?.fullName ?? store.operatorName} akan dicatat pulang shift dan kembali ke halaman Masuk.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      setState(() => _currentIndex = 0);
      await store.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    if (!store.initialized) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/logo_gsi.png',
                width: 76,
                height: 76,
              ),
              const SizedBox(height: 16),
              const CircularProgressIndicator(color: AppTheme.primaryRed),
              const SizedBox(height: 12),
              const Text(
                'Memuat GSI POS (Flutter + Rust)...',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      );
    }

    if (!store.isLoggedIn) {
      return PopScope(
        canPop: kIsWeb,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !kIsWeb) {
            _handleBackPressed();
          }
        },
        child: const LoginScreen(),
      );
    }

    if (store.isPelanggan) {
      return PopScope(
        canPop: kIsWeb,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !kIsWeb) {
            _handleBackPressed();
          }
        },
        child: CustomerPortalScreen(tabNotifier: _customerTabNotifier),
      );
    }

    final isAdmin = store.isAdmin;
    final isDark = store.isDarkMode;
    final titles = isAdmin
        ? const [
            'Beranda Toko',
            'Kasir',
            'Daftar Barang',
            'Menu Lainnya',
            'Riwayat',
          ]
        : const [
            'Kasir',
            'Daftar Barang',
            'Menu Lainnya',
            'Riwayat',
          ];

    final pages = isAdmin
        ? [
            DashboardScreen(onNavigateTab: _navigateTo),
            const PosScreen(),
            ProductsScreen(onGoToPos: () => _navigateTo(1)),
            TransactionsMenuScreen(onGoToPos: () => _navigateTo(1)),
            const HistoryScreen(),
          ]
        : [
            const PosScreen(),
            ProductsScreen(onGoToPos: () => _navigateTo(0)),
            TransactionsMenuScreen(onGoToPos: () => _navigateTo(0)),
            const HistoryScreen(),
          ];

    final safeIndex = _currentIndex.clamp(0, pages.length - 1);

    final navItems = isAdmin
        ? [
            const _NavItemMeta(
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
              label: 'Beranda',
            ),
            _NavItemMeta(
              icon: Icons.point_of_sale_outlined,
              activeIcon: Icons.point_of_sale_rounded,
              label: 'Kasir',
              badgeCount: store.cartItemCount,
            ),
            const _NavItemMeta(
              icon: Icons.inventory_2_outlined,
              activeIcon: Icons.inventory_2_rounded,
              label: 'Barang',
            ),
            const _NavItemMeta(
              icon: Icons.grid_view_outlined,
              activeIcon: Icons.grid_view_rounded,
              label: 'Menu',
            ),
            const _NavItemMeta(
              icon: Icons.receipt_long_outlined,
              activeIcon: Icons.receipt_long_rounded,
              label: 'Riwayat',
            ),
          ]
        : [
            _NavItemMeta(
              icon: Icons.point_of_sale_outlined,
              activeIcon: Icons.point_of_sale_rounded,
              label: 'Kasir',
              badgeCount: store.cartItemCount,
            ),
            const _NavItemMeta(
              icon: Icons.inventory_2_outlined,
              activeIcon: Icons.inventory_2_rounded,
              label: 'Barang',
            ),
            const _NavItemMeta(
              icon: Icons.grid_view_outlined,
              activeIcon: Icons.grid_view_rounded,
              label: 'Menu',
            ),
            const _NavItemMeta(
              icon: Icons.receipt_long_outlined,
              activeIcon: Icons.receipt_long_rounded,
              label: 'Riwayat',
            ),
          ];

    final isWide = Responsive.isWide(context);

    return PopScope(
      canPop: kIsWeb,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !kIsWeb) {
          _handleBackPressed();
        }
      },
      child: Scaffold(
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
                    Text(
                      titles[safeIndex],
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      store.isKasir &&
                              (store.currentUser?.storeName.isNotEmpty ?? false)
                          ? '${store.currentUser!.storeName} • ${store.currentUser!.fullName} (KASIR)'
                          : '${store.activeBranch.name} • ${store.operatorName} (${store.currentUser?.role.label ?? "ADMIN"})',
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
              icon: Icon(
                isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                store.toggleDarkMode();
              },
            ),
            IconButton(
              tooltip: 'Sinkronisasi Cloud (adinnugraha.site/gsi/api)',
              icon: Icon(
                store.autoSync ? Icons.cloud_done_rounded : Icons.cloud_sync_rounded,
                color: store.autoSync ? const Color(0xFF86EFAC) : Colors.white,
              ),
              onPressed: () {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  builder: (_) => const CloudSyncSheet(),
                );
              },
            ),
            if (isAdmin)
              IconButton(
                tooltip: 'Pilih Cabang (${store.selectedBranchCode})',
                icon: const Icon(
                  Icons.store_mall_directory_rounded,
                  color: Color(0xFFFDE047),
                ),
                onPressed: () => _showBranchSwitcher(context, store),
              ),
            IconButton(
              tooltip: 'Logout / Ganti Operator',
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
                        ...List.generate(navItems.length, (idx) {
                          final item = navItems[idx];
                          final selected = idx == safeIndex;
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            child: InkWell(
                              onTap: () => _navigateTo(idx),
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
                                      isLabelVisible: item.badgeCount > 0,
                                      backgroundColor: AppTheme.primaryRed,
                                      label: Text('${item.badgeCount}'),
                                      child: Icon(
                                        selected ? item.activeIcon : item.icon,
                                        size: 21,
                                        color: selected
                                            ? (isDark
                                                ? const Color(0xFFF87171)
                                                : AppTheme.primaryRed)
                                            : (isDark
                                                ? Colors.grey.shade400
                                                : const Color(0xFF64748B)),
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
                                              ? (isDark
                                                  ? const Color(0xFFF87171)
                                                  : AppTheme.primaryRed)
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
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(
                            'GSI • Multi-Device',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade500,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: safeIndex,
                      children: pages,
                    ),
                  ),
                ],
              )
            : IndexedStack(
                index: safeIndex,
                children: pages,
              ),
        // Modern Floating Pill Bottom Navigation Bar (Mobile / Narrow Screen)
        bottomNavigationBar: isWide
            ? null
            : SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: isDark ? AppTheme.darkCardBg : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isDark ? AppTheme.darkCardBorder : AppTheme.cardBorder,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryRed.withValues(alpha: isDark ? 0.16 : 0.10),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: List.generate(navItems.length, (idx) {
                final item = navItems[idx];
                final selected = idx == safeIndex;
                return Expanded(
                  child: InkWell(
                    onTap: () => _navigateTo(idx),
                    borderRadius: BorderRadius.circular(16),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppTheme.primaryRed.withValues(alpha: isDark ? 0.28 : 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Badge(
                            isLabelVisible: item.badgeCount > 0,
                            backgroundColor: AppTheme.primaryRed,
                            label: Text('${item.badgeCount}'),
                            child: Icon(
                              selected ? item.activeIcon : item.icon,
                              size: 22,
                              color: selected
                                  ? (isDark ? const Color(0xFFF87171) : AppTheme.primaryRed)
                                  : (isDark ? Colors.grey.shade400 : const Color(0xFF64748B)),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                              color: selected
                                  ? (isDark ? const Color(0xFFF87171) : AppTheme.primaryRed)
                                  : (isDark ? Colors.grey.shade400 : const Color(0xFF64748B)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
