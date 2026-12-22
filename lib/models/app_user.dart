import 'product.dart';

enum UserRole {
  admin('ADMIN'),
  kepalaCabang('KEPALA CABANG'),
  kasir('KASIR'),
  kurir('KURIR'),
  reseller('RESELLER'),
  pelanggan('PELANGGAN');

  final String label;
  const UserRole(this.label);

  static UserRole fromString(String? value) {
    return UserRole.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => UserRole.pelanggan,
    );
  }
}

enum MemberTier {
  biasa('BIASA', 0),
  bronze('BRONZE', 500000),
  silver('SILVER', 1500000),
  gold('GOLD', 3500000),
  platinum('PLATINUM', 7000000);

  final String label;
  final double minSpent;
  const MemberTier(this.label, this.minSpent);

  static MemberTier fromString(String? value) {
    return MemberTier.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => MemberTier.biasa,
    );
  }

  static MemberTier fromTotalSpent(double totalSpent) {
    if (totalSpent >= platinum.minSpent) return platinum;
    if (totalSpent >= gold.minSpent) return gold;
    if (totalSpent >= silver.minSpent) return silver;
    if (totalSpent >= bronze.minSpent) return bronze;
    return biasa;
  }

  MemberTier? get nextTier {
    final idx = MemberTier.values.indexOf(this);
    if (idx + 1 < MemberTier.values.length) {
      return MemberTier.values[idx + 1];
    }
    return null;
  }
}

enum MemberStatus {
  none('BELUM MENDAFTAR'),
  pending('MENUNGGU PERSETUJUAN'),
  approved('MEMBER AKTIF'),
  rejected('DITOLAK');

  final String label;
  const MemberStatus(this.label);

  static MemberStatus fromString(String? value) {
    return MemberStatus.values.firstWhere(
      (e) => e.name == value || e.label == value,
      orElse: () => MemberStatus.none,
    );
  }
}

enum AccountTierPreset {
  buyer('Pembeli Biasa'),
  memberBiasa('Member • Biasa'),
  memberBronze('Member • Bronze'),
  memberSilver('Member • Silver'),
  memberGold('Member • Gold'),
  memberPlatinum('Member • Platinum'),
  resellerB2B('Reseller B2B (Plafon & Kontrak)'),
  kasir('Kasir Toko (Internal)'),
  kurir('Kurir Pengiriman & COD'),
  kepalaCabang('Kepala Cabang (1 Cabang)'),
  admin('Admin (Developer)');

  final String label;
  const AccountTierPreset(this.label);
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
  final MemberStatus memberStatus;
  final MemberTier memberTier;
  final double totalSpent;
  final String? memberNo;
  final String memberApprovedBy;
  final String memberApprovedByStore;
  final DateTime? memberAppliedAt;
  final DateTime? memberApprovedAt;
  final String email;
  final String phone;
  final String address;
  final ResellerStatus resellerStatus;
  final String storeName;
  final String storeAddress;
  final String storePhone;
  final String storeGmapsUrl;
  final String businessType;
  final String resellerNote;
  final DateTime? resellerAppliedAt;
  final String generatedKasirUsername;
  final String generatedKasirPassword;
  // Granular Kasir Shift Permissions (Separation of Duties / SoD)
  final bool canReceivingRestock;
  final bool canStockOpname;
  final bool canRequestVoid;
  final double maxDiscountPercent;
  // Multi-Toko Binding, Terminal & Security Hardening
  final String terminalId;
  final bool forcePasswordChange;
  final String? tempAssignedBranch;
  final DateTime? tempAssignmentUntil;
  // Reseller B2B Credit Limit & Contract Pricing
  final double creditLimit;
  final double usedCredit;
  final double contractDiscountPercent;

