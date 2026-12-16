import 'rust_pos_engine_stub.dart'
    if (dart.library.ffi) 'rust_pos_engine_io.dart';

class RustPosEngine {
  static final RustPosEngineImpl _impl = RustPosEngineImpl();

  static bool get isNativeRustActive => _impl.isNativeRustActive;
  static String get engineLabel => _impl.engineLabel;
  static int get engineVersion => _impl.engineVersion;

  static double calcLineTotal(int qty, double unitPrice, double discPercent) =>
      _impl.calcLineTotal(qty, unitPrice, discPercent);

  static double calcMarginPct(double revenue, double cost) =>
      _impl.calcMarginPct(revenue, cost);

  static double calcChange(double total, double paid) =>
      _impl.calcChange(total, paid);

  static double calcStockValue(int stockBase, double baseCost) =>
      _impl.calcStockValue(stockBase, baseCost);

  static bool verifyEan13(String barcode) => _impl.verifyEan13(barcode);
}
