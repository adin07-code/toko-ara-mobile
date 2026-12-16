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
  });

  double get profit => total - totalCost;
  double get remainingDebt => total > paidAmount ? total - paidAmount : 0;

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

class CustomerOrder {
  final String id;
  final String orderNo;
  final DateTime date;
  final String cabang;
  final String customerId;
  final String customerName;
  final String status; // PENDING, DIPROSES, SELESAI
  final List<CartItem> items;

  const CustomerOrder({
    required this.id,
    required this.orderNo,
    required this.date,
    required this.cabang,
    required this.customerId,
    required this.customerName,
    required this.status,
    required this.items,
  });

  double get total => items.fold(0, (sum, i) => sum + i.subtotal);

  CustomerOrder copyWith({String? status}) => CustomerOrder(
        id: id,
        orderNo: orderNo,
        date: date,
        cabang: cabang,
        customerId: customerId,
        customerName: customerName,
        status: status ?? this.status,
        items: items,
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
      };

  factory CustomerOrder.fromJson(Map<String, dynamic> json) => CustomerOrder(
        id: json['id'] as String,
        orderNo: json['orderNo'] as String,
        date: DateTime.parse(json['date'] as String),
        cabang: json['cabang'] as String? ?? 'GSI PUSAT',
        customerId: json['customerId'] as String,
        customerName: json['customerName'] as String,
        status: json['status'] as String? ?? 'PENDING',
        items: (json['items'] as List<dynamic>)
            .map((e) => CartItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
