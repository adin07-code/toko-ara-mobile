import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toko_ara_mobile/main.dart';
import 'package:toko_ara_mobile/models/app_user.dart';
import 'package:toko_ara_mobile/providers/store_provider.dart';
import 'package:toko_ara_mobile/services/rust_pos_engine.dart';
import 'package:toko_ara_mobile/services/security_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('GSI Login starts with Admin Master & opens Dashboard/Kasir/Barang', (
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
    expect(find.text('ABC ALKALINE A3'), findsWidgets);

    await tester.tap(find.text('Barang'));
    await tester.pumpAndSettle();
    expect(find.text('ABC ALKALINE A3'), findsWidgets);
  });

  testWidgets('Buyer Registration enters customer portal & logout shows popup', (
    tester,
  ) async {
    await tester.pumpWidget(const TokoAraApp());
    await tester.pumpAndSettle();

    // Register a new buyer account via Login screen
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

    expect(find.text('GSI • Multi-Device'), findsOneWidget);
    expect(find.text('Pembelian Hari Ini'), findsOneWidget);
    expect(find.text('Total Aset Stok'), findsOneWidget);
  });

  test('Only Admin seed exists, strict tiered pricing, spending auto-upgrade, Reseller -> Auto Kasir', () async {
    final store = StoreProvider();
    await store.init();

    // 0. Only Master Admin account exists by default (no demo/kasir/umum/reseler/khusus)
    expect(store.users.length, 1);
    expect(store.users.first.username, 'admin');
    expect(store.users.first.isAdmin, isTrue);

    // Verify strict price hierarchy on prod-1:
    // Pelanggan Biasa > Member Biasa > Bronze > Silver > Gold > Platinum > Reseller (PALING MURAH)
    final prod1 = store.products.firstWhere((p) => p.id == 'prod-1');
    final u = prod1.defaultUnit;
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

    // 2. Request Member -> Admin approves -> Budi becomes Member Biasa (cheaper than Pelanggan Biasa)
    final memberReq = await store.requestMembership(
      email: 'budi@gmail.com',
      phone: '081234567890',
      address: 'Jl. HZ Mustofa No. 12',
    );
    expect(memberReq.ok, isTrue);
    expect(store.currentUser!.memberStatus, MemberStatus.pending);

    await store.logout();
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);
    await store.reviewMemberApplication(userId: budiId, approve: true);

    await store.logout();
    expect(await store.login(username: 'budi', password: 'budi123'), isTrue);
    expect(store.currentUser!.isMember, isTrue);
    expect(store.currentUser!.memberTier, MemberTier.biasa);
    expect(store.priceForCurrentAccount(u), pMBiasa);

    // 3. Budi shops past Rp 500.000 -> auto-upgrades to Member Bronze with cheaper price!
    store.addToCart(prod1, qty: 40); // 40 * pMBiasa > 500.000
    await store.submitCustomerSelfOrder();
    expect(store.currentUser!.totalSpent >= 500000, isTrue);
    expect(store.currentUser!.memberTier, MemberTier.bronze);
    expect(store.priceForCurrentAccount(u), pBronze);

    // 4. Budi applies for Reseller (requires Nama Toko + GMaps)
    final applyRes = await store.submitResellerApplication(
      storeName: 'Warung Budi Makmur',
      storeAddress: 'Jl. HZ Mustofa No. 12',
      storeGmapsUrl: 'https://maps.google.com/?q=-7.327,108.220',
      storePhone: '081234567890',
      businessType: 'Warung Sembako',
    );
    expect(applyRes.ok, isTrue);

    // 5. Admin approves Reseller -> Budi's EXACT account automatically converts to Kasir Reseller with Store Name & CHEAPEST price!
    await store.logout();
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);
    final approved = await store.reviewResellerApplication(
      userId: budiId,
      approve: true,
    );
    expect(approved, isNotNull);
    expect(approved!.username, 'budi');
    expect(approved.role, UserRole.kasir);
    expect(approved.storeName, 'WARUNG BUDI MAKMUR');
    expect(store.users.length, 2); // Only admin + budi (no duplicate kasir_ user!)

    // 6. Budi logs in with same credentials -> now in Kasir Reseller mode with lowest price!
    await store.logout();
    expect(await store.login(username: 'budi', password: 'budi123'), isTrue);
    expect(store.isKasir, isTrue);
    expect(store.currentUser!.storeName, 'WARUNG BUDI MAKMUR');
    expect(store.priceForCurrentAccount(u), pReseller);

    // 7. Buyer #2 (Siti) registers & requests Member -> Kasir Reseller Budi approves -> records Budi's Store!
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
    expect(await store.login(username: 'budi', password: 'budi123'), isTrue);
    await store.reviewMemberApplication(userId: sitiId, approve: true);

    final siti = store.users.firstWhere((x) => x.id == sitiId);
    expect(siti.isMember, isTrue);
    expect(siti.memberApprovedBy, contains('@budi'));
    expect(siti.memberApprovedByStore, 'WARUNG BUDI MAKMUR');

    // 8. Admin (Developer) full control: downgrade Kasir Reseller -> Member -> Buyer, upgrade Member Platinum, & delete!
    await store.logout();
    expect(await store.login(username: 'admin', password: 'admin'), isTrue);

    await store.adminCancelResellerStatus(budiId);
    final budiMember = store.users.firstWhere((x) => x.id == budiId);
    expect(budiMember.role, UserRole.pelanggan);
    expect(budiMember.isMember, isTrue);
    expect(budiMember.isActiveReseller, isFalse);

    await store.adminCancelMemberStatus(budiId);
    final budiBuyer = store.users.firstWhere((x) => x.id == budiId);
    expect(budiBuyer.isMember, isFalse);
    expect(budiBuyer.memberStatus, MemberStatus.none);

    final editRes = await store.adminUpdateUser(
      userId: sitiId,
      fullName: 'Siti Platinum',
      email: 'siti.vip@gmail.com',
      phone: '081999888777',
      address: 'Cirebon Kota',
      tier: AccountTierPreset.memberPlatinum,
    );
    expect(editRes.ok, isTrue);
    final sitiPlat = store.users.firstWhere((x) => x.id == sitiId);
    expect(sitiPlat.memberTier, MemberTier.platinum);
    expect(sitiPlat.totalSpent >= MemberTier.platinum.minSpent, isTrue);

    await store.deleteUser(budiId);
    expect(store.users.any((x) => x.id == budiId), isFalse);
  });

  test('Legacy schema v2 migration strips demo users & legacy Toko Ara/Gudang branches while keeping admin & real users', () async {
    final legacySnapshot = {
      'schemaVersion': 2,
      'selectedBranchCode': 'ARA-SATU',
      'branches': [
        {
          'code': 'ARA-SATU',
          'name': 'TOKO ARA 1',
          'address': 'Jl. RE Martadinata No. 9',
          'phone': '0813',
        },
        {
          'code': 'GUDANG ARA',
          'name': 'GUDANG ARA',
          'address': 'Indihiang',
          'phone': '0813',
        },
      ],
      'users': [
        {
          'id': 'usr-admin',
          'username': 'admin',
          'password': SecurityService.hashPassword('admin', 'admin'),
          'fullName': 'ADMIN GSI',
          'role': 'admin',
          'defaultBranch': 'ARA-SATU',
          'storeName': 'GSI PUSAT',
        },
        {
          'id': 'usr-demo',
          'username': 'demo',
          'password': SecurityService.hashPassword('demo', 'demo'),
          'fullName': 'DEMO ADMIN',
          'role': 'admin',
          'defaultBranch': 'ARA-SATU',
        },
        {
          'id': 'usr-kasir',
          'username': 'kasir',
          'password': SecurityService.hashPassword('kasir', 'kasir'),
          'fullName': 'KASIR GSI',
          'role': 'kasir',
          'defaultBranch': 'ARA-SATU',
        },
        {
          'id': 'usr-pelanggan-umum',
          'username': 'umum',
          'password': SecurityService.hashPassword('umum', 'umum'),
          'fullName': 'PELANGGAN UMUM',
          'role': 'pelanggan',
          'defaultBranch': 'ARA-SATU',
        },
        {
          'id': 'usr-reg-real',
          'username': 'adin07',
          'password': SecurityService.hashPassword('adin07', 'pass1234'),
          'fullName': 'ADIN',
          'role': 'pelanggan',
          'defaultBranch': 'ARA-SATU',
          'isMember': true,
          'memberStatus': 'approved',
        },
      ],
    };
    final raw = jsonEncode(legacySnapshot);
    SharedPreferences.setMockInitialValues({
      'toko_ara_mobile_state_v1': raw,
      'toko_ara_mobile_state_checksum_v1': SecurityService.computeSnapshotChecksum(raw),
    });

    final store = StoreProvider();
    await store.init();
    final usernames = store.users.map((u) => u.username).toSet();
    expect(usernames.contains('admin'), isTrue);
    expect(usernames.contains('adin07'), isTrue);
    expect(usernames.contains('demo'), isFalse);
    expect(usernames.contains('kasir'), isFalse);
    expect(usernames.contains('umum'), isFalse);
    expect(store.branches.length, 1);
    expect(store.branches.first.code, 'GSI PUSAT');
    expect(store.selectedBranchCode, 'GSI PUSAT');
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
    final reg = await store2.registerBuyer(
      fullName: 'Rina',
      phone: '0811111111',
      address: 'Tasikmalaya',
      username: 'rina',
      password: 'rina123',
    );
    expect(reg.ok, isTrue);

    final alkaline = store2.products.firstWhere((p) => p.id == 'prod-1');
    store2.addToCart(alkaline);
    final ord = await store2.submitCustomerSelfOrder();
    expect(store2.orders.first.orderNo, ord.orderNo);

    final backupJson = store2.exportVerifiedBackupJson();
    final tampered = backupJson
        .replaceFirst('"GSI"', '"TamperedApp"')
        .replaceFirst('"GSI PUSAT"', '"HACKED"');
    final badRestore = await store2.restoreFromVerifiedBackupJson(tampered);
    expect(badRestore.ok, isFalse);

    final goodRestore = await store2.restoreFromVerifiedBackupJson(backupJson);
    expect(goodRestore.ok, isTrue);

    final storeAfterUpdate = StoreProvider();
    await storeAfterUpdate.init();
    expect(storeAfterUpdate.isLoggedIn, isFalse);
    expect(
      storeAfterUpdate.orders.any((o) => o.orderNo == ord.orderNo),
      isTrue,
    );
  });
}
