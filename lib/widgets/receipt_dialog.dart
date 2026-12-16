import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/partner.dart';
import '../models/transaction.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class ReceiptDialog extends StatelessWidget {
  final SaleTransaction transaction;
  final Branch branch;

  const ReceiptDialog({
    super.key,
    required this.transaction,
    required this.branch,
  });

  String _buildPlainTextReceipt() {
    final buf = StringBuffer();
    buf.writeln('================================');
    buf.writeln('       ${branch.name}');
    buf.writeln(branch.address);
    buf.writeln('Telp: ${branch.phone}');
    buf.writeln('================================');
    buf.writeln('No Faktur : ${transaction.invoiceNo}');
    buf.writeln('Tanggal   : ${AppFormatters.dateTimeShort(transaction.date)}');
    buf.writeln('Kasir     : ${transaction.operatorName} | Sales: ${transaction.salesName}');
    buf.writeln('Customer  : ${transaction.customerName} (${transaction.priceTier})');
    buf.writeln('--------------------------------');
    for (final item in transaction.items) {
      buf.writeln(item.namaProduk);
      final disc = item.discountPercent > 0 ? ' (Disc ${item.discountPercent.toStringAsFixed(0)}%)' : '';
      buf.writeln(
        '  ${item.qty} ${item.satuan} x ${AppFormatters.number(item.hargaSatuan)}$disc = ${AppFormatters.number(item.subtotal)}',
      );
    }
    buf.writeln('--------------------------------');
    buf.writeln('TOTAL     : ${AppFormatters.rupiah(transaction.total)}');
    buf.writeln('BAYAR     : ${AppFormatters.rupiah(transaction.paidAmount)} (${transaction.paymentMethod})');
    if (transaction.changeAmount > 0) {
      buf.writeln('KEMBALI   : ${AppFormatters.rupiah(transaction.changeAmount)}');
    }
    if (transaction.remainingDebt > 0) {
      buf.writeln('PIUTANG   : ${AppFormatters.rupiah(transaction.remainingDebt)}');
    }
    buf.writeln('================================');
    buf.writeln('   Griya Sarana Informatika');
    buf.writeln('  Terima kasih atas kunjungan');
    buf.writeln('================================');
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.receipt_long, color: AppTheme.primaryNavy),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Struk / Nota Penjualan',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(),
              Flexible(
                child: SingleChildScrollView(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFDF7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Image.asset(
                            'assets/images/logo_gsi.png',
                            width: 44,
                            height: 44,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          branch.name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          branch.address,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                        ),
                        Text(
                          'Telp: ${branch.phone}',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                        ),
                        const Divider(height: 18),
                        _metaRow('No Faktur', transaction.invoiceNo),
                        _metaRow('Tanggal', AppFormatters.dateTimeShort(transaction.date)),
                        _metaRow('Cabang', transaction.cabang),
                        _metaRow('Operator / Sales', '${transaction.operatorName} / ${transaction.salesName}'),
                        _metaRow('Customer', '${transaction.customerName} (${transaction.priceTier})'),
                        const Divider(height: 18),
                        ...transaction.items.map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.namaProduk,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${item.qty} ${item.satuan} x ${AppFormatters.number(item.hargaSatuan)}${item.discountPercent > 0 ? ' (-${item.discountPercent.toStringAsFixed(0)}%)' : ''}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                    Text(
                                      AppFormatters.number(item.subtotal),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 16),
                        _totalRow(
                          'TOTAL',
                          AppFormatters.rupiah(transaction.total),
                          bold: true,
                          size: 15,
                        ),
                        const SizedBox(height: 4),
                        _totalRow(
                          'Bayar (${transaction.paymentMethod})',
                          AppFormatters.rupiah(transaction.paidAmount),
                        ),
                        if (transaction.changeAmount > 0)
                          _totalRow(
                            'Kembalian',
                            AppFormatters.rupiah(transaction.changeAmount),
                            color: AppTheme.posGreen,
                          ),
                        if (transaction.remainingDebt > 0)
                          _totalRow(
                            'Masuk Piutang',
                            AppFormatters.rupiah(transaction.remainingDebt),
                            color: Colors.red.shade700,
                          ),
                        const Divider(height: 18),
                        const Text(
                          'Griya Sarana Informatika • POS Mobile\nTerima kasih telah berbelanja!',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('Salin Struk'),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: _buildPlainTextReceipt()),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Teks struk disalin ke clipboard (siap cetak / WA)'),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.posGreen,
                      ),
                      icon: const Icon(Icons.print, size: 18),
                      label: const Text('Cetak / Selesai'),
                      onPressed: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Struk ${transaction.invoiceNo} dikirim ke antrean cetak Bluetooth/Thermal',
                            ),
                          ),
                        );
                      },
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

  Widget _metaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalRow(
    String label,
    String value, {
    bool bold = false,
    double size = 13,
    Color? color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: size,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            color: color,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: size,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}