  const AppUser({
    required this.id,
    required this.username,
    required this.password,
    required this.fullName,
    required this.role,
    this.defaultBranch = 'GSI PUSAT',
    this.customerLevel = PriceTier.umum,
    this.linkedCustomerId,
    this.isMember = false,
    this.memberStatus = MemberStatus.none,
    this.memberTier = MemberTier.biasa,
    this.totalSpent = 0,
    this.memberNo,
    this.memberApprovedBy = '',
    this.memberApprovedByStore = '',
    this.memberAppliedAt,
    this.memberApprovedAt,
    this.email = '',
    this.phone = '',
    this.address = '',
    this.resellerStatus = ResellerStatus.none,
    this.storeName = '',
    this.storeAddress = '',
    this.storePhone = '',
    this.storeGmapsUrl = '',
    this.businessType = '',
    this.resellerNote = '',
    this.resellerAppliedAt,
    this.generatedKasirUsername = '',
    this.generatedKasirPassword = '',
    this.canReceivingRestock = false,
    this.canStockOpname = false,
    this.canRequestVoid = true,
    this.maxDiscountPercent = 5,
    this.terminalId = 'POS-01',
    this.forcePasswordChange = false,
    this.tempAssignedBranch,
    this.tempAssignmentUntil,
    this.creditLimit = 0,
    this.usedCredit = 0,
    this.contractDiscountPercent = 0,
  });

  bool get isAdmin => role == UserRole.admin;
  bool get isKepalaCabang => role == UserRole.kepalaCabang;
  bool get hasBranchManagerAccess => isAdmin || isKepalaCabang;
  bool get isKasir => role == UserRole.kasir;
  bool get isKurir => role == UserRole.kurir;
  bool get isResellerRole => role == UserRole.reseller;
  bool get isPelanggan => role == UserRole.pelanggan;
  bool get usesCustomerPortal => isPelanggan || isResellerRole;
  bool get isTempAssigned =>
      tempAssignedBranch != null &&
      tempAssignedBranch!.isNotEmpty &&
      tempAssignmentUntil != null &&
      DateTime.now().isBefore(tempAssignmentUntil!);
  String get effectiveBranch =>
      isTempAssigned ? tempAssignedBranch! : defaultBranch;
  bool get isActiveReseller =>
      isResellerRole ||
      resellerStatus == ResellerStatus.approved ||
      customerLevel == PriceTier.reseler ||
      customerLevel == PriceTier.khusus;
  double get remainingCredit =>
      (creditLimit - usedCredit).clamp(0.0, double.infinity);

  AccountTierPreset get tierPreset {
    if (isAdmin) return AccountTierPreset.admin;
    if (isKepalaCabang) return AccountTierPreset.kepalaCabang;
    if (isKurir) return AccountTierPreset.kurir;
    if (isKasir) return AccountTierPreset.kasir;
    if (isResellerRole || isActiveReseller) return AccountTierPreset.resellerB2B;
    if (isMember) {
      switch (memberTier) {
        case MemberTier.biasa:
          return AccountTierPreset.memberBiasa;
        case MemberTier.bronze:
          return AccountTierPreset.memberBronze;
        case MemberTier.silver:
          return AccountTierPreset.memberSilver;
        case MemberTier.gold:
          return AccountTierPreset.memberGold;
        case MemberTier.platinum:
          return AccountTierPreset.memberPlatinum;
      }
    }
    return AccountTierPreset.buyer;
  }

