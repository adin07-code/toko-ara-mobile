import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/transaction.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

Color orderStatusColor(String status) {
  switch (status == 'DIPROSES' ? 'DIKEMAS' : status) {
    case 'PENDING':
      return const Color(0xFFD97706);
    case 'DIKEMAS':
      return const Color(0xFF2563EB);
    case 'DIKIRIM':
      return const Color(0xFF7C3AED);
    case 'SAMPAI':
      return const Color(0xFF0D9488);
    case 'GAGAL_KIRIM':
      return const Color(0xFFEA580C);
    case 'RETUR_LAPANGAN':
      return const Color(0xFFB91C1C);
    case 'SELESAI':
      return const Color(0xFF059669);
    case 'DIBATALKAN':
      return const Color(0xFFDC2626);
    default:
      return Colors.grey.shade700;
  }
}

IconData orderStatusIcon(String status) {
  switch (status == 'DIPROSES' ? 'DIKEMAS' : status) {
    case 'PENDING':
      return Icons.receipt_long_rounded;
    case 'DIKEMAS':
      return Icons.inventory_2_rounded;
    case 'DIKIRIM':
      return Icons.local_shipping_rounded;
    case 'SAMPAI':
      return Icons.location_on_rounded;
    case 'GAGAL_KIRIM':
      return Icons.warning_amber_rounded;
    case 'RETUR_LAPANGAN':
      return Icons.assignment_return_rounded;
    case 'SELESAI':
      return Icons.verified_rounded;
    case 'DIBATALKAN':
      return Icons.cancel_rounded;
    default:
      return Icons.local_shipping_outlined;
  }
}

Future<void> showOrderTrackingSheet(
  BuildContext context, {
  required String orderId,
  required bool isStaff,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => OrderTrackingSheet(orderId: orderId, isStaff: isStaff),
  );
}

class OrderTrackingSheet extends StatefulWidget {
  final String orderId;
  final bool isStaff;

  const OrderTrackingSheet({
    super.key,
    required this.orderId,
    required this.isStaff,
  });

  @override
  State<OrderTrackingSheet> createState() => _OrderTrackingSheetState();
}

class _OrderTrackingSheetState extends State<OrderTrackingSheet> {
  bool _showUpdateForm = false;
  String? _selectedStatus;
  String? _selectedCourier;
  final TextEditingController _resiCtrl = TextEditingController();
  final TextEditingController _locationCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _resiCtrl.dispose();
    _locationCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _initFormFrom(CustomerOrder order) {
    _selectedStatus ??= _nextSuggestedStatus(order.normalizedStatus);
    _selectedCourier ??= CustomerOrder.courierOptions.contains(order.courierName)
        ? order.courierName
        : CustomerOrder.courierOptions.first;
    if (_resiCtrl.text.isEmpty && order.trackingNumber.isNotEmpty) {
      _resiCtrl.text = order.trackingNumber;
    }
  }

  String _nextSuggestedStatus(String current) {
    switch (current) {
      case 'PENDING':
        return 'DIKEMAS';
      case 'DIKEMAS':
        return 'DIKIRIM';
      case 'DIKIRIM':
        return 'SAMPAI';
      case 'SAMPAI':
        return 'SELESAI';
      default:
        return current;
    }
  }

  ({String nextStatus, String buttonLabel, IconData icon})? _quickNextAction(
    CustomerOrder order,
  ) {
    switch (order.normalizedStatus) {
      case 'PENDING':
        return (
          nextStatus: 'DIKEMAS',
          buttonLabel: 'Konfirmasi & Kemas Pesanan',
          icon: Icons.inventory_2_rounded,
        );
      case 'DIKEMAS':
        return (
          nextStatus: 'DIKIRIM',
          buttonLabel: 'Kirim Paket Sekarang',
          icon: Icons.local_shipping_rounded,
        );
      case 'DIKIRIM':
        return (
          nextStatus: 'SAMPAI',
          buttonLabel: 'Tandai Paket Tiba di Tujuan',
          icon: Icons.location_on_rounded,
        );
      case 'SAMPAI':
        return (
          nextStatus: 'SELESAI',
          buttonLabel: 'Tandai Pesanan Selesai',
          icon: Icons.verified_rounded,
        );
      default:
        return null;
    }
  }

