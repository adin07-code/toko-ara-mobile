import 'export_service_stub.dart'
    if (dart.library.js_interop) 'export_service_web.dart' as impl;

import '../models/product.dart';
import '../models/transaction.dart';
import '../utils/formatters.dart';

class ExportService {
  static String _csvEscape(Object? value) {
    final raw = (value ?? '').toString();
    if (raw.contains(',') || raw.contains('"') || raw.contains('\n')) {
      return '"${raw.replaceAll('"', '""')}"';
    }
    return raw;
  }

  static String _buildCsv(List<String> headers, List<List<Object?>> rows) {
    // Prefix UTF-8 BOM so Microsoft Excel opens Indonesian Rupiah/UTF-8 cleanly
    final sb = StringBuffer('\uFEFF');
    sb.writeln(headers.map(_csvEscape).join(','));
    for (final row in rows) {
      sb.writeln(row.map(_csvEscape).join(','));
    }
    return sb.toString();
  }

  static String buildSalesCsv(
    List<SaleTransaction> sales, {
    required bool includeCostAndProfit,
  }) {
    final headers = [
      'No Nota',
      'Tanggal',
      'Operator',
      'Customer',
      'Level',
      'Metode Bayar',
      'Status',
      'Total (Rp)',
      'Dibayar (Rp)',
      if (includeCostAndProfit) 'HPP / Modal (Rp)',
      if (includeCostAndProfit) 'Profit (Rp)',
      'Catatan Void',
    ];
    final rows = sales.map((s) {
      return [
        s.invoiceNo,
        AppFormatters.dateTimeShort(s.date),
        s.operatorName,
        s.customerName,
        s.priceTier,
        s.paymentMethod,
        s.isVoided ? 'VOID' : 'AKTIF',
        s.total.toStringAsFixed(0),
        s.paidAmount.toStringAsFixed(0),
        if (includeCostAndProfit) s.totalCost.toStringAsFixed(0),
        if (includeCostAndProfit) s.profit.toStringAsFixed(0),
        s.isVoided ? '${s.voidReason} (${s.voidedBy})' : '',
      ];
    }).toList();
    return _buildCsv(headers, rows);
  }

  static String buildAuditJournalCsv(List<AuditJournalEntry> journal) {
    const headers = [
      'No Jurnal',
      'Waktu',
      'Aktor',
      'Role',
      'Jenis',
      'Referensi',
      'Akun Debit',
      'Akun Kredit',
      'Nominal (Rp)',
      'Reversal',
      'Catatan',
    ];
    final rows = journal.map((j) {
      return [
        j.journalNo,
        AppFormatters.dateTimeShort(j.timestamp),
        j.actor,
        j.role,
        j.type,
        j.refNo,
        j.debitAccount,
        j.creditAccount,
        j.amount.toStringAsFixed(0),
        j.isReversal ? 'YA (${j.reversedRefNo})' : 'TIDAK',
        j.note,
      ];
    }).toList();
    return _buildCsv(headers, rows);
  }

  static String buildShiftClosingCsv(List<ShiftClosingRecord> shifts) {
    const headers = [
      'No Shift',
      'Waktu Tutup',
      'Kasir',
      'Modal Awal (Rp)',
      'Penjualan Tunai (Rp)',
      'Transfer (Rp)',
      'Piutang (Rp)',
      'Target Kas Sistem (Rp)',
      'Hitung Fisik Laci (Rp)',
      'Selisih (Rp)',
      'Jml Transaksi',
      'Catatan',
    ];
    final rows = shifts.map((c) {
      return [
        c.shiftNo,
        AppFormatters.dateTimeShort(c.closedAt),
        c.cashierName,
        c.openingCash.toStringAsFixed(0),
        c.cashSales.toStringAsFixed(0),
        c.transferSales.toStringAsFixed(0),
        c.receivableSales.toStringAsFixed(0),
        c.expectedCash.toStringAsFixed(0),
        c.countedCash.toStringAsFixed(0),
        c.variance.toStringAsFixed(0),
        c.transactionCount,
        c.note,
      ];
    }).toList();
    return _buildCsv(headers, rows);
  }

  static String buildProductsCsv(
    List<Product> products, {
    required bool includeCost,
  }) {
    final headers = [
      'Nama Produk',
      'Grup',
      'Satuan Utama',
      'Barcode',
      'Stok Dasar',
      if (includeCost) 'Harga Beli (Rp)',
      'Harga Umum (Rp)',
      'Harga Member (Rp)',
      'Harga Reseller (Rp)',
      'Harga Khusus (Rp)',
    ];
    final rows = products.map((p) {
      final u = p.defaultUnit;
      return [
        p.namaProduk,
        p.produkGroup,
        u.satuan,
        u.barcode,
        p.stockBase,
        if (includeCost) u.beliBersih.toStringAsFixed(0),
        u.hargaUmum.toStringAsFixed(0),
        u.hargaUmum > u.lowestResellerPrice
            ? (u.hargaUmum - ((u.hargaUmum - u.lowestResellerPrice) * 0.25))
                .round()
                .toString()
            : u.hargaUmum.toStringAsFixed(0),
        u.lowestResellerPrice.toStringAsFixed(0),
        u.hargaKhusus.toStringAsFixed(0),
      ];
    }).toList();
    return _buildCsv(headers, rows);
  }

  /// Downloads file on Web or saves to app documents directory on mobile/desktop.
  static Future<({bool ok, String message})> saveTextFile({
    required String filename,
    required String content,
    String mimeType = 'text/csv;charset=utf-8',
  }) =>
      impl.saveTextFileImpl(
        filename: filename,
        content: content,
        mimeType: mimeType,
      );
}
