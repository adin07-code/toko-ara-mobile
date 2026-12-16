class RustPosEngineImpl {
  bool get isNativeRustActive => false;
  String get engineLabel => 'Rust Core Spec (Web/VM Mode)';
  int get engineVersion => 100;

  double calcLineTotal(int qty, double unitPrice, double discPercent) {
    if (qty <= 0 || unitPrice < 0) return 0;
    final clamped = discPercent.clamp(0.0, 100.0);
    return (qty * unitPrice * (1.0 - (clamped / 100.0))).roundToDouble();
  }

  double calcMarginPct(double revenue, double cost) {
    if (revenue <= 0) return 0;
    return (((revenue - cost) / revenue) * 1000.0).round() / 10.0;
  }

  double calcChange(double total, double paid) => (paid - total).roundToDouble();

  double calcStockValue(int stockBase, double baseCost) {
    if (stockBase <= 0 || baseCost <= 0) return 0;
    return (stockBase * baseCost).roundToDouble();
  }

  bool verifyEan13(String barcode) {
    final s = barcode.trim();
    if (s.length != 13 || !RegExp(r'^\d{13}$').hasMatch(s)) return false;
    var sum = 0;
    for (var i = 0; i < 12; i++) {
      final d = s.codeUnitAt(i) - 48;
      sum += i.isEven ? d : d * 3;
    }
    final check = (10 - (sum % 10)) % 10;
    return check == (s.codeUnitAt(12) - 48);
  }
}
