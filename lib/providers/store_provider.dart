import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/seed_data.dart';
import '../models/app_user.dart';
import '../models/partner.dart';
import '../models/product.dart';
import '../models/transaction.dart';
import '../services/app_update_service.dart';
import '../services/rust_pos_engine.dart';
import '../services/security_service.dart';
import '../services/sync_service.dart';
import '../utils/formatters.dart';

class FastMovingItem {
  final String productName;
  final Map<String, int> qtyByUnit;
  final int totalBaseQty;

  const FastMovingItem({
    required this.productName,
    required this.qtyByUnit,
    required this.totalBaseQty,
  });

  String get formattedSummary {
    return qtyByUnit.entries.map((e) => '${e.value} ${e.key}').join(', ');
  }
}

class ChartPeriodPoint {
  final String label;
  final double modal;
  final double profit;

  const ChartPeriodPoint({
    required this.label,
    required this.modal,
    required this.profit,
  });
}

class StoreProvider extends ChangeNotifier {
  static const String _storageKey = 'toko_ara_mobile_state_v1';
  static const String _backupStorageKey = 'toko_ara_mobile_state_backup_v1';
  static const String _checksumKey = 'toko_ara_mobile_state_checksum_v1';
  static const String _cloudConfigKey = 'toko_ara_cloud_config_v1';
  static const String _sessionUserKey = 'toko_ara_logged_user_v1';
  static const String _themeModeKey = 'toko_ara_dark_mode_v1';
  static const String _screenShieldKey = 'toko_ara_screen_shield_v1';
  static const int currentSchemaVersion = 6;

  bool _initialized = false;
  bool get initialized => _initialized;

  bool _isDarkMode = false;
  bool get isDarkMode => _isDarkMode;

  bool _screenShieldEnabled = false;
  bool get screenShieldEnabled => _screenShieldEnabled;

  // Brute-force login protection
  static const int maxFailedAttempts = 5;
  static const Duration lockoutDuration = Duration(seconds: 60);
  int _failedLoginAttempts = 0;
  DateTime? _lockoutUntil;

  int get failedLoginAttempts => _failedLoginAttempts;
  bool get isLoginLocked =>
      _lockoutUntil != null && DateTime.now().isBefore(_lockoutUntil!);
  int get lockoutRemainingSeconds {
    if (!isLoginLocked) return 0;
    return _lockoutUntil!.difference(DateTime.now()).inSeconds.clamp(1, 60);
  }

  String _dbIntegrityStatus = 'Terverifikasi (SHA-256 + Backup Ganda)';
  String get dbIntegrityStatus => _dbIntegrityStatus;

