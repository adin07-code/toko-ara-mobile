import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/responsive.dart';

class DashboardScreen extends StatefulWidget {
  final ValueChanged<int> onNavigateTab;

  const DashboardScreen({super.key, required this.onNavigateTab});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _hideAmounts = false;

  String _mask(double amount) =>
      _hideAmounts ? 'Rp ••••••' : AppFormatters.rupiah(amount);

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final isDark = store.isDarkMode;
    final fastMoving = store.fastMovingLast30Days();
    final branchOptions = [
      'SEMUA CABANG',
      ...store.branches.map((b) => b.code),
    ];

    final maxFastQty = fastMoving.isEmpty
        ? 1
        : fastMoving.first.totalBaseQty.clamp(1, 999999);
    final activeOrders = store.orders
        .where((o) => o.normalizedStatus != 'SELESAI' && !o.isCancelled)
        .length;
    final latestShift =
        store.shiftClosings.isEmpty ? null : store.shiftClosings.first;

    return RefreshIndicator(
      color: AppTheme.primaryRed,
      onRefresh: () async {
        HapticFeedback.lightImpact();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ringkasan shift GSI disegarkan'),
              duration: Duration(seconds: 1),
            ),
          );
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availWidth = math.min(constraints.maxWidth, 1120.0);
          final kpiCols = Responsive.kpiColumns(availWidth);
          final wideAnalytics = availWidth >= 820;