  Future<void> _confirmBuyerReceived(
    BuildContext context,
    StoreProvider store,
    CustomerOrder order,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Pesanan Diterima?'),
        content: Text(
          'Pastikan barang pada pesanan ${order.orderNo} sudah Anda terima dengan lengkap dan baik.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Belum'),
          ),
          ElevatedButton(
            key: const Key('confirm_order_received_yes'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Sudah Diterima'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final res = await store.buyerConfirmOrderReceived(order.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final match = store.orders.where((o) => o.id == widget.orderId).toList();
    if (match.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text('Pesanan tidak ditemukan.', textAlign: TextAlign.center),
      );
    }
    final order = match.first;
    _initFormFrom(order);

    final statusColor = orderStatusColor(order.normalizedStatus);
    final quickAction = widget.isStaff ? _quickNextAction(order) : null;
    final canBuyerConfirm = !widget.isStaff &&
        (order.normalizedStatus == 'DIKIRIM' ||
            order.normalizedStatus == 'SAMPAI');

    const steps = [
      (code: 'PENDING', label: 'Dibuat', icon: Icons.receipt_long_rounded),
      (code: 'DIKEMAS', label: 'Dikemas', icon: Icons.inventory_2_rounded),
      (code: 'DIKIRIM', label: 'Dikirim', icon: Icons.local_shipping_rounded),
      (code: 'SAMPAI', label: 'Tiba', icon: Icons.location_on_rounded),
      (code: 'SELESAI', label: 'Selesai', icon: Icons.verified_rounded),
    ];

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.86,
      maxChildSize: 0.95,
      builder: (_, scrollCtrl) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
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
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Lacak Pesanan',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                children: [
                  // 1. Hero Status Banner (Shopee/Tokopedia Style)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: order.isCancelled
                          ? LinearGradient(
                              colors: [
                                Colors.red.shade900,
                                Colors.red.shade700,
                              ],
                            )
                          : order.normalizedStatus == 'SELESAI'
                              ? const LinearGradient(
                                  colors: [
                                    Color(0xFF047857),
                                    Color(0xFF10B981),
                                  ],
                                )
                              : AppTheme.redHeroGradient,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            orderStatusIcon(order.normalizedStatus),
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order.statusLabel,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${order.orderNo} • ${order.estimatedDelivery}',
                                style: const TextStyle(
                                  color: Colors.white70,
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
                  const SizedBox(height: 14),

                  // 2. 5-Stage Visual Horizontal Stepper
                  if (!order.isCancelled) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 14,
                        ),
                        child: Row(
                          children: List.generate(steps.length * 2 - 1, (i) {
                            if (i.isOdd) {
                              final lineIdx = i ~/ 2;
                              final reached = order.stageIndex > lineIdx;
                              return Expanded(
                                child: Container(
                                  height: 3,
                                  margin: const EdgeInsets.only(bottom: 18),
                                  decoration: BoxDecoration(
                                    color: reached
                                        ? AppTheme.posGreen
                                        : Colors.grey.shade300,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              );
                            }
                            final stepIdx = i ~/ 2;
                            final step = steps[stepIdx];
                            final reached = order.stageIndex >= stepIdx;
                            final isCurrent = order.stageIndex == stepIdx;
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  width: isCurrent ? 34 : 28,
                                  height: isCurrent ? 34 : 28,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isCurrent
                                        ? statusColor
                                        : (reached
                                            ? AppTheme.posGreen
                                            : Colors.grey.shade200),
                                    boxShadow: isCurrent
                                        ? [
                                            BoxShadow(
                                              color: statusColor.withValues(
                                                alpha: 0.35,
                                              ),
                                              blurRadius: 8,
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Icon(
                                    step.icon,
                                    size: isCurrent ? 18 : 15,
                                    color: reached
                                        ? Colors.white
                                        : Colors.grey.shade500,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  step.label,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: isCurrent
                                        ? FontWeight.w900
                                        : FontWeight.w600,
                                    color: isCurrent
                                        ? statusColor
                                        : (reached
                                            ? AppTheme.posGreen
                                            : Colors.grey.shade500),
                                  ),
                                ),
                              ],
                            );
                          }),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // 3. Courier, Tracking Number (Resi) & Delivery Address Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.local_shipping_outlined,
                                color: AppTheme.primaryRed,
                                size: 19,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Info Pengiriman • ${order.courierName}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (order.trackingNumber.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryRed.withValues(
                                  alpha: 0.06,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'No. Resi Pengiriman',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                        Text(
                                          order.trackingNumber,
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontWeight: FontWeight.w900,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    icon: const Icon(Icons.copy_rounded, size: 15),
                                    label: const Text('Salin'),
                                    onPressed: () {
                                      Clipboard.setData(
                                        ClipboardData(
                                          text: order.trackingNumber,
                                        ),
                                      );
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'No. Resi ${order.trackingNumber} disalin!',
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 17,
                                color: Colors.grey.shade600,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Penerima: ${order.customerName}\n'
                                  'Alamat: ${order.deliveryAddress}\n'
                                  'No. HP: ${order.recipientPhone}\n'
                                  'Pembayaran: ${order.paymentMethod}'
                                  '${order.isCod ? " (${order.codSettled ? "COD Sudah Disetor" : (order.codCollected ? "COD Diterima Kurir" : "COD Belum Dibayar")})" : ""}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.4,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (order.proofRecipientName.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFF10B981),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.verified_user_rounded,
                                    size: 18,
                                    color: Color(0xFF059669),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Bukti Serah Terima (POD)\n'
                                      'Diterima oleh: ${order.proofRecipientName} • Bukti Foto: ${order.proofPhotoNote}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF065F46),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (order.deliveryIssueReason.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF7ED),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFF97316),
                                ),
                              ),
                              child: Text(
                                'Kendala / Retur Lapangan: ${order.deliveryIssueReason}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF9A3412),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // 4. Vertical Live Timeline (Riwayat Pelacakan)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Riwayat Pelacakan Paket',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...List.generate(order.trackingHistory.length, (idx) {
                            final ev = order.trackingHistory[idx];
                            final isLatest = idx == 0;
                            final isLast =
                                idx == order.trackingHistory.length - 1;
                            final dotColor = isLatest
                                ? orderStatusColor(ev.status)
                                : Colors.grey.shade400;
                            return IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 24,
                                    child: Column(
                                      children: [
                                        Container(
                                          width: isLatest ? 14 : 10,
                                          height: isLatest ? 14 : 10,
                                          margin: const EdgeInsets.only(top: 3),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: dotColor,
                                            border: isLatest
                                                ? Border.all(
                                                    color: dotColor.withValues(
                                                      alpha: 0.3,
                                                    ),
                                                    width: 3,
                                                  )
                                                : null,
                                          ),
                                        ),
                                        if (!isLast)
                                          Expanded(
                                            child: Container(
                                              width: 2,
                                              margin: const EdgeInsets.symmetric(
                                                vertical: 3,
                                              ),
                                              color: Colors.grey.shade300,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        bottom: isLast ? 2 : 14,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            ev.title,
                                            style: TextStyle(
                                              fontWeight: isLatest
                                                  ? FontWeight.w900
                                                  : FontWeight.w700,
                                              fontSize: 13,
                                              color: isLatest
                                                  ? dotColor
                                                  : null,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            ev.description,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${AppFormatters.dateTimeShort(ev.timestamp)} • ${ev.location} • ${ev.updatedBy}',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              color: Colors.grey.shade500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // 5. Staff Update Tracking Panel (Admin / Kasir)
                  if (widget.isStaff && !order.isCancelled) ...[
                    Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: AppTheme.primaryRed.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.edit_location_alt_rounded,
                                  color: AppTheme.primaryRed,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'Update Pelacakan (Admin / Kasir)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => setState(
                                    () => _showUpdateForm = !_showUpdateForm,
                                  ),
                                  child: Text(
                                    _showUpdateForm ? 'Tutup' : 'Ubah Detail',
                                  ),
                                ),
                              ],
                            ),
                            if (quickAction != null && !_showUpdateForm) ...[
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                key: const Key('staff_quick_next_track_button'),
                                icon: Icon(quickAction.icon),
                                label: Text(quickAction.buttonLabel),
                                onPressed: () async {
                                  HapticFeedback.mediumImpact();
                                  final res = await store.updateOrderTracking(
                                    orderId: order.id,
                                    status: quickAction.nextStatus,
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(res.message)),
                                    );
                                  }
                                },
                              ),
                            ],
                            if (_showUpdateForm) ...[
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                initialValue: _selectedStatus,
                                decoration: const InputDecoration(
                                  labelText: 'Status Pengiriman',
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'PENDING',
                                    child: Text('Menunggu Konfirmasi'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'DIKEMAS',
                                    child: Text('Sedang Dikemas'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'DIKIRIM',
                                    child: Text('Dalam Pengiriman'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'SAMPAI',
                                    child: Text('Tiba di Tujuan'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'SELESAI',
                                    child: Text('Pesanan Selesai'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'DIBATALKAN',
                                    child: Text('Batalkan Pesanan'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _selectedStatus = v);
                                  }
                                },
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                initialValue: _selectedCourier,
                                decoration: const InputDecoration(
                                  labelText: 'Kurir / Ekspedisi',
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
                                    setState(() => _selectedCourier = v);
                                  }
                                },
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _resiCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'No. Resi Pengiriman',
                                  prefixIcon: Icon(
                                    Icons.confirmation_number_outlined,
                                    color: AppTheme.primaryRed,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _locationCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Lokasi Paket Saat Ini (Opsional)',
                                  hintText: 'Misal: Gudang Sortir / Kurir menuju alamat',
                                  prefixIcon: Icon(
                                    Icons.my_location_rounded,
                                    color: AppTheme.primaryRed,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _noteCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Keterangan Pelacakan (Opsional)',
                                  prefixIcon: Icon(
                                    Icons.notes_rounded,
                                    color: AppTheme.primaryRed,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                key: const Key('staff_save_track_button'),
                                icon: const Icon(Icons.save_rounded),
                                label: const Text('Simpan Update Pelacakan'),
                                onPressed: () async {
                                  final res = await store.updateOrderTracking(
                                    orderId: order.id,
                                    status: _selectedStatus ?? order.normalizedStatus,
                                    courierName: _selectedCourier,
                                    trackingNumber: _resiCtrl.text,
                                    location: _locationCtrl.text,
                                    note: _noteCtrl.text,
                                  );
                                  _locationCtrl.clear();
                                  _noteCtrl.clear();
                                  setState(() {
                                    _showUpdateForm = false;
                                    _selectedStatus = null;
                                  });
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(res.message)),
                                    );
                                  }
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // 6. Order Items Summary
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Rincian Barang',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...order.items.map(
                            (i) => Padding(
                              padding: const EdgeInsets.only(bottom: 5),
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
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Total Pesanan',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              Text(
                                AppFormatters.rupiah(order.total),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 15.5,
                                  color: AppTheme.primaryRed,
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
            if (canBuyerConfirm) ...[
              const SizedBox(height: 10),
              ElevatedButton.icon(
                key: const Key('buyer_order_received_button'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.check_circle_rounded),
                label: const Text('Pesanan Diterima (Selesaikan)'),
                onPressed: () => _confirmBuyerReceived(context, store, order),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
