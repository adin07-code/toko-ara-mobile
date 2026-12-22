import '../services/rust_pos_engine.dart';
import 'app_user.dart';

enum PriceTier {
  umum('UMUM'),
  reseler('RESELER'),
  khusus('KHUSUS');

  final String label;
  const PriceTier(this.label);

  static PriceTier fromString(String? value) {
    return PriceTier.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => PriceTier.umum,
    );
  }
}

class ProductUnit {
  final String barcode;
  final String satuan; // PCS, PAK, BOX, RTG, DUS, KG, LTR
  final int isiPacking;
  final double beliBruto;
  final double beliBersih;
  final double hargaUmum;
  final double hargaReseler;
  final double hargaKhusus;

  const ProductUnit({
    required this.barcode,
    required this.satuan,
    this.isiPacking = 1,
    this.beliBruto = 0,
    this.beliBersih = 0,
    required this.hargaUmum,
    required this.hargaReseler,
    required this.hargaKhusus,
  });

  double priceForTier(PriceTier tier) {
    switch (tier) {
      case PriceTier.umum:
        return hargaUmum;
      case PriceTier.reseler:
        return lowestResellerPrice;
      case PriceTier.khusus:
        return lowestResellerPrice;
    }
  }

  /// Harga Reseller dijamin SELALU paling murah untuk setiap produk.
  double get lowestResellerPrice {
    final candidates = <double>[
      if (hargaReseler > 0) hargaReseler,
      if (hargaKhusus > 0) hargaKhusus,
    ];
    double best = candidates.isEmpty
        ? hargaUmum * 0.85
        : candidates.reduce((a, b) => a < b ? a : b);
    if (best >= hargaUmum && hargaUmum > 0) {
      best = ((hargaUmum * 0.85) / 50).round() * 50.0;
    }
    return best;
  }

  /// Harga khusus Member sesuai tingkatan (Biasa > Bronze > Silver > Gold > Platinum > Reseller).
  double priceForMemberTier(MemberTier tier) {
    final base = hargaUmum;
    final reseller = lowestResellerPrice;
    final spread = base - reseller;
    if (spread <= 0) return base;

    final double factor;
    switch (tier) {
      case MemberTier.biasa:
        factor = 0.12;
      case MemberTier.bronze:
        factor = 0.28;
      case MemberTier.silver:
        factor = 0.45;
      case MemberTier.gold:
        factor = 0.64;
      case MemberTier.platinum:
        factor = 0.82;
    }
    final raw = base - (spread * factor);
    final rounded = (raw / 50).round() * 50.0;
    if (rounded <= reseller && spread >= 100) {
      return reseller + 50;
    }
    return rounded.clamp(reseller, base);
  }

  double priceForAccount({
    required bool isReseller,
    required bool isMember,
    required MemberTier memberTier,
  }) {
    if (isReseller) return lowestResellerPrice;
    if (isMember) return priceForMemberTier(memberTier);
    return hargaUmum;
  }

  ProductUnit copyWith({
    String? barcode,
    String? satuan,
    int? isiPacking,
    double? beliBruto,
    double? beliBersih,
    double? hargaUmum,
    double? hargaReseler,
    double? hargaKhusus,
  }) {
    return ProductUnit(
      barcode: barcode ?? this.barcode,
      satuan: satuan ?? this.satuan,
      isiPacking: isiPacking ?? this.isiPacking,
      beliBruto: beliBruto ?? this.beliBruto,
      beliBersih: beliBersih ?? this.beliBersih,
      hargaUmum: hargaUmum ?? this.hargaUmum,
      hargaReseler: hargaReseler ?? this.hargaReseler,
      hargaKhusus: hargaKhusus ?? this.hargaKhusus,
    );
  }

  Map<String, dynamic> toJson() => {
        'barcode': barcode,
        'satuan': satuan,
        'isiPacking': isiPacking,
        'beliBruto': beliBruto,
        'beliBersih': beliBersih,
        'hargaUmum': hargaUmum,
        'hargaReseler': hargaReseler,
        'hargaKhusus': hargaKhusus,
      };

  factory ProductUnit.fromJson(Map<String, dynamic> json) => ProductUnit(
        barcode: json['barcode'] as String? ?? '',
        satuan: json['satuan'] as String? ?? 'PCS',
        isiPacking: (json['isiPacking'] as num?)?.toInt() ?? 1,
        beliBruto: (json['beliBruto'] as num?)?.toDouble() ?? 0,
        beliBersih: (json['beliBersih'] as num?)?.toDouble() ?? 0,
        hargaUmum: (json['hargaUmum'] as num?)?.toDouble() ?? 0,
        hargaReseler: (json['hargaReseler'] as num?)?.toDouble() ?? 0,
        hargaKhusus: (json['hargaKhusus'] as num?)?.toDouble() ?? 0,
      );
}

