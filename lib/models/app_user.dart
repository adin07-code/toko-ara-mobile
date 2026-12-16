import 'product.dart';

enum UserRole {
  admin('ADMIN'),
  kasir('KASIR'),
  pelanggan('PELANGGAN');

  final String label;
  const UserRole(this.label);

  static UserRole fromString(String? value) {
    return UserRole.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => UserRole.kasir,
    );
  }
}

enum ResellerStatus {
  none('BELUM MENGAJUKAN'),
  pending('MENUNGGU PERSETUJUAN'),
  approved('RESELLER AKTIF'),
  rejected('DITOLAK');

  final String label;
  const ResellerStatus(this.label);

  static ResellerStatus fromString(String? value) {
    return ResellerStatus.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => ResellerStatus.none,
    );
  }
}

class AppUser {
  final String id;
  final String username;
  final String password;
  final String fullName;
  final UserRole role;
  final String defaultBranch;
  final PriceTier customerLevel;
  final String? linkedCustomerId;
  final bool isMember;
  final String? memberNo;
  final String email;
  final String phone;
  final String address;
  final ResellerStatus resellerStatus;
  final String storeName;
  final String storeAddress;
  final String storePhone;
  final String businessType;
  final String resellerNote;
  final DateTime? resellerAppliedAt;

  const AppUser({
    required this.id,
    required this.username,
    required this.password,
    required this.fullName,
    required this.role,
    this.defaultBranch = 'ARA-SATU',
    this.customerLevel = PriceTier.umum,
    this.linkedCustomerId,
    this.isMember = false,
    this.memberNo,
    this.email = '',
    this.phone = '',
    this.address = '',
    this.resellerStatus = ResellerStatus.none,
    this.storeName = '',
    this.storeAddress = '',
    this.storePhone = '',
    this.businessType = '',
    this.resellerNote = '',
    this.resellerAppliedAt,
  });

  bool get isAdmin => role == UserRole.admin;
  bool get isKasir => role == UserRole.kasir;
  bool get isPelanggan => role == UserRole.pelanggan;
  bool get isActiveReseller =>
      customerLevel == PriceTier.reseler || customerLevel == PriceTier.khusus;

  String get roleDisplay {
    if (!isPelanggan) return role.label;
    if (customerLevel == PriceTier.khusus) return 'MEMBER VIP KHUSUS';
    if (customerLevel == PriceTier.reseler) return 'RESELLER AKTIF';
    if (isMember) return 'MEMBER GSI';
    return 'PEMBELI';
  }

  AppUser copyWith({
    String? id,
    String? username,
    String? password,
    String? fullName,
    UserRole? role,
    String? defaultBranch,
    PriceTier? customerLevel,
    String? linkedCustomerId,
    bool? isMember,
    String? memberNo,
    String? email,
    String? phone,
    String? address,
    ResellerStatus? resellerStatus,
    String? storeName,
    String? storeAddress,
    String? storePhone,
    String? businessType,
    String? resellerNote,
    DateTime? resellerAppliedAt,
  }) {
    return AppUser(
      id: id ?? this.id,
      username: username ?? this.username,
      password: password ?? this.password,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      defaultBranch: defaultBranch ?? this.defaultBranch,
      customerLevel: customerLevel ?? this.customerLevel,
      linkedCustomerId: linkedCustomerId ?? this.linkedCustomerId,
      isMember: isMember ?? this.isMember,
      memberNo: memberNo ?? this.memberNo,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      resellerStatus: resellerStatus ?? this.resellerStatus,
      storeName: storeName ?? this.storeName,
      storeAddress: storeAddress ?? this.storeAddress,
      storePhone: storePhone ?? this.storePhone,
      businessType: businessType ?? this.businessType,
      resellerNote: resellerNote ?? this.resellerNote,
      resellerAppliedAt: resellerAppliedAt ?? this.resellerAppliedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'password': password,
        'fullName': fullName,
        'role': role.name,
        'defaultBranch': defaultBranch,
        'customerLevel': customerLevel.name,
        'linkedCustomerId': linkedCustomerId,
        'isMember': isMember,
        'memberNo': memberNo,
        'email': email,
        'phone': phone,
        'address': address,
        'resellerStatus': resellerStatus.name,
        'storeName': storeName,
        'storeAddress': storeAddress,
        'storePhone': storePhone,
        'businessType': businessType,
        'resellerNote': resellerNote,
        'resellerAppliedAt': resellerAppliedAt?.toIso8601String(),
      };

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final level = PriceTier.fromString(json['customerLevel'] as String?);
    final defaultMember = level != PriceTier.umum;
    final defaultResellerStatus = level != PriceTier.umum
        ? ResellerStatus.approved
        : ResellerStatus.none;
    return AppUser(
      id: json['id'] as String,
      username: json['username'] as String,
      password: json['password'] as String,
      fullName: json['fullName'] as String? ?? json['username'] as String,
      role: UserRole.fromString(json['role'] as String?),
      defaultBranch: json['defaultBranch'] as String? ?? 'ARA-SATU',
      customerLevel: level,
      linkedCustomerId: json['linkedCustomerId'] as String?,
      isMember: json['isMember'] as bool? ?? defaultMember,
      memberNo: json['memberNo'] as String?,
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      address: json['address'] as String? ?? '',
      resellerStatus: json['resellerStatus'] != null
          ? ResellerStatus.fromString(json['resellerStatus'] as String?)
          : defaultResellerStatus,
      storeName: json['storeName'] as String? ?? '',
      storeAddress: json['storeAddress'] as String? ?? '',
      storePhone: json['storePhone'] as String? ?? '',
      businessType: json['businessType'] as String? ?? '',
      resellerNote: json['resellerNote'] as String? ?? '',
      resellerAppliedAt: json['resellerAppliedAt'] != null
          ? DateTime.tryParse(json['resellerAppliedAt'] as String)
          : null,
    );
  }
}

class AttendanceRecord {
  final String id;
  final String username;
  final String fullName;
  final String role;
  final String cabang;
  final String action; // MASUK or PULANG
  final DateTime timestamp;
  final String note;

  const AttendanceRecord({
    required this.id,
    required this.username,
    required this.fullName,
    required this.role,
    required this.cabang,
    required this.action,
    required this.timestamp,
    this.note = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'fullName': fullName,
        'role': role,
        'cabang': cabang,
        'action': action,
        'timestamp': timestamp.toIso8601String(),
        'note': note,
      };

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) =>
      AttendanceRecord(
        id: json['id'] as String,
        username: json['username'] as String,
        fullName: json['fullName'] as String? ?? '',
        role: json['role'] as String? ?? 'KASIR',
        cabang: json['cabang'] as String? ?? 'ARA-SATU',
        action: json['action'] as String? ?? 'MASUK',
        timestamp: DateTime.parse(json['timestamp'] as String),
        note: json['note'] as String? ?? '',
      );
}
