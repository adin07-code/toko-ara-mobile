import 'product.dart';

class Branch {
  final String code;
  final String name;
  final String address;
  final String phone;

  const Branch({
    required this.code,
    required this.name,
    required this.address,
    required this.phone,
  });

  Map<String, dynamic> toJson() => {
        'code': code,
        'name': name,
        'address': address,
        'phone': phone,
      };

  factory Branch.fromJson(Map<String, dynamic> json) => Branch(
        code: json['code'] as String,
        name: json['name'] as String,
        address: json['address'] as String,
        phone: json['phone'] as String,
      );
}

class Customer {
  final String id;
  final String kode;
  final String nama;
  final String alamat;
  final String telepon;
  final PriceTier priceTier;
  final double piutang;
  final double deposit;

  const Customer({
    required this.id,
    required this.kode,
    required this.nama,
    this.alamat = '-',
    this.telepon = '-',
    this.priceTier = PriceTier.umum,
    this.piutang = 0,
    this.deposit = 0,
  });

  Customer copyWith({
    String? id,
    String? kode,
    String? nama,
    String? alamat,
    String? telepon,
    PriceTier? priceTier,
    double? piutang,
    double? deposit,
  }) {
    return Customer(
      id: id ?? this.id,
      kode: kode ?? this.kode,
      nama: nama ?? this.nama,
      alamat: alamat ?? this.alamat,
      telepon: telepon ?? this.telepon,
      priceTier: priceTier ?? this.priceTier,
      piutang: piutang ?? this.piutang,
      deposit: deposit ?? this.deposit,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kode': kode,
        'nama': nama,
        'alamat': alamat,
        'telepon': telepon,
        'priceTier': priceTier.name,
        'piutang': piutang,
        'deposit': deposit,
      };

  factory Customer.fromJson(Map<String, dynamic> json) => Customer(
        id: json['id'] as String,
        kode: json['kode'] as String,
        nama: json['nama'] as String,
        alamat: json['alamat'] as String? ?? '-',
        telepon: json['telepon'] as String? ?? '-',
        priceTier: PriceTier.fromString(json['priceTier'] as String?),
        piutang: (json['piutang'] as num?)?.toDouble() ?? 0,
        deposit: (json['deposit'] as num?)?.toDouble() ?? 0,
      );
}

class Supplier {
  final String id;
  final String kode;
  final String nama;
  final String alamat;
  final String telepon;
  final double hutang;

  const Supplier({
    required this.id,
    required this.kode,
    required this.nama,
    this.alamat = '-',
    this.telepon = '-',
    this.hutang = 0,
  });

  Supplier copyWith({
    String? id,
    String? kode,
    String? nama,
    String? alamat,
    String? telepon,
    double? hutang,
  }) {
    return Supplier(
      id: id ?? this.id,
      kode: kode ?? this.kode,
      nama: nama ?? this.nama,
      alamat: alamat ?? this.alamat,
      telepon: telepon ?? this.telepon,
      hutang: hutang ?? this.hutang,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'kode': kode,
        'nama': nama,
        'alamat': alamat,
        'telepon': telepon,
        'hutang': hutang,
      };

  factory Supplier.fromJson(Map<String, dynamic> json) => Supplier(
        id: json['id'] as String,
        kode: json['kode'] as String,
        nama: json['nama'] as String,
        alamat: json['alamat'] as String? ?? '-',
        telepon: json['telepon'] as String? ?? '-',
        hutang: (json['hutang'] as num?)?.toDouble() ?? 0,
      );
}
