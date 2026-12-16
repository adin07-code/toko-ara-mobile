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

class AppUser {
  final String id;
  final String username;
  final String password;
  final String fullName;
  final UserRole role;
  final String defaultBranch;
  final PriceTier customerLevel;
  final String? linkedCustomerId;

  const AppUser({
    required this.id,
    required this.username,
    required this.password,
    required this.fullName,
    required this.role,
    this.defaultBranch = 'ARA-SATU',
    this.customerLevel = PriceTier.umum,
    this.linkedCustomerId,
  });

  bool get isAdmin => role == UserRole.admin;
  bool get isKasir => role == UserRole.kasir;
  bool get isPelanggan => role == UserRole.pelanggan;

  String get roleDisplay =>
      isPelanggan ? 'PELANGGAN (${customerLevel.label})' : role.label;

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'password': password,
        'fullName': fullName,
        'role': role.name,
        'defaultBranch': defaultBranch,
        'customerLevel': customerLevel.name,
        'linkedCustomerId': linkedCustomerId,
      };

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        username: json['username'] as String,
        password: json['password'] as String,
        fullName: json['fullName'] as String? ?? json['username'] as String,
        role: UserRole.fromString(json['role'] as String?),
        defaultBranch: json['defaultBranch'] as String? ?? 'ARA-SATU',
        customerLevel: PriceTier.fromString(json['customerLevel'] as String?),
        linkedCustomerId: json['linkedCustomerId'] as String?,
      );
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
