import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/cloud_sync_sheet.dart';
import 'dashboard_screen.dart';
import 'history_screen.dart';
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

    const titles = [
      'Dashboard Toko',
      'Transaksi Penjualan',
      'Daftar Product',
      'Menu Transaksi',
      'History & Master',
    ];

    final pages = [
      DashboardScreen(onNavigateTab: _navigateTo),
      const PosScreen(),
      ProductsScreen(onGoToPos: () => _navigateTo(1)),
      TransactionsMenuScreen(onGoToPos: () => _navigateTo(1)),
      const HistoryScreen(),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_currentIndex != 0) {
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
              Text(titles[_currentIndex]),
              Text(
                '${store.activeBranch.name} • Operator: ${store.operatorName}',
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
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.amberAccent),
              icon: const Icon(Icons.store_mall_directory_outlined, size: 18),
              label: Text(
                store.selectedBranchCode,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
              ),
              onPressed: () => _showBranchSwitcher(context, store),
            ),
          ],
        ),
        body: IndexedStack(
          index: _currentIndex,
          children: pages,
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: _navigateTo,
          items: [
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
          ],
        ),
      ),
    );
  }
}
