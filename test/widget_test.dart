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

  test('Buyer Register -> Member Approval by Kasir -> Reseller with GMaps -> Auto Kasir Account', () async {
    final store = StoreProvider();
    await store.init();

    // 1. Register new buyer account with email
    final reg = await store.registerBuyer(
      fullName: 'Budi Santoso',
      email: 'budi@gmail.com',
      phone: '081234567890',
      address: 'Jl. HZ Mustofa No. 12',
      username: 'budi',
      password: 'budi123',
    );
    expect(reg.ok, isTrue);
    expect(store.isLoggedIn, isTrue);
    expect(store.isPelanggan, isTrue);
    expect(store.currentUser!.email, 'budi@gmail.com');
    expect(store.currentUser!.isMember, isFalse);

    final budiId = store.currentUser!.id;

    // Update email test
    final emailUpd = await store.updateCurrentUserEmail('budi.toko@gmail.com');
    expect(emailUpd.ok, isTrue);
    expect(store.currentUser!.email, 'budi.toko@gmail.com');

    // Cannot apply reseller before Member is approved
    final earlyReseller = await store.submitResellerApplication(
      storeName: 'Warung Budi',
      storeAddress: 'Jl. HZ Mustofa No. 12',
      storeGmapsUrl: 'https://maps.google.com/?q=Warung+Budi',
      storePhone: '081234567890',
      businessType: 'Warung Sembako',
    );
    expect(earlyReseller.ok, isFalse);

    // 2. Buyer requests Membership -> status is PENDING (must be approved by Admin/Kasir)
    final memberReq = await store.requestMembership(
      email: 'budi.toko@gmail.com',
      phone: '081234567890',
      address: 'Jl. HZ Mustofa No. 12',
    );
    expect(memberReq.ok, isTrue);
    expect(store.currentUser!.isMember, isFalse);
    expect(store.currentUser!.memberStatus, MemberStatus.pending);
    expect(store.pendingMemberApplications.length, 1);

    // 3. Kasir approves Member -> records which Kasir account & store approved it!
    await store.logout();
    expect(await store.login(username: 'kasir', password: 'kasir'), isTrue);
    await store.reviewMemberApplication(userId: budiId, approve: true);

    await store.logout();
    expect(await store.login(username: 'budi', password: 'budi123'), isTrue);
    expect(store.currentUser!.isMember, isTrue);
    expect(store.currentUser!.memberStatus, MemberStatus.approved);
    expect(store.currentUser!.memberNo, isNotNull);
    expect(store.currentUser!.memberApprovedBy, contains('@kasir'));
    expect(store.currentUser!.memberApprovedByStore, 'GSI 1');

    // 4. Submit Reseller application (must include GMaps URL + store name)
    final applyRes = await store.submitResellerApplication(
      storeName: 'Warung Budi Makmur',
      storeAddress: 'Jl. HZ Mustofa No. 12',
      storeGmapsUrl: 'https://maps.google.com/?q=-7.327,108.220',
      storePhone: '081234567890',
      businessType: 'Warung Sembako',
      note: 'Belanja rutin mingguan',
    );
    expect(applyRes.ok, isTrue);
    expect(store.currentUser!.resellerStatus, ResellerStatus.pending);
    expect(store.pendingResellerApplications.length, 1);

    // 5. Admin approves Reseller -> automatically generates Kasir account carrying Reseller's store name!
    await store.logout();
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);
    final createdKasir = await store.reviewResellerApplication(
      userId: budiId,
      approve: true,
    );
    expect(createdKasir, isNotNull);
    expect(createdKasir!.kasirUsername.startsWith('kasir_'), isTrue);

    // 6. Login with the newly generated Reseller Kasir account -> verify store name & member approval attribution!
    await store.logout();
    expect(
      await store.login(
        username: createdKasir.kasirUsername,
        password: createdKasir.kasirPassword,
      ),
      isTrue,
    );
    expect(store.isKasir, isTrue);
    expect(store.currentUser!.storeName, 'WARUNG BUDI MAKMUR');

    // Register buyer #2 (Siti) -> request member -> Reseller's Kasir approves -> Siti records Reseller's Store!
    await store.logout();
    final regSiti = await store.registerBuyer(
      fullName: 'Siti Aminah',
      email: 'siti@gmail.com',
      phone: '081999888777',
      address: 'Cirebon',
      username: 'siti',
      password: 'siti123',
    );
    expect(regSiti.ok, isTrue);
    final sitiId = store.currentUser!.id;
    await store.requestMembership(phone: '081999888777', address: 'Cirebon');

    await store.logout();
    await store.login(
      username: createdKasir.kasirUsername,
      password: createdKasir.kasirPassword,
    );
    await store.reviewMemberApplication(userId: sitiId, approve: true);

    final siti = store.users.firstWhere((u) => u.id == sitiId);
    expect(siti.isMember, isTrue);
    expect(siti.memberApprovedBy, contains(createdKasir.kasirUsername));
    expect(siti.memberApprovedByStore, 'WARUNG BUDI MAKMUR');

    // 7. Admin (Developer) full control: downgrade Reseller -> Member (revokes Kasir), Member -> Buyer, edit & delete!
    await store.logout();
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);

    await store.adminCancelResellerStatus(budiId);
    final budiAsMember = store.users.firstWhere((u) => u.id == budiId);
    expect(budiAsMember.isMember, isTrue);
    expect(budiAsMember.customerLevel, PriceTier.umum);
    expect(budiAsMember.generatedKasirUsername, isEmpty);
    expect(
      store.users.any((u) => u.username == createdKasir.kasirUsername),
      isFalse,
    );

    await store.adminCancelMemberStatus(budiId);
    final budiAsBuyer = store.users.firstWhere((u) => u.id == budiId);
    expect(budiAsBuyer.isMember, isFalse);
    expect(budiAsBuyer.memberStatus, MemberStatus.none);

    final editRes = await store.adminUpdateUser(
      userId: sitiId,
      fullName: 'Siti Updated',
      email: 'siti.baru@gmail.com',
      phone: '081999888777',
      address: 'Cirebon Kota',
      tier: AccountTierPreset.buyer,
      newPassword: 'newpass99',
    );
    expect(editRes.ok, isTrue);
    expect(store.users.firstWhere((u) => u.id == sitiId).isMember, isFalse);

    await store.deleteUser(budiId);
    expect(store.users.any((u) => u.id == budiId), isFalse);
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
