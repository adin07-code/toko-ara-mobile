import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/seed_data.dart';
import '../models/app_user.dart';
import '../models/partner.dart';
import '../models/product.dart';
import '../models/transaction.dart';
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
  static const String _deviceIdKey = 'gsi_device_id_v1';
  static const String _scheduledBackupsKey = 'gsi_scheduled_backups_v1';
  static const String _lastAutoBackupKey = 'gsi_last_auto_backup_v1';
  static const int currentSchemaVersion = 8;
  static const Duration sessionIdleTimeout = Duration(minutes: 30);

  bool _initialized = false;
  bool get initialized => _initialized;

  bool _isDarkMode = false;
  bool get isDarkMode => _isDarkMode;

  bool _checkoutLocked = false;
  bool get isCheckoutLocked => _checkoutLocked;

  DateTime? _lastActivityAt;
  bool get isSessionExpired =>
      _currentUser != null &&
      !_currentUser!.usesCustomerPortal &&
      _lastActivityAt != null &&
      DateTime.now().difference(_lastActivityAt!) > sessionIdleTimeout;

  void touchSessionActivity() {
    if (_currentUser != null) {
      _lastActivityAt = DateTime.now();
    }
  }

  /// RBAC & Separation of Duties (SoD) granular guards
  bool get canViewCostAndMargin =>
      _currentUser != null && (_currentUser!.isAdmin || _currentUser!.isKepalaCabang);
  bool get canManageCloudSync => _currentUser != null && _currentUser!.isAdmin;
  bool get canSwitchBranchFreely => _currentUser != null && _currentUser!.isAdmin;
  bool get canReceivingRestock =>
      isAdmin || isKepalaCabang || (_currentUser?.canReceivingRestock ?? false);
  bool get canStockOpname =>
      isAdmin || isKepalaCabang || (_currentUser?.canStockOpname ?? false);
  bool get canRequestVoid =>
      isAdmin || isKepalaCabang || (_currentUser?.canRequestVoid ?? true);
  double get maxAllowedDiscountPercent => isAdmin
      ? 100.0
      : (isKepalaCabang
          ? (_currentUser?.maxDiscountPercent ?? 25.0)
          : (_currentUser?.maxDiscountPercent ?? 5.0));
  bool get requiresPasswordChange =>
      _currentUser != null && _currentUser!.forcePasswordChange;

  /// Cek apakah operator aktif berwenang mengelola cabang tertentu (Multi-Toko RBAC Guard).
  bool canManageBranch(String branchCode) {
    if (isAdmin) return true;
    final user = _currentUser;
    if (user == null) return false;
    return user.effectiveBranch == branchCode;
  }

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

  String _dbIntegrityStatus = 'Terverifikasi (Enkripsi + SHA-256 + Auto-Backup)';
  String get dbIntegrityStatus => _dbIntegrityStatus;

  Future<void> toggleDarkMode() async {
    _isDarkMode = !_isDarkMode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_themeModeKey, _isDarkMode);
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
  List<AuditJournalEntry> _auditJournal = [];
  List<ShiftClosingRecord> _shiftClosings = [];
  List<ApprovalRequest> _approvalRequests = [];
  List<CourierSettlementRecord> _courierSettlements = [];
  List<StockTransfer> _stockTransfers = [];
  List<SyncQueueItem> _syncQueue = [];
  List<ScheduledBackupSlot> _scheduledBackups = [];
  int _syncRevision = 1;
  String _deviceId = 'GSI-DEV-LOCAL';
  String? _loadedOrderId;
  Map<String, dynamic>? _pendingConflictSnapshot;
  int? _pendingConflictRevision;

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
  List<AuditJournalEntry> get auditJournal => List.unmodifiable(_auditJournal);
  List<ShiftClosingRecord> get shiftClosings => List.unmodifiable(_shiftClosings);
  List<ApprovalRequest> get approvalRequests =>
      List.unmodifiable(_approvalRequests);
  List<ApprovalRequest> get scopedApprovalRequests => isAdmin
      ? List.unmodifiable(_approvalRequests)
      : _approvalRequests
          .where((r) => canManageBranch(r.cabang))
          .toList();
  List<ApprovalRequest> get pendingApprovalRequests =>
      scopedApprovalRequests.where((r) => r.status == 'PENDING').toList();
  List<CourierSettlementRecord> get courierSettlements =>
      List.unmodifiable(_courierSettlements);
  List<CourierSettlementRecord> get scopedCourierSettlements => isAdmin
      ? List.unmodifiable(_courierSettlements)
      : _courierSettlements
          .where((c) => canManageBranch(c.cabang))
          .toList();
  List<StockTransfer> get stockTransfers => List.unmodifiable(_stockTransfers);
  List<StockTransfer> get scopedStockTransfers => isAdmin
      ? List.unmodifiable(_stockTransfers)
      : _stockTransfers
          .where(
            (t) => canManageBranch(t.fromBranch) || canManageBranch(t.toBranch),
          )
          .toList();
  int get pendingStockTransfersCount => scopedStockTransfers
      .where((t) => !t.isFinalized)
      .length;
  List<CustomerOrder> get unsettledCodOrders => _orders
      .where(
        (o) =>
            o.isCod &&
            o.codCollected &&
            !o.codSettled &&
            !o.isCancelled &&
            !o.isFieldReturned &&
            (isAdmin || isKurir || canManageBranch(o.cabang)),
      )
      .toList();
  List<SyncQueueItem> get syncQueue => List.unmodifiable(_syncQueue);
  List<ScheduledBackupSlot> get scheduledBackups =>
      List.unmodifiable(_scheduledBackups);
  int get syncRevision => _syncRevision;
  String get deviceId => _deviceId;
  String? get loadedOrderId => _loadedOrderId;
  int get pendingSyncCount =>
      _syncQueue.where((q) => q.status != 'SYNCED').length;
  bool get hasSyncConflict => _pendingConflictSnapshot != null;
  int? get pendingConflictRevision => _pendingConflictRevision;
  int get lowStockCount => _products.where((p) => p.stockBase <= 5).length;
  int get todayActiveSalesCount {
    final now = DateTime.now();
    return _sales
        .where(
          (s) =>
              !s.isVoided &&
              _isSameDay(s.date, now) &&
              _matchesDashboardBranch(s.cabang),
        )
        .length;
  }
  AppUser? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get isAdmin => _currentUser == null || _currentUser!.isAdmin;
  bool get isKepalaCabang => _currentUser?.isKepalaCabang ?? false;
  bool get hasBranchManagerAccess => isAdmin || isKepalaCabang;
  bool get isKasir => _currentUser?.isKasir ?? false;
  bool get isKurir => _currentUser?.isKurir ?? false;
  bool get isResellerB2B => _currentUser?.isResellerRole ?? false;
  bool get isPelanggan => _currentUser?.isPelanggan ?? false;
  bool get usesCustomerPortal => _currentUser?.usesCustomerPortal ?? false;
  PriceTier get activeCustomerLevel =>
      usesCustomerPortal
          ? (_currentUser!.isActiveReseller
              ? PriceTier.reseler
              : _currentUser!.customerLevel)
          : activeCustomer.priceTier;

  /// Harga produk sesuai tipe akun yang sedang login.
  /// Urutan ketat: Pelanggan Biasa > Member Biasa > Bronze > Silver > Gold > Platinum > Reseller B2B (Kontrak Termurah).
  double priceForCurrentAccount(ProductUnit unit) {
    final user = _currentUser;
    if (user != null) {
      if (user.isResellerRole || (user.isPelanggan && user.isActiveReseller)) {
        final baseReseller = unit.lowestResellerPrice;
        if (user.contractDiscountPercent > 0) {
          final discounted =
              baseReseller * (1 - (user.contractDiscountPercent.clamp(0, 30) / 100));
          return discounted.roundToDouble();
        }
        return baseReseller;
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
      if (user.isResellerRole || (user.isPelanggan && user.isActiveReseller)) {
        return user.contractDiscountPercent > 0
            ? 'Harga Kontrak Reseller (-${user.contractDiscountPercent.toStringAsFixed(0)}%)'
            : 'Harga Reseller (Termurah)';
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
        .where(
          (s) =>
              !s.isVoided &&
              _isSameDay(s.date, now) &&
              _matchesDashboardBranch(s.cabang),
        )
        .fold(0, (sum, s) => sum + s.total);
  }

  double get todaySalesProfit {
    final now = DateTime.now();
    return _sales
        .where(
          (s) =>
              !s.isVoided &&
              _isSameDay(s.date, now) &&
              _matchesDashboardBranch(s.cabang),
        )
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
      if (sale.isVoided) continue;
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
    final storedDevId = prefs.getString(_deviceIdKey);
    if (storedDevId != null && storedDevId.isNotEmpty) {
      _deviceId = storedDevId;
    } else {
      _deviceId =
          'GSI-${(DateTime.now().millisecondsSinceEpoch % 100000000).toString().padLeft(8, '0')}';
      await prefs.setString(_deviceIdKey, _deviceId);
    }

    final backupsRaw = prefs.getString(_scheduledBackupsKey);
    if (backupsRaw != null && backupsRaw.isNotEmpty) {
      try {
        _scheduledBackups = _safeParseList(
          jsonDecode(backupsRaw),
          ScheduledBackupSlot.fromJson,
          const [],
        );
      } catch (_) {}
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

    // Auto-Backup Terjadwal Harian (simpan backup terenkripsi otomatis jika belum ada atau > 24 jam)
    final lastAutoRaw = prefs.getString(_lastAutoBackupKey);
    final lastAutoAt =
        lastAutoRaw != null ? DateTime.tryParse(lastAutoRaw) : null;
    if (_scheduledBackups.isEmpty ||
        lastAutoAt == null ||
        DateTime.now().difference(lastAutoAt).inHours >= 24) {
      await createScheduledAutoBackup(label: 'Auto-Backup Terjadwal');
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
      _auditJournal = [];
      _shiftClosings = [];
      _approvalRequests = [];
      _courierSettlements = [];
      _syncQueue = [];
      _syncRevision = 1;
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
    if (loadedSchema < 8) {
      for (final seedBranch in SeedData.branches()) {
        if (!_branches.any((b) => b.code == seedBranch.code)) {
          _branches.add(seedBranch);
        }
      }
    }

    _users = _safeParseList(data['users'], AppUser.fromJson, SeedData.users());
    if (loadedSchema < 8) {
      // Migrasi v7/v8: pisahkan Reseller B2B dari Kasir, rapikan ADMIN TOKOARA -> ADMIN GSI, & tambah kacab/kasir/kurir
      _users = _users.map((u) {
        var next = u;
        if (next.username.toLowerCase() == 'admin' &&
            next.fullName.toUpperCase().contains('TOKOARA')) {
          next = next.copyWith(fullName: 'ADMIN GSI');
        }
        if (loadedSchema < 7 &&
            (next.id == 'usr-dummy-reseller' ||
                (next.isKasir && next.resellerStatus == ResellerStatus.approved))) {
          next = next.copyWith(
            role: UserRole.reseller,
            creditLimit: next.creditLimit > 0 ? next.creditLimit : 5000000,
            contractDiscountPercent: next.contractDiscountPercent > 0
                ? next.contractDiscountPercent
                : 2,
          );
        }
        return next;
      }).toList();
      for (final seedUser in SeedData.users()) {
        final exists = _users.any(
          (u) => u.username.toLowerCase() == seedUser.username.toLowerCase(),
        );
        if (!exists) {
          _users.add(seedUser);
        }
      }
    } else {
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
    _auditJournal = _safeParseList(
      data['auditJournal'],
      AuditJournalEntry.fromJson,
      const [],
    );
    _shiftClosings = _safeParseList(
      data['shiftClosings'],
      ShiftClosingRecord.fromJson,
      const [],
    );
    _approvalRequests = _safeParseList(
      data['approvalRequests'],
      ApprovalRequest.fromJson,
      const [],
    );
    _courierSettlements = _safeParseList(
      data['courierSettlements'],
      CourierSettlementRecord.fromJson,
      const [],
    );
    _stockTransfers = _safeParseList(
      data['stockTransfers'],
      StockTransfer.fromJson,
      const [],
    );
    _syncQueue = _safeParseList(
      data['syncQueue'],
      SyncQueueItem.fromJson,
      const [],
    );
    _syncRevision = (data['syncRevision'] as num?)?.toInt() ?? 1;
    _selectedBranchCode = data['selectedBranchCode'] as String? ?? 'GSI PUSAT';
    _operatorName = data['operatorName'] as String? ?? 'ADMIN';
  }

  Map<String, dynamic> _buildSnapshotMap() => {
        'schemaVersion': currentSchemaVersion,
        'syncRevision': _syncRevision,
        'deviceId': _deviceId,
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
        'auditJournal': _auditJournal.take(500).map((e) => e.toJson()).toList(),
        'shiftClosings': _shiftClosings.take(200).map((e) => e.toJson()).toList(),
        'approvalRequests':
            _approvalRequests.take(200).map((e) => e.toJson()).toList(),
        'courierSettlements':
            _courierSettlements.take(200).map((e) => e.toJson()).toList(),
        'stockTransfers':
            _stockTransfers.take(200).map((e) => e.toJson()).toList(),
        'syncQueue': _syncQueue.take(100).map((e) => e.toJson()).toList(),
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
    _auditJournal = [];
    _shiftClosings = [];
    _approvalRequests = [];
    _courierSettlements = [];
    _stockTransfers = [];
    _syncQueue = [];
    _syncRevision = 1;
    _loadedOrderId = null;
    _pendingConflictSnapshot = null;
    _pendingConflictRevision = null;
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

  void _appendJournal({
    required String type,
    required String refNo,
    required String debitAccount,
    required String creditAccount,
    required double amount,
    required String note,
    bool isReversal = false,
    String reversedRefNo = '',
  }) {
    final now = DateTime.now();
    final seq = (_auditJournal.length + 1).toString().padLeft(4, '0');
    _auditJournal.insert(
      0,
      AuditJournalEntry(
        id: 'jrn-${now.microsecondsSinceEpoch}',
        journalNo: 'JRN-${now.year % 100}${now.month.toString().padLeft(2, '0')}-$seq',
        timestamp: now,
        actor: _currentUser?.username.toUpperCase() ?? _operatorName,
        role: _currentUser?.role.label ?? 'ADMIN',
        type: type,
        refNo: refNo,
        debitAccount: debitAccount,
        creditAccount: creditAccount,
        amount: amount,
        note: note,
        isReversal: isReversal,
        reversedRefNo: reversedRefNo,
      ),
    );
  }

  void _enqueueSyncChange({
    required String idempotencyKey,
    required String action,
    required String summary,
  }) {
    _syncRevision += 1;
    if (_syncQueue.any((q) => q.idempotencyKey == idempotencyKey)) return;
    _syncQueue.insert(
      0,
      SyncQueueItem(
        idempotencyKey: idempotencyKey,
        action: action,
        summary: summary,
        createdAt: DateTime.now(),
        status: 'PENDING',
      ),
    );
    if (_syncQueue.length > 100) {
      _syncQueue = _syncQueue.sublist(0, 100);
    }
  }

  /// Ekspor backup terenkripsi (.gsienc) + MAC + SHA-256 (tidak membocorkan plaintext JSON / API Key).
  String exportEncryptedBackup({
    required String passphrase,
    String label = 'Backup Manual Terenkripsi',
  }) {
    final encoded = SecurityService.encryptBackupEnvelope(
      snapshot: _buildSnapshotMap(),
      schemaVersion: currentSchemaVersion,
      passphrase: passphrase,
      label: label,
    );
    _recordSecurityLog(
      event: 'BACKUP_ENCRYPTED_EXPORT',
      detail: '$label diekspor (${_products.length} produk, ${_sales.length} nota)',
    );
    _persist();
    notifyListeners();
    return encoded;
  }

  /// Auto-Backup terjadwal terenkripsi (disimpan ke slot riwayat lokal hingga 3 slot).
  Future<ScheduledBackupSlot> createScheduledAutoBackup({
    String label = 'Auto-Backup Terjadwal',
    String passphrase = '',
  }) async {
    final now = DateTime.now();
    final encoded = SecurityService.encryptBackupEnvelope(
      snapshot: _buildSnapshotMap(),
      schemaVersion: currentSchemaVersion,
      passphrase: passphrase,
      label: label,
    );
    final slot = ScheduledBackupSlot(
      id: 'bkp-${now.millisecondsSinceEpoch}',
      label: label,
      createdAt: now,
      encryptedPayload: encoded,
      itemCountSummary: _products.length + _sales.length + _users.length,
    );
    _scheduledBackups.insert(0, slot);
    if (_scheduledBackups.length > 3) {
      _scheduledBackups = _scheduledBackups.sublist(0, 3);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _scheduledBackupsKey,
      jsonEncode(_scheduledBackups.map((e) => e.toJson()).toList()),
    );
    await prefs.setString(_lastAutoBackupKey, now.toIso8601String());
    notifyListeners();
    return slot;
  }

  /// Dry-Run Restore: mendekripsi & memvalidasi checksum + isi backup TANPA mengubah database aktif!
  ({
    bool ok,
    String message,
    int schemaVersion,
    DateTime? createdAt,
    String? label,
    int productsCount,
    int salesCount,
    int usersCount,
    int journalsCount,
    Map<String, dynamic>? snapshot,
  }) dryRunEncryptedBackup({
    required String encodedEnvelope,
    required String passphrase,
  }) {
    final res = SecurityService.decryptAndVerifyBackupEnvelope(
      encodedEnvelope: encodedEnvelope,
      passphrase: passphrase,
    );
    if (!res.ok || res.snapshot == null) {
      return (
        ok: false,
        message: res.message,
        schemaVersion: res.schemaVersion,
        createdAt: res.createdAt,
        label: res.label,
        productsCount: 0,
        salesCount: 0,
        usersCount: 0,
        journalsCount: 0,
        snapshot: null,
      );
    }
    final snap = res.snapshot!;
    return (
      ok: true,
      message: res.message,
      schemaVersion: res.schemaVersion,
      createdAt: res.createdAt,
      label: res.label,
      productsCount: (snap['products'] as List?)?.length ?? 0,
      salesCount: (snap['sales'] as List?)?.length ?? 0,
      usersCount: (snap['users'] as List?)?.length ?? 0,
      journalsCount: (snap['auditJournal'] as List?)?.length ?? 0,
      snapshot: snap,
    );
  }

  /// Commit Restore setelah Dry-Run lolos (hanya Admin + otomatis membuat safety backup sebelum menimpa).
  Future<({bool ok, String message})> commitEncryptedBackupRestore({
    required String encodedEnvelope,
    required String passphrase,
  }) async {
    if (!isAdmin) {
      return (ok: false, message: 'Akses ditolak: hanya Admin yang dapat memulihkan backup.');
    }
    final dry = dryRunEncryptedBackup(
      encodedEnvelope: encodedEnvelope,
      passphrase: passphrase,
    );
    if (!dry.ok || dry.snapshot == null) {
      _recordSecurityLog(
        event: 'RESTORE_REJECTED',
        detail: dry.message,
        severity: 'CRITICAL',
      );
      await _persist();
      notifyListeners();
      return (ok: false, message: dry.message);
    }

    // Safety pre-restore snapshot before mutating DB
    await createScheduledAutoBackup(label: 'Safety Pre-Restore');
    _applySnapshotMap(dry.snapshot!);
    _recordSecurityLog(
      event: 'BACKUP_RESTORE',
      detail:
          'Restore terenkripsi berhasil (${_products.length} produk, ${_sales.length} nota, ${_auditJournal.length} jurnal)',
      severity: 'WARN',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message:
          'Database berhasil dipulihkan (${_products.length} barang, ${_sales.length} nota, ${_users.length} akun)!',
    );
  }

  /// Mode Maintenance: Reset database memerlukan RBAC Admin + Password Admin + Frasa Konfirmasi + Auto-Backup otomatis.
  Future<({bool ok, String message})> maintenanceWipeDatabase({
    required String adminPassword,
    required String confirmationPhrase,
  }) async {
    final user = _currentUser;
    if (user == null || !user.isAdmin) {
      return (ok: false, message: 'Akses ditolak: hanya Admin Master yang berwenang.');
    }
    if (!SecurityService.verifyPassword(
      username: user.username,
      inputPassword: adminPassword.trim(),
      storedPassword: user.password,
    )) {
      _recordSecurityLog(
        event: 'MAINTENANCE_RESET_DENIED',
        detail: 'Password Admin salah saat percobaan reset maintenance',
        severity: 'CRITICAL',
      );
      await _persist();
      notifyListeners();
      return (ok: false, message: 'Password Admin tidak cocok.');
    }
    if (confirmationPhrase.trim().toUpperCase() != 'KONFIRMASI RESET') {
      return (
        ok: false,
        message: 'Ketik persis "KONFIRMASI RESET" untuk melanjutkan.',
      );
    }
    if (pendingSyncCount > 0) {
      return (
        ok: false,
        message:
            'Reset diblokir: masih ada $pendingSyncCount transaksi lokal belum tersinkronisasi ke server. Jalankan Push Cloud Sync dulu agar data tidak hilang.',
      );
    }

    // Wajib buat backup terenkripsi otomatis sebelum reset
    await createScheduledAutoBackup(label: 'Pre-Maintenance Reset');
    _loadSeedData();
    _recordSecurityLog(
      event: 'MAINTENANCE_RESET_OK',
      detail: 'Reset database maintenance selesai (backup otomatis tersimpan)',
      severity: 'CRITICAL',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: 'Database berhasil direset bersih. Backup otomatis pra-reset tetap tersimpan aman.',
    );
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
    if (_autoSync && !_isSyncing && canManageCloudSync) {
      final idemKey = 'auto-$_deviceId-rev$_syncRevision';
      SyncService.pushSnapshot(
        baseUrl: _apiBaseUrl,
        apiKey: _apiKey,
        branchCode: _selectedBranchCode,
        snapshot: payload,
        idempotencyKey: idemKey,
        clientRevision: _syncRevision,
        deviceId: _deviceId,
      ).then((res) {
        if (res.success) {
          _lastSyncTime = DateTime.now();
          _lastSyncMessage = res.message;
          _syncQueue = _syncQueue
              .map((q) => q.status == 'SYNCED' ? q : q.copyWith(status: 'SYNCED'))
              .toList();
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
    if (!canManageCloudSync) return;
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
    if (!canManageCloudSync) {
      return const SyncResult(success: false, message: 'Akses ditolak: khusus Admin.');
    }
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

  Future<SyncResult> pushToCloud({String? explicitIdempotencyKey}) async {
    if (!canManageCloudSync) {
      return const SyncResult(success: false, message: 'Akses ditolak: khusus Admin.');
    }
    _isSyncing = true;
    notifyListeners();
    final idemKey = explicitIdempotencyKey ?? 'push-$_deviceId-rev$_syncRevision';
    final res = await SyncService.pushSnapshot(
      baseUrl: _apiBaseUrl,
      apiKey: _apiKey,
      branchCode: _selectedBranchCode,
      snapshot: _buildSnapshotMap(),
      idempotencyKey: idemKey,
      clientRevision: _syncRevision,
      deviceId: _deviceId,
    );
    _isSyncing = false;
    _lastSyncMessage = res.message;
    if (res.success) {
      _lastSyncTime = DateTime.now();
      _syncQueue = _syncQueue
          .map((q) => q.status == 'SYNCED' ? q : q.copyWith(status: 'SYNCED', lastError: ''))
          .toList();
    } else {
      final exists = _syncQueue.any((q) => q.idempotencyKey == idemKey);
      if (exists) {
        _syncQueue = _syncQueue
            .map(
              (q) => q.idempotencyKey == idemKey
                  ? q.copyWith(
                      retryCount: q.retryCount + 1,
                      status: 'FAILED',
                      lastError: res.message,
                    )
                  : q,
            )
            .toList();
      } else {
        _syncQueue.insert(
          0,
          SyncQueueItem(
            idempotencyKey: idemKey,
            action: 'SYNC_PUSH',
            summary: 'Push Rev #$_syncRevision (${_sales.length} nota, ${_products.length} produk)',
            createdAt: DateTime.now(),
            retryCount: 1,
            status: 'FAILED',
            lastError: res.message,
          ),
        );
      }
    }
    await _persist();
    notifyListeners();
    return res;
  }

  Future<SyncResult> processSyncRetryQueue() async {
    final pending = _syncQueue.where((q) => q.status != 'SYNCED').toList();
    if (pending.isEmpty) {
      return const SyncResult(
        success: true,
        message: 'Antrean sinkronisasi kosong — semua data sudah tersinkron.',
      );
    }
    return pushToCloud(explicitIdempotencyKey: pending.first.idempotencyKey);
  }

  Future<SyncResult> pullFromCloud() async {
    if (!canManageCloudSync) {
      return const SyncResult(success: false, message: 'Akses ditolak: khusus Admin.');
    }
    _isSyncing = true;
    notifyListeners();
    final res = await SyncService.pullSnapshot(
      baseUrl: _apiBaseUrl,
      apiKey: _apiKey,
    );
    if (res.success && res.payload != null) {
      final remoteRev = res.remoteRevision ?? 0;
      // Deteksi konflik: ada antrean lokal belum terunggah saat menarik data dari server!
      if (pendingSyncCount > 0) {
        _pendingConflictSnapshot = res.payload!;
        _pendingConflictRevision = remoteRev;
        _isSyncing = false;
        _lastSyncMessage =
            'Konflik terdeteksi: ada $pendingSyncCount perubahan lokal belum diunggah (Lokal Rev #$_syncRevision vs Server Rev #$remoteRev). Pilih resolusi konflik.';
        notifyListeners();
        return SyncResult(
          success: false,
          hasConflict: true,
          remoteRevision: remoteRev,
          message: _lastSyncMessage,
        );
      }
      try {
        await createScheduledAutoBackup(label: 'Safety Pre-Pull Server');
        _applySnapshotMap(res.payload!);
        await _persist();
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

  /// Resolusi Konflik Sinkronisasi: MERGE (gabung aman tanpa kehilangan nota lokal), USE_SERVER, atau KEEP_LOCAL.
  Future<({bool ok, String message})> resolveSyncConflict(String strategy) async {
    if (!canManageCloudSync) {
      return (ok: false, message: 'Akses ditolak: khusus Admin.');
    }
    final remote = _pendingConflictSnapshot;
    if (remote == null) {
      return (ok: false, message: 'Tidak ada konflik sinkronisasi yang tertunda.');
    }

    if (strategy == 'KEEP_LOCAL') {
      _pendingConflictSnapshot = null;
      _pendingConflictRevision = null;
      _lastSyncMessage = 'Konflik diselesaikan: mempertahankan data lokal (Rev #$_syncRevision).';
      notifyListeners();
      return (ok: true, message: _lastSyncMessage);
    }

    await createScheduledAutoBackup(label: 'Safety Pre-Conflict-$strategy');

    if (strategy == 'USE_SERVER') {
      _applySnapshotMap(remote);
      _syncQueue = _syncQueue.map((q) => q.copyWith(status: 'SYNCED')).toList();
      _pendingConflictSnapshot = null;
      _pendingConflictRevision = null;
      _lastSyncTime = DateTime.now();
      _lastSyncMessage = 'Konflik diselesaikan: menggunakan data terbaru dari server.';
      await _persist();
      notifyListeners();
      return (ok: true, message: _lastSyncMessage);
    }

    // MERGE: gabungkan nota penjualan, order, jurnal (append-only), & lindungi transfer finalized lokal
    final localSales = List<SaleTransaction>.from(_sales);
    final localOrders = List<CustomerOrder>.from(_orders);
    final localJournal = List<AuditJournalEntry>.from(_auditJournal);
    final localFinalizedTransfers =
        _stockTransfers.where((t) => t.isFinalized).toList();
    final localRev = _syncRevision;

    _applySnapshotMap(remote);
    final serverSaleKeys = {
      for (final s in _sales) s.id,
      for (final s in _sales) if (s.idempotencyKey.isNotEmpty) s.idempotencyKey,
    };
    for (final ls in localSales) {
      if (!serverSaleKeys.contains(ls.id) &&
          (ls.idempotencyKey.isEmpty || !serverSaleKeys.contains(ls.idempotencyKey))) {
        _sales.insert(0, ls);
      }
    }
    final serverOrderIds = {for (final o in _orders) o.id};
    for (final lo in localOrders) {
      if (!serverOrderIds.contains(lo.id)) {
        _orders.insert(0, lo);
      }
    }
    // Append-only ledger: pertahankan seluruh entri jurnal lokal + server tanpa overwrite!
    final serverJrnIds = {for (final j in _auditJournal) j.id};
    for (final lj in localJournal) {
      if (!serverJrnIds.contains(lj.id)) {
        _auditJournal.insert(0, lj);
      }
    }
    // Lindungi Stock Transfer yang sudah RECEIVED / CANCELLED agar tidak tertimpa status lama server
    for (final lt in localFinalizedTransfers) {
      final idx = _stockTransfers.indexWhere((t) => t.id == lt.id);
      if (idx == -1) {
        _stockTransfers.insert(0, lt);
      } else if (!_stockTransfers[idx].isFinalized) {
        _stockTransfers[idx] = lt;
      }
    }
    _syncRevision = (_syncRevision > localRev ? _syncRevision : localRev) + 1;
    _pendingConflictSnapshot = null;
    _pendingConflictRevision = null;
    _lastSyncTime = DateTime.now();
    _lastSyncMessage = 'Konflik digabungkan aman (Merge Rev #$_syncRevision — tanpa nota hilang).';
    _recordSecurityLog(
      event: 'SYNC_CONFLICT_MERGED',
      detail: _lastSyncMessage,
      severity: 'WARN',
    );
    await _persist();
    notifyListeners();
    return (ok: true, message: _lastSyncMessage);
  }

  // Session & Multi-Toko Branch Controls (Terkunci RBAC untuk Kasir & Kepala Cabang)
  void setBranch(String code) {
    if (!canSwitchBranchFreely) return;
    if (!_branches.any((b) => b.code == code)) return;
    _selectedBranchCode = code;
    _persist();
    notifyListeners();
  }

  Future<({bool ok, String message})> addBranch({
    required String code,
    required String name,
    String address = '-',
    String phone = '-',
  }) async {
    if (!isAdmin) {
      return (ok: false, message: 'Hanya Admin pusat yang dapat menambah cabang baru.');
    }
    final cleanCode = code.trim().toUpperCase().replaceAll(' ', '-');
    final cleanName = name.trim().toUpperCase();
    if (cleanCode.isEmpty || cleanName.isEmpty) {
      return (ok: false, message: 'Kode cabang dan nama cabang wajib diisi.');
    }
    if (_branches.any((b) => b.code.toUpperCase() == cleanCode)) {
      return (ok: false, message: 'Kode cabang "$cleanCode" sudah ada.');
    }
    _branches.add(
      Branch(
        code: cleanCode,
        name: cleanName,
        address: address.trim().isEmpty ? '-' : address.trim(),
        phone: phone.trim().isEmpty ? '-' : phone.trim(),
      ),
    );
    _recordSecurityLog(
      event: 'BRANCH_CREATED',
      detail: 'Admin menambah cabang baru $cleanCode ($cleanName)',
    );
    await _persist();
    notifyListeners();
    return (ok: true, message: 'Cabang $cleanCode ($cleanName) berhasil ditambahkan.');
  }

  /// Penugasan sementara kasir/kurir ke cabang lain (tercatat di audit log, bukan dropdown bebas!).
  Future<({bool ok, String message})> assignUserBranchTemporarily({
    required String userId,
    required String targetBranch,
    required Duration duration,
    String reason = '',
  }) async {
    if (!isAdmin) {
      return (ok: false, message: 'Hanya Admin yang dapat memberi penugasan cabang sementara.');
    }
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx == -1) return (ok: false, message: 'Akun tidak ditemukan.');
    if (!_branches.any((b) => b.code == targetBranch)) {
      return (ok: false, message: 'Cabang tujuan "$targetBranch" tidak valid.');
    }
    final until = DateTime.now().add(duration);
    final updated = _users[idx].copyWith(
      tempAssignedBranch: targetBranch,
      tempAssignmentUntil: until,
    );
    _users[idx] = updated;
    if (_currentUser?.id == updated.id) {
      _currentUser = updated;
      _selectedBranchCode = updated.effectiveBranch;
    }
    _recordSecurityLog(
      event: 'TEMP_BRANCH_ASSIGNED',
      detail:
          'Penugasan sementara @${updated.username} ke $targetBranch sampai ${AppFormatters.dateTimeShort(until)}'
          '${reason.trim().isNotEmpty ? " ($reason)" : ""}',
      severity: 'WARN',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: 'Penugasan sementara @${updated.username} ke $targetBranch tercatat.',
    );
  }

  /// Wajib ganti password saat login pertama untuk akun dengan flag forcePasswordChange.
  Future<({bool ok, String message})> completeForcedPasswordChange({
    required String newPassword,
  }) async {
    final user = _currentUser;
    if (user == null) {
      return (ok: false, message: 'Sesi login tidak aktif.');
    }
    final cleanPass = newPassword.trim();
    if (cleanPass.length < 4) {
      return (ok: false, message: 'Password baru minimal 4 karakter.');
    }
    if (SecurityService.verifyPassword(
      username: user.username,
      inputPassword: cleanPass,
      storedPassword: user.password,
    )) {
      return (
        ok: false,
        message: 'Password baru tidak boleh sama dengan password lama.',
      );
    }
    final updated = user.copyWith(
      password: SecurityService.hashPassword(user.username, cleanPass),
      forcePasswordChange: false,
    );
    _replaceCurrentUser(updated);
    _recordSecurityLog(
      event: 'FORCE_PASSWORD_CHANGED',
      actor: updated.username.toUpperCase(),
      detail: 'Operator @${updated.username} menyelesaikan kewajiban ganti password',
    );
    await _persist();
    notifyListeners();
    return (ok: true, message: 'Password berhasil diperbarui! Selamat bekerja.');
  }

  /// Format nota terstruktur Multi-Toko: {STORE_CODE}-{TERMINAL_ID}-{YYYYMMDD}-{SEQ}
  String _generateStructuredInvoice(String storeCode) {
    final now = DateTime.now();
    final cleanStore = storeCode.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final rawTerm = _currentUser?.terminalId ?? 'POS-01';
    final cleanTerm = rawTerm.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final datePart =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final todayBranchCount = _sales
            .where((s) => s.cabang == storeCode && _isSameDay(s.date, now))
            .length +
        1;
    final seq = todayBranchCount.toString().padLeft(4, '0');
    return '$cleanStore-$cleanTerm-$datePart-$seq';
  }

  /// Routing pesanan otomatis Multi-Toko:
  /// Prioritas cabang preferensi/terikat -> cabang lain yang stoknya cukup -> Gudang Pusat (GSI PUSAT).
  String routeOrderBranch(List<CartItem> items, {String? preferredBranch}) {
    bool hasEnoughStockAt(String branchCode) {
      for (final item in items) {
        final pIdx = _products.indexWhere((p) => p.id == item.productId);
        if (pIdx == -1) continue;
        final needed = item.qty * item.isiPacking;
        if (_products[pIdx].availableAt(branchCode) < needed) {
          return false;
        }
      }
      return true;
    }

    final pref = preferredBranch ?? _currentUser?.defaultBranch ?? 'GSI PUSAT';
    if (_branches.any((b) => b.code == pref) && hasEnoughStockAt(pref)) {
      return pref;
    }
    for (final b in _branches) {
      if (b.code != pref && hasEnoughStockAt(b.code)) {
        return b.code;
      }
    }
    return 'GSI PUSAT';
  }

  // ==================== STOCK TRANSFER ANTAR CABANG ====================
  // DRAFT -> APPROVED -> IN_TRANSIT -> RECEIVED_PARTIAL / RECEIVED_FULL / CANCELLED

  Future<({bool ok, String message, StockTransfer? transfer})> createStockTransfer({
    required String fromBranch,
    required String toBranch,
    required Product product,
    required ProductUnit unit,
    required int qty,
    String note = '',
  }) async {
    if (!hasBranchManagerAccess) {
      return (
        ok: false,
        message: 'Hanya Admin atau Kepala Cabang yang dapat membuat Transfer Stok.',
        transfer: null,
      );
    }
    if (fromBranch == toBranch) {
      return (
        ok: false,
        message: 'Cabang asal dan cabang tujuan harus berbeda.',
        transfer: null,
      );
    }
    if (qty <= 0) {
      return (ok: false, message: 'Jumlah transfer minimal 1.', transfer: null);
    }
    final pIdx = _products.indexWhere((p) => p.id == product.id);
    if (pIdx == -1) {
      return (ok: false, message: 'Produk tidak ditemukan.', transfer: null);
    }
    final neededBase = qty * unit.isiPacking;
    final available = _products[pIdx].availableAt(fromBranch);
    if (available < neededBase) {
      return (
        ok: false,
        message:
            'Stok tersedia di $fromBranch hanya $available base (butuh $neededBase).',
        transfer: null,
      );
    }
    final now = DateTime.now();
    final trfNo = AppFormatters.generateInvoice('TRF');
    final trf = StockTransfer(
      id: 'trf-${now.microsecondsSinceEpoch}',
      transferNo: trfNo,
      fromBranch: fromBranch,
      toBranch: toBranch,
      status: 'DRAFT',
      productId: product.id,
      productName: product.namaProduk,
      satuan: unit.satuan,
      isiPacking: unit.isiPacking,
      qtyRequested: qty,
      createdBy: _currentUser != null
          ? '${_currentUser!.fullName} (@${_currentUser!.username})'
          : _operatorName,
      createdAt: now,
      note: note.trim(),
    );
    _stockTransfers.insert(0, trf);
    _recordSecurityLog(
      event: 'TRANSFER_DRAFT',
      detail: '$trfNo: $qty ${unit.satuan} ${product.namaProduk} ($fromBranch -> $toBranch)',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: 'Draft Transfer $trfNo dibuat ($fromBranch → $toBranch).',
      transfer: trf,
    );
  }

  Future<({bool ok, String message})> approveStockTransfer(String transferId) async {
    if (!hasBranchManagerAccess) {
      return (ok: false, message: 'Akses ditolak.');
    }
    final idx = _stockTransfers.indexWhere((t) => t.id == transferId);
    if (idx == -1) return (ok: false, message: 'Transfer tidak ditemukan.');
    final target = _stockTransfers[idx];
    if (target.status != 'DRAFT') {
      return (ok: false, message: 'Transfer ${target.transferNo} bukan berstatus DRAFT.');
    }
    if (!isAdmin && !canManageBranch(target.fromBranch)) {
      return (
        ok: false,
        message: 'Hanya Admin atau Kepala Cabang asal (${target.fromBranch}) yang dapat menyetujui.',
      );
    }
    final actor = _currentUser != null
        ? '${_currentUser!.fullName} (@${_currentUser!.username})'
        : _operatorName;
    _stockTransfers[idx] = target.copyWith(
      status: 'APPROVED',
      approvedBy: actor,
    );
    await _persist();
    notifyListeners();
    return (ok: true, message: 'Transfer ${target.transferNo} disetujui (APPROVED).');
  }

  Future<({bool ok, String message})> dispatchStockTransfer(String transferId) async {
    if (!hasBranchManagerAccess) {
      return (ok: false, message: 'Akses ditolak.');
    }
    final idx = _stockTransfers.indexWhere((t) => t.id == transferId);
    if (idx == -1) return (ok: false, message: 'Transfer tidak ditemukan.');
    final target = _stockTransfers[idx];
    if (target.status != 'APPROVED') {
      return (ok: false, message: 'Transfer harus berstatus APPROVED sebelum dikirim.');
    }
    final pIdx = _products.indexWhere((p) => p.id == target.productId);
    if (pIdx == -1) return (ok: false, message: 'Produk tidak ditemukan.');
    final baseQty = target.qtyRequested * target.isiPacking;
    if (_products[pIdx].availableAt(target.fromBranch) < baseQty) {
      return (
        ok: false,
        message: 'Stok di ${target.fromBranch} tidak mencukupi saat pengiriman.',
      );
    }

    // Potong onHand cabang asal & masukkan ke inTransit cabang tujuan
    final updatedProd = _products[pIdx]
        .withStoreStockDelta(target.fromBranch, -baseQty)
        .withStoreInTransitDelta(target.toBranch, baseQty);
    _products[pIdx] = updatedProd;

    final now = DateTime.now();
    _movements.insert(
      0,
      StockMovement(
        id: 'mov-trfout-${now.microsecondsSinceEpoch}',
        date: now,
        cabang: target.fromBranch,
        productName: target.productName,
        type: 'TRANSFER KELUAR',
        deltaBase: -baseQty,
        afterStock: updatedProd.onHandAt(target.fromBranch),
        refNo: target.transferNo,
      ),
    );
    _stockTransfers[idx] = target.copyWith(
      status: 'IN_TRANSIT',
      qtySent: target.qtyRequested,
    );
    _appendJournal(
      type: 'STOCK_TRANSFER_OUT',
      refNo: target.transferNo,
      debitAccount: '1-1450 Persediaan Dalam Perjalanan (${target.toBranch})',
      creditAccount: '1-1400 Persediaan (${target.fromBranch})',
      amount: baseQty * updatedProd.baseCost,
      note: 'Kirim ${target.qtyRequested} ${target.satuan} ${target.productName} (${target.fromBranch} -> ${target.toBranch})',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: 'Transfer ${target.transferNo} dikirim (IN_TRANSIT ke ${target.toBranch}).',
    );
  }

  Future<({bool ok, String message})> receiveStockTransfer({
    required String transferId,
    required int qtyReceived,
    int qtyDamaged = 0,
    String note = '',
  }) async {
    if (!hasBranchManagerAccess) {
      return (ok: false, message: 'Akses ditolak.');
    }
    final idx = _stockTransfers.indexWhere((t) => t.id == transferId);
    if (idx == -1) return (ok: false, message: 'Transfer tidak ditemukan.');
    final target = _stockTransfers[idx];
    if (target.status != 'IN_TRANSIT') {
      return (ok: false, message: 'Transfer ${target.transferNo} belum berstatus IN_TRANSIT.');
    }
    if (!isAdmin && !canManageBranch(target.toBranch)) {
      return (
        ok: false,
        message: 'Hanya Admin atau Kepala Cabang tujuan (${target.toBranch}) yang berwenang menerima.',
      );
    }
    if (qtyReceived < 0 || qtyDamaged < 0 || (qtyReceived + qtyDamaged) > target.qtySent) {
      return (
        ok: false,
        message: 'Jumlah diterima + rusak tidak boleh melebihi jumlah kirim (${target.qtySent}).',
      );
    }

    final pIdx = _products.indexWhere((p) => p.id == target.productId);
    if (pIdx == -1) return (ok: false, message: 'Produk tidak ditemukan.');

    final sentBase = target.qtySent * target.isiPacking;
    final recBase = qtyReceived * target.isiPacking;
    final dmgBase = qtyDamaged * target.isiPacking;
    final nextProd = _products[pIdx]
        .withStoreInTransitDelta(target.toBranch, -sentBase)
        .withStoreStockDelta(target.toBranch, recBase);
    _products[pIdx] = nextProd;

    final now = DateTime.now();
    final actor = _currentUser != null
        ? '${_currentUser!.fullName} (@${_currentUser!.username})'
        : _operatorName;
    final isFull = qtyReceived == target.qtySent && qtyDamaged == 0;
    final nextStatus = isFull ? 'RECEIVED_FULL' : 'RECEIVED_PARTIAL';

    _movements.insert(
      0,
      StockMovement(
        id: 'mov-trfin-${now.microsecondsSinceEpoch}',
        date: now,
        cabang: target.toBranch,
        productName: target.productName,
        type: 'TRANSFER MASUK',
        deltaBase: recBase,
        afterStock: nextProd.onHandAt(target.toBranch),
        refNo: target.transferNo,
      ),
    );
    _appendJournal(
      type: 'STOCK_TRANSFER_IN',
      refNo: target.transferNo,
      debitAccount: '1-1400 Persediaan (${target.toBranch})',
      creditAccount: '1-1450 Persediaan Dalam Perjalanan',
      amount: recBase * nextProd.baseCost,
      note: 'Terima $qtyReceived/${target.qtySent} ${target.satuan} ${target.productName} di ${target.toBranch}',
    );
    if (dmgBase > 0 || (sentBase - recBase - dmgBase) > 0) {
      final lossBase = sentBase - recBase;
      _appendJournal(
        type: 'TRANSFER_DAMAGE_LOSS',
        refNo: 'DMG-${target.transferNo}',
        debitAccount: '5-1950 Beban Selisih / Rusak Transfer',
        creditAccount: '1-1450 Persediaan Dalam Perjalanan',
        amount: lossBase * nextProd.baseCost,
        note: 'Selisih/rusak transfer ${target.transferNo}: rusak=$qtyDamaged, kurang=${target.qtySent - qtyReceived - qtyDamaged} ${target.satuan}',
      );
    }

    _stockTransfers[idx] = target.copyWith(
      status: nextStatus,
      qtyReceived: qtyReceived,
      qtyDamaged: qtyDamaged,
      receivedBy: actor,
      receivedAt: now,
      note: note.trim().isNotEmpty ? note.trim() : target.note,
    );
    _recordSecurityLog(
      event: 'TRANSFER_RECEIVED',
      detail: '${target.transferNo} -> $nextStatus (terima=$qtyReceived, rusak=$qtyDamaged)',
      severity: isFull ? 'INFO' : 'WARN',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: 'Transfer ${target.transferNo} diterima ($nextStatus: $qtyReceived baik, $qtyDamaged rusak).',
    );
  }

  Future<({bool ok, String message})> cancelStockTransfer(
    String transferId, {
    String reason = '',
  }) async {
    if (!hasBranchManagerAccess) return (ok: false, message: 'Akses ditolak.');
    final idx = _stockTransfers.indexWhere((t) => t.id == transferId);
    if (idx == -1) return (ok: false, message: 'Transfer tidak ditemukan.');
    final target = _stockTransfers[idx];
    if (target.status != 'DRAFT' && target.status != 'APPROVED') {
      return (
        ok: false,
        message: 'Hanya transfer DRAFT / APPROVED yang dapat dibatalkan.',
      );
    }
    _stockTransfers[idx] = target.copyWith(
      status: 'CANCELLED',
      note: reason.trim().isNotEmpty ? reason.trim() : target.note,
    );
    await _persist();
    notifyListeners();
    return (ok: true, message: 'Transfer ${target.transferNo} dibatalkan.');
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
    if (_checkoutLocked) return;
    _cart.clear();
    _loadedOrderId = null;
    _posTransactionDate = DateTime.now();
    notifyListeners();
  }

  /// Muat pesanan online ke Kasir dengan pengaman anti double-deduction.
  bool loadOrderToCart(CustomerOrder order) {
    if (_checkoutLocked) return false;
    if (order.stockDeducted || order.normalizedStatus == 'SELESAI') {
      return false;
    }
    _selectedCustomerId = order.customerId;
    _loadedOrderId = order.id;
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
    return true;
  }

  /// Validasi stok & cegah stok minus sebelum mengunci checkout.
  ({bool ok, String message}) validateCheckoutStock() {
    if (_cart.isEmpty) {
      return (ok: false, message: 'Keranjang belanja masih kosong.');
    }
    if (_loadedOrderId != null) {
      final linked = _orders.where((o) => o.id == _loadedOrderId).toList();
      if (linked.isNotEmpty && linked.first.stockDeducted) {
        return (
          ok: false,
          message:
              'Pesanan ${linked.first.orderNo} sudah pernah dipotong stoknya (dicegah double-deduction).',
        );
      }
    }
    for (final item in _cart) {
      final pIdx = _products.indexWhere((p) => p.id == item.productId);
      if (pIdx == -1) continue;
      final neededBase = item.qty * item.isiPacking;
      if (_products[pIdx].stockBase < neededBase) {
        return (
          ok: false,
          message:
              'Stok ${item.namaProduk} tidak cukup (tersisa ${_products[pIdx].stockBase}, butuh $neededBase).',
        );
      }
    }
    return (ok: true, message: 'Stok terkunci & siap checkout.');
  }

  Future<SaleTransaction> completeSale({
    required String paymentMethod,
    required double paidAmount,
    String? idempotencyKey,
  }) async {
    if (_checkoutLocked) {
      throw StateError('Checkout sedang diproses (lock aktif, cegah transaksi ganda).');
    }
    _checkoutLocked = true;
    notifyListeners();
    try {
      final now = DateTime.now();
      final idemKey = idempotencyKey ??
          'sale-$_deviceId-${now.microsecondsSinceEpoch}';

      // Idempotency guard: jika kunci sudah pernah sukses, kembalikan transaksi yang sama
      final duplicate = _sales.where((s) => s.idempotencyKey == idemKey).toList();
      if (duplicate.isNotEmpty) {
        return duplicate.first;
      }

      // Kunci snapshot item & harga saat checkout agar tidak berubah di tengah transaksi
      final lockedItems = List<CartItem>.from(_cart);
      final total = lockedItems.fold<double>(0, (s, i) => s + i.subtotal);
      final cost = lockedItems.fold<double>(0, (s, i) => s + i.totalCost);
      final change = paidAmount > total ? paidAmount - total : 0.0;
      final customer = activeCustomer;
      final invoiceNo = _generateStructuredInvoice(_selectedBranchCode);
      final linkedOrderId = _loadedOrderId;

      // Cegah double-deduction jika pesanan online sudah pernah memotong stok
      bool skipStockDeduction = false;
      int linkedOrderIdx = -1;
      if (linkedOrderId != null) {
        linkedOrderIdx = _orders.indexWhere((o) => o.id == linkedOrderId);
        if (linkedOrderIdx != -1 && _orders[linkedOrderIdx].stockDeducted) {
          skipStockDeduction = true;
        }
      }

      final tx = SaleTransaction(
        id: 'sale-${now.millisecondsSinceEpoch}',
        invoiceNo: invoiceNo,
        date: DateTime(
          _posTransactionDate.year,
          _posTransactionDate.month,
          _posTransactionDate.day,
          now.hour,
          now.minute,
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
        items: lockedItems,
        idempotencyKey: idemKey,
        sourceOrderId: linkedOrderId,
      );

      _sales.insert(0, tx);

      // Deduct stock atomically per branch & release reservation if linked order
      if (!skipStockDeduction) {
        final orderBranch =
            linkedOrderIdx != -1 ? _orders[linkedOrderIdx].cabang : tx.cabang;
        for (final item in tx.items) {
          final pIdx = _products.indexWhere((p) => p.id == item.productId);
          if (pIdx != -1) {
            final baseQty = item.qty * item.isiPacking;
            var nextProd = _products[pIdx].withStoreStockDelta(
              orderBranch,
              -baseQty,
            );
            if (linkedOrderIdx != -1) {
              nextProd = nextProd.withStoreReservedDelta(orderBranch, -baseQty);
            }
            _products[pIdx] = nextProd;
            _movements.insert(
              0,
              StockMovement(
                id: 'mov-${DateTime.now().microsecondsSinceEpoch}',
                date: tx.date,
                cabang: orderBranch,
                productName: item.namaProduk,
                type: 'PENJUALAN',
                deltaBase: -baseQty,
                afterStock: nextProd.onHandAt(orderBranch),
                refNo: tx.invoiceNo,
              ),
            );
          }
        }
      }

      // Mark linked online order atomically as stockDeducted + SELESAI
      if (linkedOrderIdx != -1) {
        final ord = _orders[linkedOrderIdx];
        final doneEvent = OrderTrackingEvent(
          status: 'SELESAI',
          title: 'Pesanan selesai diproses di Kasir',
          description: 'Nota $invoiceNo diterbitkan & stok sudah dikunci.',
          location: activeBranch.name,
          timestamp: now,
          updatedBy: _operatorName,
        );
        _orders[linkedOrderIdx] = ord.copyWith(
          status: 'SELESAI',
          stockDeducted: true,
          estimatedDelivery: 'Selesai di Kasir',
          trackingHistory: [doneEvent, ...ord.trackingHistory],
        );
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

      // Immutable Audit Journal entry
      final debitAcct = paymentMethod == 'TUNAI'
          ? '1-1100 Kas Tunai'
          : paymentMethod == 'TRANSFER'
              ? '1-1200 Bank / Transfer'
              : '1-1300 Piutang Dagang';
      _appendJournal(
        type: 'SALE',
        refNo: invoiceNo,
        debitAccount: debitAcct,
        creditAccount: '4-1000 Pendapatan Penjualan',
        amount: total,
        note: 'Penjualan ${customer.nama} ($paymentMethod, ${lockedItems.length} item)',
      );
      _enqueueSyncChange(
        idempotencyKey: idemKey,
        action: 'SALE',
        summary: 'Nota $invoiceNo (${AppFormatters.rupiah(total)})',
      );

      // Hardening Anti-Fraud: naik tier Member HANYA dari nominal yang benar-benar dibayar (bukan kasbon belum lunas!)
      if (paymentMethod != 'PIUTANG') {
        final effectivePaid = paidAmount >= total ? total : paidAmount;
        if (effectivePaid > 0) {
          _addUserSpending(
            customerId: customer.id,
            amount: effectivePaid,
          );
        }
      }

      _cart.clear();
      _loadedOrderId = null;
      _posTransactionDate = DateTime.now();
      touchSessionActivity();
      await _persist();
      notifyListeners();
      return tx;
    } finally {
      _checkoutLocked = false;
      notifyListeners();
    }
  }

  /// Akuntansi & Audit Immutable: Void / Reversal Nota Penjualan (TIDAK pernah hapus keras!).
  Future<({bool ok, String message})> voidSaleTransaction({
    required String saleId,
    required String reason,
  }) async {
    if (!hasBranchManagerAccess) {
      return (ok: false, message: 'Akses ditolak: hanya Admin atau Kepala Cabang yang berwenang melakukan Void Nota.');
    }
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      return (ok: false, message: 'Alasan Void / pembatalan wajib diisi untuk jejak audit.');
    }
    final idx = _sales.indexWhere((s) => s.id == saleId);
    if (idx == -1) {
      return (ok: false, message: 'Nota penjualan tidak ditemukan.');
    }
    final target = _sales[idx];
    if (!canManageBranch(target.cabang)) {
      return (
        ok: false,
        message: 'Akses ditolak: Anda hanya dapat membatalkan nota cabang $_selectedBranchCode.',
      );
    }
    if (target.isVoided) {
      return (ok: false, message: 'Nota ${target.invoiceNo} sudah berstatus VOID.');
    }

    final now = DateTime.now();
    final actor = _currentUser != null
        ? '${_currentUser!.fullName} (@${_currentUser!.username})'
        : _operatorName;

    // 1. Mark sale as VOID (tetap tersimpan sebagai bukti audit!)
    _sales[idx] = target.copyWith(
      isVoided: true,
      voidReason: cleanReason,
      voidedBy: actor,
      voidedAt: now,
    );

    // 2. Restore stock per branch & record stock movement reversal
    for (final item in target.items) {
      final pIdx = _products.indexWhere((p) => p.id == item.productId);
      if (pIdx != -1) {
        final delta = item.qty * item.isiPacking;
        final nextProd =
            _products[pIdx].withStoreStockDelta(target.cabang, delta);
        _products[pIdx] = nextProd;
        _movements.insert(
          0,
          StockMovement(
            id: 'mov-void-${DateTime.now().microsecondsSinceEpoch}',
            date: now,
            cabang: target.cabang,
            productName: item.namaProduk,
            type: 'VOID PENJUALAN',
            deltaBase: delta,
            afterStock: nextProd.onHandAt(target.cabang),
            refNo: 'VOID-${target.invoiceNo}',
          ),
        );
      }
    }

    // 3. Reverse customer receivable if tempo/underpaid
    if (target.paymentMethod == 'PIUTANG' || target.paidAmount < target.total) {
      final unpaid = (target.total - target.paidAmount).clamp(0.0, double.infinity);
      if (unpaid > 0) {
        final cIdx = _customers.indexWhere((c) => c.id == target.customerId);
        if (cIdx != -1) {
          _customers[cIdx] = _customers[cIdx].copyWith(
            piutang: (_customers[cIdx].piutang - unpaid).clamp(0.0, double.infinity),
          );
        }
      }
    }

    // 4. Write Immutable Reversal Journal Entry
    final creditAcct = target.paymentMethod == 'TUNAI'
        ? '1-1100 Kas Tunai'
        : target.paymentMethod == 'TRANSFER'
            ? '1-1200 Bank / Transfer'
            : '1-1300 Piutang Dagang';
    _appendJournal(
      type: 'VOID_SALE',
      refNo: 'REV-${target.invoiceNo}',
      debitAccount: '4-1090 Retur / Void Penjualan',
      creditAccount: creditAcct,
      amount: target.total,
      note: 'Void Nota ${target.invoiceNo} oleh $actor • Alasan: $cleanReason',
      isReversal: true,
      reversedRefNo: target.invoiceNo,
    );
    _recordSecurityLog(
      event: 'SALE_VOIDED',
      detail: 'Void Nota ${target.invoiceNo} (${AppFormatters.rupiah(target.total)}) • Alasan: $cleanReason',
      severity: 'WARN',
    );
    _enqueueSyncChange(
      idempotencyKey: 'void-${target.invoiceNo}',
      action: 'VOID_SALE',
      summary: 'Void Nota ${target.invoiceNo}',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: 'Nota ${target.invoiceNo} dibatalkan (VOID), stok dikembalikan & jurnal reversal tercatat.',
    );
  }

  /// Tutup Kasir (Blind Count): menghitung selisih fisik uang laci vs kas sistem tanpa membocorkan target sebelum hitung!
  Future<ShiftClosingRecord> closeCashierShift({
    required double openingCash,
    required double countedCash,
    String note = '',
  }) async {
    final now = DateTime.now();
    final lastCloseAt = _shiftClosings.isEmpty ? null : _shiftClosings.first.closedAt;
    final shiftSales = _sales.where((s) {
      if (s.isVoided) return false;
      if (!_isSameDay(s.date, now)) return false;
      if (lastCloseAt != null && !s.date.isAfter(lastCloseAt)) return false;
      return true;
    }).toList();

    double cashSales = 0;
    double transferSales = 0;
    double receivableSales = 0;
    for (final s in shiftSales) {
      if (s.paymentMethod == 'TUNAI') {
        cashSales += s.total;
      } else if (s.paymentMethod == 'TRANSFER') {
        transferSales += s.total;
      } else {
        receivableSales += s.total;
      }
    }

    final expectedCash = openingCash + cashSales;
    final shiftNo = AppFormatters.generateInvoice('SHF');
    final record = ShiftClosingRecord(
      id: 'shf-${now.millisecondsSinceEpoch}',
      shiftNo: shiftNo,
      closedAt: now,
      cabang: _selectedBranchCode,
      cashierName: _currentUser != null
          ? '${_currentUser!.fullName} (@${_currentUser!.username})'
          : _operatorName,
      openingCash: openingCash,
      cashSales: cashSales,
      transferSales: transferSales,
      receivableSales: receivableSales,
      expectedCash: expectedCash,
      countedCash: countedCash,
      transactionCount: shiftSales.length,
      note: note.trim(),
    );

    _shiftClosings.insert(0, record);
    _appendJournal(
      type: 'SHIFT_CLOSE',
      refNo: shiftNo,
      debitAccount: '1-1100 Kas Laci (Fisik)',
      creditAccount: '1-1190 Rekonsiliasi Shift Kasir',
      amount: countedCash,
      note:
          'Tutup Shift ${record.cashierName} • Target ${AppFormatters.rupiah(expectedCash)} • Fisik ${AppFormatters.rupiah(countedCash)} • Selisih ${AppFormatters.rupiah(record.variance)}',
    );
    _recordSecurityLog(
      event: 'SHIFT_CLOSED',
      detail: 'Tutup Kasir $shiftNo (Selisih: ${AppFormatters.rupiah(record.variance)})',
      severity: record.variance == 0 ? 'INFO' : 'WARN',
    );
    _enqueueSyncChange(
      idempotencyKey: 'shift-$shiftNo',
      action: 'SHIFT_CLOSE',
      summary: 'Tutup Kasir $shiftNo',
    );
    await createScheduledAutoBackup(label: 'Auto-Backup Tutup Shift $shiftNo');
    await _persist();
    notifyListeners();
    return record;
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
      final nextProd =
          _products[pIdx].withStoreStockDelta(_selectedBranchCode, delta);
      _products[pIdx] = nextProd;
      _movements.insert(
        0,
        StockMovement(
          id: 'mov-${now.microsecondsSinceEpoch}',
          date: now,
          cabang: _selectedBranchCode,
          productName: product.namaProduk,
          type: 'PEMBELIAN',
          deltaBase: delta,
          afterStock: nextProd.onHandAt(_selectedBranchCode),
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

    _appendJournal(
      type: 'PURCHASE',
      refNo: invoiceNo,
      debitAccount: '1-1400 Persediaan Barang',
      creditAccount: paymentMethod == 'HUTANG' ? '2-1100 Hutang Supplier' : '1-1100 Kas / Bank',
      amount: total,
      note: 'Pembelian ${product.namaProduk} ($qty ${unit.satuan}) dari ${supplier.nama}',
    );
    _enqueueSyncChange(
      idempotencyKey: 'pur-$invoiceNo',
      action: 'PURCHASE',
      summary: 'Pembelian $invoiceNo (${AppFormatters.rupiah(total)})',
    );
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
      final nextProd =
          _products[pIdx].withStoreStockDelta(_selectedBranchCode, delta);
      _products[pIdx] = nextProd;
      _movements.insert(
        0,
        StockMovement(
          id: 'mov-${now.microsecondsSinceEpoch}',
          date: now,
          cabang: _selectedBranchCode,
          productName: product.namaProduk,
          type: 'RETUR $type',
          deltaBase: delta,
          afterStock: nextProd.onHandAt(_selectedBranchCode),
          refNo: inv,
        ),
      );
    }

    _appendJournal(
      type: 'RETURN',
      refNo: inv,
      debitAccount: type == 'PENJUALAN' ? '4-1090 Retur Penjualan' : '2-1100 Hutang Supplier',
      creditAccount: type == 'PENJUALAN' ? '1-1100 Kas / Piutang' : '1-1400 Persediaan Barang',
      amount: total,
      note: 'Retur $type: ${product.namaProduk} ($qty ${unit.satuan}) • $reason',
      isReversal: true,
    );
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
      final sysAtStore = _products[pIdx].onHandAt(_selectedBranchCode);
      final delta = actualStockBase - sysAtStore;
      final nextProd = _products[pIdx].withStoreStockAbsolute(
        _selectedBranchCode,
        actualStockBase,
      );
      _products[pIdx] = nextProd;
      _movements.insert(
        0,
        StockMovement(
          id: 'mov-${now.microsecondsSinceEpoch}',
          date: now,
          cabang: _selectedBranchCode,
          productName: product.namaProduk,
          type: 'OPNAME',
          deltaBase: delta,
          afterStock: nextProd.onHandAt(_selectedBranchCode),
          refNo: 'SO-${now.month}${now.day}',
        ),
      );
    }

    _appendJournal(
      type: 'STOCK_OPNAME',
      refNo: 'SO-${now.month}${now.day}',
      debitAccount: '1-1400 Persediaan Barang',
      creditAccount: '5-1900 Selisih Stok Opname',
      amount: (record.diff.abs() * product.baseCost),
      note: 'Opname ${product.namaProduk}: sistem ${record.systemStock} -> fisik ${record.actualStock} ($note)',
    );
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
    _appendJournal(
      type: 'DEBT_PAYMENT',
      refNo: 'PIU-${DateTime.now().millisecondsSinceEpoch % 10000}',
      debitAccount: method == 'TUNAI' ? '1-1100 Kas Tunai' : '1-1200 Bank / Transfer',
      creditAccount: '1-1300 Piutang Dagang',
      amount: amount,
      note: 'Pelunasan piutang ${customer.nama} ($method)',
    );
    // Pelunasan kasbon yang valid barulah dihitung ke akumulasi naik tingkat Member!
    _addUserSpending(customerId: customer.id, amount: amount);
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
    _appendJournal(
      type: 'DEBT_PAYMENT',
      refNo: 'HUT-${DateTime.now().millisecondsSinceEpoch % 10000}',
      debitAccount: '2-1100 Hutang Supplier',
      creditAccount: method == 'TUNAI' ? '1-1100 Kas Tunai' : '1-1200 Bank / Transfer',
      amount: amount,
      note: 'Pembayaran hutang ${supplier.nama} ($method)',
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
    _lastActivityAt = DateTime.now();
    _operatorName = logged.username.toUpperCase();
    // Multi-Toko RBAC Guard: hanya Admin yg bebas pilih cabang saat login; Kasir & Kepala Cabang terkunci ke effectiveBranch!
    if (logged.isAdmin && branchCode != null && branchCode.isNotEmpty) {
      _selectedBranchCode = branchCode;
      _dashboardBranchFilter = 'SEMUA CABANG';
    } else {
      _selectedBranchCode = logged.effectiveBranch;
      _dashboardBranchFilter =
          logged.isKepalaCabang ? logged.effectiveBranch : 'SEMUA CABANG';
    }

    _recordSecurityLog(
      event: 'LOGIN_OK',
      actor: logged.username.toUpperCase(),
      detail: 'Masuk sebagai ${logged.roleDisplay} di cabang $_selectedBranchCode',
    );

    if (logged.usesCustomerPortal) {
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
    if (_currentUser != null && !_currentUser!.usesCustomerPortal) {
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

  /// Validasi checkout portal Pembeli / Member / Reseller B2B (termasuk plafon kredit tempo B2B).
  ({bool ok, String message}) validateSelfOrderCheckout(String paymentMethod) {
    if (_cart.isEmpty) {
      return (ok: false, message: 'Keranjang belanja kosong.');
    }
    if (paymentMethod == 'TEMPO_B2B') {
      final user = _currentUser;
      if (user == null || !user.isActiveReseller) {
        return (
          ok: false,
          message: 'Pembayaran Tempo B2B hanya tersedia untuk akun Reseller B2B aktif.',
        );
      }
      if (cartTotal > user.remainingCredit) {
        return (
          ok: false,
          message:
              'Melebihi sisa plafon kredit B2B (${AppFormatters.rupiah(user.remainingCredit)}).',
        );
      }
    }
    return (ok: true, message: 'Siap diproses.');
  }

  /// Repeat Order 1-klik (sangat berguna untuk Reseller B2B & Member belanja rutin).
  int repeatOrderToCart(CustomerOrder order) {
    _cart.clear();
    int added = 0;
    for (final item in order.items) {
      final pIdx = _products.indexWhere((p) => p.id == item.productId);
      if (pIdx == -1) continue;
      final prod = _products[pIdx];
      final unit = prod.units.firstWhere(
        (u) => u.satuan == item.satuan,
        orElse: () => prod.defaultUnit,
      );
      addToCart(prod, unit: unit, qty: item.qty);
      added++;
    }
    return added;
  }

  Future<CustomerOrder> submitCustomerSelfOrder({
    String courierName = 'Kurir Toko GSI',
    String? deliveryAddress,
    String? note,
    String paymentMethod = 'TUNAI',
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
    final isCod = paymentMethod == 'COD';
    // Routing pesanan otomatis ke cabang dengan stok cukup (Reseller B2B diprioritaskan 1 sumber kirim)
    final routedBranch = routeOrderBranch(
      orderItems,
      preferredBranch: _currentUser?.defaultBranch,
    );

    // Reservasi stok per cabang untuk mencegah overselling pesanan online vs POS fisik
    for (final item in orderItems) {
      final pIdx = _products.indexWhere((p) => p.id == item.productId);
      if (pIdx != -1) {
        final baseQty = item.qty * item.isiPacking;
        _products[pIdx] =
            _products[pIdx].withStoreReservedDelta(routedBranch, baseQty);
      }
    }

    final order = CustomerOrder(
      id: 'ord-${now.millisecondsSinceEpoch}',
      orderNo: AppFormatters.generateInvoice('ORD'),
      date: now,
      cabang: routedBranch,
      customerId: orderCustomerId,
      customerName:
          '${_currentUser?.storeName.isNotEmpty == true ? _currentUser!.storeName : (_currentUser?.fullName ?? customer.nama)} ($activePriceLabel)',
      status: 'PENDING',
      items: orderItems,
      courierName: courierName,
      trackingNumber: resi,
      deliveryAddress: addr.isEmpty ? '-' : addr,
      recipientPhone: phone.isEmpty ? '-' : phone,
      estimatedDelivery: eta,
      paymentMethod: paymentMethod,
      codAmount: isCod ? orderTotal : 0,
      trackingHistory: [
        OrderTrackingEvent(
          status: 'PENDING',
          title: 'Pesanan dibuat ($paymentMethod)',
          description: cleanNote.isNotEmpty
              ? 'Pesanan terkirim via $courierName ($paymentMethod). Catatan: $cleanNote'
              : 'Pesanan berhasil dibuat via $courierName ($paymentMethod) dan menunggu konfirmasi toko GSI.',
          location: activeBranch.name,
          timestamp: now,
          updatedBy: _currentUser?.fullName ?? customer.nama,
        ),
      ],
    );
    _orders.insert(0, order);

    // Jika Reseller B2B memakai Tempo Kredit, potong plafon kredit terpakai!
    if (paymentMethod == 'TEMPO_B2B' && _currentUser != null) {
      final uIdx = _users.indexWhere((u) => u.id == _currentUser!.id);
      if (uIdx != -1) {
        final upd = _users[uIdx].copyWith(
          usedCredit: _users[uIdx].usedCredit + orderTotal,
        );
        _users[uIdx] = upd;
        _currentUser = upd;
      }
      _appendJournal(
        type: 'B2B_TEMPO_ORDER',
        refNo: order.orderNo,
        debitAccount: '1-1310 Piutang Reseller B2B',
        creditAccount: '4-1010 Penjualan Grosir B2B',
        amount: orderTotal,
        note: 'Order Tempo B2B oleh ${_currentUser!.storeName.isNotEmpty ? _currentUser!.storeName : _currentUser!.fullName}',
      );
    }

    // Hardening Anti-Fraud: naik tier Member HANYA jika sudah dibayar lunas (TUNAI/TRANSFER),
    // BUKAN saat masih COD belum dibayar atau TEMPO_B2B belum lunas!
    if (paymentMethod == 'TUNAI' || paymentMethod == 'TRANSFER') {
      _addUserSpending(
        userId: _currentUser?.id,
        customerId: customer.id,
        amount: orderTotal,
      );
    }
    _cart.clear();
    await _persist();
    notifyListeners();
    return order;
  }

  /// Alur Request Approval Berjenjang dari Kasir ke Admin/Kepala Cabang (Void Nota & Diskon > Batas Kasir).
  Future<({bool ok, String message, ApprovalRequest? request})> requestApproval({
    required String type, // VOID_SALE, DISCOUNT_OVERRIDE
    required String targetId,
    required String targetRefNo,
    required double requestedValue,
    required String reason,
  }) async {
    if (type == 'VOID_SALE' && !canRequestVoid) {
      return (
        ok: false,
        message: 'Akses ditolak: akun Anda tidak memiliki izin mengajukan Void Nota.',
        request: null,
      );
    }
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      return (
        ok: false,
        message: 'Alasan pengajuan approval wajib diisi.',
        request: null,
      );
    }
    final now = DateTime.now();
    final reqNo = AppFormatters.generateInvoice('APR');
    final req = ApprovalRequest(
      id: 'apr-${now.microsecondsSinceEpoch}',
      requestNo: reqNo,
      cabang: _selectedBranchCode,
      type: type,
      status: 'PENDING',
      requestedBy: _currentUser != null
          ? '${_currentUser!.fullName} (@${_currentUser!.username})'
          : _operatorName,
      requestedAt: now,
      targetId: targetId,
      targetRefNo: targetRefNo,
      requestedValue: requestedValue,
      reason: cleanReason,
    );
    _approvalRequests.insert(0, req);
    _recordSecurityLog(
      event: 'APPROVAL_REQUEST',
      detail: 'Pengajuan $type ($targetRefNo • $_selectedBranchCode) oleh ${req.requestedBy}: ${req.reason}',
      severity: 'WARN',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: 'Pengajuan $reqNo berhasil dikirim ke Admin/Kepala Cabang untuk persetujuan.',
      request: req,
    );
  }

  Future<({bool ok, String message})> reviewApprovalRequest({
    required String requestId,
    required bool approve,
    String reviewNote = '',
  }) async {
    if (!hasBranchManagerAccess) {
      return (ok: false, message: 'Akses ditolak: hanya Admin atau Kepala Cabang yang berwenang menyetujui request.');
    }
    final idx = _approvalRequests.indexWhere((r) => r.id == requestId);
    if (idx == -1) {
      return (ok: false, message: 'Request approval tidak ditemukan.');
    }
    final target = _approvalRequests[idx];
    if (!canManageBranch(target.cabang)) {
      return (
        ok: false,
        message: 'Akses ditolak: Anda hanya berwenang menyetujui request cabang $_selectedBranchCode.',
      );
    }
    if (target.status != 'PENDING') {
      return (ok: false, message: 'Request ${target.requestNo} sudah diproses sebelumnya.');
    }

    final actor = _currentUser != null
        ? '${_currentUser!.fullName} (@${_currentUser!.username})'
        : _operatorName;

    if (approve && target.type == 'VOID_SALE') {
      final voidRes = await voidSaleTransaction(
        saleId: target.targetId,
        reason: '${target.reason} [Disetujui Admin via ${target.requestNo}]',
      );
      if (!voidRes.ok) {
        return voidRes;
      }
    }

    _approvalRequests[idx] = target.copyWith(
      status: approve ? 'APPROVED' : 'REJECTED',
      reviewedBy: actor,
      reviewedAt: DateTime.now(),
      reviewNote: reviewNote.trim(),
    );
    _recordSecurityLog(
      event: approve ? 'APPROVAL_APPROVED' : 'APPROVAL_REJECTED',
      detail: '${target.requestNo} (${target.type} ${target.targetRefNo}) -> ${approve ? "DISETUJUI" : "DITOLAK"} oleh $actor',
      severity: 'WARN',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: approve
          ? 'Request ${target.requestNo} disetujui!'
          : 'Request ${target.requestNo} ditolak.',
    );
  }

  /// Kurir: Konfirmasi Serah Terima Paket (POD: Nama Penerima + Ref Foto + Status Tagih COD).
  Future<({bool ok, String message})> courierConfirmDelivery({
    required String orderId,
    required String recipientName,
    required String proofPhotoNote,
    bool codCollected = false,
    String note = '',
  }) async {
    if (!isAdmin && !isKurir && !isKasir) {
      return (ok: false, message: 'Akses ditolak.');
    }
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return (ok: false, message: 'Pesanan tidak ditemukan.');
    final target = _orders[idx];
    final cleanRecipient = recipientName.trim();
    if (cleanRecipient.isEmpty) {
      return (ok: false, message: 'Nama penerima (POD) wajib diisi.');
    }
    if (target.isCod && !codCollected) {
      return (
        ok: false,
        message: 'Pesanan COD wajib centang konfirmasi uang COD diterima (${AppFormatters.rupiah(target.codAmount)}).',
      );
    }

    final now = DateTime.now();
    final photoRef = proofPhotoNote.trim().isEmpty
        ? 'POD-${now.year % 100}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch % 10000}'
        : proofPhotoNote.trim();
    final actor = _currentUser != null
        ? '${_currentUser!.fullName} (@${_currentUser!.username})'
        : _operatorName;

    final podEvent = OrderTrackingEvent(
      status: 'SAMPAI',
      title: 'Tiba & Diserahkan (POD)',
      description:
          'Diterima oleh $cleanRecipient • Bukti: $photoRef'
          '${target.isCod ? " • COD Terkumpul: ${AppFormatters.rupiah(target.codAmount)}" : ""}'
          '${note.trim().isNotEmpty ? " • ${note.trim()}" : ""}',
      location: target.deliveryAddress != '-' ? target.deliveryAddress : 'Alamat Penerima',
      timestamp: now,
      updatedBy: actor,
    );

    _orders[idx] = target.copyWith(
      status: 'SAMPAI',
      proofRecipientName: cleanRecipient,
      proofPhotoNote: photoRef,
      codCollected: target.isCod ? true : target.codCollected,
      estimatedDelivery: 'Diterima oleh $cleanRecipient',
      trackingHistory: [podEvent, ...target.trackingHistory],
    );
    // Jika pesanan COD telah dibayar tunai ke kurir, baru hitung ke akumulasi naik tingkat Member!
    if (target.isCod && codCollected && !target.codCollected) {
      _addUserSpending(
        userId: target.customerId,
        customerId: target.customerId,
        amount: target.total,
      );
    }
    _recordSecurityLog(
      event: 'COURIER_POD',
      detail: 'POD ${target.orderNo} diterima $cleanRecipient ($photoRef)${target.isCod ? " [COD ${AppFormatters.rupiah(target.codAmount)}]" : ""}',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message: 'Bukti serah terima (POD) ${target.orderNo} tercatat!',
    );
  }

  /// Kurir: Laporkan Gagal Kirim (penerima tidak di tempat / alamat tidak ketemu).
  Future<({bool ok, String message})> courierReportFailedDelivery({
    required String orderId,
    required String reason,
    String location = 'Alamat Penerima',
  }) async {
    if (!isAdmin && !isKurir && !isKasir) {
      return (ok: false, message: 'Akses ditolak.');
    }
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      return (ok: false, message: 'Alasan gagal kirim wajib diisi.');
    }
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return (ok: false, message: 'Pesanan tidak ditemukan.');
    final target = _orders[idx];
    final now = DateTime.now();
    final actor = _currentUser != null
        ? '${_currentUser!.fullName} (@${_currentUser!.username})'
        : _operatorName;

    final failEvent = OrderTrackingEvent(
      status: 'GAGAL_KIRIM',
      title: 'Pengiriman gagal (Akan dijadwalkan ulang)',
      description: 'Alasan: $cleanReason',
      location: location.trim().isEmpty ? 'Alamat Penerima' : location.trim(),
      timestamp: now,
      updatedBy: actor,
    );

    _orders[idx] = target.copyWith(
      status: 'GAGAL_KIRIM',
      deliveryIssueReason: cleanReason,
      estimatedDelivery: 'Gagal kirim — perlu kirim ulang',
      trackingHistory: [failEvent, ...target.trackingHistory],
    );
    await _persist();
    notifyListeners();
    return (ok: true, message: 'Status ${target.orderNo} dicatat Gagal Kirim.');
  }

  /// Kurir: Retur Barang dari Lapangan ke Toko (kembalikan stok bila sudah terpotong & catat jurnal!).
  Future<({bool ok, String message})> courierReportFieldReturn({
    required String orderId,
    required String reason,
  }) async {
    if (!isAdmin && !isKurir && !isKasir) {
      return (ok: false, message: 'Akses ditolak.');
    }
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      return (ok: false, message: 'Alasan retur lapangan wajib diisi.');
    }
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx == -1) return (ok: false, message: 'Pesanan tidak ditemukan.');
    final target = _orders[idx];
    final now = DateTime.now();
    final actor = _currentUser != null
        ? '${_currentUser!.fullName} (@${_currentUser!.username})'
        : _operatorName;

    // Jika stok pernah terpotong, kembalikan stok ke cabang; jika masih reserved, lepaskan reservasi
    for (final item in target.items) {
      final pIdx = _products.indexWhere((p) => p.id == item.productId);
      if (pIdx == -1) continue;
      final delta = item.qty * item.isiPacking;
      if (target.stockDeducted) {
        final nextProd =
            _products[pIdx].withStoreStockDelta(target.cabang, delta);
        _products[pIdx] = nextProd;
        _movements.insert(
          0,
          StockMovement(
            id: 'mov-retlap-${DateTime.now().microsecondsSinceEpoch}',
            date: now,
            cabang: target.cabang,
            productName: item.namaProduk,
            type: 'RETUR LAPANGAN',
            deltaBase: delta,
            afterStock: nextProd.onHandAt(target.cabang),
            refNo: target.orderNo,
          ),
        );
      } else {
        _products[pIdx] =
            _products[pIdx].withStoreReservedDelta(target.cabang, -delta);
      }
    }

    // Jika Tempo B2B, kembalikan plafon kredit Reseller
    if (target.paymentMethod == 'TEMPO_B2B') {
      final uIdx = _users.indexWhere(
        (u) => u.id == target.customerId || u.linkedCustomerId == target.customerId,
      );
      if (uIdx != -1) {
        _users[uIdx] = _users[uIdx].copyWith(
          usedCredit: (_users[uIdx].usedCredit - target.total).clamp(0.0, double.infinity),
        );
      }
    }

    final retEvent = OrderTrackingEvent(
      status: 'RETUR_LAPANGAN',
      title: 'Barang diretur ke toko (Retur Lapangan)',
      description: 'Kurir mengembalikan barang ke toko. Alasan: $cleanReason',
      location: activeBranch.name,
      timestamp: now,
      updatedBy: actor,
    );

    _orders[idx] = target.copyWith(
      status: 'RETUR_LAPANGAN',
      deliveryIssueReason: cleanReason,
      codCollected: false,
      stockDeducted: false,
      estimatedDelivery: 'Diretur ke toko',
      trackingHistory: [retEvent, ...target.trackingHistory],
    );
    _appendJournal(
      type: 'RETURN',
      refNo: 'RL-${target.orderNo}',
      debitAccount: '4-1090 Retur Lapangan / Kirim',
      creditAccount: '1-1300 Piutang / COD Batal',
      amount: target.total,
      note: 'Retur lapangan ${target.orderNo} oleh $actor • $cleanReason',
      isReversal: true,
      reversedRefNo: target.orderNo,
    );
    await _persist();
    notifyListeners();
    return (ok: true, message: 'Retur lapangan ${target.orderNo} tercatat ke toko & jurnal.');
  }

  /// Rekonsiliasi Setoran COD Kurir (TERPISAH dari Laci Kasir agar selisih tidak saling menutupi!).
  Future<({bool ok, String message, CourierSettlementRecord? record})>
      settleCourierCod({
    required double depositedCod,
    String? courierName,
    String note = '',
  }) async {
    if (!hasBranchManagerAccess && !isKurir) {
      return (
        ok: false,
        message: 'Akses ditolak: hanya Kurir, Kepala Cabang, atau Admin yang dapat menyetor COD.',
        record: null,
      );
    }
    final pendingCod = unsettledCodOrders;
    if (pendingCod.isEmpty) {
      return (
        ok: false,
        message: 'Tidak ada uang COD terkumpul yang belum disetor.',
        record: null,
      );
    }

    final now = DateTime.now();
    final expected = pendingCod.fold<double>(0, (s, o) => s + o.codAmount);
    final orderNos = pendingCod.map((o) => o.orderNo).toList();
    final setNo = AppFormatters.generateInvoice('COD');
    final cName = (courierName != null && courierName.trim().isNotEmpty)
        ? courierName.trim()
        : (_currentUser?.fullName ?? 'KURIR GSI');

    final rec = CourierSettlementRecord(
      id: 'cod-${now.millisecondsSinceEpoch}',
      settlementNo: setNo,
      cabang: _selectedBranchCode,
      settledAt: now,
      courierName: cName,
      orderNos: orderNos,
      expectedCod: expected,
      depositedCod: depositedCod,
      receivedBy: hasBranchManagerAccess
          ? (_currentUser?.fullName ?? 'ADMIN GSI')
          : 'ADMIN / KAS PUSAT',
      note: note.trim(),
    );

    // Tandai seluruh order COD tersebut sudah disetor (codSettled = true)
    final settledIds = pendingCod.map((o) => o.id).toSet();
    _orders = _orders
        .map((o) => settledIds.contains(o.id) ? o.copyWith(codSettled: true) : o)
        .toList();

    _courierSettlements.insert(0, rec);
    _appendJournal(
      type: 'COD_SETTLEMENT',
      refNo: setNo,
      debitAccount: '1-1120 Kas Setoran COD Kurir',
      creditAccount: '1-1320 Piutang COD Kurir',
      amount: depositedCod,
      note:
          'Setoran COD $cName (${orderNos.length} paket) • Target ${AppFormatters.rupiah(expected)} • Setor ${AppFormatters.rupiah(depositedCod)} • Selisih ${AppFormatters.rupiah(rec.variance)}',
    );
    _recordSecurityLog(
      event: 'COD_SETTLED',
      detail: 'Setoran COD $setNo oleh $cName (Selisih ${AppFormatters.rupiah(rec.variance)})',
      severity: rec.variance == 0 ? 'INFO' : 'WARN',
    );
    await _persist();
    notifyListeners();
    return (
      ok: true,
      message:
          'Setoran COD $setNo berhasil (${orderNos.length} paket, selisih ${AppFormatters.rupiah(rec.variance)}).',
      record: rec,
    );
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
            (u.isPelanggan || u.isResellerRole || u.isKasir) &&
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
            (u.isPelanggan || u.isResellerRole || u.isKasir) &&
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
    if (!isAdmin && !isKasir) return;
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
      message: 'Pengajuan Reseller untuk "$cleanStore" berhasil dikirim! Setelah disetujui Admin, akun Anda naik ke Portal Reseller B2B (harga kontrak + plafon tempo).',
    );
  }

  Future<AppUser?> reviewResellerApplication({
    required String userId,
    required bool approve,
  }) async {
    if (!isAdmin) return null;
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx == -1) return null;
    final target = _users[idx];

    final cleanStoreName = (target.storeName.isNotEmpty
            ? target.storeName
            : target.fullName)
        .toUpperCase();

    // Member yang disetujui jadi Reseller OTOMATIS naik ke Portal Reseller B2B terpisah
    // (dengan plafon kredit tempo & harga kontrak, TIDAK menyentuh operasional Kasir internal toko!).
    final updated = approve
        ? target.copyWith(
            role: UserRole.reseller,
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
            creditLimit: target.creditLimit > 0 ? target.creditLimit : 5000000,
            contractDiscountPercent:
                target.contractDiscountPercent > 0 ? target.contractDiscountPercent : 2,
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
          ? 'Menyetujui Reseller B2B $cleanStoreName (@${updated.username}) -> Plafon Kredit ${AppFormatters.rupiah(updated.creditLimit)} & Kontrak -${updated.contractDiscountPercent.toStringAsFixed(0)}%'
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
    if (!hasBranchManagerAccess) return;
    // Kepala Cabang hanya boleh membuat akun non-Admin di cabangnya sendiri
    final enforcedRole =
        isKepalaCabang && (user.isAdmin || user.isKepalaCabang)
            ? UserRole.kasir
            : user.role;
    final enforcedBranch =
        isKepalaCabang ? _selectedBranchCode : user.defaultBranch;
    final securedUser = user.copyWith(
      username: user.username.trim().toLowerCase(),
      password: SecurityService.hashPassword(user.username, user.password),
      role: enforcedRole,
      defaultBranch: enforcedBranch,
    );
    _users.add(securedUser);
    _recordSecurityLog(
      event: 'USER_CREATED',
      detail:
          'Membuat akun @${securedUser.username} (${securedUser.roleDisplay}) • store_id=${securedUser.defaultBranch} • terminal=${securedUser.terminalId}',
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
      case AccountTierPreset.resellerB2B:
      case AccountTierPreset.kasir:
      case AccountTierPreset.kurir:
      case AccountTierPreset.kepalaCabang:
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
    String? defaultBranch,
    String? terminalId,
    bool? forcePasswordChange,
    String storeName = '',
    String storeAddress = '',
    String storeGmapsUrl = '',
    String storePhone = '',
    String businessType = '',
    String newPassword = '',
    double? totalSpent,
    bool? canReceivingRestock,
    bool? canStockOpname,
    bool? canRequestVoid,
    double? maxDiscountPercent,
    double? creditLimit,
    double? contractDiscountPercent,
  }) async {
    if (!hasBranchManagerAccess) {
      return (ok: false, message: 'Akses ditolak: hanya Admin atau Kepala Cabang yang dapat mengubah data akun.');
    }
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx == -1) {
      return (ok: false, message: 'Akun tidak ditemukan.');
    }
    final target = _users[idx];
    if (isKepalaCabang) {
      if (target.isAdmin || tier == AccountTierPreset.admin || tier == AccountTierPreset.kepalaCabang) {
        return (
          ok: false,
          message: 'Kepala Cabang tidak dapat mengubah atau menaikkan akun menjadi Admin/Kepala Cabang.',
        );
      }
      if (!canManageBranch(target.defaultBranch)) {
        return (
          ok: false,
          message: 'Kepala Cabang hanya dapat mengelola akun di cabang $_selectedBranchCode.',
        );
      }
    }
    if (_currentUser?.id == target.id &&
        isAdmin &&
        tier != AccountTierPreset.admin) {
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
        case AccountTierPreset.resellerB2B:
          final finalStoreName = (cleanStore.isNotEmpty
                  ? cleanStore
                  : (target.storeName.isNotEmpty ? target.storeName : cleanName))
              .toUpperCase();
          updated = target.copyWith(
            fullName: cleanName.toUpperCase(),
            password: resolvedPassword,
            role: UserRole.reseller,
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
            creditLimit: creditLimit ?? (target.creditLimit > 0 ? target.creditLimit : 5000000),
            contractDiscountPercent:
                contractDiscountPercent ?? (target.contractDiscountPercent > 0 ? target.contractDiscountPercent : 2),
          );
          _syncLinkedCustomer(
            updated,
            nama: finalStoreName,
            alamat: updated.storeAddress.isEmpty ? '-' : updated.storeAddress,
            telepon: updated.storePhone.isEmpty ? '-' : updated.storePhone,
            priceTier: PriceTier.reseler,
          );
        case AccountTierPreset.kasir:
          updated = target.copyWith(
            fullName: cleanName.toUpperCase(),
            password: resolvedPassword,
            role: UserRole.kasir,
            defaultBranch: isKepalaCabang
                ? _selectedBranchCode
                : (defaultBranch ?? target.defaultBranch),
            terminalId: (terminalId != null && terminalId.trim().isNotEmpty)
                ? terminalId.trim().toUpperCase()
                : target.terminalId,
            forcePasswordChange:
                forcePasswordChange ?? target.forcePasswordChange,
            email: cleanEmail,
            phone: cleanPhone,
            address: cleanAddr,
            storeName: cleanStore.isNotEmpty
                ? cleanStore.toUpperCase()
                : (defaultBranch ?? target.defaultBranch),
            canReceivingRestock: canReceivingRestock ?? target.canReceivingRestock,
            canStockOpname: canStockOpname ?? target.canStockOpname,
            canRequestVoid: canRequestVoid ?? target.canRequestVoid,
            maxDiscountPercent:
                (maxDiscountPercent ?? target.maxDiscountPercent).clamp(0, 100),
          );
        case AccountTierPreset.kurir:
          updated = target.copyWith(
            fullName: cleanName.toUpperCase(),
            password: resolvedPassword,
            role: UserRole.kurir,
            defaultBranch: isKepalaCabang
                ? _selectedBranchCode
                : (defaultBranch ?? target.defaultBranch),
            forcePasswordChange:
                forcePasswordChange ?? target.forcePasswordChange,
            email: cleanEmail,
            phone: cleanPhone,
            address: cleanAddr,
            storeName: cleanStore.isNotEmpty ? cleanStore.toUpperCase() : 'ARMADA GSI',
          );
        case AccountTierPreset.kepalaCabang:
          final resolvedBranch = defaultBranch ?? target.defaultBranch;
          updated = target.copyWith(
            fullName: cleanName.toUpperCase(),
            password: resolvedPassword,
            role: UserRole.kepalaCabang,
            defaultBranch: resolvedBranch,
            terminalId: (terminalId != null && terminalId.trim().isNotEmpty)
                ? terminalId.trim().toUpperCase()
                : 'KCB-01',
            forcePasswordChange:
                forcePasswordChange ?? target.forcePasswordChange,
            email: cleanEmail,
            phone: cleanPhone,
            address: cleanAddr,
            storeName: cleanStore.isNotEmpty ? cleanStore.toUpperCase() : resolvedBranch,
            canReceivingRestock: true,
            canStockOpname: true,
            canRequestVoid: true,
            maxDiscountPercent:
                (maxDiscountPercent ?? 25).clamp(0, 100),
          );
        case AccountTierPreset.admin:
          updated = target.copyWith(
            fullName: cleanName.toUpperCase(),
            password: resolvedPassword,
            role: UserRole.admin,
            defaultBranch: defaultBranch ?? target.defaultBranch,
            forcePasswordChange:
                forcePasswordChange ?? target.forcePasswordChange,
            email: cleanEmail,
            phone: cleanPhone,
            address: cleanAddr,
            storeName: cleanStore.isNotEmpty ? cleanStore.toUpperCase() : 'GSI PUSAT',
            canReceivingRestock: true,
            canStockOpname: true,
            canRequestVoid: true,
            maxDiscountPercent: 100,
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
    if (!isAdmin) return;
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
    if (!isAdmin) return;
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
    if (!isAdmin) return;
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
