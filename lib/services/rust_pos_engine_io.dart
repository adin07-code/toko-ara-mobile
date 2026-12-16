import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

typedef _CalcLineNative = Double Function(Int32, Double, Double);
typedef _CalcLineDart = double Function(int, double, double);

typedef _CalcTwoDoubleNative = Double Function(Double, Double);
typedef _CalcTwoDoubleDart = double Function(double, double);

typedef _CalcStockNative = Double Function(Int32, Double);
typedef _CalcStockDart = double Function(int, double);

typedef _VerifyEanNative = Int32 Function(Pointer<Uint8>);
typedef _VerifyEanDart = int Function(Pointer<Uint8>);

typedef _VersionNative = Int32 Function();
typedef _VersionDart = int Function();

class RustPosEngineImpl {
  DynamicLibrary? _lib;
  _CalcLineDart? _calcLine;
  _CalcTwoDoubleDart? _calcMargin;
  _CalcTwoDoubleDart? _calcChange;
  _CalcStockDart? _calcStock;
  _VerifyEanDart? _verifyEan;
  _VersionDart? _version;

  RustPosEngineImpl() {
    if (!Platform.isAndroid) return;
    try {
      final lib = DynamicLibrary.open('libtoko_ara_core.so');
      _calcLine = lib.lookupFunction<_CalcLineNative, _CalcLineDart>(
        'gsi_calc_line_total',
      );
      _calcMargin = lib.lookupFunction<_CalcTwoDoubleNative, _CalcTwoDoubleDart>(
        'gsi_calc_margin_pct',
      );
      _calcChange = lib.lookupFunction<_CalcTwoDoubleNative, _CalcTwoDoubleDart>(
        'gsi_calc_change',
      );
      _calcStock = lib.lookupFunction<_CalcStockNative, _CalcStockDart>(
        'gsi_calc_stock_value',
      );
      _verifyEan = lib.lookupFunction<_VerifyEanNative, _VerifyEanDart>(
        'gsi_verify_ean13',
      );
      _version = lib.lookupFunction<_VersionNative, _VersionDart>(
        'gsi_engine_version',
      );
      _lib = lib;
    } catch (_) {
      _lib = null;
    }
  }

  bool get isNativeRustActive => _lib != null;

  int get engineVersion => _version != null ? _version!() : 100;

  String get engineLabel => isNativeRustActive
      ? 'Rust Native FFI v${(engineVersion / 100).toStringAsFixed(1)}'
      : 'Rust Core Engine (Fallback)';

  double calcLineTotal(int qty, double unitPrice, double discPercent) {
    if (_calcLine != null) {
      return _calcLine!(qty, unitPrice, discPercent);
    }
    if (qty <= 0 || unitPrice < 0) return 0;
    final clamped = discPercent.clamp(0.0, 100.0);
    return (qty * unitPrice * (1.0 - (clamped / 100.0))).roundToDouble();
  }

  double calcMarginPct(double revenue, double cost) {
    if (_calcMargin != null) {
      return _calcMargin!(revenue, cost);
    }
    if (revenue <= 0) return 0;
    return (((revenue - cost) / revenue) * 1000.0).round() / 10.0;
  }

  double calcChange(double total, double paid) {
    if (_calcChange != null) {
      return _calcChange!(total, paid);
    }
    return (paid - total).roundToDouble();
  }

  double calcStockValue(int stockBase, double baseCost) {
    if (_calcStock != null) {
      return _calcStock!(stockBase, baseCost);
    }
    if (stockBase <= 0 || baseCost <= 0) return 0;
    return (stockBase * baseCost).roundToDouble();
  }

  bool verifyEan13(String barcode) {
    final s = barcode.trim();
    if (_verifyEan != null) {
      final bytes = utf8.encode(s);
      final ptr = _callocBytes(bytes);
      try {
        return _verifyEan!(ptr) == 1;
      } finally {
        _freeBytes(ptr);
      }
    }
    if (s.length != 13 || !RegExp(r'^\d{13}$').hasMatch(s)) return false;
    var sum = 0;
    for (var i = 0; i < 12; i++) {
      final d = s.codeUnitAt(i) - 48;
      sum += i.isEven ? d : d * 3;
    }
    final check = (10 - (sum % 10)) % 10;
    return check == (s.codeUnitAt(12) - 48);
  }

  // Zero-dependency C allocator via libc for passing null-terminated strings to Rust FFI
  static final DynamicLibrary _libc = DynamicLibrary.open('libc.so');
  static final Pointer<Uint8> Function(int) _malloc = _libc
      .lookupFunction<Pointer<Uint8> Function(IntPtr), Pointer<Uint8> Function(int)>(
        'malloc',
      );
  static final void Function(Pointer<Uint8>) _free = _libc
      .lookupFunction<Void Function(Pointer<Uint8>), void Function(Pointer<Uint8>)>(
        'free',
      );

  static Pointer<Uint8> _callocBytes(List<int> bytes) {
    final ptr = _malloc(bytes.length + 1);
    final list = ptr.asTypedList(bytes.length + 1);
    list.setRange(0, bytes.length, bytes);
    list[bytes.length] = 0;
    return ptr;
  }

  static void _freeBytes(Pointer<Uint8> ptr) => _free(ptr);
}
