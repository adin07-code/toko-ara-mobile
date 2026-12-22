import '../services/rust_pos_engine.dart';

class CartItem {
  final String productId;
  final String cabang;
  final String barcode;
  final String namaProduk;
  final String satuan;
  final int isiPacking;
  final int qty;
  final double hargaSatuan;
  final double hargaPokok;
  final double discountPercent;

  const CartItem({
    required this.productId,
    required this.cabang,
    required this.barcode,
    required this.namaProduk,
    required this.satuan,
    required this.isiPacking,
    required this.qty,
    required this.hargaSatuan,
    required this.hargaPokok,
    this.discountPercent = 0,
  });

  double get grossTotal => qty * hargaSatuan;
  double get subtotal =>
      RustPosEngine.calcLineTotal(qty, hargaSatuan, discountPercent);
  double get discountAmount => grossTotal - subtotal;
  double get totalCost => qty * hargaPokok;
  double get profit => subtotal - totalCost;

  CartItem copyWith({
    String? productId,
    String? cabang,
    String? barcode,
    String? namaProduk,
    String? satuan,
    int? isiPacking,
    int? qty,
    double? hargaSatuan,
    double? hargaPokok,
    double? discountPercent,
  }) {
    return CartItem(
      productId: productId ?? this.productId,
      cabang: cabang ?? this.cabang,
      barcode: barcode ?? this.barcode,
      namaProduk: namaProduk ?? this.namaProduk,
      satuan: satuan ?? this.satuan,
      isiPacking: isiPacking ?? this.isiPacking,
      qty: qty ?? this.qty,
      hargaSatuan: hargaSatuan ?? this.hargaSatuan,
      hargaPokok: hargaPokok ?? this.hargaPokok,
      discountPercent: discountPercent ?? this.discountPercent,
    );
  }

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'cabang': cabang,
        'barcode': barcode,
        'namaProduk': namaProduk,
        'satuan': satuan,
        'isiPacking': isiPacking,
        'qty': qty,
        'hargaSatuan': hargaSatuan,
        'hargaPokok': hargaPokok,
        'discountPercent': discountPercent,
      };

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
        productId: json['productId'] as String,
        cabang: json['cabang'] as String? ?? 'GSI PUSAT',
        barcode: json['barcode'] as String? ?? '',
        namaProduk: json['namaProduk'] as String,
        satuan: json['satuan'] as String? ?? 'PCS',
        isiPacking: (json['isiPacking'] as num?)?.toInt() ?? 1,
        qty: (json['qty'] as num?)?.toInt() ?? 1,
        hargaSatuan: (json['hargaSatuan'] as num?)?.toDouble() ?? 0,
        hargaPokok: (json['hargaPokok'] as num?)?.toDouble() ?? 0,
        discountPercent: (json['discountPercent'] as num?)?.toDouble() ?? 0,
      );
}

class SaleTransaction {
  final String id;
  final String invoiceNo;
  final DateTime date;
  final String cabang;
  final String operatorName;
  final String salesName;
  final String customerId;
  final String customerName;
  final String priceTier;
  final String paymentMethod; // TUNAI, TRANSFER, PIUTANG
  final double total;
  final double paidAmount;
  final double changeAmount;
  final double totalCost;
  final List<CartItem> items;
  final bool isVoided;
  final String voidReason;
  final String voidedBy;
  final DateTime? voidedAt;
  final String idempotencyKey;
  final String? sourceOrderId;

  const SaleTransaction({
    required this.id,
    required this.invoiceNo,
    required this.date,
    required this.cabang,
    required this.operatorName,
    required this.salesName,
    required this.customerId,
    required this.customerName,
    required this.priceTier,
    required this.paymentMethod,
    required this.total,
    required this.paidAmount,
    required this.changeAmount,
    required this.totalCost,
    required this.items,
    this.isVoided = false,
    this.voidReason = '',
    this.voidedBy = '',
    this.voidedAt,
    this.idempotencyKey = '',
    this.sourceOrderId,
  });

  double get profit => isVoided ? 0 : (total - totalCost);
  double get remainingDebt =>
      isVoided ? 0 : (total > paidAmount ? total - paidAmount : 0);

  SaleTransaction copyWith({
    bool? isVoided,
    String? voidReason,
    String? voidedBy,
    DateTime? voidedAt,
  }) =>
      SaleTransaction(
        id: id,
        invoiceNo: invoiceNo,
        date: date,
        cabang: cabang,
        operatorName: operatorName,
        salesName: salesName,
        customerId: customerId,
        customerName: customerName,
        priceTier: priceTier,
        paymentMethod: paymentMethod,
        total: total,
        paidAmount: paidAmount,
        changeAmount: changeAmount,
        totalCost: totalCost,
        items: items,
        isVoided: isVoided ?? this.isVoided,
        voidReason: voidReason ?? this.voidReason,
        voidedBy: voidedBy ?? this.voidedBy,
        voidedAt: voidedAt ?? this.voidedAt,
        idempotencyKey: idempotencyKey,
        sourceOrderId: sourceOrderId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'invoiceNo': invoiceNo,
        'date': date.toIso8601String(),
        'cabang': cabang,
        'operatorName': operatorName,
        'salesName': salesName,
        'customerId': customerId,
        'customerName': customerName,
        'priceTier': priceTier,
        'paymentMethod': paymentMethod,
        'total': total,
        'paidAmount': paidAmount,
        'changeAmount': changeAmount,
        'totalCost': totalCost,
        'items': items.map((e) => e.toJson()).toList(),
        'isVoided': isVoided,
        'voidReason': voidReason,
        'voidedBy': voidedBy,
        'voidedAt': voidedAt?.toIso8601String(),
        'idempotencyKey': idempotencyKey,
        'sourceOrderId': sourceOrderId,
      };