class Product {
  final String id;
  final String namaProduk;
  final String namaLain;
  final bool flagPenting;
  final String rak;
  final String baki;
  final List<String> cabangList;
  final String supplier;
  final String gudangDo;
  final bool noDiscount;
  final bool lock;
  final bool tampil;
  final bool jualKurangPokok;
  final bool jasa;
  final String coa;
  final String produkGroup;
  final String jenisProduk;
  final int stockBase; // Total stok gabungan lintas cabang (satuan terkecil)
  final Map<String, int> stockByStore; // Isolasi stok on_hand per cabang
  final Map<String, int> reservedByStore; // Stok ter-reservasi pesanan aktif per cabang
  final Map<String, int> inTransitByStore; // Stok IN_TRANSIT masuk ke cabang tujuan
  final List<ProductUnit> units;

  const Product({
    required this.id,
    required this.namaProduk,
    this.namaLain = '',
    this.flagPenting = false,
    this.rak = 'RAK-A1',
    this.baki = 'BAKI-1',
    this.cabangList = const ['GSI PUSAT'],
    this.supplier = 'SUPPLIER UMUM',
    this.gudangDo = 'GSI PUSAT',
    this.noDiscount = false,
    this.lock = false,
    this.tampil = true,
    this.jualKurangPokok = false,
    this.jasa = false,
    this.coa = '1-1400 Persediaan Barang',
    this.produkGroup = 'SEMBAKO',
    this.jenisProduk = 'BARANG DAGANG',
    this.stockBase = 0,
    this.stockByStore = const {},
    this.reservedByStore = const {},
    this.inTransitByStore = const {},
    required this.units,
  });

  int onHandAt(String storeCode) {
    if (stockByStore.isEmpty) {
      return storeCode == 'GSI PUSAT' ? stockBase : 0;
    }
    return stockByStore[storeCode] ?? 0;
  }

  int reservedAt(String storeCode) => reservedByStore[storeCode] ?? 0;

  int availableAt(String storeCode) {
    final avail = onHandAt(storeCode) - reservedAt(storeCode);
    return avail < 0 ? 0 : avail;
  }

  int inTransitAt(String storeCode) => inTransitByStore[storeCode] ?? 0;

  Product withStoreStockDelta(String storeCode, int delta) {
    final nextMap = Map<String, int>.from(
      stockByStore.isEmpty ? {'GSI PUSAT': stockBase} : stockByStore,
    );
    final nextVal = (nextMap[storeCode] ?? 0) + delta;
    nextMap[storeCode] = nextVal < 0 ? 0 : nextVal;
    final total = nextMap.values.fold<int>(0, (s, v) => s + v);
    return copyWith(stockBase: total, stockByStore: nextMap);
  }

  Product withStoreStockAbsolute(String storeCode, int actualQty) {
    final nextMap = Map<String, int>.from(
      stockByStore.isEmpty ? {'GSI PUSAT': stockBase} : stockByStore,
    );
    nextMap[storeCode] = actualQty < 0 ? 0 : actualQty;
    final total = nextMap.values.fold<int>(0, (s, v) => s + v);
    return copyWith(stockBase: total, stockByStore: nextMap);
  }

  Product withStoreReservedDelta(String storeCode, int delta) {
    final nextMap = Map<String, int>.from(reservedByStore);
    final nextVal = (nextMap[storeCode] ?? 0) + delta;
    if (nextVal <= 0) {
      nextMap.remove(storeCode);
    } else {
      nextMap[storeCode] = nextVal;
    }
    return copyWith(reservedByStore: nextMap);
  }

  Product withStoreInTransitDelta(String storeCode, int delta) {
    final nextMap = Map<String, int>.from(inTransitByStore);
    final nextVal = (nextMap[storeCode] ?? 0) + delta;
    if (nextVal <= 0) {
      nextMap.remove(storeCode);
    } else {
      nextMap[storeCode] = nextVal;
    }
    return copyWith(inTransitByStore: nextMap);
  }

  ProductUnit get defaultUnit => units.first;

  double get baseCost {
    if (units.isEmpty) return 0;
    final smallest = units.reduce(
      (a, b) => a.isiPacking <= b.isiPacking ? a : b,
    );
    if (smallest.beliBersih > 0 && smallest.isiPacking > 0) {
      return smallest.beliBersih / smallest.isiPacking;
    }
    return smallest.hargaReseler * 0.85;
  }

  double get stockAssetValue =>
      RustPosEngine.calcStockValue(stockBase, baseCost);

  String formatStockBreakdown() {
    if (units.isEmpty) return '$stockBase PCS';
    final sorted = [...units]
      ..sort((a, b) => b.isiPacking.compareTo(a.isiPacking));
    int remaining = stockBase;
    final parts = <String>[];
    for (final unit in sorted) {
      if (unit.isiPacking <= 0) continue;
      if (unit.isiPacking > 1 && remaining >= unit.isiPacking) {
        final count = remaining ~/ unit.isiPacking;
        remaining = remaining % unit.isiPacking;
        if (count > 0) parts.add('$count ${unit.satuan}');
      } else if (unit.isiPacking == 1 && (remaining > 0 || parts.isEmpty)) {
        parts.add('$remaining ${unit.satuan}');
        remaining = 0;
      }
    }
    if (remaining > 0) {
      parts.add('$remaining ${sorted.last.satuan}');
    }
    return parts.join(', ');
  }

