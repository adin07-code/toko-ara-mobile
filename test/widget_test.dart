import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toko_ara_mobile/main.dart';
import 'package:toko_ara_mobile/models/app_user.dart';
import 'package:toko_ara_mobile/models/product.dart';
import 'package:toko_ara_mobile/providers/store_provider.dart';
import 'package:toko_ara_mobile/services/rust_pos_engine.dart';
import 'package:toko_ara_mobile/services/security_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('GSI Login supports Admin, Kasir, and Pelanggan Berlevel', (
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

    expect(find.text('Dashboard TOKO SEMBAKO'), findsOneWidget);

    await tester.tap(find.text('Kasir'));
    await tester.pumpAndSettle();
    expect(find.text('ABC ALKALINE A3'), findsWidgets);

    await tester.tap(find.text('Barang'));
    await tester.pumpAndSettle();
    expect(find.text('ABC ALKALINE A3'), findsWidgets);
  });

  testWidgets('Pelanggan Reseller sees customer portal & logout shows popup', (
    tester,
  ) async {
    await tester.pumpWidget(const TokoAraApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('login_username_field')), 'reseler');
    await tester.enterText(find.byKey(const Key('login_password_field')), 'reseler');
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Member Level RESELER'), findsOneWidget);
    expect(find.text('Belanja'), findsOneWidget);
    expect(find.text('Pesanan Saya'), findsOneWidget);

    // Tap logout icon -> confirmation popup must appear!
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

    // Sidebar visible on laptop instead of stretched bottom bar
    expect(find.text('GSI • Multi-Device'), findsOneWidget);
    // KPI cards must be compact (all 6 titles visible, not stretched off screen)
    expect(find.text('Pembelian Hari Ini'), findsOneWidget);
    expect(find.text('Total Aset Stok'), findsOneWidget);
  });

  test('Buyer Register -> Join Member -> Apply Reseller -> Admin Approval flow', () async {
    final store = StoreProvider();
    await store.init();

    // 1. Register new buyer account with email
    final reg = await store.registerBuyer(
      fullName: 'Budi Santoso',
      email: 'budi@gmail.com',
      phone: '081234567890',
      address: 'Jl. HZ Mustofa No. 12, Tasikmalaya',
      username: 'budi',
      password: 'budi123',
    );
    expect(reg.ok, isTrue);
    expect(store.isLoggedIn, isTrue);
    expect(store.isPelanggan, isTrue);
    expect(store.currentUser!.email, 'budi@gmail.com');
    expect(store.currentUser!.isMember, isFalse);

    // Update email test
    final emailUpd = await store.updateCurrentUserEmail('budi.toko@gmail.com');
    expect(emailUpd.ok, isTrue);
    expect(store.currentUser!.email, 'budi.toko@gmail.com');

    // Cannot apply reseller before becoming Member
    final earlyReseller = await store.submitResellerApplication(
      storeName: 'Warung Budi',
      storeAddress: 'Jl. HZ Mustofa No. 12',
      storePhone: '081234567890',
      businessType: 'Warung Sembako',
    );
    expect(earlyReseller.ok, isFalse);

    // 2. Activate Membership inside buyer account
    final memberRes = await store.activateMembership(
      phone: '081234567890',
      address: 'Jl. HZ Mustofa No. 12, Tasikmalaya',
    );
    expect(memberRes.ok, isTrue);
    expect(store.currentUser!.isMember, isTrue);
    expect(store.currentUser!.memberNo, isNotNull);

    // 3. Submit Reseller application (nama toko, alamat, jenis usaha, no WA)
    final applyRes = await store.submitResellerApplication(
      storeName: 'Warung Budi Makmur',
      storeAddress: 'Jl. HZ Mustofa No. 12, Tasikmalaya',
      storePhone: '081234567890',
      businessType: 'Warung Sembako',
      note: 'Belanja rutin mingguan',
    );
    expect(applyRes.ok, isTrue);
    expect(store.currentUser!.resellerStatus, ResellerStatus.pending);
    expect(store.pendingResellerApplications.length, 1);

    // 4. Admin approves reseller -> buyer level upgrades to RESELER
    final budiId = store.currentUser!.id;
    await store.reviewResellerApplication(userId: budiId, approve: true);
    expect(store.currentUser!.customerLevel, PriceTier.reseler);
    expect(store.currentUser!.resellerStatus, ResellerStatus.approved);
    expect(store.activeCustomer.priceTier, PriceTier.reseler);
  });

  test('Security, SHA-256 hashing, brute-force lockout, backup/restore & DB persistence', () async {
    // 1. Rust Engine checks
    expect(RustPosEngine.calcLineTotal(2, 14000, 10), 25200);
    expect(RustPosEngine.calcMarginPct(100000, 78000), 22.0);
    expect(RustPosEngine.calcChange(14000, 20000), 6000);
    expect(RustPosEngine.calcStockValue(48, 10800), 518400);
    expect(RustPosEngine.verifyEan13('8886022941512'), isTrue);

    final store = StoreProvider();
    await store.init();

    // 2. All user passwords are automatically hashed with Salted SHA-256
    for (final u in store.users) {
      expect(u.password.startsWith(SecurityService.hashPrefix), isTrue);
    }

    // 3. Brute-force protection locks after 5 consecutive failures
    for (var i = 0; i < 5; i++) {
      expect(await store.login(username: 'admin', password: 'wrong'), isFalse);
    }
    expect(store.isLoginLocked, isTrue);
    expect(await store.login(username: 'admin', password: 'admin'), isFalse);

    // 4. Fresh session login + verified backup & tamper rejection
    final store2 = StoreProvider();
    await store2.init();
    expect(await store2.login(username: 'khusus', password: 'khusus'), isTrue);
    expect(store2.isPelanggan, isTrue);
    expect(store2.activeCustomerLevel, PriceTier.khusus);

    final alkaline = store2.products.firstWhere((p) => p.id == 'prod-1');
    store2.addToCart(alkaline);
    expect(store2.cartTotal, 12500);
    final ord = await store2.submitCustomerSelfOrder();
    expect(store2.orders.first.orderNo, ord.orderNo);

    // Verified backup export & restore
    final backupJson = store2.exportVerifiedBackupJson();
    final tampered = backupJson.replaceFirst('"GSI"', '"TamperedApp"').replaceFirst('"ARA-SATU"', '"HACKED"');
    final badRestore = await store2.restoreFromVerifiedBackupJson(tampered);
    expect(badRestore.ok, isFalse);

    final goodRestore = await store2.restoreFromVerifiedBackupJson(backupJson);
    expect(goodRestore.ok, isTrue);

    // 5. Simulate app restart/update -> orders & data persist intact, and login is required again!
    final storeAfterUpdate = StoreProvider();
    await storeAfterUpdate.init();
    expect(storeAfterUpdate.isLoggedIn, isFalse);
    expect(
      storeAfterUpdate.orders.any((o) => o.orderNo == ord.orderNo),
      isTrue,
    );
  });
}
