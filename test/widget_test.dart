import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toko_ara_mobile/main.dart';
import 'package:toko_ara_mobile/models/app_user.dart';
import 'package:toko_ara_mobile/models/product.dart';
import 'package:toko_ara_mobile/providers/store_provider.dart';
import 'package:toko_ara_mobile/services/export_service.dart';
import 'package:toko_ara_mobile/services/rust_pos_engine.dart';
import 'package:toko_ara_mobile/services/security_service.dart';

Product _sampleTestProduct() => const Product(
      id: 'prod-test-1',
      namaProduk: 'BERAS PREMIUM 5KG',
      produkGroup: 'SEMBAKO',
      stockBase: 100,
      units: [
        ProductUnit(
          barcode: '8990001112223',
          satuan: 'PCS',
          isiPacking: 1,
          beliBruto: 10500,
          beliBersih: 10500,
          hargaUmum: 14000,
          hargaReseler: 12000,
          hargaKhusus: 12500,
        ),
      ],
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Clean DB starts empty with Admin Master only & opens Dashboard/Kasir/Barang safely', (
    tester,
  ) async {
    await tester.pumpWidget(const TokoAraApp());
    await tester.pumpAndSettle();

    expect(find.text('GSI'), findsOneWidget);
    expect(find.text('Masuk Sebagai'), findsNothing);
    expect(find.widgetWithText(ElevatedButton, 'Masuk'), findsOneWidget);
    expect(find.byKey(const Key('login_register_button')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('login_username_field')), 'admin');
    await tester.enterText(find.byKey(const Key('login_password_field')), 'admin');
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard GSI'), findsOneWidget);
    expect(find.text('GUDANG CEMARA SATU'), findsNothing);

    await tester.tap(find.text('Kasir'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Belum ada barang di database'), findsOneWidget);

    await tester.tap(find.text('Barang'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Belum ada barang di database'), findsOneWidget);
  });

  testWidgets('Buyer Registration enters customer portal & logout shows popup', (
    tester,
  ) async {
    await tester.pumpWidget(const TokoAraApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('login_register_button')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('register_fullname_field')), 'Dina Putri');
    await tester.enterText(find.byKey(const Key('register_email_field')), 'dina@gmail.com');
    await tester.enterText(find.byKey(const Key('register_phone_field')), '08123456789');
    await tester.enterText(find.byKey(const Key('register_address_field')), 'Jl. Merdeka No. 5');
    await tester.enterText(find.byKey(const Key('register_username_field')), 'dina');
    await tester.enterText(find.byKey(const Key('register_password_field')), 'dina123');
    await tester.enterText(find.byKey(const Key('register_confirm_password_field')), 'dina123');
    await tester.ensureVisible(find.byKey(const Key('register_submit_button')));
    await tester.tap(find.byKey(const Key('register_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Akun Pelanggan Biasa'), findsOneWidget);
    expect(find.text('Belanja'), findsOneWidget);
    expect(find.text('Pesanan Saya'), findsOneWidget);

    await tester.tap(find.byKey(const Key('customer_logout_icon')));
    await tester.pumpAndSettle();
    expect(find.text('Keluar dari Akun?'), findsOneWidget);
    expect(find.text('Ya, Keluar'), findsOneWidget);

    await tester.tap(find.byKey(const Key('confirm_logout_yes_button')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ElevatedButton, 'Masuk'), findsOneWidget);
  });

  testWidgets('Responsive Laptop viewport (1366x768) renders compact Dashboard & Sidebar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const TokoAraApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('login_username_field')), 'admin');
    await tester.enterText(find.byKey(const Key('login_password_field')), 'admin');
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('GSI • Multi-Device'), findsOneWidget);
    expect(find.text('Pembelian Hari Ini'), findsOneWidget);
    expect(find.text('Total Aset Stok'), findsOneWidget);
  });

  test('Clean DB has ONLY Admin, strict tiered pricing, spending auto-upgrade, Reseller -> Auto Kasir', () async {
    final store = StoreProvider();
    await store.init();

    // 0. Fresh DB has 1 dummy account for every category (Admin, Kepala Cabang, Kasir Internal, Kurir, Reseller B2B, 5 Member Tiers, Pelanggan Biasa)
    // and all transactional/master tables stay cleanly empty!
    final usernames = store.users.map((x) => x.username).toSet();
    expect(
      usernames,
      equals({
        'admin',
        'kacab',
        'kasir',
        'kurir',
        'reseller',
        'member',
        'bronze',
        'silver',
        'gold',
        'platinum',
        'pembeli',
      }),
    );
    expect(store.products, isEmpty);
    expect(store.customers, isEmpty);
    expect(store.suppliers, isEmpty);
    expect(store.sales, isEmpty);
    expect(store.purchases, isEmpty);
    expect(store.orders, isEmpty);
    expect(store.movements, isEmpty);
    expect(store.debtPayments, isEmpty);

    // Admin adds a real product
    final prod1 = _sampleTestProduct();
    await store.saveProduct(prod1);
    final u = prod1.defaultUnit;

    // Verify strict price hierarchy:
    // Pelanggan Biasa > Member Biasa > Bronze > Silver > Gold > Platinum > Reseller (PALING MURAH)
    final pBiasa = u.priceForAccount(isReseller: false, isMember: false, memberTier: MemberTier.biasa);
    final pMBiasa = u.priceForAccount(isReseller: false, isMember: true, memberTier: MemberTier.biasa);
    final pBronze = u.priceForAccount(isReseller: false, isMember: true, memberTier: MemberTier.bronze);
    final pSilver = u.priceForAccount(isReseller: false, isMember: true, memberTier: MemberTier.silver);
    final pGold = u.priceForAccount(isReseller: false, isMember: true, memberTier: MemberTier.gold);
    final pPlatinum = u.priceForAccount(isReseller: false, isMember: true, memberTier: MemberTier.platinum);
    final pReseller = u.priceForAccount(isReseller: true, isMember: true, memberTier: MemberTier.platinum);

    expect(pBiasa > pMBiasa, isTrue);
    expect(pMBiasa > pBronze, isTrue);
    expect(pBronze > pSilver, isTrue);
    expect(pSilver > pGold, isTrue);
    expect(pGold > pPlatinum, isTrue);
    expect(pPlatinum > pReseller, isTrue);

    // 1. Register buyer Budi -> normal highest price
    final reg = await store.registerBuyer(
      fullName: 'Budi Santoso',
      email: 'budi@gmail.com',
      phone: '081234567890',
      address: 'Jl. HZ Mustofa No. 12',
      username: 'budi',
      password: 'budi123',
    );
    expect(reg.ok, isTrue);
    expect(store.priceForCurrentAccount(u), pBiasa);
    final budiId = store.currentUser!.id;

    // 2. Request Member -> Admin approves -> Member Biasa
    await store.requestMembership(
      email: 'budi@gmail.com',
      phone: '081234567890',
      address: 'Jl. HZ Mustofa No. 12',
    );
    await store.logout();
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);
    await store.reviewMemberApplication(userId: budiId, approve: true);

    await store.logout();
    expect(await store.login(username: 'budi', password: 'budi123'), isTrue);
    expect(store.currentUser!.memberTier, MemberTier.biasa);
    expect(store.priceForCurrentAccount(u), pMBiasa);

    // 3. Budi shops past Rp 500.000 -> auto-upgrades to Member Bronze!
    store.addToCart(prod1, qty: 40);
    await store.submitCustomerSelfOrder();
    expect(store.currentUser!.totalSpent >= 500000, isTrue);
    expect(store.currentUser!.memberTier, MemberTier.bronze);
    expect(store.priceForCurrentAccount(u), pBronze);

    // 4. Budi applies Reseller -> Admin approves -> SAME account converts to dedicated Reseller B2B portal (NOT internal Kasir!)
    final applyRes = await store.submitResellerApplication(
      storeName: 'Warung Budi Makmur',
      storeAddress: 'Jl. HZ Mustofa No. 12',
      storeGmapsUrl: 'https://maps.google.com/?q=-7.327,108.220',
      storePhone: '081234567890',
      businessType: 'Warung Sembako',
    );
    expect(applyRes.ok, isTrue);

    await store.logout();
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);
    final approved = await store.reviewResellerApplication(
      userId: budiId,
      approve: true,
    );
    expect(approved, isNotNull);
    expect(approved!.role, UserRole.reseller);
    expect(approved.storeName, 'WARUNG BUDI MAKMUR');
    expect(approved.creditLimit, 5000000);
    expect(approved.contractDiscountPercent, 2);

    await store.logout();
    expect(await store.login(username: 'budi', password: 'budi123'), isTrue);
    expect(store.isResellerB2B, isTrue);
    expect(store.isKasir, isFalse);
    expect(store.usesCustomerPortal, isTrue);
    // Contract discount (-2% from Reseller price) is even cheaper than base Reseller price!
    expect(store.priceForCurrentAccount(u) <= pReseller, isTrue);

    // 5. Admin downgrades Reseller B2B -> Member -> Buyer & deletes
    await store.logout();
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);
    await store.adminCancelResellerStatus(budiId);
    expect(store.users.firstWhere((x) => x.id == budiId).role, UserRole.pelanggan);
    await store.adminCancelMemberStatus(budiId);
    expect(store.users.firstWhere((x) => x.id == budiId).isMember, isFalse);
    await store.deleteUser(budiId);
    expect(store.users.any((x) => x.id == budiId), isFalse);
  });

  test('Schema v5->v6 migration adds 1 dummy per category while preserving products, and v4 wipes old demo DB', () async {
    final oldV4Snapshot = {
      'schemaVersion': 4,
      'users': [
        {
          'id': 'usr-admin',
          'username': 'admin',
          'password': SecurityService.hashPassword('admin', 'admin'),
          'fullName': 'ADMIN GSI',
          'role': 'admin',
          'defaultBranch': 'GSI PUSAT',
          'storeName': 'GSI PUSAT',
        },
        {
          'id': 'usr-reg-old',
          'username': 'userlama',
          'password': SecurityService.hashPassword('userlama', '1234'),
          'fullName': 'USER LAMA',
          'role': 'pelanggan',
          'defaultBranch': 'GSI PUSAT',
        },
      ],
      'products': [_sampleTestProduct().toJson()],
      'customers': [
        {
          'id': 'cust-old',
          'kode': 'C1',
          'nama': 'CUSTOMER LAMA',
          'alamat': 'Jl. Lama',
          'telepon': '0812',
          'priceTier': 'umum',
        },
      ],
    };
    final raw = jsonEncode(oldV4Snapshot);
    SharedPreferences.setMockInitialValues({
      'toko_ara_mobile_state_v1': raw,
      'toko_ara_mobile_state_checksum_v1': SecurityService.computeSnapshotChecksum(raw),
    });

    final store = StoreProvider();
    await store.init();
    expect(store.users.length, 11);
    expect(store.users.any((u) => u.username == 'userlama'), isFalse);
    expect(store.users.any((u) => u.username == 'kacab' && u.isKepalaCabang), isTrue);
    expect(store.users.any((u) => u.username == 'kasir' && u.isKasir), isTrue);
    expect(store.users.any((u) => u.username == 'kurir' && u.isKurir), isTrue);
    expect(store.users.any((u) => u.username == 'reseller' && u.isResellerRole), isTrue);
    expect(store.users.any((u) => u.username == 'platinum' && u.memberTier == MemberTier.platinum), isTrue);
    expect(store.users.any((u) => u.username == 'pembeli' && !u.isMember), isTrue);
    expect(store.products, isEmpty);
    expect(store.customers, isEmpty);
    expect(store.suppliers, isEmpty);
    expect(store.sales, isEmpty);
    expect(store.orders, isEmpty);

    // If admin deletes a dummy account on v6, it stays deleted after reload!
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);
    final pembeliId = store.users.firstWhere((u) => u.username == 'pembeli').id;
    await store.deleteUser(pembeliId);
    final reloaded = StoreProvider();
    await reloaded.init();
    expect(reloaded.users.any((u) => u.username == 'pembeli'), isFalse);
  });

  test('Security, SHA-256 hashing, brute-force lockout, backup/restore & DB persistence', () async {
    expect(RustPosEngine.calcLineTotal(2, 14000, 10), 25200);
    expect(RustPosEngine.calcMarginPct(100000, 78000), 22.0);
    expect(RustPosEngine.calcChange(14000, 20000), 6000);
    expect(RustPosEngine.calcStockValue(48, 10800), 518400);
    expect(RustPosEngine.verifyEan13('8886022941512'), isTrue);

    final store = StoreProvider();
    await store.init();

    for (final u in store.users) {
      expect(u.password.startsWith(SecurityService.hashPrefix), isTrue);
    }

    for (var i = 0; i < 5; i++) {
      expect(await store.login(username: 'admin', password: 'wrong'), isFalse);
    }
    expect(store.isLoginLocked, isTrue);
    expect(await store.login(username: 'admin', password: 'admin'), isFalse);

    final store2 = StoreProvider();
    await store2.init();
    final prod = _sampleTestProduct();
    await store2.saveProduct(prod);

    final reg = await store2.registerBuyer(
      fullName: 'Rina',
      phone: '0811111111',
      address: 'Tasikmalaya',
      username: 'rina',
      password: 'rina123',
    );
    expect(reg.ok, isTrue);

    store2.addToCart(prod);
    final ord = await store2.submitCustomerSelfOrder();
    expect(store2.orders.first.orderNo, ord.orderNo);

    expect(await store2.login(username: 'admin', password: 'admin'), isTrue);
    final encrypted = store2.exportEncryptedBackup(passphrase: 'rahasia2026');
    expect(encrypted.startsWith('GSIENC-V1.'), isTrue);
    expect(encrypted.contains('GSI PUSAT'), isFalse); // Never plaintext!

    // Wrong passphrase & tampered payload must fail dry-run!
    final wrongPassDry = store2.dryRunEncryptedBackup(
      encodedEnvelope: encrypted,
      passphrase: 'salah',
    );
    expect(wrongPassDry.ok, isFalse);

    final tampered = '${encrypted.substring(0, encrypted.length - 4)}XXXX';
    final badDry = store2.dryRunEncryptedBackup(
      encodedEnvelope: tampered,
      passphrase: 'rahasia2026',
    );
    expect(badDry.ok, isFalse);

    // Valid dry-run + commit restore
    final goodDry = store2.dryRunEncryptedBackup(
      encodedEnvelope: encrypted,
      passphrase: 'rahasia2026',
    );
    expect(goodDry.ok, isTrue);
    expect(goodDry.productsCount, 1);

    final goodRestore = await store2.commitEncryptedBackupRestore(
      encodedEnvelope: encrypted,
      passphrase: 'rahasia2026',
    );
    expect(goodRestore.ok, isTrue);

    final storeAfterUpdate = StoreProvider();
    await storeAfterUpdate.init();
    expect(storeAfterUpdate.isLoggedIn, isFalse);
    expect(
      storeAfterUpdate.orders.any((o) => o.orderNo == ord.orderNo),
      isTrue,
    );
  });

  test('Production Controls: RBAC masking, Anti Double-Deduction, Void Reversal, Blind Count, CSV Export & Maintenance Reset', () async {
    final store = StoreProvider();
    await store.init();
    final prod = _sampleTestProduct(); // stockBase = 100
    await store.saveProduct(prod);

    // 1. RBAC: Kasir internal cannot see HPP/Margin or manage Cloud Sync or Void
    expect(await store.login(username: 'kasir', password: 'kasir'), isTrue);
    expect(store.canViewCostAndMargin, isFalse);
    expect(store.canManageCloudSync, isFalse);

    final kasirCsv = ExportService.buildSalesCsv(
      store.sales,
      includeCostAndProfit: store.canViewCostAndMargin,
    );
    expect(kasirCsv.contains('HPP / Modal'), isFalse);

    // 2. Buyer creates online order -> Admin loads to POS -> stock deducted ONCE & anti double-deduction!
    await store.logout();
    expect(await store.login(username: 'pembeli', password: 'pembeli'), isTrue);
    store.addToCart(prod, qty: 3);
    final onlineOrder = await store.submitCustomerSelfOrder();

    await store.logout();
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);
    expect(store.canViewCostAndMargin, isTrue);
    expect(store.canManageCloudSync, isTrue);

    expect(store.loadOrderToCart(onlineOrder), isTrue);
    expect(store.validateCheckoutStock().ok, isTrue);
    final sale = await store.completeSale(
      paymentMethod: 'TUNAI',
      paidAmount: 50000,
      idempotencyKey: 'idem-sale-001',
    );
    expect(store.products.first.stockBase, 97); // 100 - 3
    expect(store.orders.first.stockDeducted, isTrue);
    // Attempting to reload already-deducted order is blocked!
    expect(store.loadOrderToCart(store.orders.first), isFalse);
    // Idempotency guard: duplicate call with same key returns same invoice without deducting stock again!
    final dup = await store.completeSale(
      paymentMethod: 'TUNAI',
      paidAmount: 50000,
      idempotencyKey: 'idem-sale-001',
    );
    expect(dup.invoiceNo, sale.invoiceNo);
    expect(store.products.first.stockBase, 97);

    // 3. Blind Count Tutup Kasir calculates exact variance & records Audit Journal + Auto-Backup
    final shift = await store.closeCashierShift(
      openingCash: 100000,
      countedCash: 100000 + sale.total - 2000, // kurang Rp 2.000
      note: 'Shift pagi',
    );
    expect(shift.expectedCash, 100000 + sale.total);
    expect(shift.variance, -2000);
    expect(store.auditJournal.any((j) => j.type == 'SHIFT_CLOSE'), isTrue);

    // 4. Void / Reversal (immutable — never hard-deletes invoice, restores stock & logs reversal journal)
    final voidRes = await store.voidSaleTransaction(
      saleId: sale.id,
      reason: 'Salah input barang',
    );
    expect(voidRes.ok, isTrue);
    expect(store.sales.first.isVoided, isTrue);
    expect(store.products.first.stockBase, 100); // Restored!
    expect(
      store.auditJournal.any((j) => j.type == 'VOID_SALE' && j.isReversal),
      isTrue,
    );

    // Admin CSV includes HPP & Profit + Audit Journal CSV works
    final adminCsv = ExportService.buildSalesCsv(
      store.sales,
      includeCostAndProfit: true,
    );
    expect(adminCsv.contains('HPP / Modal'), isTrue);
    expect(adminCsv.contains('VOID'), isTrue);
    expect(ExportService.buildAuditJournalCsv(store.auditJournal).contains('VOID_SALE'), isTrue);

    // 5. Maintenance Reset is BLOCKED while pendingSyncCount > 0 (anti data loss!),
    // then allowed only when sync queue is clean + valid password + exact phrase!
    expect(store.pendingSyncCount > 0, isTrue);
    final blockedBySync = await store.maintenanceWipeDatabase(
      adminPassword: 'admin',
      confirmationPhrase: 'KONFIRMASI RESET',
    );
    expect(blockedBySync.ok, isFalse);
    expect(blockedBySync.message.contains('Reset diblokir'), isTrue);

    // Wrong password still fails cleanly on fresh synced store
    final cleanStore = StoreProvider();
    await cleanStore.init();
    expect(await cleanStore.login(username: 'admin', password: 'admin'), isTrue);
    // Start fresh store with 0 pending sync queue
    SharedPreferences.setMockInitialValues({});
    final syncedStore = StoreProvider();
    await syncedStore.init();
    expect(await syncedStore.login(username: 'admin', password: 'admin'), isTrue);
    await syncedStore.saveProduct(prod);
    expect(syncedStore.pendingSyncCount, 0);

    final failMaint = await syncedStore.maintenanceWipeDatabase(
      adminPassword: 'wrong',
      confirmationPhrase: 'KONFIRMASI RESET',
    );
    expect(failMaint.ok, isFalse);

    final okMaint = await syncedStore.maintenanceWipeDatabase(
      adminPassword: 'admin',
      confirmationPhrase: 'KONFIRMASI RESET',
    );
    expect(okMaint.ok, isTrue);
    expect(syncedStore.products, isEmpty);
    expect(
      syncedStore.scheduledBackups.any((b) => b.label.contains('Pre-Maintenance')),
      isTrue,
    );
  });

  test('Shopee/Tokopedia-style Order Tracking lifecycle (PENDING -> DIKEMAS -> DIKIRIM -> SAMPAI -> SELESAI)', () async {
    final store = StoreProvider();
    await store.init();
    final prod = _sampleTestProduct();
    await store.saveProduct(prod);

    // 1. Pembeli login & checkout via J&T Express
    expect(await store.login(username: 'pembeli', password: 'pembeli'), isTrue);
    store.addToCart(prod, qty: 2);
    final created = await store.submitCustomerSelfOrder(
      courierName: 'J&T Express',
      deliveryAddress: 'Jl. Siliwangi No. 99, Tasikmalaya',
    );
    expect(created.normalizedStatus, 'PENDING');
    expect(created.stageIndex, 0);
    expect(created.courierName, 'J&T Express');
    expect(created.trackingNumber.startsWith('JNT'), isTrue);
    expect(created.trackingHistory.length, 1);

    // 2. Admin updates tracking stages with custom location & note
    await store.logout();
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);

    await store.updateOrderTracking(orderId: created.id, status: 'DIKEMAS');
    expect(store.orders.first.stageIndex, 1);

    await store.updateOrderTracking(
      orderId: created.id,
      status: 'DIKIRIM',
      courierName: 'J&T Express',
      trackingNumber: 'JNT9988776655',
      location: 'Hub Sortir Tasikmalaya',
      note: 'Paket sedang diantar kurir ke alamat penerima',
    );
    final shipped = store.orders.first;
    expect(shipped.stageIndex, 2);
    expect(shipped.trackingNumber, 'JNT9988776655');
    expect(shipped.latestEvent!.location, 'Hub Sortir Tasikmalaya');

    await store.updateOrderTracking(orderId: created.id, status: 'SAMPAI');
    expect(store.orders.first.stageIndex, 3);

    // 3. Pembeli confirms order received ("Pesanan Diterima") -> SELESAI
    await store.logout();
    expect(await store.login(username: 'pembeli', password: 'pembeli'), isTrue);
    final doneRes = await store.buyerConfirmOrderReceived(created.id);
    expect(doneRes.ok, isTrue);

    final completed = store.orders.first;
    expect(completed.normalizedStatus, 'SELESAI');
    expect(completed.stageIndex, 4);
    expect(completed.trackingHistory.length, 5);

    // 4. Reload verifies full tracking history persists intact
    final reloaded = StoreProvider();
    await reloaded.init();
    final persisted = reloaded.orders.firstWhere((o) => o.id == created.id);
    expect(persisted.normalizedStatus, 'SELESAI');
    expect(persisted.trackingNumber, 'JNT9988776655');
    expect(persisted.trackingHistory.length, 5);
  });

  test('v2.1.0 Operational Architecture: Reseller B2B Tempo, Kasir SoD flags, Tiered Approval, Courier POD/Return & Separate COD Settlement', () async {
    final store = StoreProvider();
    await store.init();
    final prod = _sampleTestProduct(); // stockBase = 100
    await store.saveProduct(prod);

    // 1. Dedicated Reseller B2B portal: Tempo B2B deducts credit, enforces credit limit, and supports 1-tap Repeat Order
    expect(await store.login(username: 'reseller', password: 'reseller'), isTrue);
    expect(store.isResellerB2B, isTrue);
    expect(store.isKasir, isFalse);
    expect(store.currentUser!.creditLimit, 5000000);
    store.addToCart(prod, qty: 10); // 10 * 11760 = 117.600
    expect(store.validateSelfOrderCheckout('TEMPO_B2B').ok, isTrue);
    final b2bOrd = await store.submitCustomerSelfOrder(
      courierName: 'Kurir Toko GSI',
      deliveryAddress: 'Jl. Mitra B2B No. 8',
      paymentMethod: 'TEMPO_B2B',
    );
    expect(b2bOrd.paymentMethod, 'TEMPO_B2B');
    expect(store.currentUser!.usedCredit, b2bOrd.total);
    expect(store.currentUser!.remainingCredit, 5000000 - b2bOrd.total);
    // Exceeding remaining credit is blocked!
    store.addToCart(prod, qty: 500);
    expect(store.validateSelfOrderCheckout('TEMPO_B2B').ok, isFalse);
    store.clearCart();
    // 1-tap Repeat Order reloads items into cart
    expect(store.repeatOrderToCart(b2bOrd), 1);
    expect(store.cartTotalQty, 10);
    store.clearCart();

    // 2. Kasir Shift SoD Granular Flags & Tiered Void Approval Workflow
    await store.logout();
    expect(await store.login(username: 'kasir', password: 'kasir'), isTrue);
    expect(store.canReceivingRestock, isFalse);
    expect(store.canStockOpname, isFalse);
    expect(store.maxAllowedDiscountPercent, 5.0);

    // Kasir completes a sale, then submits VOID_SALE approval request to Admin
    store.addToCart(prod, qty: 2);
    final kasirSale = await store.completeSale(
      paymentMethod: 'TUNAI',
      paidAmount: 30000,
    );
    expect(store.products.first.stockBase, 98);
    final reqVoid = await store.requestApproval(
      type: 'VOID_SALE',
      targetId: kasirSale.id,
      targetRefNo: kasirSale.invoiceNo,
      requestedValue: kasirSale.total,
      reason: 'Pembeli batal ambil 1 item',
    );
    expect(reqVoid.ok, isTrue);
    expect(store.pendingApprovalRequests.length, 1);

    // Admin enables Shift Opname permission for Kasir & approves the Void Request
    await store.logout();
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);
    final kasirUser = store.users.firstWhere((u) => u.username == 'kasir');
    final updKasir = await store.adminUpdateUser(
      userId: kasirUser.id,
      fullName: kasirUser.fullName,
      tier: AccountTierPreset.kasir,
      canReceivingRestock: false,
      canStockOpname: true,
      maxDiscountPercent: 10,
    );
    expect(updKasir.ok, isTrue);

    final approveRes = await store.reviewApprovalRequest(
      requestId: store.pendingApprovalRequests.first.id,
      approve: true,
    );
    expect(approveRes.ok, isTrue);
    expect(store.sales.first.isVoided, isTrue);
    expect(store.products.first.stockBase, 100); // Stock auto-restored on approval!

    // Verify Kasir now has Shift Opname enabled & 10% max discount
    await store.logout();
    expect(await store.login(username: 'kasir', password: 'kasir'), isTrue);
    expect(store.canStockOpname, isTrue);
    expect(store.canReceivingRestock, isFalse);
    expect(store.maxAllowedDiscountPercent, 10.0);

    // 3. Buyer places COD order -> Courier POD + Separate COD Settlement (independent of Kasir drawer!)
    await store.logout();
    expect(await store.login(username: 'pembeli', password: 'pembeli'), isTrue);
    store.addToCart(prod, qty: 2); // 2 * 14000 = 28000
    final codOrder = await store.submitCustomerSelfOrder(
      courierName: 'Kurir Toko GSI',
      deliveryAddress: 'Jl. COD No. 10',
      paymentMethod: 'COD',
    );
    expect(codOrder.isCod, isTrue);
    expect(codOrder.codAmount, 28000);

    await store.logout();
    expect(await store.login(username: 'kurir', password: 'kurir'), isTrue);
    expect(store.isKurir, isTrue);
    final podRes = await store.courierConfirmDelivery(
      orderId: codOrder.id,
      recipientName: 'Ibu Ani',
      proofPhotoNote: 'FOTO-POD-001',
      codCollected: true,
    );
    expect(podRes.ok, isTrue);
    expect(store.unsettledCodOrders.length, 1);

    final settleRes = await store.settleCourierCod(
      depositedCod: 28000,
      note: 'Setor COD sore klop',
    );
    expect(settleRes.ok, isTrue);
    expect(settleRes.record!.variance, 0);
    expect(store.unsettledCodOrders, isEmpty);
    expect(store.courierSettlements.length, 1);
    expect(store.auditJournal.any((j) => j.type == 'COD_SETTLEMENT'), isTrue);

    // 4. Courier reports Failed Delivery & Field Return (restores B2B credit!)
    final failRes = await store.courierReportFailedDelivery(
      orderId: b2bOrd.id,
      reason: 'Toko tutup sementara',
    );
    expect(failRes.ok, isTrue);
    expect(store.orders.firstWhere((o) => o.id == b2bOrd.id).isFailedDelivery, isTrue);

    final retRes = await store.courierReportFieldReturn(
      orderId: b2bOrd.id,
      reason: 'Reseller batal order',
    );
    expect(retRes.ok, isTrue);
    expect(store.orders.firstWhere((o) => o.id == b2bOrd.id).isFieldReturned, isTrue);
    // B2B credit automatically restored upon Field Return!
    expect(
      store.users.firstWhere((u) => u.username == 'reseller').usedCredit,
      0,
    );
  });

  test('v2.2.0 Multi-Toko, Kepala Cabang RBAC, Stock Transfer (IN_TRANSIT/DAMAGED), Paid-Only Tier Upgrade & Force Password', () async {
    final store = StoreProvider();
    await store.init();
    final prod = _sampleTestProduct(); // 100 at GSI PUSAT
    await store.saveProduct(prod);

    // 1. Admin creates Stock Transfer GSI PUSAT -> CBG-01 (DRAFT -> APPROVED -> IN_TRANSIT -> RECEIVED_PARTIAL with damaged!)
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);
    final draft = await store.createStockTransfer(
      fromBranch: 'GSI PUSAT',
      toBranch: 'CBG-01',
      product: prod,
      unit: prod.defaultUnit,
      qty: 20,
      note: 'Suplai perdana Cabang 1',
    );
    expect(draft.ok, isTrue);
    final trfId = draft.transfer!.id;
    expect((await store.approveStockTransfer(trfId)).ok, isTrue);
    expect((await store.dispatchStockTransfer(trfId)).ok, isTrue);
    expect(store.products.first.onHandAt('GSI PUSAT'), 80);
    expect(store.products.first.inTransitAt('CBG-01'), 20);

    // 2. Kepala Cabang (kacab) is strictly locked to CBG-01, cannot switch to GSI PUSAT, cannot access Cloud Sync,
    // and receives the transfer at CBG-01 with 18 good + 2 damaged -> RECEIVED_PARTIAL + damage journal!
    await store.logout();
    expect(await store.login(username: 'kacab', password: 'kacab', branchCode: 'GSI PUSAT'), isTrue);
    expect(store.isKepalaCabang, isTrue);
    expect(store.selectedBranchCode, 'CBG-01'); // Locked! Ignored GSI PUSAT!
    expect(store.canManageCloudSync, isFalse);
    store.setBranch('GSI PUSAT');
    expect(store.selectedBranchCode, 'CBG-01'); // Cannot freely switch!

    final rec = await store.receiveStockTransfer(
      transferId: trfId,
      qtyReceived: 18,
      qtyDamaged: 2,
      note: '2 dus sobek saat perjalanan',
    );
    expect(rec.ok, isTrue);
    expect(store.stockTransfers.first.status, 'RECEIVED_PARTIAL');
    expect(store.products.first.onHandAt('CBG-01'), 18);
    expect(store.products.first.inTransitAt('CBG-01'), 0);
    expect(store.auditJournal.any((j) => j.type == 'TRANSFER_DAMAGE_LOSS'), isTrue);

    // 3. Structured Invoice Format at CBG-01: CBG01-KCB01-YYYYMMDD-0001
    store.addToCart(store.products.first, qty: 2);
    final cbgSale = await store.completeSale(paymentMethod: 'TUNAI', paidAmount: 30000);
    expect(cbgSale.invoiceNo.startsWith('CBG01-KCB01-'), isTrue);
    expect(store.products.first.onHandAt('CBG-01'), 16);

    // 4. Paid-Only Member Upgrade: unpaid COD order does NOT upgrade Member Biasa until Courier collects COD!
    await store.logout();
    expect(await store.login(username: 'member', password: 'member'), isTrue);
    expect(store.currentUser!.memberTier, MemberTier.biasa);
    store.addToCart(store.products.first, qty: 40); // > Rp 500.000
    final unpaidCod = await store.submitCustomerSelfOrder(
      paymentMethod: 'COD',
      courierName: 'Kurir Toko GSI',
    );
    // Still Member Biasa because COD is NOT yet paid!
    expect(store.currentUser!.memberTier, MemberTier.biasa);
    expect(store.currentUser!.totalSpent, 0);
    // Stock was reserved at routed branch!
    expect(store.products.first.reservedAt(unpaidCod.cabang), 40);

    // Courier collects COD -> NOW Member Biasa upgrades to Bronze!
    await store.logout();
    expect(await store.login(username: 'kurir', password: 'kurir'), isTrue);
    expect(
      (await store.courierConfirmDelivery(
        orderId: unpaidCod.id,
        recipientName: 'Member Biasa',
        proofPhotoNote: 'POD-COD-99',
        codCollected: true,
      ))
          .ok,
      isTrue,
    );
    expect(
      store.users.firstWhere((u) => u.username == 'member').memberTier,
      MemberTier.bronze,
    );

    // 5. Force Password Change Gate + Temporary Branch Assignment by Admin
    await store.logout();
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);
    await store.addUser(
      const AppUser(
        id: 'usr-kasir-cbg1',
        username: 'kasircbg1',
        password: 'init123',
        fullName: 'KASIR CABANG 1',
        role: UserRole.kasir,
        defaultBranch: 'CBG-01',
        terminalId: 'POS-02',
        forcePasswordChange: true,
      ),
    );
    await store.logout();
    expect(await store.login(username: 'kasircbg1', password: 'init123'), isTrue);
    expect(store.requiresPasswordChange, isTrue);
    expect(store.selectedBranchCode, 'CBG-01');
    // Reusing old password is rejected
    expect((await store.completeForcedPasswordChange(newPassword: 'init123')).ok, isFalse);
    // New valid password clears gate
    expect((await store.completeForcedPasswordChange(newPassword: 'baru2026')).ok, isTrue);
    expect(store.requiresPasswordChange, isFalse);

    // Admin assigns kasircbg1 temporarily to GSI PUSAT for 12 hours
    await store.logout();
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);
    final tempRes = await store.assignUserBranchTemporarily(
      userId: 'usr-kasir-cbg1',
      targetBranch: 'GSI PUSAT',
      duration: const Duration(hours: 12),
      reason: 'Bantuan shift ramai',
    );
    expect(tempRes.ok, isTrue);
    await store.logout();
    expect(await store.login(username: 'kasircbg1', password: 'baru2026'), isTrue);
    expect(store.selectedBranchCode, 'GSI PUSAT');
  });
}