  factory SaleTransaction.fromJson(Map<String, dynamic> json) => SaleTransaction(
        id: json['id'] as String,
        invoiceNo: json['invoiceNo'] as String,
        date: DateTime.parse(json['date'] as String),
        cabang: json['cabang'] as String? ?? 'GSI PUSAT',
        operatorName: json['operatorName'] as String? ?? 'ADMIN',
        salesName: json['salesName'] as String? ?? 'UMUM',
        customerId: json['customerId'] as String? ?? 'cust-a',
        customerName: json['customerName'] as String? ?? 'A (UMUM)',
        priceTier: json['priceTier'] as String? ?? 'UMUM',
        paymentMethod: json['paymentMethod'] as String? ?? 'TUNAI',
        total: (json['total'] as num?)?.toDouble() ?? 0,
        paidAmount: (json['paidAmount'] as num?)?.toDouble() ?? 0,
        changeAmount: (json['changeAmount'] as num?)?.toDouble() ?? 0,
        totalCost: (json['totalCost'] as num?)?.toDouble() ?? 0,
        items: (json['items'] as List<dynamic>)
            .map((e) => CartItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        isVoided: json['isVoided'] as bool? ?? false,
        voidReason: json['voidReason'] as String? ?? '',
        voidedBy: json['voidedBy'] as String? ?? '',
        voidedAt: json['voidedAt'] != null
            ? DateTime.tryParse(json['voidedAt'] as String)
            : null,
        idempotencyKey: json['idempotencyKey'] as String? ?? '',
        sourceOrderId: json['sourceOrderId'] as String?,
      );
}

class PurchaseTransaction {
  final String id;
  final String invoiceNo;
  final DateTime date;
  final String cabang;
  final String supplierId;
  final String supplierName;
  final String paymentMethod; // TUNAI, TRANSFER, HUTANG
  final double total;
  final double paidAmount;
  final List<CartItem> items;

