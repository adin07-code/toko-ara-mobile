import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/seed_data.dart';
import '../models/app_user.dart';
import '../models/partner.dart';
import '../models/product.dart';
import '../models/transaction.dart';
import '../services/rust_pos_engine.dart';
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
  static const String _cloudConfigKey = 'toko_ara_cloud_config_v1';
  static const String _sessionUserKey = 'toko_ara_logged_user_v1';
  static const String _themeModeKey = 'toko_ara_dark_mode_v1';

  bool _initialized = false;
  bool get initialized => _initialized;

  bool _isDarkMode = false;
  bool get isDarkMode => _isDarkMode;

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
  String _selectedBranchCode = 'ARA-SATU';
  String _dashboardBranchFilter = 'SEMUA CABANG';
  String _operatorName = 'ADMIN';
  String _selectedSalesName = 'UMUM';
  String _selectedCustomerId = 'cust-a';
  DateTime _posTransactionDate = DateTime.now();
  List<CartItem> _cart = [];

  // Getters
  List<Branch> get branches => List.unmodifiable(_branches);
  List<AppUser> get users => List.unmodifiable(_users);
  List<AttendanceRecord> get attendance => List.unmodifiable(_attendance);
  AppUser? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get isAdmin => _currentUser == null || _currentUser!.isAdmin;
  bool get isKasir => _currentUser?.isKasir ?? false;
  bool get isPelanggan => _currentUser?.isPelanggan ?? false;
  PriceTier get activeCustomerLevel =>
      isPelanggan ? _currentUser!.customerLevel : activeCustomer.priceTier;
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

  Branch get activeBranch => _branches.firstWhere(
        (b) => b.code == _selectedBranchCode,
        orElse: () => _branches.first,
      );

  Customer get activeCustomer => _customers.firstWhere(
        (c) => c.id == _selectedCustomerId,
        orElse: () => _customers.first,
      );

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
    final cloudRaw = prefs.getString(_cloudConfigKey);
    if (cloudRaw != null && cloudRaw.isNotEmpty) {
      try {
        final cfg = jsonDecode(cloudRaw) as Map<String, dynamic>;
        _apiBaseUrl = cfg['apiBaseUrl'] as String? ?? SyncService.defaultApiBaseUrl;
        _apiKey = cfg['apiKey'] as String? ?? SyncService.defaultApiKey;
        _autoSync = cfg['autoSync'] as bool? ?? false;
      } catch (_) {}
    }

    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        _applySnapshotMap(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        _loadSeedData();
      }
    } else {
      _loadSeedData();
    }

    final savedUsername = prefs.getString(_sessionUserKey);
    if (savedUsername != null && savedUsername.isNotEmpty) {
      final matched = _users.where(
        (u) => u.username.toLowerCase() == savedUsername.toLowerCase(),
      );
      if (matched.isNotEmpty) {
        _currentUser = matched.first;
        _operatorName = _currentUser!.username.toUpperCase();
      }
    }

    _initialized = true;
    notifyListeners();
  }

  void _applySnapshotMap(Map<String, dynamic> data) {
    _branches = (data['branches'] as List<dynamic>)
        .map((e) => Branch.fromJson(e as Map<String, dynamic>))
        .toList();
    _users = (data['users'] as List<dynamic>?)
            ?.map((e) => AppUser.fromJson(e as Map<String, dynamic>))
            .toList() ??
        List.of(SeedData.users());
    // Ensure default customer-level accounts exist when migrating older saved state
    for (final seedUser in SeedData.users()) {
      final exists = _users.any(
        (u) => u.username.toLowerCase() == seedUser.username.toLowerCase(),
      );
      if (!exists) {
        _users.add(seedUser);
      }
    }
    _attendance = (data['attendance'] as List<dynamic>?)
            ?.map((e) => AttendanceRecord.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    _products = (data['products'] as List<dynamic>)
        .map((e) => Product.fromJson(e as Map<String, dynamic>))
        .toList();
    _customers = (data['customers'] as List<dynamic>)
        .map((e) => Customer.fromJson(e as Map<String, dynamic>))
        .toList();
    _suppliers = (data['suppliers'] as List<dynamic>)
        .map((e) => Supplier.fromJson(e as Map<String, dynamic>))
        .toList();
    _sales = (data['sales'] as List<dynamic>)
        .map((e) => SaleTransaction.fromJson(e as Map<String, dynamic>))
        .toList();
    _purchases = (data['purchases'] as List<dynamic>)
        .map((e) => PurchaseTransaction.fromJson(e as Map<String, dynamic>))
        .toList();
    _returns = (data['returns'] as List<dynamic>)
        .map((e) => ReturnTransaction.fromJson(e as Map<String, dynamic>))
        .toList();
    _opnames = (data['opnames'] as List<dynamic>)
        .map((e) => StockOpnameRecord.fromJson(e as Map<String, dynamic>))
        .toList();
    _movements = (data['movements'] as List<dynamic>)
        .map((e) => StockMovement.fromJson(e as Map<String, dynamic>))
        .toList();
    _debtPayments = (data['debtPayments'] as List<dynamic>)
        .map((e) => DebtPaymentRecord.fromJson(e as Map<String, dynamic>))
        .toList();
    _orders = (data['orders'] as List<dynamic>)
        .map((e) => CustomerOrder.fromJson(e as Map<String, dynamic>))
        .toList();
    _selectedBranchCode = data['selectedBranchCode'] as String? ?? 'ARA-SATU';
    _operatorName = data['operatorName'] as String? ?? 'ADMIN';
  }

  Map<String, dynamic> _buildSnapshotMap() => {
        'branches': _branches.map((e) => e.toJson()).toList(),
        'users': _users.map((e) => e.toJson()).toList(),
        'attendance': _attendance.map((e) => e.toJson()).toList(),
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
    _attendance = [];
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
    _selectedBranchCode = 'ARA-SATU';
    _dashboardBranchFilter = 'SEMUA CABANG';
    _selectedCustomerId = 'cust-a';
    _selectedSalesName = 'UMUM';
    _posTransactionDate = DateTime.now();
    _cart = [];
  }

  Future<void> resetDemoData() async {
    _loadSeedData();
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final payload = _buildSnapshotMap();
    await prefs.setString(_storageKey, jsonEncode(payload));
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
    final tier = activeCustomer.priceTier;
    // Automatically recalculate cart prices based on customer tier!
    _cart = _cart.map((item) {
      final prodIndex = _products.indexWhere((p) => p.id == item.productId);
      if (prodIndex == -1) return item;
      final prod = _products[prodIndex];
      final unit = prod.units.firstWhere(
        (u) => u.satuan == item.satuan,
        orElse: () => prod.defaultUnit,
      );
      return item.copyWith(hargaSatuan: unit.priceForTier(tier));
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
    final tierPrice = chosenUnit.priceForTier(activeCustomer.priceTier);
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
      hargaSatuan: newUnit.priceForTier(activeCustomer.priceTier),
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
    if (idx != -1) {
      _orders[idx] = _orders[idx].copyWith(status: 'DIPROSES');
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

  // Customer Order Creation
  Future<void> addCustomerOrder({
    required Customer customer,
    required List<CartItem> items,
  }) async {
    final now = DateTime.now();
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
      ),
    );
    await _persist();
    notifyListeners();
  }

  // Authentication, Role & Shift Attendance
  Future<bool> login({
    required String username,
    required String password,
    String? branchCode,
  }) async {
    final u = username.trim().toLowerCase();
    final p = password.trim();
    final matched = _users.where(
      (user) => user.username.toLowerCase() == u && user.password == p,
    );
    if (matched.isEmpty) return false;

    final logged = matched.first;
    _currentUser = logged;
    _operatorName = logged.username.toUpperCase();
    if (branchCode != null && branchCode.isNotEmpty) {
      _selectedBranchCode = branchCode;
    } else {
      _selectedBranchCode = logged.defaultBranch;
    }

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
    await prefs.setString(_sessionUserKey, logged.username);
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

  Future<CustomerOrder> submitCustomerSelfOrder() async {
    final now = DateTime.now();
    final customer = activeCustomer;
    final order = CustomerOrder(
      id: 'ord-${now.millisecondsSinceEpoch}',
      orderNo: AppFormatters.generateInvoice('ORD'),
      date: now,
      cabang: _selectedBranchCode,
      customerId: customer.id,
      customerName:
          '${_currentUser?.fullName ?? customer.nama} (${activeCustomerLevel.label})',
      status: 'PENDING',
      items: List<CartItem>.from(_cart),
    );
    _orders.insert(0, order);
    _cart.clear();
    await _persist();
    notifyListeners();
    return order;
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

  Future<void> addUser(AppUser user) async {
    _users.add(user);
    await _persist();
    notifyListeners();
  }

  Future<void> deleteUser(String userId) async {
    if (_currentUser?.id == userId) return;
    _users.removeWhere((u) => u.id == userId);
    await _persist();
    notifyListeners();
  }
}
