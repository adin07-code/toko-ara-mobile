import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/cloud_sync_sheet.dart';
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

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  void _navigateTo(int index) {
    setState(() => _currentIndex = index);
  }

  Future<void> _showBranchSwitcher(BuildContext context, StoreProvider store) async {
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
              'Pilih Cabang / Gudang Aktif',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            ...store.branches.map((b) {
              final selected = b.code == store.selectedBranchCode;
              return ListTile(
                leading: Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: selected ? AppTheme.primaryNavy : Colors.grey,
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
        title: const Text('Logout / Ganti Operator?'),
        content: Text(
          'Operator ${store.currentUser?.fullName ?? store.operatorName} akan dicatat pulang shift dan kembali ke layar Log on.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Logout'),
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
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppTheme.primaryNavy),
              SizedBox(height: 12),
              Text(
                'Memuat Griya Sarana Informatika POS...',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
    }

    if (!store.isLoggedIn) {
      return const LoginScreen();
    }

    final isAdmin = store.isAdmin;
    final titles = isAdmin
        ? const [
            'Dashboard Toko',
            'Transaksi Penjualan',
            'Daftar Product',
            'Menu Transaksi',
            'History & Master',
          ]
        : const [
            'Transaksi Penjualan',
            'Daftar Product',
            'Menu Kasir',
            'History Penjualan',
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
            const BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard),
              label: 'Dashboard',
            ),
            BottomNavigationBarItem(
              icon: Badge(
                isLabelVisible: store.cartItemCount > 0,
                label: Text('${store.cartItemCount}'),
                child: const Icon(Icons.point_of_sale_outlined),
              ),
              activeIcon: Badge(
                isLabelVisible: store.cartItemCount > 0,
                label: Text('${store.cartItemCount}'),
                child: const Icon(Icons.point_of_sale),
              ),
              label: 'Kasir',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.inventory_2_outlined),
              activeIcon: Icon(Icons.inventory_2),
              label: 'Produk',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.swap_horiz_outlined),
              activeIcon: Icon(Icons.swap_horiz),
              label: 'Transaksi',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.history_outlined),
              activeIcon: Icon(Icons.history),
              label: 'History',
            ),
          ]
        : [
            BottomNavigationBarItem(
              icon: Badge(
                isLabelVisible: store.cartItemCount > 0,
                label: Text('${store.cartItemCount}'),
                child: const Icon(Icons.point_of_sale_outlined),
              ),
              activeIcon: Badge(
                isLabelVisible: store.cartItemCount > 0,
                label: Text('${store.cartItemCount}'),
                child: const Icon(Icons.point_of_sale),
              ),
              label: 'Kasir',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.inventory_2_outlined),
              activeIcon: Icon(Icons.inventory_2),
              label: 'Produk',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.swap_horiz_outlined),
              activeIcon: Icon(Icons.swap_horiz),
              label: 'Menu Kasir',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.history_outlined),
              activeIcon: Icon(Icons.history),
              label: 'History',
            ),
          ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (safeIndex != 0) {
          _navigateTo(0);
          return;
        }
        final shouldExit = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Keluar Aplikasi?'),
            content: const Text(
              'Semua data transaksi & produk tersimpan otomatis di perangkat ini.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Keluar'),
              ),
            ],
          ),
        );
        if (shouldExit == true) {
          await SystemNavigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titles[safeIndex]),
              Text(
                '${store.activeBranch.name} • ${store.operatorName} (${store.currentUser?.role.label ?? "ADMIN"})',
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Sinkronisasi Hostinger (toko.adinnugraha.site)',
              icon: Icon(
                store.autoSync ? Icons.cloud_done : Icons.cloud_sync_outlined,
                color: store.autoSync ? Colors.lightGreenAccent : Colors.white,
              ),
              onPressed: () {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  builder: (_) => const CloudSyncSheet(),
                );
              },
            ),
            if (isAdmin)
              IconButton(
                tooltip: 'Pilih Cabang (${store.selectedBranchCode})',
                icon: const Icon(
                  Icons.store_mall_directory_outlined,
                  color: Colors.amberAccent,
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
        body: IndexedStack(
          index: safeIndex,
          children: pages,
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: safeIndex,
          onTap: _navigateTo,
          items: navItems,
        ),
      ),
    );
  }
}