  Product copyWith({
    String? id,
    String? namaProduk,
    String? namaLain,
    bool? flagPenting,
    String? rak,
    String? baki,
    List<String>? cabangList,
    String? supplier,
    String? gudangDo,
    bool? noDiscount,
    bool? lock,
    bool? tampil,
    bool? jualKurangPokok,
    bool? jasa,
    String? coa,
    String? produkGroup,
    String? jenisProduk,
    int? stockBase,
    Map<String, int>? stockByStore,
    Map<String, int>? reservedByStore,
    Map<String, int>? inTransitByStore,
    List<ProductUnit>? units,
  }) {
    return Product(
      id: id ?? this.id,
      namaProduk: namaProduk ?? this.namaProduk,
      namaLain: namaLain ?? this.namaLain,
      flagPenting: flagPenting ?? this.flagPenting,
      rak: rak ?? this.rak,
      baki: baki ?? this.baki,
      cabangList: cabangList ?? this.cabangList,
      supplier: supplier ?? this.supplier,
      gudangDo: gudangDo ?? this.gudangDo,
      noDiscount: noDiscount ?? this.noDiscount,
      lock: lock ?? this.lock,
      tampil: tampil ?? this.tampil,
      jualKurangPokok: jualKurangPokok ?? this.jualKurangPokok,
      jasa: jasa ?? this.jasa,
      coa: coa ?? this.coa,
      produkGroup: produkGroup ?? this.produkGroup,
      jenisProduk: jenisProduk ?? this.jenisProduk,
      stockBase: stockBase ?? this.stockBase,
      stockByStore: stockByStore ?? this.stockByStore,
      reservedByStore: reservedByStore ?? this.reservedByStore,
      inTransitByStore: inTransitByStore ?? this.inTransitByStore,
      units: units ?? this.units,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'namaProduk': namaProduk,
        'namaLain': namaLain,
        'flagPenting': flagPenting,
        'rak': rak,
        'baki': baki,
        'cabangList': cabangList,
        'supplier': supplier,
        'gudangDo': gudangDo,
        'noDiscount': noDiscount,
        'lock': lock,
        'tampil': tampil,
        'jualKurangPokok': jualKurangPokok,
        'jasa': jasa,
        'coa': coa,
        'produkGroup': produkGroup,
        'jenisProduk': jenisProduk,
        'stockBase': stockBase,
        'stockByStore': stockByStore,
        'reservedByStore': reservedByStore,
        'inTransitByStore': inTransitByStore,
        'units': units.map((e) => e.toJson()).toList(),
      };

  static Map<String, int> _parseIntMap(dynamic raw) {
    if (raw is! Map) return const {};
    final out = <String, int>{};
    raw.forEach((k, v) {
      final parsed = (v as num?)?.toInt();
      if (parsed != null) out[k.toString()] = parsed;
    });
    return out;
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    final stockBase = (json['stockBase'] as num?)?.toInt() ?? 0;
    final parsedByStore = _parseIntMap(json['stockByStore']);
    return Product(
      id: json['id'] as String,
      namaProduk: json['namaProduk'] as String,
      namaLain: json['namaLain'] as String? ?? '',
      flagPenting: json['flagPenting'] as bool? ?? false,
      rak: json['rak'] as String? ?? 'RAK-A1',
      baki: json['baki'] as String? ?? 'BAKI-1',
      cabangList: (json['cabangList'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const ['GSI PUSAT'],
      supplier: json['supplier'] as String? ?? 'SUPPLIER UMUM',
      gudangDo: json['gudangDo'] as String? ?? 'GSI PUSAT',
      noDiscount: json['noDiscount'] as bool? ?? false,
      lock: json['lock'] as bool? ?? false,
      tampil: json['tampil'] as bool? ?? true,
      jualKurangPokok: json['jualKurangPokok'] as bool? ?? false,
      jasa: json['jasa'] as bool? ?? false,
      coa: json['coa'] as String? ?? '1-1400 Persediaan Barang',
      produkGroup: json['produkGroup'] as String? ?? 'SEMBAKO',
      jenisProduk: json['jenisProduk'] as String? ?? 'BARANG DAGANG',
      stockBase: stockBase,
      stockByStore:
          parsedByStore.isEmpty ? {'GSI PUSAT': stockBase} : parsedByStore,
      reservedByStore: _parseIntMap(json['reservedByStore']),
      inTransitByStore: _parseIntMap(json['inTransitByStore']),
      units: (json['units'] as List<dynamic>)
          .map((e) => ProductUnit.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