          final shiftSummaryCard = Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryRed.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.bolt_rounded,
                          size: 18,
                          color: AppTheme.primaryRed,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ringkasan Shift Cepat',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'Status operasional ringan & instan saat buka/tutup shift',
                              style: TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _ShiftStatusRow(
                    icon: Icons.receipt_long_rounded,
                    color: AppTheme.primaryRed,
                    label: 'Nota Aktif Hari Ini',
                    value: '${store.todayActiveSalesCount} transaksi',
                    onTap: () => widget.onNavigateTab(4),
                  ),
                  const Divider(height: 14),
                  _ShiftStatusRow(
                    icon: Icons.local_shipping_rounded,
                    color: Colors.indigo,
                    label: 'Pesanan Online Aktif',
                    value: '$activeOrders pesanan',
                    onTap: () => widget.onNavigateTab(3),
                  ),
                  const Divider(height: 14),
                  _ShiftStatusRow(
                    icon: Icons.warning_amber_rounded,
                    color: store.lowStockCount > 0
                        ? Colors.orange.shade800
                        : AppTheme.posGreen,
                    label: 'Stok Menipis (<= 5)',
                    value: store.lowStockCount > 0
                        ? '${store.lowStockCount} barang perlu restok'
                        : 'Semua stok aman',
                    onTap: () => widget.onNavigateTab(2),
                  ),
                  const Divider(height: 14),
                  _ShiftStatusRow(
                    icon: Icons.point_of_sale_rounded,
                    color: const Color(0xFF059669),
                    label: 'Tutup Kasir Terakhir',
                    value: latestShift == null
                        ? 'Belum ada tutup shift'
                        : '${AppFormatters.dateTimeShort(latestShift.closedAt)} (Selisih ${AppFormatters.rupiah(latestShift.variance)})',
                    onTap: () => widget.onNavigateTab(3),
                  ),
                  if (store.pendingSyncCount > 0 || store.hasSyncConflict) ...[
                    const Divider(height: 14),
                    _ShiftStatusRow(
                      icon: Icons.sync_problem_rounded,
                      color: Colors.amber.shade800,
                      label: 'Antrean Sinkronisasi',
                      value: store.hasSyncConflict
                          ? 'Konflik revisi — perlu resolusi'
                          : '${store.pendingSyncCount} antrean retry',
                      onTap: () => widget.onNavigateTab(3),
                    ),
                  ],
                ],
              ),
            ),
          );

          final fastMovingCard = Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  decoration: BoxDecoration(
                    gradient: isDark
                        ? AppTheme.darkRedHeroGradient
                        : AppTheme.redHeroGradient,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        color: Color(0xFFFDE047),
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Barang Paling Laku (30 Hari)',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (fastMoving.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Belum ada transaksi penjualan 30 hari terakhir.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: List.generate(
                        math.min(fastMoving.length, 6),
                        (idx) {
                          final item = fastMoving[idx];
                          final ratio = (item.totalBaseQty / maxFastQty).clamp(
                            0.08,
                            1.0,
                          );
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 24,
                                      height: 24,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: idx == 0
                                            ? AppTheme.primaryRed
                                            : AppTheme.primaryRed.withValues(
                                                alpha: 0.12,
                                              ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '#${idx + 1}',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                          color: idx == 0
                                              ? Colors.white
                                              : AppTheme.primaryRed,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        item.productName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      item.formattedSummary,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.primaryRed,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: ratio,
                                    minHeight: 6,
                                    backgroundColor:
                                        AppTheme.primaryRed.withValues(alpha: 0.12),
                                    valueColor: const AlwaysStoppedAnimation(
                                      AppTheme.primaryRed,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          );

          return ResponsiveContainer(
            maxWidth: 1120,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
              children: [
                // Hero Omzet Card Gradient Merah ala Fintech Modern
                Container(
                  decoration: BoxDecoration(
                    gradient: isDark
                        ? AppTheme.darkRedHeroGradient
                        : AppTheme.redHeroGradient,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryRed.withValues(alpha: 0.30),
                        blurRadius: 22,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Dashboard GSI',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Ringkasan Penjualan & Stok Real-Time',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: _hideAmounts
                                ? 'Tampilkan Nominal'
                                : 'Sembunyikan Nominal',
                            icon: Icon(
                              _hideAmounts
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              setState(() => _hideAmounts = !_hideAmounts);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Penjualan Hari Ini',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: store.todaySalesTotal),
                        duration: const Duration(milliseconds: 650),
                        curve: Curves.easeOutCubic,
                        builder: (_, val, _) => Text(
                          _hideAmounts ? 'Rp ••••••••' : AppFormatters.rupiah(val),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _HeroBadge(
                            icon: Icons.trending_up_rounded,
                            iconColor: const Color(0xFF86EFAC),
                            text:
                                'Untung ${store.todayMarginPercent.toStringAsFixed(1)}%',
                          ),
                          _HeroBadge(
                            icon: Icons.account_balance_wallet_outlined,
                            iconColor: Colors.white,
                            text: 'Laba ${_mask(store.todaySalesProfit)}',
                          ),
                        ],
                      ),
                      if (store.branches.length > 1) ...[
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 32,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: branchOptions.length,
                            separatorBuilder: (_, _) => const SizedBox(width: 6),
                            itemBuilder: (_, idx) {
                              final b = branchOptions[idx];
                              final selected = store.dashboardBranchFilter == b;
                              return GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  store.setDashboardBranchFilter(b);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    b,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: selected
                                          ? AppTheme.primaryDarkRed
                                          : Colors.white,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Quick Modern Action Row
                Row(
                  children: [
                    Expanded(
                      child: _QuickActionPill(
                        icon: Icons.point_of_sale_rounded,
                        label: 'Buka Kasir',
                        color: AppTheme.primaryRed,
                        onTap: () => widget.onNavigateTab(1),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickActionPill(
                        icon: Icons.inventory_2_rounded,
                        label: 'Produk (${store.products.length})',
                        color: const Color(0xFFE11D48),
                        onTap: () => widget.onNavigateTab(2),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickActionPill(
                        icon: Icons.receipt_long_rounded,
                        label: 'Nota (${store.sales.length})',
                        color: const Color(0xFF0F766E),
                        onTap: () => widget.onNavigateTab(4),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 6 Modern KPI Cards with Fixed Sensible Height (Never Stretches Vertically on Laptop!)
                GridView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: kpiCols,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 112,
                  ),
                  children: [
                    _ModernKpiCard(
                      title: 'Penjualan Hari Ini',
                      value: _mask(store.todaySalesTotal),
                      accent: AppTheme.primaryRed,
                      icon: Icons.shopping_bag_rounded,
                      onTap: () => widget.onNavigateTab(1),
                    ),
                    _ModernKpiCard(
                      title: 'Pembelian Hari Ini',
                      value: _mask(store.todayPurchasesTotal),
                      accent: const Color(0xFF059669),
                      icon: Icons.download_rounded,
                      onTap: () => widget.onNavigateTab(3),
                    ),
                    _ModernKpiCard(
                      title: 'Pembayaran Piutang',
                      value: _mask(store.todayReceivablePaymentsTotal),
                      accent: const Color(0xFFD97706),
                      icon: Icons.payments_rounded,
                      onTap: () => widget.onNavigateTab(3),
                    ),
                    _ModernKpiCard(
                      title: 'Total Aset Stok',
                      value: _mask(store.totalStockAssetValue),
                      accent: const Color(0xFF2563EB),
                      icon: Icons.warehouse_rounded,
                      onTap: () => widget.onNavigateTab(2),
                    ),
                    _ModernKpiCard(
                      title: 'Total Piutang Beredar',
                      value: _mask(store.totalReceivables),
                      accent: const Color(0xFFE11D48),
                      icon: Icons.account_balance_wallet_rounded,
                      onTap: () => widget.onNavigateTab(3),
                    ),
                    _ModernKpiCard(
                      title: 'Total Hutang',
                      value: _mask(store.totalPayables),
                      accent: const Color(0xFF475569),
                      icon: Icons.credit_card_rounded,
                      onTap: () => widget.onNavigateTab(3),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Side-by-side on Laptop/Desktop, Stacked on Mobile
                if (wideAnalytics)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: shiftSummaryCard),
                      const SizedBox(width: 14),
                      Expanded(flex: 5, child: fastMovingCard),
                    ],
                  )
                else ...[
                  shiftSummaryCard,
                  const SizedBox(height: 14),
                  fastMovingCard,
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HeroBadge extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String text;

  const _HeroBadge({
    required this.icon,
    required this.iconColor,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: iconColor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModernKpiCard extends StatelessWidget {
  final String title;
  final String value;
  final Color accent;
  final IconData icon;
  final VoidCallback onTap;

  const _ModernKpiCard({
    required this.title,
    required this.value,
    required this.accent,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 18, color: accent),
                  ),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 12,
                    color: Colors.grey.shade400,
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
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
  }
}

class _QuickActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShiftStatusRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _ShiftStatusRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 17, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }
}
