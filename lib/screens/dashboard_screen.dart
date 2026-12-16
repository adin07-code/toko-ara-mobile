import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class DashboardScreen extends StatefulWidget {
  final ValueChanged<int> onNavigateTab;

  const DashboardScreen({super.key, required this.onNavigateTab});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _monthlyChart = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final fastMoving = store.fastMovingLast30Days();
    final chartPoints = store.salesChartData(monthly: _monthlyChart);
    final branchOptions = [
      'SEMUA CABANG',
      ...store.branches.map((b) => b.code),
    ];

    return RefreshIndicator(
      onRefresh: () async {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Data dashboard berhasil diperbarui'),
              duration: Duration(seconds: 1),
            ),
          );
        }
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          // Header Dashboard Toko Sembako + Branch Filter
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Data toko disegarkan'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Dashboard TOKO SEMBAKO',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primaryNavy,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${store.activeBranch.name} • Klik nama toko untuk refresh data',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryNavy.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'GSI POS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryNavy,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.storefront, size: 18, color: AppTheme.primaryNavy),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: branchOptions.contains(store.dashboardBranchFilter)
                              ? store.dashboardBranchFilter
                              : 'SEMUA CABANG',
                          decoration: const InputDecoration(
                            labelText: 'Filter Cabang Dashboard',
                          ),
                          items: branchOptions
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(
                                    c,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              store.setDashboardBranchFilter(val);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 6 KPI Cards matching screenshot colors and labels
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _KpiCard(
                title: 'Penjualan Hari Ini',
                value: AppFormatters.rupiah(store.todaySalesTotal),
                color: AppTheme.kpiSalesTeal,
                icon: Icons.shopping_bag_outlined,
                onTap: () => widget.onNavigateTab(1),
              ),
              _KpiCard(
                title: 'Pembelian Hari Ini',
                value: AppFormatters.rupiah(store.todayPurchasesTotal),
                color: AppTheme.kpiPurchaseGreen,
                icon: Icons.download_rounded,
                onTap: () => widget.onNavigateTab(3),
              ),
              _KpiCard(
                title: 'Pembayaran Piutang',
                value: AppFormatters.rupiah(store.todayReceivablePaymentsTotal),
                color: AppTheme.kpiReceivableAmber,
                icon: Icons.attach_money_rounded,
                darkText: true,
                onTap: () => widget.onNavigateTab(3),
              ),
              _KpiCard(
                title: 'Total Aset Stok',
                value: AppFormatters.rupiah(store.totalStockAssetValue),
                color: AppTheme.kpiAssetBlue,
                icon: Icons.inventory_2_outlined,
                onTap: () => widget.onNavigateTab(2),
              ),
              _KpiCard(
                title: 'Total Piutang Beredar',
                value: AppFormatters.rupiah(store.totalReceivables),
                color: AppTheme.kpiDarkSlate,
                icon: Icons.account_balance_wallet_outlined,
                onTap: () => widget.onNavigateTab(3),
              ),
              _KpiCard(
                title: 'Total Hutang',
                value: AppFormatters.rupiah(store.totalPayables),
                color: const Color(0xFF495057),
                icon: Icons.payments_outlined,
                onTap: () => widget.onNavigateTab(3),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Quick Shortcut Strip
          Row(
            children: [
              Expanded(
                child: _QuickActionChip(
                  icon: Icons.point_of_sale,
                  label: 'Kasir POS',
                  color: AppTheme.posOrange,
                  onTap: () => widget.onNavigateTab(1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickActionChip(
                  icon: Icons.inventory,
                  label: 'Produk (${store.products.length})',
                  color: AppTheme.primaryNavy,
                  onTap: () => widget.onNavigateTab(2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickActionChip(
                  icon: Icons.history,
                  label: 'History (${store.sales.length})',
                  color: AppTheme.kpiSalesTeal,
                  onTap: () => widget.onNavigateTab(4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Grafik Penjualan (Modal vs Profit) — Perpekan / Perbulan
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.pie_chart_outline, size: 18, color: AppTheme.primaryNavy),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Penjualan (Modal vs Profit)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        style: ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          textStyle: WidgetStateProperty.all(
                            const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ),
                        segments: const [
                          ButtonSegment(value: false, label: Text('Perpekan')),
                          ButtonSegment(value: true, label: Text('Perbulan')),
                        ],
                        selected: {_monthlyChart},
                        onSelectionChanged: (val) {
                          setState(() => _monthlyChart = val.first);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _LegendDot(color: const Color(0xFF3B82F6), label: 'Modal'),
                      const SizedBox(width: 16),
                      _LegendDot(color: const Color(0xFF10B981), label: 'Profit'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 170,
                    child: _ModalProfitBarChart(points: chartPoints),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Fast Moving Last 30 days
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: AppTheme.kpiPurchaseGreen,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: const Row(
                    children: [
                      Icon(Icons.local_fire_department, color: Colors.white, size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Fast Moving Last 30 days',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  color: const Color(0xFFF8FAFC),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: const Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          'Nama Barang',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Total Terjual',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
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
                      style: TextStyle(color: Colors.black54, fontSize: 13),
                    ),
                  )
                else
                  ...fastMoving.take(8).map(
                        (item) => Column(
                          children: [
                            const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      item.productName,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      item.formattedSummary,
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.primaryNavy,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final IconData icon;
  final bool darkText;
  final VoidCallback onTap;

  const _KpiCard({
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
    required this.onTap,
    this.darkText = false,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = darkText ? const Color(0xFF1E293B) : Colors.white;
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            Positioned(
              right: -6,
              bottom: -6,
              child: Icon(
                icon,
                size: 56,
                color: textColor.withValues(alpha: 0.16),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.92),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.cardBorder),
          ),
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
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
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

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _ModalProfitBarChart extends StatelessWidget {
  final List<ChartPeriodPoint> points;

  const _ModalProfitBarChart({required this.points});

  @override
  Widget build(BuildContext context) {
    final maxVal = points.fold<double>(
      100000,
      (prev, e) => math.max(prev, math.max(e.modal, e.profit)),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: points.map((p) {
        final modalRatio = (p.modal / maxVal).clamp(0.0, 1.0);
        final profitRatio = (p.profit / maxVal).clamp(0.0, 1.0);
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (p.modal + p.profit > 0)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${((p.modal + p.profit) / 1000).round()}k',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          width: 12,
                          height: math.max(4, modalRatio * 125),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3B82F6),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Container(
                          width: 12,
                          height: math.max(4, profitRatio * 125),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  p.label,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