  Future<void> toggleDarkMode() async {
    _isDarkMode = !_isDarkMode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_themeModeKey, _isDarkMode);
    notifyListeners();
  }

  Future<void> setScreenShield(bool enabled) async {
    _screenShieldEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_screenShieldKey, enabled);
    await AppUpdateService.setScreenSecure(enabled);
    _recordSecurityLog(
      event: 'SCREEN_SHIELD',
      detail: enabled ? 'Mode anti-screenshot diaktifkan' : 'Mode anti-screenshot dimatikan',
    );
    await _persist();
    notifyListeners();
  }

  // Cloud Sync (Hostinger toko.adinnugraha.site)
  String _apiBaseUrl = SyncService.defaultApiBaseUrl;
  String _apiKey = SyncService.defaultApiKey;
  bool _autoSync = false;
  bool _isSyncing = false;
  String _lastSyncMessage = 'Mode lokal (siap dihubungkan ke toko.adinnugraha.site)';
  DateTime? _lastSyncTime;

  String get apiBaseUrl => _apiBaseUrl;
  String get apiKey => _apiKey;
  bool get autoSync => _autoSync;
  bool get isSyncing => _isSyncing;
  String get lastSyncMessage => _lastSyncMessage;
  DateTime? get lastSyncTime => _lastSyncTime;

  List<Branch> _branches = [];
  List<AppUser> _users = [];
  List<AttendanceRecord> _attendance = [];
  List<SecurityLogEntry> _securityLogs = [];
  AppUser? _currentUser;
  List<Product> _products = [];
  List<Customer> _customers = [];
  List<Supplier> _suppliers = [];
  List<SaleTransaction> _sales = [];
  List<PurchaseTransaction> _purchases = [];
  List<ReturnTransaction> _returns = [];
  List<StockOpnameRecord> _opnames = [];
  List<StockMovement> _movements = [];
  List<DebtPaymentRecord> _debtPayments = [];
  List<CustomerOrder> _orders = [];

  // Active session state
  String _selectedBranchCode = 'GSI PUSAT';
  String _dashboardBranchFilter = 'SEMUA CABANG';
  String _operatorName = 'ADMIN';
  String _selectedSalesName = 'UMUM';
  String _selectedCustomerId = '';
  DateTime _posTransactionDate = DateTime.now();
  List<CartItem> _cart = [];

  // Getters
  List<Branch> get branches => List.unmodifiable(_branches);
  List<AppUser> get users => List.unmodifiable(_users);
  List<AttendanceRecord> get attendance => List.unmodifiable(_attendance);
  List<SecurityLogEntry> get securityLogs => List.unmodifiable(_securityLogs);
  AppUser? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get isAdmin => _currentUser == null || _currentUser!.isAdmin;
  bool get isKasir => _currentUser?.isKasir ?? false;
  bool get isPelanggan => _currentUser?.isPelanggan ?? false;
  PriceTier get activeCustomerLevel =>
      isPelanggan
          ? _currentUser!.customerLevel
          : (isKasir ? PriceTier.reseler : activeCustomer.priceTier);

  /// Harga produk sesuai tipe akun yang sedang login.
  /// Urutan ketat: Pelanggan Biasa > Member Biasa > Bronze > Silver > Gold > Platinum > Reseller/Kasir (Paling Murah).
  double priceForCurrentAccount(ProductUnit unit) {
    final user = _currentUser;
    if (user != null) {
      if (user.isKasir || user.isActiveReseller) {
        return unit.lowestResellerPrice;
      }
      if (user.isPelanggan) {
        return unit.priceForAccount(
          isReseller: user.isActiveReseller,
          isMember: user.isMember,
          memberTier: user.memberTier,
        );
      }
    }
    return unit.priceForTier(activeCustomer.priceTier);
  }

  String get activePriceLabel {
    final user = _currentUser;
    if (user != null) {
      if (user.isKasir || user.isActiveReseller) {
        return 'Harga Reseller (Termurah)';
      }
      if (user.isPelanggan) {
        return user.isMember
            ? 'Harga Member ${user.memberTier.label}'
            : 'Harga Pelanggan Biasa';
      }
    }
    return activeCustomer.priceTier.label;
  }
  List<Product> get products => List.unmodifiable(_products);
  List<Customer> get customers => List.unmodifiable(_customers);
  List<Supplier> get suppliers => List.unmodifiable(_suppliers);
  List<SaleTransaction> get sales => List.unmodifiable(_sales);
  List<PurchaseTransaction> get purchases => List.unmodifiable(_purchases);
  List<ReturnTransaction> get returns => List.unmodifiable(_returns);
  List<StockOpnameRecord> get opnames => List.unmodifiable(_opnames);
  List<StockMovement> get movements => List.unmodifiable(_movements);
  List<DebtPaymentRecord> get debtPayments => List.unmodifiable(_debtPayments);
  List<CustomerOrder> get orders => List.unmodifiable(_orders);

  String get selectedBranchCode => _selectedBranchCode;
  String get dashboardBranchFilter => _dashboardBranchFilter;
  String get operatorName => _operatorName;
  String get selectedSalesName => _selectedSalesName;
  DateTime get posTransactionDate => _posTransactionDate;
  List<CartItem> get cart => List.unmodifiable(_cart);

  static const Customer _fallbackWalkInCustomer = Customer(
    id: 'cust-umum',
    kode: 'UMUM',
    nama: 'PELANGGAN UMUM',
    alamat: '-',
    telepon: '-',
    priceTier: PriceTier.umum,
  );

  Branch get activeBranch => _branches.isEmpty
      ? SeedData.branches().first
      : _branches.firstWhere(
          (b) => b.code == _selectedBranchCode,
          orElse: () => _branches.first,
        );

  Customer get activeCustomer {
    if (_customers.isEmpty) return _fallbackWalkInCustomer;
    return _customers.firstWhere(
      (c) => c.id == _selectedCustomerId,
      orElse: () => _customers.first,
    );
  }

  double get cartTotal => _cart.fold(0, (sum, i) => sum + i.subtotal);
  double get cartTotalCost => _cart.fold(0, (sum, i) => sum + i.totalCost);
  int get cartItemCount => _cart.length;
  int get cartTotalQty => _cart.fold(0, (sum, i) => sum + i.qty);

  // Dashboard KPI Calculations
  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _matchesDashboardBranch(String cabang) =>
      _dashboardBranchFilter == 'SEMUA CABANG' ||
      cabang == _dashboardBranchFilter;

  double get todaySalesTotal {
    final now = DateTime.now();
    return _sales
        .where((s) => _isSameDay(s.date, now) && _matchesDashboardBranch(s.cabang))
        .fold(0, (sum, s) => sum + s.total);
  }

  double get todaySalesProfit {
    final now = DateTime.now();
    return _sales
        .where((s) => _isSameDay(s.date, now) && _matchesDashboardBranch(s.cabang))
        .fold(0, (sum, s) => sum + s.profit);
  }

  double get todayMarginPercent => RustPosEngine.calcMarginPct(
        todaySalesTotal,
        todaySalesTotal - todaySalesProfit,
      );

  double get todayPurchasesTotal {
    final now = DateTime.now();
    return _purchases
        .where((p) => _isSameDay(p.date, now) && _matchesDashboardBranch(p.cabang))
        .fold(0, (sum, p) => sum + p.total);
  }

  double get todayReceivablePaymentsTotal {
    final now = DateTime.now();
    return _debtPayments
        .where(
          (d) =>
              d.type == 'PIUTANG' &&
              _isSameDay(d.date, now) &&
              _matchesDashboardBranch(d.cabang),
        )
        .fold(0, (sum, d) => sum + d.amount);
  }

  double get totalStockAssetValue {
    return _products
        .where(
          (p) =>
              _dashboardBranchFilter == 'SEMUA CABANG' ||
              p.cabangList.contains(_dashboardBranchFilter),
        )
        .fold(0, (sum, p) => sum + p.stockAssetValue);
  }

  double get totalReceivables =>
      _customers.fold(0, (sum, c) => sum + c.piutang);

  double get totalPayables => _suppliers.fold(0, (sum, s) => sum + s.hutang);

  List<FastMovingItem> fastMovingLast30Days() {
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    final byProduct = <String, Map<String, int>>{};
    final baseTotals = <String, int>{};

    for (final sale in _sales) {
      if (sale.date.isBefore(cutoff)) continue;
      if (!_matchesDashboardBranch(sale.cabang)) continue;
      for (final item in sale.items) {
        byProduct.putIfAbsent(item.namaProduk, () => {});
        byProduct[item.namaProduk]![item.satuan] =
            (byProduct[item.namaProduk]![item.satuan] ?? 0) + item.qty;
        baseTotals[item.namaProduk] =
            (baseTotals[item.namaProduk] ?? 0) + (item.qty * item.isiPacking);
      }
    }

    final result = byProduct.entries
        .map(
          (e) => FastMovingItem(
            productName: e.key,
            qtyByUnit: e.value,
            totalBaseQty: baseTotals[e.key] ?? 0,
          ),
        )
        .toList()
      ..sort((a, b) => b.totalBaseQty.compareTo(a.totalBaseQty));
    return result;
  }

  List<ChartPeriodPoint> salesChartData({required bool monthly}) {
    final now = DateTime.now();
    if (!monthly) {
      // Last 7 days (Perpekan)
      const dayLabels = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
      final points = <ChartPeriodPoint>[];
      for (int i = 6; i >= 0; i--) {
        final day = now.subtract(Duration(days: i));
        final matching = _sales.where(
          (s) => _isSameDay(s.date, day) && _matchesDashboardBranch(s.cabang),
        );
        final modal = matching.fold<double>(0, (sum, s) => sum + s.totalCost);
        final profit = matching.fold<double>(0, (sum, s) => sum + s.profit);
        points.add(
          ChartPeriodPoint(
            label: dayLabels[day.weekday - 1],
            modal: modal,
            profit: profit,
          ),
        );
      }
      return points;
    } else {
      // Last 6 months (Perbulan)
      const monthLabels = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'Mei',
        'Jun',
        'Jul',
        'Agu',
        'Sep',
        'Okt',
        'Nov',
        'Des',
      ];
      final points = <ChartPeriodPoint>[];
      for (int i = 5; i >= 0; i--) {
        final monthDate = DateTime(now.year, now.month - i, 1);
        final matching = _sales.where(
          (s) =>
              s.date.year == monthDate.year &&
              s.date.month == monthDate.month &&
              _matchesDashboardBranch(s.cabang),
        );
        final modal = matching.fold<double>(0, (sum, s) => sum + s.totalCost);
        final profit = matching.fold<double>(0, (sum, s) => sum + s.profit);
        points.add(
          ChartPeriodPoint(
            label: monthLabels[monthDate.month - 1],
            modal: modal,
            profit: profit,
          ),
        );
      }
      return points;
    }
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _isDarkMode = prefs.getBool(_themeModeKey) ?? false;
    _screenShieldEnabled = prefs.getBool(_screenShieldKey) ?? false;
    if (_screenShieldEnabled) {
      AppUpdateService.setScreenSecure(true);
    }

    final cloudRaw = prefs.getString(_cloudConfigKey);
    if (cloudRaw != null && cloudRaw.isNotEmpty) {
      try {
        final cfg = jsonDecode(cloudRaw) as Map<String, dynamic>;
        _apiBaseUrl = cfg['apiBaseUrl'] as String? ?? SyncService.defaultApiBaseUrl;
        _apiKey = cfg['apiKey'] as String? ?? SyncService.defaultApiKey;
        _autoSync = cfg['autoSync'] as bool? ?? false;
      } catch (_) {}
    }

    final primaryRaw = prefs.getString(_storageKey);
    final backupRaw = prefs.getString(_backupStorageKey);
    final savedChecksum = prefs.getString(_checksumKey);

    bool loaded = false;
    if (primaryRaw != null && primaryRaw.isNotEmpty) {
      try {
        final checksumOk = savedChecksum == null ||
            SecurityService.constantTimeEquals(
              savedChecksum,
              SecurityService.computeSnapshotChecksum(primaryRaw),
            );
        _applySnapshotMap(jsonDecode(primaryRaw) as Map<String, dynamic>);
        loaded = true;
        _dbIntegrityStatus = checksumOk
            ? 'Aman & Terverifikasi (SHA-256 + Backup Ganda)'
            : 'Dimigrasi Aman ke Skema v$currentSchemaVersion';
      } catch (_) {
        loaded = false;
      }
    }

    // Automatic recovery from dual-slot backup if primary slot was corrupted
    if (!loaded && backupRaw != null && backupRaw.isNotEmpty) {
      try {
        _applySnapshotMap(jsonDecode(backupRaw) as Map<String, dynamic>);
        loaded = true;
        _dbIntegrityStatus = 'Dipulihkan Otomatis dari Backup Lokal';
        _recordSecurityLog(
          event: 'AUTO_RECOVERY',
          detail: 'Database utama dipulihkan otomatis dari slot backup',
          severity: 'WARN',
        );
      } catch (_) {
        loaded = false;
      }
    }

    if (!loaded) {
      _loadSeedData();
      _dbIntegrityStatus = 'Database Awal Terenkripsi Password (SHA-256)';
    }

    // Migrate any plaintext passwords to Salted SHA-256 without losing accounts
    final migrated = _migrateUserPasswordsToSha256();
    if (migrated || !loaded) {
      await _persist();
    }

    // Demi keamanan: setiap aplikasi dibuka ulang wajib login kembali (tidak auto-login),
    // namun seluruh database (produk, transaksi, akun, pesanan) tetap tersimpan utuh.
    await prefs.remove(_sessionUserKey);
    _currentUser = null;

    _initialized = true;
    notifyListeners();
  }

  bool _migrateUserPasswordsToSha256() {
    bool changed = false;
    _users = _users.map((u) {
      if (!u.password.startsWith(SecurityService.hashPrefix)) {
        changed = true;
        return u.copyWith(
          password: SecurityService.hashPassword(u.username, u.password),
        );
      }
      return u;
    }).toList();
    return changed;
  }

  List<T> _safeParseList<T>(
    dynamic rawList,
    T Function(Map<String, dynamic>) parser,
    List<T> fallback,
  ) {
    if (rawList is! List) return List<T>.from(fallback);
    final result = <T>[];
    for (final item in rawList) {
      if (item is Map<String, dynamic>) {
        try {
          result.add(parser(item));
        } catch (_) {
          // Skip only malformed single entry, never wipe the rest of the database!
        }
      }
    }
    return result;
  }

  void _applySnapshotMap(Map<String, dynamic> data) {
    final loadedSchema = (data['schemaVersion'] as num?)?.toInt() ?? 1;

    // Migrasi v5/v6: bersihkan database demo lama, sisakan Admin + 1 akun dummy per kategori
    if (loadedSchema < 5) {
      final oldUsers = _safeParseList(data['users'], AppUser.fromJson, SeedData.users());
      final existingAdmin = oldUsers.where(
        (u) => u.id == 'usr-admin' || u.username.toLowerCase() == 'admin',
      );
      _branches = List.of(SeedData.branches());
      _users = List.of(SeedData.users());
      if (existingAdmin.isNotEmpty) {
        final adminIdx = _users.indexWhere((u) => u.username.toLowerCase() == 'admin');
        final preserved = existingAdmin.first.copyWith(
          defaultBranch: 'GSI PUSAT',
          storeName: 'GSI PUSAT',
        );
        if (adminIdx != -1) {
          _users[adminIdx] = preserved;
        } else {
          _users.insert(0, preserved);
        }
      }
      _migrateUserPasswordsToSha256();
      _attendance = [];
      _securityLogs = [
        SecurityLogEntry(
          id: 'sec-clean-v6',
          timestamp: DateTime.now(),
          event: 'DB_CLEAN_INIT',
          actor: 'SYSTEM',
          detail: 'Database siap (v$currentSchemaVersion) dengan akun Admin & 1 akun dummy per kategori',
        ),
      ];
      _products = [];
      _customers = [];
      _suppliers = [];
      _sales = [];
      _purchases = [];
      _returns = [];
      _opnames = [];
      _movements = [];
      _debtPayments = [];
      _orders = [];
      _selectedBranchCode = 'GSI PUSAT';
      _dashboardBranchFilter = 'SEMUA CABANG';
      _selectedCustomerId = '';
      _operatorName = 'ADMIN';
      return;
    }

    _branches = _safeParseList(
      data['branches'],
      Branch.fromJson,
      SeedData.branches(),
    );
    if (_branches.isEmpty) {
      _branches = List.of(SeedData.branches());
    }

    _users = _safeParseList(data['users'], AppUser.fromJson, SeedData.users());
    if (loadedSchema < 6) {
      // Tambahkan 1 akun dummy per kategori satu kali saat migrasi dari v5 -> v6
      for (final seedUser in SeedData.users()) {
        final exists = _users.any(
          (u) => u.username.toLowerCase() == seedUser.username.toLowerCase(),
        );
        if (!exists) {
          _users.add(seedUser);
        }
      }
    } else {
      // Pada skema >= 6, pastikan minimal akun master admin selalu tersedia (akun dummy yang dihapus admin tidak muncul lagi)
      final hasAdmin = _users.any((u) => u.username.toLowerCase() == 'admin');
      if (!hasAdmin) {
        _users.insert(0, SeedData.users().first);
      }
    }
    _migrateUserPasswordsToSha256();

    _attendance = _safeParseList(
      data['attendance'],
      AttendanceRecord.fromJson,
      const [],
    );
    _securityLogs = _safeParseList(
      data['securityLogs'],
      SecurityLogEntry.fromJson,
      const [],
    );
    _products = _safeParseList(
      data['products'],
      Product.fromJson,
      const [],
    );
    _customers = _safeParseList(
      data['customers'],
      Customer.fromJson,
      const [],
    );
    _suppliers = _safeParseList(
      data['suppliers'],
      Supplier.fromJson,
      const [],
    );
    _sales = _safeParseList(data['sales'], SaleTransaction.fromJson, const []);
    _purchases = _safeParseList(
      data['purchases'],
      PurchaseTransaction.fromJson,
      const [],
    );
    _returns = _safeParseList(
      data['returns'],
      ReturnTransaction.fromJson,
      const [],
    );
    _opnames = _safeParseList(
      data['opnames'],
      StockOpnameRecord.fromJson,
      const [],
    );
    _movements = _safeParseList(
      data['movements'],
      StockMovement.fromJson,
      const [],
    );
    _debtPayments = _safeParseList(
      data['debtPayments'],
      DebtPaymentRecord.fromJson,
      const [],
    );
    _orders = _safeParseList(data['orders'], CustomerOrder.fromJson, const []);
    _selectedBranchCode = data['selectedBranchCode'] as String? ?? 'GSI PUSAT';
    _operatorName = data['operatorName'] as String? ?? 'ADMIN';
  }

  Map<String, dynamic> _buildSnapshotMap() => {
        'schemaVersion': currentSchemaVersion,
        'savedAt': DateTime.now().toIso8601String(),
        'branches': _branches.map((e) => e.toJson()).toList(),
        'users': _users.map((e) => e.toJson()).toList(),
        'attendance': _attendance.map((e) => e.toJson()).toList(),
        'securityLogs': _securityLogs.take(100).map((e) => e.toJson()).toList(),
        'products': _products.map((e) => e.toJson()).toList(),
        'customers': _customers.map((e) => e.toJson()).toList(),
        'suppliers': _suppliers.map((e) => e.toJson()).toList(),
        'sales': _sales.map((e) => e.toJson()).toList(),
        'purchases': _purchases.map((e) => e.toJson()).toList(),
        'returns': _returns.map((e) => e.toJson()).toList(),
        'opnames': _opnames.map((e) => e.toJson()).toList(),
        'movements': _movements.map((e) => e.toJson()).toList(),
        'debtPayments': _debtPayments.map((e) => e.toJson()).toList(),
        'orders': _orders.map((e) => e.toJson()).toList(),
        'selectedBranchCode': _selectedBranchCode,
        'operatorName': _operatorName,
      };

  void _loadSeedData() {
    _branches = List.of(SeedData.branches());
    _users = List.of(SeedData.users());
    _migrateUserPasswordsToSha256();
    _attendance = [];
    _securityLogs = [
      SecurityLogEntry(
        id: 'sec-init',
        timestamp: DateTime.now(),
        event: 'DB_INIT',
        actor: 'SYSTEM',
        detail: 'Database GSI v$currentSchemaVersion siap dengan SHA-256 & Backup Ganda',
      ),
    ];
    _products = List.of(SeedData.products());
    _customers = List.of(SeedData.customers());
    _suppliers = List.of(SeedData.suppliers());
    _sales = List.of(SeedData.initialSales());
    _purchases = List.of(SeedData.initialPurchases());
    _returns = [];
    _opnames = [];
    _movements = List.of(SeedData.initialMovements());
    _debtPayments = List.of(SeedData.initialDebtPayments());
    _orders = List.of(SeedData.initialOrders());
    _selectedBranchCode = 'GSI PUSAT';
    _dashboardBranchFilter = 'SEMUA CABANG';
    _selectedCustomerId = '';
    _selectedSalesName = 'UMUM';
    _posTransactionDate = DateTime.now();
    _cart = [];
  }

  void _recordSecurityLog({
    required String event,
    required String detail,
    String? actor,
    String severity = 'INFO',
  }) {
    _securityLogs.insert(
      0,
      SecurityLogEntry(
        id: 'sec-${DateTime.now().microsecondsSinceEpoch}',
        timestamp: DateTime.now(),
        event: event,
        actor: actor ?? _currentUser?.username.toUpperCase() ?? _operatorName,
        detail: detail,
        severity: severity,
      ),
    );
    if (_securityLogs.length > 100) {
      _securityLogs = _securityLogs.sublist(0, 100);
    }
  }

  String exportVerifiedBackupJson() {
    final snapshot = _buildSnapshotMap();
    final dataJson = jsonEncode(snapshot);
    final checksum = SecurityService.computeSnapshotChecksum(dataJson);
    _recordSecurityLog(
      event: 'BACKUP_EXPORT',
      detail: 'Backup database diekspor (${_products.length} produk, ${_sales.length} penjualan)',
    );
    _persist();
    notifyListeners();
    return jsonEncode({
      'app': 'GSI',
      'schemaVersion': currentSchemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'checksum': checksum,
      'data': snapshot,
    });
  }

  Future<({bool ok, String message})> restoreFromVerifiedBackupJson(
    String rawBackup,
  ) async {
    try {
      final parsed = jsonDecode(rawBackup.trim()) as Map<String, dynamic>;
      final data = parsed['data'];
      final expectedChecksum = parsed['checksum'] as String?;
      if (data is! Map<String, dynamic> || expectedChecksum == null) {
        return (ok: false, message: 'Format file backup tidak valid.');
      }
      final actualChecksum = SecurityService.computeSnapshotChecksum(
        jsonEncode(data),
      );
      if (!SecurityService.constantTimeEquals(expectedChecksum, actualChecksum)) {
        _recordSecurityLog(
          event: 'RESTORE_REJECTED',
          detail: 'Restore ditolak: checksum SHA-256 tidak cocok (data korup/diubah)',
          severity: 'CRITICAL',
        );
        await _persist();
        notifyListeners();
        return (
          ok: false,
          message: 'Keamanan: Checksum SHA-256 backup tidak cocok (file rusak/dimodifikasi).',
        );
      }
      _applySnapshotMap(data);
      _recordSecurityLog(
        event: 'BACKUP_RESTORE',
        detail: 'Database berhasil dipulihkan (${_products.length} produk, ${_sales.length} penjualan)',
        severity: 'WARN',
      );
      await _persist();
      notifyListeners();
      return (
        ok: true,
        message: 'Database berhasil dipulihkan (${_products.length} barang, ${_sales.length} nota)!',
      );
    } catch (e) {
      return (ok: false, message: 'Gagal membaca JSON backup: $e');
    }
  }

  Future<void> resetDemoData() async {
    _loadSeedData();
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    // Atomic dual-slot backup: preserve previous valid snapshot before overwriting primary
    final previousRaw = prefs.getString(_storageKey);
    if (previousRaw != null && previousRaw.isNotEmpty) {
      await prefs.setString(_backupStorageKey, previousRaw);
    }
    final payload = _buildSnapshotMap();
    final encoded = jsonEncode(payload);
    final checksum = SecurityService.computeSnapshotChecksum(encoded);
    await prefs.setString(_storageKey, encoded);
    await prefs.setString(_checksumKey, checksum);
    if (_autoSync && !_isSyncing) {
      // Background best-effort sync; stays silent on offline errors
      SyncService.pushSnapshot(
        baseUrl: _apiBaseUrl,
        apiKey: _apiKey,
        branchCode: _selectedBranchCode,
        snapshot: payload,
      ).then((res) {
        if (res.success) {
          _lastSyncTime = DateTime.now();
          _lastSyncMessage = res.message;
          notifyListeners();
        }
      });
    }
  }

  Future<void> updateCloudSettings({
    required String apiBaseUrl,
    required String apiKey,
    required bool autoSync,
  }) async {
    _apiBaseUrl = apiBaseUrl.trim().isEmpty
        ? SyncService.defaultApiBaseUrl
        : apiBaseUrl.trim();
    _apiKey = apiKey.trim().isEmpty ? SyncService.defaultApiKey : apiKey.trim();
    _autoSync = autoSync;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cloudConfigKey,
      jsonEncode({
        'apiBaseUrl': _apiBaseUrl,
        'apiKey': _apiKey,
        'autoSync': _autoSync,
      }),
    );
    notifyListeners();
  }

  Future<SyncResult> testCloudConnection() async {
    _isSyncing = true;
    notifyListeners();
    final res = await SyncService.testConnection(
      baseUrl: _apiBaseUrl,
      apiKey: _apiKey,
    );
    _isSyncing = false;
    _lastSyncMessage = res.message;
    if (res.success) _lastSyncTime = DateTime.now();
    notifyListeners();
    return res;
  }

  Future<SyncResult> pushToCloud() async {
    _isSyncing = true;
    notifyListeners();
    final res = await SyncService.pushSnapshot(
      baseUrl: _apiBaseUrl,
      apiKey: _apiKey,
      branchCode: _selectedBranchCode,
      snapshot: _buildSnapshotMap(),
    );
    _isSyncing = false;
    _lastSyncMessage = res.message;
    if (res.success) _lastSyncTime = DateTime.now();
    notifyListeners();
    return res;
  }

  Future<SyncResult> pullFromCloud() async {
    _isSyncing = true;
    notifyListeners();
    final res = await SyncService.pullSnapshot(
      baseUrl: _apiBaseUrl,
      apiKey: _apiKey,
    );
    if (res.success && res.payload != null) {
      try {
        _applySnapshotMap(res.payload!);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_storageKey, jsonEncode(_buildSnapshotMap()));
        _lastSyncTime = DateTime.now();
      } catch (e) {
        _isSyncing = false;
        _lastSyncMessage = 'Format data server tidak valid: $e';
        notifyListeners();
        return SyncResult(success: false, message: _lastSyncMessage);
      }
    }
    _isSyncing = false;
    _lastSyncMessage = res.message;
    notifyListeners();
    return res;
  }

  // Session & Filter Controls
  void setBranch(String code) {
    _selectedBranchCode = code;
    _persist();
    notifyListeners();
  }

  void setDashboardBranchFilter(String branch) {
    _dashboardBranchFilter = branch;
    notifyListeners();
  }

  void setSalesPerson(String salesName) {
    _selectedSalesName = salesName;
    notifyListeners();
  }

  void setPosDate(DateTime date) {
    _posTransactionDate = date;
    notifyListeners();
  }

  void setActiveCustomer(String customerId) {
    _selectedCustomerId = customerId;
    // Automatically recalculate cart prices based on account/customer tier!
    _cart = _cart.map((item) {
      final prodIndex = _products.indexWhere((p) => p.id == item.productId);
      if (prodIndex == -1) return item;
      final prod = _products[prodIndex];
      final unit = prod.units.firstWhere(
        (u) => u.satuan == item.satuan,
        orElse: () => prod.defaultUnit,
      );
      return item.copyWith(hargaSatuan: priceForCurrentAccount(unit));
    }).toList();
    notifyListeners();
  }

  // Cart & POS Actions
  Product? findProductByBarcode(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final p in _products) {
      for (final u in p.units) {
        if (u.barcode.toLowerCase() == q) return p;
      }
    }
    return null;
  }

  bool addByBarcodeOrCode(String code) {
    final q = code.trim().toLowerCase();
    if (q.isEmpty) return false;
    for (final p in _products) {
      for (final u in p.units) {
        if (u.barcode.toLowerCase() == q) {
          addToCart(p, unit: u);
          return true;
        }
      }
    }
    return false;
  }

  void addToCart(Product product, {ProductUnit? unit, int qty = 1}) {
    final chosenUnit = unit ?? product.defaultUnit;
    final tierPrice = priceForCurrentAccount(chosenUnit);
    final existingIdx = _cart.indexWhere(
      (i) => i.productId == product.id && i.satuan == chosenUnit.satuan,
    );
    if (existingIdx != -1) {
      final existing = _cart[existingIdx];
      _cart[existingIdx] = existing.copyWith(qty: existing.qty + qty);
    } else {
      _cart.add(
        CartItem(
          productId: product.id,
          cabang: _selectedBranchCode,
          barcode: chosenUnit.barcode,
          namaProduk: product.namaProduk,
          satuan: chosenUnit.satuan,
          isiPacking: chosenUnit.isiPacking,
          qty: qty,
          hargaSatuan: tierPrice,
          hargaPokok: chosenUnit.beliBersih > 0
              ? chosenUnit.beliBersih
              : product.baseCost * chosenUnit.isiPacking,
        ),
      );
    }
    notifyListeners();
  }

  void updateCartQty(int index, int newQty) {
    if (index < 0 || index >= _cart.length) return;
    if (newQty <= 0) {
      _cart.removeAt(index);
    } else {
      _cart[index] = _cart[index].copyWith(qty: newQty);
    }
    notifyListeners();
  }

  void updateCartUnit(int index, ProductUnit newUnit) {
    if (index < 0 || index >= _cart.length) return;
    final current = _cart[index];
    final prod = _products.firstWhere((p) => p.id == current.productId);
    _cart[index] = current.copyWith(
      barcode: newUnit.barcode,
      satuan: newUnit.satuan,
      isiPacking: newUnit.isiPacking,
      hargaSatuan: priceForCurrentAccount(newUnit),
      hargaPokok: newUnit.beliBersih > 0
          ? newUnit.beliBersih
          : prod.baseCost * newUnit.isiPacking,
    );
    notifyListeners();
  }

  void updateCartItemPriceAndDiscount(
    int index, {
    required double hargaSatuan,
    required double discountPercent,
  }) {
    if (index < 0 || index >= _cart.length) return;
    _cart[index] = _cart[index].copyWith(
      hargaSatuan: hargaSatuan,
      discountPercent: discountPercent.clamp(0, 100),
    );
    notifyListeners();
  }

  void removeCartItem(int index) {
    if (index < 0 || index >= _cart.length) return;
    _cart.removeAt(index);
    notifyListeners();
  }

  void clearCart() {
    _cart.clear();
    _posTransactionDate = DateTime.now();
    notifyListeners();
  }

  void loadOrderToCart(CustomerOrder order) {
    _selectedCustomerId = order.customerId;
    _cart = List<CartItem>.from(order.items);
    final idx = _orders.indexWhere((o) => o.id == order.id);
    if (idx != -1 && _orders[idx].stageIndex < 1) {
      final now = DateTime.now();
      final actor = _currentUser != null
          ? '${_currentUser!.fullName} (@${_currentUser!.username})'
          : _operatorName;
      final storeLabel = (_currentUser != null && _currentUser!.storeName.isNotEmpty)
          ? _currentUser!.storeName
          : activeBranch.name;
      final event = OrderTrackingEvent(
        status: 'DIKEMAS',
        title: 'Pesanan sedang dikemas',
        description: 'Pesanan dimuat ke Kasir untuk diproses & dikemas.',
        location: storeLabel,
        timestamp: now,
        updatedBy: actor,
      );
      _orders[idx] = _orders[idx].copyWith(
        status: 'DIKEMAS',
        trackingHistory: [event, ..._orders[idx].trackingHistory],
      );
    }
    _persist();
    notifyListeners();
  }

  Future<SaleTransaction> completeSale({
    required String paymentMethod,
    required double paidAmount,
  }) async {
    final invoiceNo = AppFormatters.generateInvoice('PJ');
    final total = cartTotal;
    final cost = cartTotalCost;
    final change = paidAmount > total ? paidAmount - total : 0.0;
    final customer = activeCustomer;

    final tx = SaleTransaction(
      id: 'sale-${DateTime.now().millisecondsSinceEpoch}',
      invoiceNo: invoiceNo,
      date: DateTime(
        _posTransactionDate.year,
        _posTransactionDate.month,
        _posTransactionDate.day,
        DateTime.now().hour,
        DateTime.now().minute,
      ),
      cabang: _selectedBranchCode,
      operatorName: _operatorName,
      salesName: _selectedSalesName,
      customerId: customer.id,
      customerName: customer.nama,
      priceTier: customer.priceTier.label,
      paymentMethod: paymentMethod,
      total: total,
      paidAmount: paidAmount,
      changeAmount: change,
      totalCost: cost,
      items: List<CartItem>.from(_cart),
    );

    _sales.insert(0, tx);

    // Deduct stock & record stock movement
    for (final item in tx.items) {
      final pIdx = _products.indexWhere((p) => p.id == item.productId);
      if (pIdx != -1) {
        final delta = -(item.qty * item.isiPacking);
        final updatedStock = (_products[pIdx].stockBase + delta).clamp(0, 999999);
        _products[pIdx] = _products[pIdx].copyWith(stockBase: updatedStock);
        _movements.insert(
          0,
          StockMovement(
            id: 'mov-${DateTime.now().microsecondsSinceEpoch}',
            date: tx.date,
            cabang: tx.cabang,
            productName: item.namaProduk,
            type: 'PENJUALAN',
            deltaBase: delta,
            afterStock: updatedStock,
            refNo: tx.invoiceNo,
          ),
        );
      }
    }

    // Update customer receivable if tempo/underpaid
    if (paymentMethod == 'PIUTANG' || paidAmount < total) {
      final unpaid = total - paidAmount;
      if (unpaid > 0) {
        final cIdx = _customers.indexWhere((c) => c.id == customer.id);
        if (cIdx != -1) {
          _customers[cIdx] = _customers[cIdx].copyWith(
            piutang: _customers[cIdx].piutang + unpaid,
          );
        }
      }
    }

    // Tambah total belanja ke akun member/pembeli yang terhubung untuk kenaikan tingkatan otomatis
    _addUserSpending(
      customerId: customer.id,
      amount: total,
    );

    _cart.clear();
    _posTransactionDate = DateTime.now();
    await _persist();
    notifyListeners();
    return tx;
  }

  // Product Management
  Future<void> saveProduct(Product product) async {
    final idx = _products.indexWhere((p) => p.id == product.id);
    if (idx != -1) {
      _products[idx] = product;
    } else {
      _products.insert(0, product);
    }
    await _persist();
    notifyListeners();
  }

  Future<void> quickUpdateUnitPrice({
    required String productId,
    required String satuan,
    required double hargaUmum,
    required double hargaReseler,
    required double hargaKhusus,
  }) async {
    final idx = _products.indexWhere((p) => p.id == productId);
    if (idx == -1) return;
    final prod = _products[idx];
    final updatedUnits = prod.units.map((u) {
      if (u.satuan == satuan) {
        return u.copyWith(
          hargaUmum: hargaUmum,
          hargaReseler: hargaReseler,
          hargaKhusus: hargaKhusus,
        );
      }
      return u;
    }).toList();
    _products[idx] = prod.copyWith(units: updatedUnits);
    await _persist();
    notifyListeners();
  }

  Future<void> deleteProduct(String productId) async {
    _products.removeWhere((p) => p.id == productId);
    await _persist();
    notifyListeners();
  }

  // Purchase Transaction
  Future<PurchaseTransaction> recordPurchase({
    required Supplier supplier,
    required Product product,
    required ProductUnit unit,
    required int qty,
    required double unitCost,
    required String paymentMethod,
  }) async {
    final total = qty * unitCost;
    final invoiceNo = AppFormatters.generateInvoice('PB');
    final now = DateTime.now();
    final tx = PurchaseTransaction(
      id: 'pur-${now.millisecondsSinceEpoch}',
      invoiceNo: invoiceNo,
      date: now,
      cabang: _selectedBranchCode,
      supplierId: supplier.id,
      supplierName: supplier.nama,
      paymentMethod: paymentMethod,
      total: total,
      paidAmount: paymentMethod == 'HUTANG' ? 0 : total,
      items: [
        CartItem(
          productId: product.id,
          cabang: _selectedBranchCode,
          barcode: unit.barcode,
          namaProduk: product.namaProduk,
          satuan: unit.satuan,
          isiPacking: unit.isiPacking,
          qty: qty,
          hargaSatuan: unitCost,
          hargaPokok: unitCost,
        ),
      ],
    );
    _purchases.insert(0, tx);

    final pIdx = _products.indexWhere((p) => p.id == product.id);
    if (pIdx != -1) {
      final delta = qty * unit.isiPacking;
      final newStock = _products[pIdx].stockBase + delta;
      _products[pIdx] = _products[pIdx].copyWith(stockBase: newStock);
      _movements.insert(
        0,
        StockMovement(
          id: 'mov-${now.microsecondsSinceEpoch}',
          date: now,
          cabang: _selectedBranchCode,
          productName: product.namaProduk,
          type: 'PEMBELIAN',
          deltaBase: delta,
          afterStock: newStock,
          refNo: invoiceNo,
        ),
      );
    }

    if (paymentMethod == 'HUTANG') {
      final sIdx = _suppliers.indexWhere((s) => s.id == supplier.id);
      if (sIdx != -1) {
        _suppliers[sIdx] = _suppliers[sIdx].copyWith(
          hutang: _suppliers[sIdx].hutang + total,
        );
      }
    }

    await _persist();
    notifyListeners();
    return tx;
  }

  // Return Transaction (Penjualan or Pembelian)
  Future<ReturnTransaction> recordReturn({
    required String type, // PENJUALAN or PEMBELIAN
    required String partnerName,
    required Product product,
    required ProductUnit unit,
    required int qty,
    required String reason,
  }) async {
    final now = DateTime.now();
    final inv = AppFormatters.generateInvoice(
      type == 'PENJUALAN' ? 'RJ' : 'RB',
    );
    final unitPrice = type == 'PENJUALAN'
        ? unit.hargaUmum
        : (unit.beliBersih > 0 ? unit.beliBersih : unit.hargaReseler);
    final total = qty * unitPrice;

    final record = ReturnTransaction(
      id: 'ret-${now.millisecondsSinceEpoch}',
      invoiceNo: inv,
      date: now,
      cabang: _selectedBranchCode,
      type: type,
      partnerName: partnerName,
      productName: product.namaProduk,
      satuan: unit.satuan,
      qty: qty,
      total: total,
      reason: reason,
    );
    _returns.insert(0, record);

    final pIdx = _products.indexWhere((p) => p.id == product.id);
    if (pIdx != -1) {
      final delta = type == 'PENJUALAN'
          ? (qty * unit.isiPacking)
          : -(qty * unit.isiPacking);
      final newStock = (_products[pIdx].stockBase + delta).clamp(0, 999999);
      _products[pIdx] = _products[pIdx].copyWith(stockBase: newStock);
      _movements.insert(
        0,
        StockMovement(
          id: 'mov-${now.microsecondsSinceEpoch}',
          date: now,
          cabang: _selectedBranchCode,
          productName: product.namaProduk,
          type: 'RETUR $type',
          deltaBase: delta,
          afterStock: newStock,
          refNo: inv,
        ),
      );
    }

    await _persist();
    notifyListeners();
    return record;
  }

  // Stock Opname
  Future<StockOpnameRecord> recordStockOpname({
    required Product product,
    required int actualStockBase,
    required String note,
  }) async {
    final now = DateTime.now();
    final record = StockOpnameRecord(
      id: 'opn-${now.millisecondsSinceEpoch}',
      date: now,
      cabang: _selectedBranchCode,
      productId: product.id,
      productName: product.namaProduk,
      systemStock: product.stockBase,
      actualStock: actualStockBase,
      note: note,
    );
    _opnames.insert(0, record);

    final pIdx = _products.indexWhere((p) => p.id == product.id);
    if (pIdx != -1) {
      final delta = actualStockBase - product.stockBase;
      _products[pIdx] = _products[pIdx].copyWith(stockBase: actualStockBase);
      _movements.insert(
        0,
        StockMovement(
          id: 'mov-${now.microsecondsSinceEpoch}',
          date: now,
          cabang: _selectedBranchCode,
          productName: product.namaProduk,
          type: 'OPNAME',
          deltaBase: delta,
          afterStock: actualStockBase,
          refNo: 'SO-${now.month}${now.day}',
        ),
      );
    }

    await _persist();
    notifyListeners();
    return record;
  }

  // Receivable & Payable Payments
  Future<void> payCustomerReceivable({
    required Customer customer,
    required double amount,
    required String method,
    String note = '',
  }) async {
    final cIdx = _customers.indexWhere((c) => c.id == customer.id);
    if (cIdx == -1) return;
    final newPiutang = (_customers[cIdx].piutang - amount).clamp(0.0, double.infinity);
    _customers[cIdx] = _customers[cIdx].copyWith(piutang: newPiutang);
    _debtPayments.insert(
      0,
      DebtPaymentRecord(
        id: 'dp-${DateTime.now().millisecondsSinceEpoch}',
        date: DateTime.now(),
        cabang: _selectedBranchCode,
        type: 'PIUTANG',
        partnerName: customer.nama,
        amount: amount,
        method: method,
        note: note.isEmpty ? 'Pembayaran piutang customer' : note,
      ),
    );
    await _persist();
    notifyListeners();
  }

  Future<void> paySupplierPayable({
    required Supplier supplier,
    required double amount,
    required String method,
    String note = '',
  }) async {
    final sIdx = _suppliers.indexWhere((s) => s.id == supplier.id);
    if (sIdx == -1) return;
    final newHutang = (_suppliers[sIdx].hutang - amount).clamp(0.0, double.infinity);
    _suppliers[sIdx] = _suppliers[sIdx].copyWith(hutang: newHutang);
    _debtPayments.insert(
      0,
      DebtPaymentRecord(
        id: 'dp-${DateTime.now().millisecondsSinceEpoch}',
        date: DateTime.now(),
        cabang: _selectedBranchCode,
        type: 'HUTANG',
        partnerName: supplier.nama,
        amount: amount,
        method: method,
        note: note.isEmpty ? 'Pembayaran hutang supplier' : note,
      ),
    );
    await _persist();
    notifyListeners();
  }

  // Partner CRUD
  Future<void> addCustomer(Customer customer) async {
    _customers.add(customer);
    await _persist();
    notifyListeners();
  }

  Future<void> addSupplier(Supplier supplier) async {
    _suppliers.add(supplier);
    await _persist();
    notifyListeners();
  }

  String _generateTrackingNumber(String courierName, DateTime now) {
    final prefix = courierName.toUpperCase().contains('JNE')
        ? 'JNE'
        : courierName.toUpperCase().contains('J&T')
            ? 'JNT'
            : courierName.toUpperCase().contains('SICEPAT')
                ? 'SCP'
                : courierName.toUpperCase().contains('SPX')
                    ? 'SPX'
                    : courierName.toUpperCase().contains('GOSEND')
                        ? 'GSG'
                        : 'GSI';
    final code = (now.millisecondsSinceEpoch % 1000000).toString().padLeft(6, '0');
    return '$prefix${now.year % 100}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}$code';
  }

  String _defaultTrackingTitle(String status) {
    switch (status) {
      case 'PENDING':
        return 'Pesanan dibuat';
      case 'DIKEMAS':
        return 'Pesanan sedang dikemas';
      case 'DIKIRIM':
        return 'Paket sedang dalam pengiriman';
      case 'SAMPAI':
        return 'Paket telah tiba di alamat tujuan';
      case 'SELESAI':
        return 'Pesanan selesai & diterima';
      case 'DIBATALKAN':
        return 'Pesanan dibatalkan';
      default:
        return 'Status pesanan diperbarui';
    }
  }

  String _defaultTrackingDesc(String status, String courier) {
    switch (status) {
      case 'PENDING':
        return 'Pesanan berhasil dibuat dan menunggu konfirmasi toko GSI.';
      case 'DIKEMAS':
        return 'Penjual sedang menyiapkan dan mengemas barang pesanan Anda.';
      case 'DIKIRIM':
        return 'Paket telah diserahkan ke $courier dan sedang menuju alamat penerima.';
      case 'SAMPAI':
        return 'Kurir ($courier) telah mengantarkan paket ke alamat tujuan.';
      case 'SELESAI':
        return 'Penerima telah mengonfirmasi paket diterima dengan baik.';
      case 'DIBATALKAN':
        return 'Pesanan dibatalkan.';
      default:
        return 'Status pesanan diperbarui.';
    }
  }

  // Customer Order Creation
  Future<void> addCustomerOrder({
    required Customer customer,
    required List<CartItem> items,
    String courierName = 'Kurir Toko GSI',
    String? deliveryAddress,
  }) async {
    final now = DateTime.now();
    final addr = (deliveryAddress != null && deliveryAddress.trim().isNotEmpty)
        ? deliveryAddress.trim()
        : customer.alamat;
    final resi = _generateTrackingNumber(courierName, now);
    _orders.insert(
      0,
      CustomerOrder(
        id: 'ord-${now.millisecondsSinceEpoch}',
        orderNo: AppFormatters.generateInvoice('ORD'),
        date: now,
        cabang: _selectedBranchCode,
        customerId: customer.id,
        customerName: customer.nama,
        status: 'PENDING',
        items: items,
        courierName: courierName,
        trackingNumber: resi,
        deliveryAddress: addr.isEmpty ? '-' : addr,
        recipientPhone: customer.telepon.isEmpty ? '-' : customer.telepon,
        estimatedDelivery: courierName == 'Ambil di Toko'
            ? 'Siap diambil setelah dikemas'
            : 'Estimasi tiba 1-2 hari',
        trackingHistory: [
          OrderTrackingEvent(
            status: 'PENDING',
            title: 'Pesanan dibuat',
            description:
                'Pesanan dibuat untuk ${customer.nama} ($courierName). Menunggu konfirmasi & pengemasan.',
            location: activeBranch.name,
            timestamp: now,
            updatedBy: _currentUser?.fullName ?? _operatorName,
          ),
        ],
      ),
    );
    await _persist();
    notifyListeners();
  }

  Future<({bool ok, String message})> updateOrderTracking({
    required String orderId,
    required String status,
    String? courierName,
    String? trackingNumber,
    String? location,
    String? note,
    String? estimatedDelivery,
  }) async {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx == -1) {
      return (ok: false, message: 'Pesanan tidak ditemukan.');
    }
    final target = _orders[idx];
    final now = DateTime.now();
    final nextCourier = (courierName != null && courierName.trim().isNotEmpty)
        ? courierName.trim()
        : target.courierName;
    final nextResi = (trackingNumber != null && trackingNumber.trim().isNotEmpty)
        ? trackingNumber.trim()
        : (target.trackingNumber.isNotEmpty
            ? target.trackingNumber
            : _generateTrackingNumber(nextCourier, now));
    final actor = _currentUser != null
        ? '${_currentUser!.fullName} (@${_currentUser!.username})'
        : _operatorName;
    final defaultLoc = status == 'SAMPAI' || status == 'SELESAI'
        ? (target.deliveryAddress != '-' ? target.deliveryAddress : 'Alamat Penerima')
        : status == 'DIKIRIM'
            ? 'Dalam Perjalanan ($nextCourier)'
            : ((_currentUser != null && _currentUser!.storeName.isNotEmpty)
                ? _currentUser!.storeName
                : activeBranch.name);
    final nextLocation = (location != null && location.trim().isNotEmpty)
        ? location.trim()
        : defaultLoc;
    final desc = (note != null && note.trim().isNotEmpty)
        ? note.trim()
        : _defaultTrackingDesc(status, nextCourier);

    final event = OrderTrackingEvent(
      status: status,
      title: _defaultTrackingTitle(status),
      description: desc,
      location: nextLocation,
      timestamp: now,
      updatedBy: actor,
    );

    final nextEta = (estimatedDelivery != null && estimatedDelivery.trim().isNotEmpty)
        ? estimatedDelivery.trim()
        : (status == 'SELESAI'
            ? 'Telah diterima'
            : status == 'SAMPAI'
                ? 'Sudah tiba di tujuan'
                : status == 'DIBATALKAN'
                    ? 'Dibatalkan'
                    : target.estimatedDelivery);

    _orders[idx] = target.copyWith(
      status: status,
      courierName: nextCourier,
      trackingNumber: nextResi,
      estimatedDelivery: nextEta,
      trackingHistory: [event, ...target.trackingHistory],
    );

    _recordSecurityLog(
      event: 'ORDER_TRACK_UPDATE',
      detail: '${target.orderNo} -> $status ($nextCourier • Resi: $nextResi)',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: 'Status pesanan ${target.orderNo} diperbarui ke ${_orders[idx].statusLabel}.',
    );
  }

  Future<({bool ok, String message})> buyerConfirmOrderReceived(
    String orderId,
  ) async {
    return updateOrderTracking(
      orderId: orderId,
      status: 'SELESAI',
      note: 'Pembeli mengonfirmasi paket telah diterima dengan baik.',
    );
  }

  // Authentication, Role & Shift Attendance (with SHA-256 + Brute-Force Protection)
  Future<bool> login({
    required String username,
    required String password,
    String? branchCode,
  }) async {
    if (isLoginLocked) {
      return false;
    }

    final u = username.trim().toLowerCase();
    final p = password.trim();
    final matched = _users.where(
      (user) =>
          (user.username.toLowerCase() == u ||
              (user.email.isNotEmpty && user.email.toLowerCase() == u)) &&
          SecurityService.verifyPassword(
            username: user.username,
            inputPassword: p,
            storedPassword: user.password,
          ),
    );
    if (matched.isEmpty) {
      _failedLoginAttempts += 1;
      if (_failedLoginAttempts >= maxFailedAttempts) {
        _lockoutUntil = DateTime.now().add(lockoutDuration);
        _failedLoginAttempts = 0;
        _recordSecurityLog(
          event: 'LOCKOUT',
          actor: u.isEmpty ? 'UNKNOWN' : u.toUpperCase(),
          detail: 'Login dikunci 60 detik karena 5x salah password berturut-turut',
          severity: 'CRITICAL',
        );
      } else {
        _recordSecurityLog(
          event: 'LOGIN_FAIL',
          actor: u.isEmpty ? 'UNKNOWN' : u.toUpperCase(),
          detail: 'Percobaan login gagal ($_failedLoginAttempts/$maxFailedAttempts)',
          severity: 'WARN',
        );
      }
      await _persist();
      notifyListeners();
      return false;
    }

    _failedLoginAttempts = 0;
    _lockoutUntil = null;
    final logged = matched.first;
    _currentUser = logged;
    _operatorName = logged.username.toUpperCase();
    if (branchCode != null && branchCode.isNotEmpty) {
      _selectedBranchCode = branchCode;
    } else {
      _selectedBranchCode = logged.defaultBranch;
    }

    _recordSecurityLog(
      event: 'LOGIN_OK',
      actor: logged.username.toUpperCase(),
      detail: 'Masuk sebagai ${logged.roleDisplay} di cabang $_selectedBranchCode',
    );

    if (logged.isPelanggan) {
      if (logged.linkedCustomerId != null &&
          _customers.any((c) => c.id == logged.linkedCustomerId)) {
        _selectedCustomerId = logged.linkedCustomerId!;
      }
      _cart.clear();
    } else {
      _attendance.insert(
        0,
        AttendanceRecord(
          id: 'att-${DateTime.now().millisecondsSinceEpoch}',
          username: logged.username,
          fullName: logged.fullName,
          role: logged.role.label,
          cabang: _selectedBranchCode,
          action: 'MASUK',
          timestamp: DateTime.now(),
          note: 'Login shift otomatis',
        ),
      );
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionUserKey);
    await _persist();
    notifyListeners();
    return true;
  }

  Future<void> logout() async {
    if (_currentUser != null && !_currentUser!.isPelanggan) {
      _attendance.insert(
        0,
        AttendanceRecord(
          id: 'att-${DateTime.now().millisecondsSinceEpoch}',
          username: _currentUser!.username,
          fullName: _currentUser!.fullName,
          role: _currentUser!.role.label,
          cabang: _selectedBranchCode,
          action: 'PULANG',
          timestamp: DateTime.now(),
          note: 'Logout shift',
        ),
      );
      await _persist();
    }
    _currentUser = null;
    _cart.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionUserKey);
    notifyListeners();
  }

  Future<CustomerOrder> submitCustomerSelfOrder({
    String courierName = 'Kurir Toko GSI',
    String? deliveryAddress,
    String? note,
  }) async {
    final now = DateTime.now();
    final customer = activeCustomer;
    final orderItems = List<CartItem>.from(_cart);
    final orderTotal = orderItems.fold<double>(0, (sum, i) => sum + i.subtotal);
    final orderCustomerId =
        _currentUser?.linkedCustomerId ?? _currentUser?.id ?? customer.id;
    final addr = (deliveryAddress != null && deliveryAddress.trim().isNotEmpty)
        ? deliveryAddress.trim()
        : ((_currentUser?.address.isNotEmpty ?? false)
            ? _currentUser!.address
            : customer.alamat);
    final phone = (_currentUser?.phone.isNotEmpty ?? false)
        ? _currentUser!.phone
        : customer.telepon;
    final resi = _generateTrackingNumber(courierName, now);
    final eta = courierName == 'Ambil di Toko'
        ? 'Siap diambil setelah dikemas'
        : courierName == 'GoSend / Grab'
            ? 'Estimasi tiba hari ini (Instan)'
            : 'Estimasi tiba 1-2 hari';
    final cleanNote = note?.trim() ?? '';

    final order = CustomerOrder(
      id: 'ord-${now.millisecondsSinceEpoch}',
      orderNo: AppFormatters.generateInvoice('ORD'),
      date: now,
      cabang: _selectedBranchCode,
      customerId: orderCustomerId,
      customerName:
          '${_currentUser?.fullName ?? customer.nama} ($activePriceLabel)',
      status: 'PENDING',
      items: orderItems,
      courierName: courierName,
      trackingNumber: resi,
      deliveryAddress: addr.isEmpty ? '-' : addr,
      recipientPhone: phone.isEmpty ? '-' : phone,
      estimatedDelivery: eta,
      trackingHistory: [
        OrderTrackingEvent(
          status: 'PENDING',
          title: 'Pesanan dibuat',
          description: cleanNote.isNotEmpty
              ? 'Pesanan terkirim via $courierName. Catatan: $cleanNote'
              : 'Pesanan berhasil dibuat via $courierName dan menunggu konfirmasi toko GSI.',
          location: activeBranch.name,
          timestamp: now,
          updatedBy: _currentUser?.fullName ?? customer.nama,
        ),
      ],
    );
    _orders.insert(0, order);
    _addUserSpending(
      userId: _currentUser?.id,
      customerId: customer.id,
      amount: orderTotal,
    );
    _cart.clear();
    await _persist();
    notifyListeners();
    return order;
  }

  void _addUserSpending({
    String? userId,
    String? customerId,
    required double amount,
  }) {
    if (amount <= 0) return;
    int idx = -1;
    if (userId != null) {
      idx = _users.indexWhere((u) => u.id == userId);
    }
    if (idx == -1 && customerId != null) {
      idx = _users.indexWhere((u) => u.linkedCustomerId == customerId);
    }
    if (idx == -1) return;
    final target = _users[idx];
    final newSpent = target.totalSpent + amount;
    var nextTier = target.memberTier;
    if (target.isMember) {
      final computed = MemberTier.fromTotalSpent(newSpent);
      if (computed.index > nextTier.index) {
        nextTier = computed;
        _recordSecurityLog(
          event: 'MEMBER_TIER_UP',
          actor: target.username.toUpperCase(),
          detail:
              'Naik tingkat Member ${target.memberTier.label} -> ${nextTier.label} (Total belanja Rp ${newSpent.toStringAsFixed(0)})',
        );
      }
    }
    final updated = target.copyWith(
      totalSpent: newSpent,
      memberTier: nextTier,
    );
    _users[idx] = updated;
    if (_currentUser?.id == updated.id) {
      _currentUser = updated;
    }
  }

  Future<void> recordAttendance({
    required String action,
    String note = '',
  }) async {
    final user = _currentUser;
    _attendance.insert(
      0,
      AttendanceRecord(
        id: 'att-${DateTime.now().millisecondsSinceEpoch}',
        username: user?.username ?? _operatorName.toLowerCase(),
        fullName: user?.fullName ?? _operatorName,
        role: user?.role.label ?? 'ADMIN',
        cabang: _selectedBranchCode,
        action: action,
        timestamp: DateTime.now(),
        note: note.isEmpty ? 'Absensi manual di aplikasi' : note,
      ),
    );
    await _persist();
    notifyListeners();
  }

  List<AppUser> get pendingMemberApplications => _users
      .where((u) => u.isPelanggan && u.memberStatus == MemberStatus.pending)
      .toList();

  List<AppUser> get allMemberApplications => _users
      .where(
        (u) =>
            (u.isPelanggan || u.isKasir) &&
            (u.memberStatus == MemberStatus.pending ||
                u.memberStatus == MemberStatus.approved ||
                u.memberStatus == MemberStatus.rejected),
      )
      .toList();

  List<AppUser> get pendingResellerApplications => _users
      .where((u) => u.isPelanggan && u.resellerStatus == ResellerStatus.pending)
      .toList();

  List<AppUser> get allResellerApplications => _users
      .where(
        (u) =>
            (u.isPelanggan || u.isKasir) &&
            (u.resellerStatus == ResellerStatus.pending ||
                u.resellerStatus == ResellerStatus.approved ||
                u.resellerStatus == ResellerStatus.rejected),
      )
      .toList();

  static bool _isValidEmail(String email) {
    final trimmed = email.trim();
    final atIdx = trimmed.indexOf('@');
    final dotIdx = trimmed.lastIndexOf('.');
    return atIdx > 0 &&
        dotIdx > atIdx + 1 &&
        dotIdx < trimmed.length - 1 &&
        !trimmed.contains(' ');
  }

  Future<({bool ok, String message})> registerBuyer({
    required String fullName,
    String email = '',
    required String phone,
    required String address,
    required String username,
    required String password,
  }) async {
    final cleanName = fullName.trim();
    final cleanEmail = email.trim().toLowerCase();
    final cleanPhone = phone.trim();
    final cleanAddr = address.trim();
    final cleanUser = username.trim().toLowerCase();
    final cleanPass = password.trim();

    if (cleanName.isEmpty || cleanPhone.isEmpty || cleanAddr.isEmpty) {
      return (ok: false, message: 'Nama lengkap, No. HP, dan Alamat wajib diisi.');
    }
    if (cleanEmail.isNotEmpty && !_isValidEmail(cleanEmail)) {
      return (ok: false, message: 'Format email tidak valid.');
    }
    if (cleanEmail.isNotEmpty &&
        _users.any((u) => u.email.isNotEmpty && u.email.toLowerCase() == cleanEmail)) {
      return (ok: false, message: 'Email "$cleanEmail" sudah terdaftar.');
    }
    if (cleanUser.length < 3 || cleanUser.contains(' ')) {
      return (
        ok: false,
        message: 'Username minimal 3 karakter dan tidak boleh mengandung spasi.',
      );
    }
    if (cleanPass.length < 4) {
      return (ok: false, message: 'Password minimal 4 karakter.');
    }
    if (_users.any((u) => u.username.toLowerCase() == cleanUser)) {
      return (
        ok: false,
        message: 'Username "$cleanUser" sudah terdaftar. Gunakan username lain.',
      );
    }

    final now = DateTime.now();
    final custId = 'cust-reg-${now.millisecondsSinceEpoch}';
    final custCode =
        'BUY-${(now.millisecondsSinceEpoch % 100000).toString().padLeft(5, '0')}';

    final newCustomer = Customer(
      id: custId,
      kode: custCode,
      nama: cleanName.toUpperCase(),
      alamat: cleanAddr,
      telepon: cleanPhone,
      priceTier: PriceTier.umum,
    );
    _customers.add(newCustomer);

    final newUser = AppUser(
      id: 'usr-reg-${now.millisecondsSinceEpoch}',
      username: cleanUser,
      password: SecurityService.hashPassword(cleanUser, cleanPass),
      fullName: cleanName.toUpperCase(),
      role: UserRole.pelanggan,
      defaultBranch: 'GSI PUSAT',
      customerLevel: PriceTier.umum,
      linkedCustomerId: custId,
      isMember: false,
      email: cleanEmail,
      phone: cleanPhone,
      address: cleanAddr,
      resellerStatus: ResellerStatus.none,
    );
    _users.add(newUser);

    _currentUser = newUser;
    _operatorName = newUser.username.toUpperCase();
    _selectedCustomerId = custId;
    _cart.clear();

    _recordSecurityLog(
      event: 'USER_REGISTER',
      actor: cleanUser.toUpperCase(),
      detail: 'Registrasi akun pembeli baru ($cleanName)',
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionUserKey);
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: 'Registrasi berhasil! Selamat datang di GSI, $cleanName.',
    );
  }

  Future<({bool ok, String message})> requestMembership({
    String? email,
    required String phone,
    required String address,
  }) async {
    final user = _currentUser;
    if (user == null || !user.isPelanggan) {
      return (ok: false, message: 'Hanya akun pembeli yang dapat mendaftar Member.');
    }
    if (user.isMember && user.memberStatus == MemberStatus.approved) {
      return (ok: false, message: 'Akun Anda sudah aktif sebagai Member GSI.');
    }
    final cleanEmail = (email ?? user.email).trim().toLowerCase();
    final cleanPhone = phone.trim();
    final cleanAddr = address.trim();
    if (cleanPhone.isEmpty || cleanAddr.isEmpty) {
      return (ok: false, message: 'No. HP dan Alamat wajib diisi untuk pengajuan Member.');
    }
    if (cleanEmail.isNotEmpty && !_isValidEmail(cleanEmail)) {
      return (ok: false, message: 'Format email tidak valid.');
    }

    final updated = user.copyWith(
      memberStatus: MemberStatus.pending,
      memberAppliedAt: DateTime.now(),
      email: cleanEmail,
      phone: cleanPhone,
      address: cleanAddr,
    );

    _replaceCurrentUser(updated);
    _syncLinkedCustomer(
      updated,
      alamat: cleanAddr,
      telepon: cleanPhone,
    );

    _recordSecurityLog(
      event: 'MEMBER_APPLY',
      actor: updated.username.toUpperCase(),
      detail: 'Mengajukan pendaftaran Member GSI (menunggu persetujuan Admin/Kasir)',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: 'Pengajuan Member berhasil dikirim! Menunggu persetujuan Admin atau Kasir.',
    );
  }

  Future<void> reviewMemberApplication({
    required String userId,
    required bool approve,
  }) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx == -1) return;
    final target = _users[idx];
    final approver = _currentUser;
    final approverLabel = approver != null
        ? '${approver.fullName} (@${approver.username})'
        : 'ADMIN GSI (@admin)';
    final approverStore = (approver != null && approver.storeName.isNotEmpty)
        ? approver.storeName
        : activeBranch.name;

    final now = DateTime.now();
    final memberNo = target.memberNo ??
        'MBR-${now.year % 100}${now.month.toString().padLeft(2, '0')}${(now.millisecondsSinceEpoch % 10000).toString().padLeft(4, '0')}';

    final computedTier = MemberTier.fromTotalSpent(target.totalSpent);
    final updated = approve
        ? target.copyWith(
            isMember: true,
            memberStatus: MemberStatus.approved,
            memberTier: computedTier.index > target.memberTier.index
                ? computedTier
                : target.memberTier,
            memberNo: memberNo,
            memberApprovedBy: approverLabel,
            memberApprovedByStore: approverStore,
            memberApprovedAt: now,
          )
        : target.copyWith(
            isMember: false,
            memberStatus: MemberStatus.rejected,
            memberApprovedBy: approverLabel,
            memberApprovedByStore: approverStore,
          );

    _users[idx] = updated;
    if (_currentUser?.id == updated.id) {
      _currentUser = updated;
    }

    _recordSecurityLog(
      event: approve ? 'MEMBER_APPROVED' : 'MEMBER_REJECTED',
      detail: approve
          ? 'Menyetujui Member ${updated.fullName} ($memberNo) oleh $approverLabel • Toko: $approverStore'
          : 'Menolak pengajuan Member ${updated.fullName} oleh $approverLabel • Toko: $approverStore',
    );
    await _persist();
    notifyListeners();
  }

  Future<({bool ok, String message})> updateCurrentUserEmail(
    String rawEmail,
  ) async {
    final user = _currentUser;
    if (user == null) {
      return (ok: false, message: 'Silakan login terlebih dahulu.');
    }
    final cleanEmail = rawEmail.trim().toLowerCase();
    if (cleanEmail.isEmpty || !_isValidEmail(cleanEmail)) {
      return (ok: false, message: 'Masukkan alamat email yang valid.');
    }
    final duplicate = _users.any(
      (u) =>
          u.id != user.id &&
          u.email.isNotEmpty &&
          u.email.toLowerCase() == cleanEmail,
    );
    if (duplicate) {
      return (ok: false, message: 'Email "$cleanEmail" sudah digunakan akun lain.');
    }

    final updated = user.copyWith(email: cleanEmail);
    _replaceCurrentUser(updated);
    _recordSecurityLog(
      event: 'EMAIL_UPDATE',
      actor: updated.username.toUpperCase(),
      detail: 'Memperbarui email akun menjadi $cleanEmail',
    );
    await _persist();
    notifyListeners();
    return (ok: true, message: 'Email berhasil disimpan ($cleanEmail).');
  }

  Future<({bool ok, String message})> submitResellerApplication({
    required String storeName,
    required String storeAddress,
    required String storeGmapsUrl,
    required String storePhone,
    required String businessType,
    String note = '',
  }) async {
    final user = _currentUser;
    if (user == null || !user.isPelanggan) {
      return (ok: false, message: 'Akun tidak valid.');
    }
    if (!user.isMember || user.memberStatus != MemberStatus.approved) {
      return (
        ok: false,
        message: 'Pengajuan Member Anda harus disetujui Admin/Kasir terlebih dahulu sebelum mengajukan Reseller.',
      );
    }
    final cleanStore = storeName.trim();
    final cleanAddr = storeAddress.trim();
    final cleanGmaps = storeGmapsUrl.trim();
    final cleanPhone = storePhone.trim();
    final cleanType = businessType.trim().isEmpty ? 'Warung Sembako' : businessType.trim();

    if (cleanStore.isEmpty || cleanAddr.isEmpty || cleanGmaps.isEmpty || cleanPhone.isEmpty) {
      return (
        ok: false,
        message: 'Nama Toko, Alamat Toko, Link Google Maps (GMaps), dan No. HP/WA Toko wajib diisi.',
      );
    }

    final updated = user.copyWith(
      resellerStatus: ResellerStatus.pending,
      storeName: cleanStore,
      storeAddress: cleanAddr,
      storeGmapsUrl: cleanGmaps,
      storePhone: cleanPhone,
      businessType: cleanType,
      resellerNote: note.trim(),
      resellerAppliedAt: DateTime.now(),
    );

    _replaceCurrentUser(updated);
    _recordSecurityLog(
      event: 'RESELLER_APPLY',
      actor: updated.username.toUpperCase(),
      detail: 'Pengajuan Reseller: $cleanStore ($cleanType) • GMaps: $cleanGmaps',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: 'Pengajuan Reseller untuk "$cleanStore" berhasil dikirim! Setelah disetujui Admin, akun Anda otomatis menjadi Akun Kasir Reseller bertuliskan nama toko Anda.',
    );
  }

  Future<AppUser?> reviewResellerApplication({
    required String userId,
    required bool approve,
  }) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx == -1) return null;
    final target = _users[idx];

    final cleanStoreName = (target.storeName.isNotEmpty
            ? target.storeName
            : target.fullName)
        .toUpperCase();

    // Member yang disetujui jadi Reseller OTOMATIS berubah menjadi Akun Kasir (Reseller)
    // dengan nama tokonya sendiri dan harga barang termurah.
    final updated = approve
        ? target.copyWith(
            role: UserRole.kasir,
            isMember: true,
            memberStatus: MemberStatus.approved,
            customerLevel: PriceTier.reseler,
            resellerStatus: ResellerStatus.approved,
            storeName: cleanStoreName,
            storeAddress: target.storeAddress.isNotEmpty
                ? target.storeAddress
                : target.address,
            storePhone: target.storePhone.isNotEmpty
                ? target.storePhone
                : target.phone,
            generatedKasirUsername: target.username,
            generatedKasirPassword: '',
          )
        : target.copyWith(resellerStatus: ResellerStatus.rejected);

    _users[idx] = updated;
    if (_currentUser?.id == updated.id) {
      _currentUser = updated;
    }

    if (approve) {
      _syncLinkedCustomer(
        updated,
        nama: cleanStoreName,
        alamat: updated.storeAddress.isNotEmpty
            ? updated.storeAddress
            : updated.address,
        telepon: updated.storePhone.isNotEmpty
            ? updated.storePhone
            : updated.phone,
        priceTier: PriceTier.reseler,
      );
    }

    _recordSecurityLog(
      event: approve ? 'RESELLER_APPROVED' : 'RESELLER_REJECTED',
      detail: approve
          ? 'Menyetujui Reseller $cleanStoreName (@${updated.username}) -> Otomatis menjadi Akun Kasir Reseller'
          : 'Menolak pengajuan Reseller ${updated.storeName} (@${updated.username})',
    );
    await _persist();
    notifyListeners();
    return approve ? updated : null;
  }

  void _replaceCurrentUser(AppUser updated) {
    final idx = _users.indexWhere((u) => u.id == updated.id);
    if (idx != -1) {
      _users[idx] = updated;
    }
    _currentUser = updated;
  }

  void _syncLinkedCustomer(
    AppUser user, {
    String? nama,
    String? alamat,
    String? telepon,
    PriceTier? priceTier,
  }) {
    final cid = user.linkedCustomerId;
    if (cid == null) return;
    final cIdx = _customers.indexWhere((c) => c.id == cid);
    if (cIdx == -1) return;
    _customers[cIdx] = _customers[cIdx].copyWith(
      nama: nama,
      alamat: alamat,
      telepon: telepon,
      priceTier: priceTier,
    );
  }

  Future<void> addUser(AppUser user) async {
    final securedUser = user.copyWith(
      username: user.username.trim().toLowerCase(),
      password: SecurityService.hashPassword(user.username, user.password),
    );
    _users.add(securedUser);
    _recordSecurityLog(
      event: 'USER_ADD',
      detail: 'Menambah akun ${securedUser.username} (${securedUser.roleDisplay})',
    );
    await _persist();
    notifyListeners();
  }

  MemberTier? _memberTierForPreset(AccountTierPreset preset) {
    switch (preset) {
      case AccountTierPreset.memberBiasa:
        return MemberTier.biasa;
      case AccountTierPreset.memberBronze:
        return MemberTier.bronze;
      case AccountTierPreset.memberSilver:
        return MemberTier.silver;
      case AccountTierPreset.memberGold:
        return MemberTier.gold;
      case AccountTierPreset.memberPlatinum:
        return MemberTier.platinum;
      case AccountTierPreset.buyer:
      case AccountTierPreset.kasirReseller:
      case AccountTierPreset.admin:
        return null;
    }
  }

  Future<({bool ok, String message})> adminUpdateUser({
    required String userId,
    required String fullName,
    String email = '',
    String phone = '',
    String address = '',
    required AccountTierPreset tier,
    String storeName = '',
    String storeAddress = '',
    String storeGmapsUrl = '',
    String storePhone = '',
    String businessType = '',
    String newPassword = '',
    double? totalSpent,
  }) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx == -1) {
      return (ok: false, message: 'Akun tidak ditemukan.');
    }
    final target = _users[idx];
    if (_currentUser?.id == target.id && tier != AccountTierPreset.admin) {
      return (
        ok: false,
        message: 'Tidak dapat menurunkan role akun Admin yang sedang dipakai login.',
      );
    }

    final cleanName = fullName.trim().isEmpty ? target.fullName : fullName.trim();
    final cleanEmail = email.trim().toLowerCase();
    final cleanPhone = phone.trim();
    final cleanAddr = address.trim();
    final cleanStore = storeName.trim();
    final cleanStoreAddr = storeAddress.trim();
    final cleanGmaps = storeGmapsUrl.trim();
    final cleanStorePhone = storePhone.trim();
    final cleanBiz = businessType.trim();
    final cleanPass = newPassword.trim();
    final baseSpent = totalSpent ?? target.totalSpent;

    if (cleanEmail.isNotEmpty && !_isValidEmail(cleanEmail)) {
      return (ok: false, message: 'Format email tidak valid.');
    }
    if (cleanPass.isNotEmpty && cleanPass.length < 4) {
      return (ok: false, message: 'Password baru minimal 4 karakter.');
    }

    final resolvedPassword = cleanPass.isNotEmpty
        ? SecurityService.hashPassword(target.username, cleanPass)
        : target.password;

    final approver = _currentUser;
    final approverLabel = approver != null
        ? '${approver.fullName} (@${approver.username})'
        : 'ADMIN GSI (@admin)';
    final approverStore = (approver != null && approver.storeName.isNotEmpty)
        ? approver.storeName
        : activeBranch.name;

    final now = DateTime.now();
    final generatedMemberNo = target.memberNo ??
        'MBR-${now.year % 100}${now.month.toString().padLeft(2, '0')}${(now.millisecondsSinceEpoch % 10000).toString().padLeft(4, '0')}';

    AppUser updated;
    final selectedMemberTier = _memberTierForPreset(tier);
    if (selectedMemberTier != null) {
      final adjustedSpent = baseSpent < selectedMemberTier.minSpent
          ? selectedMemberTier.minSpent
          : baseSpent;
      updated = target.copyWith(
        fullName: cleanName.toUpperCase(),
        password: resolvedPassword,
        role: UserRole.pelanggan,
        customerLevel: PriceTier.umum,
        isMember: true,
        memberStatus: MemberStatus.approved,
        memberTier: selectedMemberTier,
        totalSpent: adjustedSpent,
        memberNo: generatedMemberNo,
        memberApprovedBy: target.memberApprovedBy.isNotEmpty
            ? target.memberApprovedBy
            : approverLabel,
        memberApprovedByStore: target.memberApprovedByStore.isNotEmpty
            ? target.memberApprovedByStore
            : approverStore,
        memberApprovedAt: target.memberApprovedAt ?? now,
        resellerStatus: ResellerStatus.none,
        email: cleanEmail,
        phone: cleanPhone,
        address: cleanAddr,
        storeName: cleanStore,
        storeAddress: cleanStoreAddr,
        storeGmapsUrl: cleanGmaps,
        storePhone: cleanStorePhone,
        businessType: cleanBiz,
        generatedKasirUsername: '',
        generatedKasirPassword: '',
      );
      _syncLinkedCustomer(
        updated,
        nama: cleanName.toUpperCase(),
        alamat: cleanAddr.isEmpty ? '-' : cleanAddr,
        telepon: cleanPhone.isEmpty ? '-' : cleanPhone,
        priceTier: PriceTier.umum,
      );
    } else {
      switch (tier) {
        case AccountTierPreset.buyer:
          updated = target.copyWith(
            fullName: cleanName.toUpperCase(),
            password: resolvedPassword,
            role: UserRole.pelanggan,
            customerLevel: PriceTier.umum,
            isMember: false,
            memberStatus: MemberStatus.none,
            memberTier: MemberTier.biasa,
            totalSpent: baseSpent,
            resellerStatus: ResellerStatus.none,
            email: cleanEmail,
            phone: cleanPhone,
            address: cleanAddr,
            storeName: cleanStore,
            storeAddress: cleanStoreAddr,
            storeGmapsUrl: cleanGmaps,
            storePhone: cleanStorePhone,
            businessType: cleanBiz,
            generatedKasirUsername: '',
            generatedKasirPassword: '',
          );
          _syncLinkedCustomer(
            updated,
            nama: cleanName.toUpperCase(),
            alamat: cleanAddr.isEmpty ? '-' : cleanAddr,
            telepon: cleanPhone.isEmpty ? '-' : cleanPhone,
            priceTier: PriceTier.umum,
          );
        case AccountTierPreset.kasirReseller:
          final finalStoreName = (cleanStore.isNotEmpty
                  ? cleanStore
                  : (target.storeName.isNotEmpty ? target.storeName : cleanName))
              .toUpperCase();
          updated = target.copyWith(
            fullName: cleanName.toUpperCase(),
            password: resolvedPassword,
            role: UserRole.kasir,
            customerLevel: PriceTier.reseler,
            isMember: true,
            memberStatus: MemberStatus.approved,
            totalSpent: baseSpent,
            memberNo: generatedMemberNo,
            memberApprovedBy: target.memberApprovedBy.isNotEmpty
                ? target.memberApprovedBy
                : approverLabel,
            memberApprovedByStore: target.memberApprovedByStore.isNotEmpty
                ? target.memberApprovedByStore
                : approverStore,
            memberApprovedAt: target.memberApprovedAt ?? now,
            resellerStatus: ResellerStatus.approved,
            email: cleanEmail,
            phone: cleanPhone,
            address: cleanAddr,
            storeName: finalStoreName,
            storeAddress: cleanStoreAddr.isNotEmpty ? cleanStoreAddr : cleanAddr,
            storeGmapsUrl: cleanGmaps,
            storePhone: cleanStorePhone.isNotEmpty ? cleanStorePhone : cleanPhone,
            businessType: cleanBiz,
            generatedKasirUsername: target.username,
            generatedKasirPassword: '',
          );
          _syncLinkedCustomer(
            updated,
            nama: finalStoreName,
            alamat: updated.storeAddress.isEmpty ? '-' : updated.storeAddress,
            telepon: updated.storePhone.isEmpty ? '-' : updated.storePhone,
            priceTier: PriceTier.reseler,
          );
        case AccountTierPreset.admin:
          updated = target.copyWith(
            fullName: cleanName.toUpperCase(),
            password: resolvedPassword,
            role: UserRole.admin,
            email: cleanEmail,
            phone: cleanPhone,
            address: cleanAddr,
            storeName: cleanStore.isNotEmpty ? cleanStore.toUpperCase() : 'GSI PUSAT',
          );
        case AccountTierPreset.memberBiasa:
        case AccountTierPreset.memberBronze:
        case AccountTierPreset.memberSilver:
        case AccountTierPreset.memberGold:
        case AccountTierPreset.memberPlatinum:
          updated = target;
      }
    }

    final finalIdx = _users.indexWhere((u) => u.id == target.id);
    if (finalIdx != -1) {
      _users[finalIdx] = updated;
    }
    if (_currentUser?.id == updated.id) {
      _currentUser = updated;
    }

    _recordSecurityLog(
      event: 'ADMIN_USER_EDIT',
      detail: 'Admin mengubah akun @${updated.username} -> ${tier.label}',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: 'Akun @${updated.username} berhasil diperbarui (${tier.label}).',
    );
  }

  Future<void> adminCancelMemberStatus(String userId) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx == -1) return;
    final target = _users[idx];
    final updated = target.copyWith(
      role: UserRole.pelanggan,
      isMember: false,
      memberStatus: MemberStatus.none,
      memberTier: MemberTier.biasa,
      resellerStatus: ResellerStatus.none,
      customerLevel: PriceTier.umum,
      generatedKasirUsername: '',
      generatedKasirPassword: '',
    );
    _users[idx] = updated;
    if (_currentUser?.id == userId) _currentUser = updated;
    _syncLinkedCustomer(updated, nama: updated.fullName, priceTier: PriceTier.umum);
    _recordSecurityLog(
      event: 'MEMBER_CANCELLED',
      detail: 'Admin membatalkan status Member @${updated.username} -> Pelanggan Biasa',
      severity: 'WARN',
    );
    await _persist();
    notifyListeners();
  }

  Future<void> adminCancelResellerStatus(String userId) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx == -1) return;
    final target = _users[idx];
    final updated = target.copyWith(
      role: UserRole.pelanggan,
      isMember: true,
      memberStatus: MemberStatus.approved,
      customerLevel: PriceTier.umum,
      resellerStatus: ResellerStatus.none,
      generatedKasirUsername: '',
      generatedKasirPassword: '',
    );
    _users[idx] = updated;
    if (_currentUser?.id == userId) _currentUser = updated;
    _syncLinkedCustomer(
      updated,
      nama: updated.fullName,
      priceTier: PriceTier.umum,
    );
    _recordSecurityLog(
      event: 'RESELLER_CANCELLED',
      detail: 'Admin menurunkan Kasir Reseller @${updated.username} -> Member ${updated.memberTier.label}',
      severity: 'WARN',
    );
    await _persist();
    notifyListeners();
  }

  Future<void> deleteUser(String userId) async {
    if (_currentUser?.id == userId) return;
    final target = _users.where((u) => u.id == userId).toList();
    if (target.isEmpty) return;
    final deleted = target.first;

    _users.removeWhere((u) => u.id == userId);
    _recordSecurityLog(
      event: 'USER_DELETE',
      detail: 'Admin menghapus akun @${deleted.username} (${deleted.roleDisplay})',
      severity: 'WARN',
    );
    await _persist();
    notifyListeners();
  }
}