  String get roleDisplay {
    if (isAdmin) return 'ADMIN (DEVELOPER)';
    if (isKepalaCabang) return 'KEPALA CABANG ($effectiveBranch)';
    if (isKurir) return 'KURIR PENGIRIMAN & COD';
    if (isKasir) {
      return isTempAssigned
          ? 'KASIR TOKO (TUGAS SEMENTARA: $effectiveBranch)'
          : 'KASIR TOKO (INTERNAL)';
    }
    if (isResellerRole || isActiveReseller) return 'RESELLER B2B';
    if (isMember) return 'MEMBER ${memberTier.label}';
    if (memberStatus == MemberStatus.pending) return 'MENUNGGU MEMBER';
    return 'PEMBELI BIASA';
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
    MemberStatus? memberStatus,
    MemberTier? memberTier,
    double? totalSpent,
    String? memberNo,
    String? memberApprovedBy,
    String? memberApprovedByStore,
    DateTime? memberAppliedAt,
    DateTime? memberApprovedAt,
    String? email,
    String? phone,
    String? address,
    ResellerStatus? resellerStatus,
    String? storeName,
    String? storeAddress,
    String? storePhone,
    String? storeGmapsUrl,
    String? businessType,
    String? resellerNote,
    DateTime? resellerAppliedAt,
    String? generatedKasirUsername,
    String? generatedKasirPassword,
    bool? canReceivingRestock,
    bool? canStockOpname,
    bool? canRequestVoid,
    double? maxDiscountPercent,
    String? terminalId,
    bool? forcePasswordChange,
    String? tempAssignedBranch,
    DateTime? tempAssignmentUntil,
    bool clearTempAssignment = false,
    double? creditLimit,
    double? usedCredit,
    double? contractDiscountPercent,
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
      memberStatus: memberStatus ?? this.memberStatus,
      memberTier: memberTier ?? this.memberTier,
      totalSpent: totalSpent ?? this.totalSpent,
      memberNo: memberNo ?? this.memberNo,
      memberApprovedBy: memberApprovedBy ?? this.memberApprovedBy,
      memberApprovedByStore:
          memberApprovedByStore ?? this.memberApprovedByStore,
      memberAppliedAt: memberAppliedAt ?? this.memberAppliedAt,
      memberApprovedAt: memberApprovedAt ?? this.memberApprovedAt,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      resellerStatus: resellerStatus ?? this.resellerStatus,
      storeName: storeName ?? this.storeName,
      storeAddress: storeAddress ?? this.storeAddress,
      storePhone: storePhone ?? this.storePhone,
      storeGmapsUrl: storeGmapsUrl ?? this.storeGmapsUrl,
      businessType: businessType ?? this.businessType,
      resellerNote: resellerNote ?? this.resellerNote,
      resellerAppliedAt: resellerAppliedAt ?? this.resellerAppliedAt,
      generatedKasirUsername:
          generatedKasirUsername ?? this.generatedKasirUsername,
      generatedKasirPassword:
          generatedKasirPassword ?? this.generatedKasirPassword,
      canReceivingRestock: canReceivingRestock ?? this.canReceivingRestock,
      canStockOpname: canStockOpname ?? this.canStockOpname,
      canRequestVoid: canRequestVoid ?? this.canRequestVoid,
      maxDiscountPercent: maxDiscountPercent ?? this.maxDiscountPercent,
      terminalId: terminalId ?? this.terminalId,
      forcePasswordChange: forcePasswordChange ?? this.forcePasswordChange,
      tempAssignedBranch: clearTempAssignment
          ? null
          : (tempAssignedBranch ?? this.tempAssignedBranch),
      tempAssignmentUntil: clearTempAssignment
          ? null
          : (tempAssignmentUntil ?? this.tempAssignmentUntil),
      creditLimit: creditLimit ?? this.creditLimit,
      usedCredit: usedCredit ?? this.usedCredit,
      contractDiscountPercent:
          contractDiscountPercent ?? this.contractDiscountPercent,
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
        'memberStatus': memberStatus.name,
        'memberTier': memberTier.name,
        'totalSpent': totalSpent,
        'memberNo': memberNo,
        'memberApprovedBy': memberApprovedBy,
        'memberApprovedByStore': memberApprovedByStore,
        'memberAppliedAt': memberAppliedAt?.toIso8601String(),
        'memberApprovedAt': memberApprovedAt?.toIso8601String(),
        'email': email,
        'phone': phone,
        'address': address,
        'resellerStatus': resellerStatus.name,
        'storeName': storeName,
        'storeAddress': storeAddress,
        'storePhone': storePhone,
        'storeGmapsUrl': storeGmapsUrl,
        'businessType': businessType,
        'resellerNote': resellerNote,
        'resellerAppliedAt': resellerAppliedAt?.toIso8601String(),
        'generatedKasirUsername': generatedKasirUsername,
        'generatedKasirPassword': generatedKasirPassword,
        'canReceivingRestock': canReceivingRestock,
        'canStockOpname': canStockOpname,
        'canRequestVoid': canRequestVoid,
        'maxDiscountPercent': maxDiscountPercent,
        'terminalId': terminalId,
        'forcePasswordChange': forcePasswordChange,
        'tempAssignedBranch': tempAssignedBranch,
        'tempAssignmentUntil': tempAssignmentUntil?.toIso8601String(),
        'creditLimit': creditLimit,
        'usedCredit': usedCredit,
        'contractDiscountPercent': contractDiscountPercent,
      };

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final role = UserRole.fromString(json['role'] as String?);
    final level = PriceTier.fromString(json['customerLevel'] as String?);
    final defaultMember = role == UserRole.reseller || level != PriceTier.umum;
    final resolvedIsMember = json['isMember'] as bool? ?? defaultMember;
    final resolvedMemberStatus = json['memberStatus'] != null
        ? MemberStatus.fromString(json['memberStatus'] as String?)
        : (resolvedIsMember ? MemberStatus.approved : MemberStatus.none);
    final resolvedSpent = (json['totalSpent'] as num?)?.toDouble() ?? 0;
    final resolvedMemberTier = json['memberTier'] != null
        ? MemberTier.fromString(json['memberTier'] as String?)
        : MemberTier.fromTotalSpent(resolvedSpent);
    final defaultResellerStatus =
        (role == UserRole.reseller || level != PriceTier.umum)
            ? ResellerStatus.approved
            : ResellerStatus.none;
    return AppUser(
      id: json['id'] as String,
      username: json['username'] as String,
      password: json['password'] as String,
      fullName: json['fullName'] as String? ?? json['username'] as String,
      role: role,
      defaultBranch: json['defaultBranch'] as String? ?? 'GSI PUSAT',
      customerLevel: level,
      linkedCustomerId: json['linkedCustomerId'] as String?,
      isMember: resolvedIsMember,
      memberStatus: resolvedMemberStatus,
      memberTier: resolvedMemberTier,
      totalSpent: resolvedSpent,
      memberNo: json['memberNo'] as String?,
      memberApprovedBy: json['memberApprovedBy'] as String? ?? '',
      memberApprovedByStore: json['memberApprovedByStore'] as String? ?? '',
      memberAppliedAt: json['memberAppliedAt'] != null
          ? DateTime.tryParse(json['memberAppliedAt'] as String)
          : null,
      memberApprovedAt: json['memberApprovedAt'] != null
          ? DateTime.tryParse(json['memberApprovedAt'] as String)
          : null,
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      address: json['address'] as String? ?? '',
      resellerStatus: json['resellerStatus'] != null
          ? ResellerStatus.fromString(json['resellerStatus'] as String?)
          : defaultResellerStatus,
      storeName: json['storeName'] as String? ?? '',
      storeAddress: json['storeAddress'] as String? ?? '',
      storePhone: json['storePhone'] as String? ?? '',
      storeGmapsUrl: json['storeGmapsUrl'] as String? ?? '',
      businessType: json['businessType'] as String? ?? '',
      resellerNote: json['resellerNote'] as String? ?? '',
      resellerAppliedAt: json['resellerAppliedAt'] != null
          ? DateTime.tryParse(json['resellerAppliedAt'] as String)
          : null,
      generatedKasirUsername: json['generatedKasirUsername'] as String? ?? '',
      generatedKasirPassword: json['generatedKasirPassword'] as String? ?? '',
      canReceivingRestock: json['canReceivingRestock'] as bool? ??
          (role == UserRole.admin || role == UserRole.kepalaCabang),
      canStockOpname: json['canStockOpname'] as bool? ??
          (role == UserRole.admin || role == UserRole.kepalaCabang),
      canRequestVoid: json['canRequestVoid'] as bool? ?? true,
      maxDiscountPercent: (json['maxDiscountPercent'] as num?)?.toDouble() ??
          (role == UserRole.admin
              ? 100
              : (role == UserRole.kepalaCabang ? 25 : 5)),
      terminalId: json['terminalId'] as String? ?? 'POS-01',
      forcePasswordChange: json['forcePasswordChange'] as bool? ?? false,
      tempAssignedBranch: json['tempAssignedBranch'] as String?,
      tempAssignmentUntil: json['tempAssignmentUntil'] != null
          ? DateTime.tryParse(json['tempAssignmentUntil'] as String)
          : null,
      creditLimit: (json['creditLimit'] as num?)?.toDouble() ??
          (role == UserRole.reseller ? 5000000 : 0),
      usedCredit: (json['usedCredit'] as num?)?.toDouble() ?? 0,
      contractDiscountPercent:
          (json['contractDiscountPercent'] as num?)?.toDouble() ??
              (role == UserRole.reseller ? 2 : 0),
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
        cabang: json['cabang'] as String? ?? 'GSI PUSAT',
        action: json['action'] as String? ?? 'MASUK',
        timestamp: DateTime.parse(json['timestamp'] as String),
        note: json['note'] as String? ?? '',
      );
}