  const PurchaseTransaction({
    required this.id,
    required this.invoiceNo,
    required this.date,
    required this.cabang,
    required this.supplierId,
    required this.supplierName,
    required this.paymentMethod,
    required this.total,
    required this.paidAmount,
    required this.items,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'invoiceNo': invoiceNo,
        'date': date.toIso8601String(),
        'cabang': cabang,
        'supplierId': supplierId,
        'supplierName': supplierName,
        'paymentMethod': paymentMethod,
        'total': total,
        'paidAmount': paidAmount,
        'items': items.map((e) => e.toJson()).toList(),
      };

  factory PurchaseTransaction.fromJson(Map<String, dynamic> json) =>
      PurchaseTransaction(
        id: json['id'] as String,
        invoiceNo: json['invoiceNo'] as String,
        date: DateTime.parse(json['date'] as String),
        cabang: json['cabang'] as String? ?? 'GSI PUSAT',
        supplierId: json['supplierId'] as String,
        supplierName: json['supplierName'] as String,
        paymentMethod: json['paymentMethod'] as String? ?? 'TUNAI',
        total: (json['total'] as num?)?.toDouble() ?? 0,
        paidAmount: (json['paidAmount'] as num?)?.toDouble() ?? 0,
        items: (json['items'] as List<dynamic>)
            .map((e) => CartItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class ReturnTransaction {
  final String id;
  final String invoiceNo;
  final DateTime date;
  final String cabang;
  final String type; // PENJUALAN or PEMBELIAN
  final String partnerName;
  final String productName;
  final String satuan;
  final int qty;
  final double total;
  final String reason;

  const ReturnTransaction({
    required this.id,
    required this.invoiceNo,
    required this.date,
    required this.cabang,
    required this.type,
    required this.partnerName,
    required this.productName,
    required this.satuan,
    required this.qty,
    required this.total,
    required this.reason,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'invoiceNo': invoiceNo,
        'date': date.toIso8601String(),
        'cabang': cabang,
        'type': type,
        'partnerName': partnerName,
        'productName': productName,
        'satuan': satuan,
        'qty': qty,
        'total': total,
        'reason': reason,
      };

  factory ReturnTransaction.fromJson(Map<String, dynamic> json) =>
      ReturnTransaction(
        id: json['id'] as String,
        invoiceNo: json['invoiceNo'] as String,
        date: DateTime.parse(json['date'] as String),
        cabang: json['cabang'] as String? ?? 'GSI PUSAT',
        type: json['type'] as String? ?? 'PENJUALAN',
        partnerName: json['partnerName'] as String? ?? '-',
        productName: json['productName'] as String? ?? '-',
        satuan: json['satuan'] as String? ?? 'PCS',
        qty: (json['qty'] as num?)?.toInt() ?? 1,
        total: (json['total'] as num?)?.toDouble() ?? 0,
        reason: json['reason'] as String? ?? '-',
      );
}

class StockOpnameRecord {
  final String id;
  final DateTime date;
  final String cabang;
  final String productId;
  final String productName;
  final int systemStock;
  final int actualStock;
  final String note;

  const StockOpnameRecord({
    required this.id,
    required this.date,
    required this.cabang,
    required this.productId,
    required this.productName,
    required this.systemStock,
    required this.actualStock,
    required this.note,
  });

  int get diff => actualStock - systemStock;

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'cabang': cabang,
        'productId': productId,
        'productName': productName,
        'systemStock': systemStock,
        'actualStock': actualStock,
        'note': note,
      };

  factory StockOpnameRecord.fromJson(Map<String, dynamic> json) =>
      StockOpnameRecord(
        id: json['id'] as String,
        date: DateTime.parse(json['date'] as String),
        cabang: json['cabang'] as String? ?? 'GSI PUSAT',
        productId: json['productId'] as String,
        productName: json['productName'] as String,
        systemStock: (json['systemStock'] as num?)?.toInt() ?? 0,
        actualStock: (json['actualStock'] as num?)?.toInt() ?? 0,
        note: json['note'] as String? ?? '',
      );
}

class StockMovement {
  final String id;
  final DateTime date;
  final String cabang;
  final String productName;
  final String type; // PENJUALAN, PEMBELIAN, RETUR, OPNAME
  final int deltaBase;
  final int afterStock;
  final String refNo;

  const StockMovement({
    required this.id,
    required this.date,
    required this.cabang,
    required this.productName,
    required this.type,
    required this.deltaBase,
    required this.afterStock,
    required this.refNo,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'cabang': cabang,
        'productName': productName,
        'type': type,
        'deltaBase': deltaBase,
        'afterStock': afterStock,
        'refNo': refNo,
      };

  factory StockMovement.fromJson(Map<String, dynamic> json) => StockMovement(
        id: json['id'] as String,
        date: DateTime.parse(json['date'] as String),
        cabang: json['cabang'] as String? ?? 'GSI PUSAT',
        productName: json['productName'] as String,
        type: json['type'] as String,
        deltaBase: (json['deltaBase'] as num?)?.toInt() ?? 0,
        afterStock: (json['afterStock'] as num?)?.toInt() ?? 0,
        refNo: json['refNo'] as String? ?? '-',
      );
}

class DebtPaymentRecord {
  final String id;
  final DateTime date;
  final String cabang;
  final String type; // PIUTANG or HUTANG
  final String partnerName;
  final double amount;
  final String method;
  final String note;

  const DebtPaymentRecord({
    required this.id,
    required this.date,
    required this.cabang,
    required this.type,
    required this.partnerName,
    required this.amount,
    required this.method,
    required this.note,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'cabang': cabang,
        'type': type,
        'partnerName': partnerName,
        'amount': amount,
        'method': method,
        'note': note,
      };

  factory DebtPaymentRecord.fromJson(Map<String, dynamic> json) =>
      DebtPaymentRecord(
        id: json['id'] as String,
        date: DateTime.parse(json['date'] as String),
        cabang: json['cabang'] as String? ?? 'GSI PUSAT',
        type: json['type'] as String,
        partnerName: json['partnerName'] as String,
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        method: json['method'] as String? ?? 'TUNAI',
        note: json['note'] as String? ?? '',
      );
}

class OrderTrackingEvent {
  final String status; // PENDING, DIKEMAS, DIKIRIM, SAMPAI, SELESAI, DIBATALKAN
  final String title;
  final String description;
  final String location;
  final DateTime timestamp;
  final String updatedBy;

  const OrderTrackingEvent({
    required this.status,
    required this.title,
    required this.description,
    this.location = 'GSI PUSAT',
    required this.timestamp,
    this.updatedBy = 'SISTEM GSI',
  });

  Map<String, dynamic> toJson() => {
        'status': status,
        'title': title,
        'description': description,
        'location': location,
        'timestamp': timestamp.toIso8601String(),
        'updatedBy': updatedBy,
      };

  factory OrderTrackingEvent.fromJson(Map<String, dynamic> json) =>
      OrderTrackingEvent(
        status: json['status'] as String? ?? 'PENDING',
        title: json['title'] as String? ?? 'Update Pesanan',
        description: json['description'] as String? ?? '',
        location: json['location'] as String? ?? 'GSI PUSAT',
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
            DateTime.now(),
        updatedBy: json['updatedBy'] as String? ?? 'SISTEM GSI',
      );
}

class CustomerOrder {
  static const List<String> stageOrder = [
    'PENDING',
    'DIKEMAS',
    'DIKIRIM',
    'SAMPAI',
    'SELESAI',
  ];

  static const List<String> courierOptions = [
    'Kurir Toko GSI',
    'Ambil di Toko',
    'J&T Express',
    'JNE Reguler',
    'SiCepat',
    'SPX Express',
    'GoSend / Grab',
  ];

  final String id;
  final String orderNo;
  final DateTime date;
  final String cabang;
  final String customerId;
  final String customerName;
  final String status; // PENDING, DIKEMAS, DIKIRIM, SAMPAI, SELESAI, DIBATALKAN
  final List<CartItem> items;
  final String courierName;
  final String trackingNumber;
  final String deliveryAddress;
  final String recipientPhone;
  final String estimatedDelivery;
  final List<OrderTrackingEvent> trackingHistory;
  final bool stockDeducted;
  final String paymentMethod; // TUNAI, TRANSFER, COD, TEMPO_B2B
  final double codAmount;
  final bool codCollected;
  final bool codSettled;
  final String proofRecipientName;
  final String proofPhotoNote;
  final String deliveryIssueReason;

  const CustomerOrder({
    required this.id,
    required this.orderNo,
    required this.date,
    required this.cabang,
    required this.customerId,
    required this.customerName,
    required this.status,
    required this.items,
    this.courierName = 'Kurir Toko GSI',
    this.trackingNumber = '',
    this.deliveryAddress = '-',
    this.recipientPhone = '-',
    this.estimatedDelivery = 'Estimasi 1-2 hari kerja',
    this.trackingHistory = const [],
    this.stockDeducted = false,
    this.paymentMethod = 'TUNAI',
    this.codAmount = 0,
    this.codCollected = false,
    this.codSettled = false,
    this.proofRecipientName = '',
    this.proofPhotoNote = '',
    this.deliveryIssueReason = '',
  });

  double get total => items.fold(0, (sum, i) => sum + i.subtotal);

  String get normalizedStatus => status == 'DIPROSES' ? 'DIKEMAS' : status;

  bool get isCancelled => normalizedStatus == 'DIBATALKAN';
  bool get isFailedDelivery => normalizedStatus == 'GAGAL_KIRIM';
  bool get isFieldReturned => normalizedStatus == 'RETUR_LAPANGAN';
  bool get isCod => paymentMethod == 'COD';

  int get stageIndex {
    if (isCancelled || isFieldReturned) return -1;
    if (isFailedDelivery) return 2;
    final idx = stageOrder.indexOf(normalizedStatus);
    return idx == -1 ? 0 : idx;
  }

  String get statusLabel {
    switch (normalizedStatus) {
      case 'PENDING':
        return 'Menunggu Konfirmasi';
      case 'DIKEMAS':
        return 'Sedang Dikemas';
      case 'DIKIRIM':
        return 'Dalam Pengiriman';
      case 'SAMPAI':
        return 'Tiba di Tujuan';
      case 'SELESAI':
        return 'Pesanan Selesai';
      case 'GAGAL_KIRIM':
        return 'Gagal Kirim';
      case 'RETUR_LAPANGAN':
        return 'Retur Lapangan';
      case 'DIBATALKAN':
        return 'Dibatalkan';
      default:
        return status;
    }
  }

  OrderTrackingEvent? get latestEvent =>
      trackingHistory.isEmpty ? null : trackingHistory.first;

  CustomerOrder copyWith({
    String? status,
    String? courierName,
    String? trackingNumber,
    String? deliveryAddress,
    String? recipientPhone,
    String? estimatedDelivery,
    List<OrderTrackingEvent>? trackingHistory,
    bool? stockDeducted,
    String? paymentMethod,
    double? codAmount,
    bool? codCollected,
    bool? codSettled,
    String? proofRecipientName,
    String? proofPhotoNote,
    String? deliveryIssueReason,
  }) =>
      CustomerOrder(
        id: id,
        orderNo: orderNo,
        date: date,
        cabang: cabang,
        customerId: customerId,
        customerName: customerName,
        status: status ?? this.status,
        items: items,
        courierName: courierName ?? this.courierName,
        trackingNumber: trackingNumber ?? this.trackingNumber,
        deliveryAddress: deliveryAddress ?? this.deliveryAddress,
        recipientPhone: recipientPhone ?? this.recipientPhone,
        estimatedDelivery: estimatedDelivery ?? this.estimatedDelivery,
        trackingHistory: trackingHistory ?? this.trackingHistory,
        stockDeducted: stockDeducted ?? this.stockDeducted,
        paymentMethod: paymentMethod ?? this.paymentMethod,
        codAmount: codAmount ?? this.codAmount,
        codCollected: codCollected ?? this.codCollected,
        codSettled: codSettled ?? this.codSettled,
        proofRecipientName: proofRecipientName ?? this.proofRecipientName,
        proofPhotoNote: proofPhotoNote ?? this.proofPhotoNote,
        deliveryIssueReason: deliveryIssueReason ?? this.deliveryIssueReason,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'orderNo': orderNo,
        'date': date.toIso8601String(),
        'cabang': cabang,
        'customerId': customerId,
        'customerName': customerName,
        'status': status,
        'items': items.map((e) => e.toJson()).toList(),
        'courierName': courierName,
        'trackingNumber': trackingNumber,
        'deliveryAddress': deliveryAddress,
        'recipientPhone': recipientPhone,
        'estimatedDelivery': estimatedDelivery,
        'trackingHistory': trackingHistory.map((e) => e.toJson()).toList(),
        'stockDeducted': stockDeducted,
        'paymentMethod': paymentMethod,
        'codAmount': codAmount,
        'codCollected': codCollected,
        'codSettled': codSettled,
        'proofRecipientName': proofRecipientName,
        'proofPhotoNote': proofPhotoNote,
        'deliveryIssueReason': deliveryIssueReason,
      };

  factory CustomerOrder.fromJson(Map<String, dynamic> json) {
    final parsedDate = DateTime.parse(json['date'] as String);
    final rawStatus = json['status'] as String? ?? 'PENDING';
    final normStatus = rawStatus == 'DIPROSES' ? 'DIKEMAS' : rawStatus;
    final rawHistory = (json['trackingHistory'] as List<dynamic>?)
            ?.map((e) => OrderTrackingEvent.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    return CustomerOrder(
      id: json['id'] as String,
      orderNo: json['orderNo'] as String,
      date: parsedDate,
      cabang: json['cabang'] as String? ?? 'GSI PUSAT',
      customerId: json['customerId'] as String,
      customerName: json['customerName'] as String,
      status: normStatus,
      items: (json['items'] as List<dynamic>)
          .map((e) => CartItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      courierName: json['courierName'] as String? ?? 'Kurir Toko GSI',
      trackingNumber: json['trackingNumber'] as String? ?? '',
      deliveryAddress: json['deliveryAddress'] as String? ?? '-',
      recipientPhone: json['recipientPhone'] as String? ?? '-',
      estimatedDelivery:
          json['estimatedDelivery'] as String? ?? 'Estimasi 1-2 hari kerja',
      trackingHistory: rawHistory.isNotEmpty
          ? rawHistory
          : [
              OrderTrackingEvent(
                status: normStatus,
                title: 'Pesanan dibuat',
                description: 'Pesanan berhasil masuk ke sistem GSI.',
                location: json['cabang'] as String? ?? 'GSI PUSAT',
                timestamp: parsedDate,
              ),
            ],
      stockDeducted: json['stockDeducted'] as bool? ?? false,
      paymentMethod: json['paymentMethod'] as String? ?? 'TUNAI',
      codAmount: (json['codAmount'] as num?)?.toDouble() ?? 0,
      codCollected: json['codCollected'] as bool? ?? false,
      codSettled: json['codSettled'] as bool? ?? false,
      proofRecipientName: json['proofRecipientName'] as String? ?? '',
      proofPhotoNote: json['proofPhotoNote'] as String? ?? '',
      deliveryIssueReason: json['deliveryIssueReason'] as String? ?? '',
    );
  }
}

/// Jurnal Akuntansi & Audit Immutable (append-only, tidak pernah dihapus keras).
class AuditJournalEntry {
  final String id;
  final String journalNo;
  final DateTime timestamp;
  final String actor;
  final String role;
  final String type; // SALE, VOID_SALE, PURCHASE, RETURN, DEBT_PAYMENT, SHIFT_CLOSE, STOCK_OPNAME
  final String refNo;
  final String debitAccount;
  final String creditAccount;
  final double amount;
  final String note;
  final bool isReversal;
  final String reversedRefNo;

  const AuditJournalEntry({
    required this.id,
    required this.journalNo,
    required this.timestamp,
    required this.actor,
    required this.role,
    required this.type,
    required this.refNo,
    required this.debitAccount,
    required this.creditAccount,
    required this.amount,
    required this.note,
    this.isReversal = false,
    this.reversedRefNo = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'journalNo': journalNo,
        'timestamp': timestamp.toIso8601String(),
        'actor': actor,
        'role': role,
        'type': type,
        'refNo': refNo,
        'debitAccount': debitAccount,
        'creditAccount': creditAccount,
        'amount': amount,
        'note': note,
        'isReversal': isReversal,
        'reversedRefNo': reversedRefNo,
      };

  factory AuditJournalEntry.fromJson(Map<String, dynamic> json) =>
      AuditJournalEntry(
        id: json['id'] as String? ?? 'jrn-0',
        journalNo: json['journalNo'] as String? ?? 'JRN-0000',
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
            DateTime.now(),
        actor: json['actor'] as String? ?? 'SYSTEM',
        role: json['role'] as String? ?? 'ADMIN',
        type: json['type'] as String? ?? 'SALE',
        refNo: json['refNo'] as String? ?? '-',
        debitAccount: json['debitAccount'] as String? ?? '1-1100 Kas',
        creditAccount: json['creditAccount'] as String? ?? '4-1000 Penjualan',
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        note: json['note'] as String? ?? '',
        isReversal: json['isReversal'] as bool? ?? false,
        reversedRefNo: json['reversedRefNo'] as String? ?? '',
      );
}

/// Rekonsiliasi Tutup Kasir (Blind Count) per Shift.
class ShiftClosingRecord {
  final String id;
  final String shiftNo;
  final DateTime closedAt;
  final String cabang;
  final String cashierName;
  final double openingCash;
  final double cashSales;
  final double transferSales;
  final double receivableSales;
  final double expectedCash;
  final double countedCash;
  final int transactionCount;
  final String note;

  const ShiftClosingRecord({
    required this.id,
    required this.shiftNo,
    required this.closedAt,
    required this.cabang,
    required this.cashierName,
    required this.openingCash,
    required this.cashSales,
    required this.transferSales,
    required this.receivableSales,
    required this.expectedCash,
    required this.countedCash,
    required this.transactionCount,
    this.note = '',
  });

  double get variance => countedCash - expectedCash;
  double get totalSales => cashSales + transferSales + receivableSales;

  Map<String, dynamic> toJson() => {
        'id': id,
        'shiftNo': shiftNo,
        'closedAt': closedAt.toIso8601String(),
        'cabang': cabang,
        'cashierName': cashierName,
        'openingCash': openingCash,
        'cashSales': cashSales,
        'transferSales': transferSales,
        'receivableSales': receivableSales,
        'expectedCash': expectedCash,
        'countedCash': countedCash,
        'transactionCount': transactionCount,
        'note': note,
      };

  factory ShiftClosingRecord.fromJson(Map<String, dynamic> json) =>
      ShiftClosingRecord(
        id: json['id'] as String? ?? 'shf-0',
        shiftNo: json['shiftNo'] as String? ?? 'SHF-0000',
        closedAt: DateTime.tryParse(json['closedAt'] as String? ?? '') ??
            DateTime.now(),
        cabang: json['cabang'] as String? ?? 'GSI PUSAT',
        cashierName: json['cashierName'] as String? ?? 'KASIR',
        openingCash: (json['openingCash'] as num?)?.toDouble() ?? 0,
        cashSales: (json['cashSales'] as num?)?.toDouble() ?? 0,
        transferSales: (json['transferSales'] as num?)?.toDouble() ?? 0,
        receivableSales: (json['receivableSales'] as num?)?.toDouble() ?? 0,
        expectedCash: (json['expectedCash'] as num?)?.toDouble() ?? 0,
        countedCash: (json['countedCash'] as num?)?.toDouble() ?? 0,
        transactionCount: (json['transactionCount'] as num?)?.toInt() ?? 0,
        note: json['note'] as String? ?? '',
      );
}

/// Item Antrean Sinkronisasi dengan Idempotency Key & Retry Count.
class SyncQueueItem {
  final String idempotencyKey;
  final String action;
  final String summary;
  final DateTime createdAt;
  final int retryCount;
  final String status; // PENDING, SYNCED, FAILED
  final String lastError;

  const SyncQueueItem({
    required this.idempotencyKey,
    required this.action,
    required this.summary,
    required this.createdAt,
    this.retryCount = 0,
    this.status = 'PENDING',
    this.lastError = '',
  });

  SyncQueueItem copyWith({
    int? retryCount,
    String? status,
    String? lastError,
  }) =>
      SyncQueueItem(
        idempotencyKey: idempotencyKey,
        action: action,
        summary: summary,
        createdAt: createdAt,
        retryCount: retryCount ?? this.retryCount,
        status: status ?? this.status,
        lastError: lastError ?? this.lastError,
      );

  Map<String, dynamic> toJson() => {
        'idempotencyKey': idempotencyKey,
        'action': action,
        'summary': summary,
        'createdAt': createdAt.toIso8601String(),
        'retryCount': retryCount,
        'status': status,
        'lastError': lastError,
      };

  factory SyncQueueItem.fromJson(Map<String, dynamic> json) => SyncQueueItem(
        idempotencyKey: json['idempotencyKey'] as String? ?? 'idem-0',
        action: json['action'] as String? ?? 'SYNC_PUSH',
        summary: json['summary'] as String? ?? 'Sinkronisasi data',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        retryCount: (json['retryCount'] as num?)?.toInt() ?? 0,
        status: json['status'] as String? ?? 'PENDING',
        lastError: json['lastError'] as String? ?? '',
      );
}

/// Slot Auto-Backup Terenkripsi Terjadwal.
class ScheduledBackupSlot {
  final String id;
  final String label;
  final DateTime createdAt;
  final String encryptedPayload;
  final int itemCountSummary;

  const ScheduledBackupSlot({
    required this.id,
    required this.label,
    required this.createdAt,
    required this.encryptedPayload,
    required this.itemCountSummary,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'createdAt': createdAt.toIso8601String(),
        'encryptedPayload': encryptedPayload,
        'itemCountSummary': itemCountSummary,
      };

  factory ScheduledBackupSlot.fromJson(Map<String, dynamic> json) =>
      ScheduledBackupSlot(
        id: json['id'] as String? ?? 'bkp-0',
        label: json['label'] as String? ?? 'Auto-Backup Terjadwal',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        encryptedPayload: json['encryptedPayload'] as String? ?? '',
        itemCountSummary: (json['itemCountSummary'] as num?)?.toInt() ?? 0,
      );
}

/// Alur Request Approval Berjenjang dari Kasir ke Admin/Kepala Cabang (Void Nota & Diskon > Batas Kasir).
class ApprovalRequest {
  final String id;
  final String requestNo;
  final String cabang;
  final String type; // VOID_SALE, DISCOUNT_OVERRIDE
  final String status; // PENDING, APPROVED, REJECTED
  final String requestedBy;
  final DateTime requestedAt;
  final String targetId;
  final String targetRefNo;
  final double requestedValue; // nominal nota atau persentase diskon diminta
  final String reason;
  final String reviewedBy;
  final DateTime? reviewedAt;
  final String reviewNote;

  const ApprovalRequest({
    required this.id,
    required this.requestNo,
    this.cabang = 'GSI PUSAT',
    required this.type,
    required this.status,
    required this.requestedBy,
    required this.requestedAt,
    required this.targetId,
    required this.targetRefNo,
    required this.requestedValue,
    required this.reason,
    this.reviewedBy = '',
    this.reviewedAt,
    this.reviewNote = '',
  });

  ApprovalRequest copyWith({
    String? status,
    String? reviewedBy,
    DateTime? reviewedAt,
    String? reviewNote,
  }) =>
      ApprovalRequest(
        id: id,
        requestNo: requestNo,
        cabang: cabang,
        type: type,
        status: status ?? this.status,
        requestedBy: requestedBy,
        requestedAt: requestedAt,
        targetId: targetId,
        targetRefNo: targetRefNo,
        requestedValue: requestedValue,
        reason: reason,
        reviewedBy: reviewedBy ?? this.reviewedBy,
        reviewedAt: reviewedAt ?? this.reviewedAt,
        reviewNote: reviewNote ?? this.reviewNote,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'requestNo': requestNo,
        'cabang': cabang,
        'type': type,
        'status': status,
        'requestedBy': requestedBy,
        'requestedAt': requestedAt.toIso8601String(),
        'targetId': targetId,
        'targetRefNo': targetRefNo,
        'requestedValue': requestedValue,
        'reason': reason,
        'reviewedBy': reviewedBy,
        'reviewedAt': reviewedAt?.toIso8601String(),
        'reviewNote': reviewNote,
      };

  factory ApprovalRequest.fromJson(Map<String, dynamic> json) =>
      ApprovalRequest(
        id: json['id'] as String? ?? 'apr-0',
        requestNo: json['requestNo'] as String? ?? 'APR-0000',
        cabang: json['cabang'] as String? ?? 'GSI PUSAT',
        type: json['type'] as String? ?? 'VOID_SALE',
        status: json['status'] as String? ?? 'PENDING',
        requestedBy: json['requestedBy'] as String? ?? 'KASIR',
        requestedAt: DateTime.tryParse(json['requestedAt'] as String? ?? '') ??
            DateTime.now(),
        targetId: json['targetId'] as String? ?? '',
        targetRefNo: json['targetRefNo'] as String? ?? '-',
        requestedValue: (json['requestedValue'] as num?)?.toDouble() ?? 0,
        reason: json['reason'] as String? ?? '',
        reviewedBy: json['reviewedBy'] as String? ?? '',
        reviewedAt: json['reviewedAt'] != null
            ? DateTime.tryParse(json['reviewedAt'] as String)
            : null,
        reviewNote: json['reviewNote'] as String? ?? '',
      );
}

/// Rekonsiliasi Setoran COD Kurir Terpisah dari Laci Kasir (Blind Count Setoran COD).
class CourierSettlementRecord {
  final String id;
  final String settlementNo;
  final String cabang;
  final DateTime settledAt;
  final String courierName;
  final List<String> orderNos;
  final double expectedCod;
  final double depositedCod;
  final String receivedBy;
  final String note;

  const CourierSettlementRecord({
    required this.id,
    required this.settlementNo,
    this.cabang = 'GSI PUSAT',
    required this.settledAt,
    required this.courierName,
    required this.orderNos,
    required this.expectedCod,
    required this.depositedCod,
    required this.receivedBy,
    this.note = '',
  });

  double get variance => depositedCod - expectedCod;

  Map<String, dynamic> toJson() => {
        'id': id,
        'settlementNo': settlementNo,
        'cabang': cabang,
        'settledAt': settledAt.toIso8601String(),
        'courierName': courierName,
        'orderNos': orderNos,
        'expectedCod': expectedCod,
        'depositedCod': depositedCod,
        'receivedBy': receivedBy,
        'note': note,
      };

  factory CourierSettlementRecord.fromJson(Map<String, dynamic> json) =>
      CourierSettlementRecord(
        id: json['id'] as String? ?? 'cod-0',
        settlementNo: json['settlementNo'] as String? ?? 'COD-0000',
        cabang: json['cabang'] as String? ?? 'GSI PUSAT',
        settledAt: DateTime.tryParse(json['settledAt'] as String? ?? '') ??
            DateTime.now(),
        courierName: json['courierName'] as String? ?? 'KURIR',
        orderNos: (json['orderNos'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        expectedCod: (json['expectedCod'] as num?)?.toDouble() ?? 0,
        depositedCod: (json['depositedCod'] as num?)?.toDouble() ?? 0,
        receivedBy: json['receivedBy'] as String? ?? 'ADMIN',
        note: json['note'] as String? ?? '',
      );
}

/// Transfer Stok Antar Cabang Multi-Toko:
/// DRAFT -> APPROVED -> IN_TRANSIT -> RECEIVED_PARTIAL / RECEIVED_FULL / CANCELLED
class StockTransfer {
  final String id;
  final String transferNo;
  final String fromBranch;
  final String toBranch;
  final String status;
  final String productId;
  final String productName;
  final String satuan;
  final int isiPacking;
  final int qtyRequested;
  final int qtySent;
  final int qtyReceived;
  final int qtyDamaged;
  final String createdBy;
  final DateTime createdAt;
  final String approvedBy;
  final String receivedBy;
  final DateTime? receivedAt;
  final String note;

  const StockTransfer({
    required this.id,
    required this.transferNo,
    required this.fromBranch,
    required this.toBranch,
    required this.status,
    required this.productId,
    required this.productName,
    required this.satuan,
    this.isiPacking = 1,
    required this.qtyRequested,
    this.qtySent = 0,
    this.qtyReceived = 0,
    this.qtyDamaged = 0,
    required this.createdBy,
    required this.createdAt,
    this.approvedBy = '',
    this.receivedBy = '',
    this.receivedAt,
    this.note = '',
  });

  bool get isFinalized =>
      status == 'RECEIVED_FULL' ||
      status == 'RECEIVED_PARTIAL' ||
      status == 'CANCELLED';

  StockTransfer copyWith({
    String? status,
    int? qtySent,
    int? qtyReceived,
    int? qtyDamaged,
    String? approvedBy,
    String? receivedBy,
    DateTime? receivedAt,
    String? note,
  }) =>
      StockTransfer(
        id: id,
        transferNo: transferNo,
        fromBranch: fromBranch,
        toBranch: toBranch,
        status: status ?? this.status,
        productId: productId,
        productName: productName,
        satuan: satuan,
        isiPacking: isiPacking,
        qtyRequested: qtyRequested,
        qtySent: qtySent ?? this.qtySent,
        qtyReceived: qtyReceived ?? this.qtyReceived,
        qtyDamaged: qtyDamaged ?? this.qtyDamaged,
        createdBy: createdBy,
        createdAt: createdAt,
        approvedBy: approvedBy ?? this.approvedBy,
        receivedBy: receivedBy ?? this.receivedBy,
        receivedAt: receivedAt ?? this.receivedAt,
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'transferNo': transferNo,
        'fromBranch': fromBranch,
        'toBranch': toBranch,
        'status': status,
        'productId': productId,
        'productName': productName,
        'satuan': satuan,
        'isiPacking': isiPacking,
        'qtyRequested': qtyRequested,
        'qtySent': qtySent,
        'qtyReceived': qtyReceived,
        'qtyDamaged': qtyDamaged,
        'createdBy': createdBy,
        'createdAt': createdAt.toIso8601String(),
        'approvedBy': approvedBy,
        'receivedBy': receivedBy,
        'receivedAt': receivedAt?.toIso8601String(),
        'note': note,
      };

  factory StockTransfer.fromJson(Map<String, dynamic> json) => StockTransfer(
        id: json['id'] as String? ?? 'trf-0',
        transferNo: json['transferNo'] as String? ?? 'TRF-0000',
        fromBranch: json['fromBranch'] as String? ?? 'GSI PUSAT',
        toBranch: json['toBranch'] as String? ?? 'CBG-01',
        status: json['status'] as String? ?? 'DRAFT',
        productId: json['productId'] as String? ?? '',
        productName: json['productName'] as String? ?? '-',
        satuan: json['satuan'] as String? ?? 'PCS',
        isiPacking: (json['isiPacking'] as num?)?.toInt() ?? 1,
        qtyRequested: (json['qtyRequested'] as num?)?.toInt() ?? 1,
        qtySent: (json['qtySent'] as num?)?.toInt() ?? 0,
        qtyReceived: (json['qtyReceived'] as num?)?.toInt() ?? 0,
        qtyDamaged: (json['qtyDamaged'] as num?)?.toInt() ?? 0,
        createdBy: json['createdBy'] as String? ?? 'ADMIN',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        approvedBy: json['approvedBy'] as String? ?? '',
        receivedBy: json['receivedBy'] as String? ?? '',
        receivedAt: json['receivedAt'] != null
            ? DateTime.tryParse(json['receivedAt'] as String)
            : null,
        note: json['note'] as String? ?? '',
      );
}
