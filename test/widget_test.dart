import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toko_ara_mobile/main.dart';
import 'package:toko_ara_mobile/models/product.dart';
import 'package:toko_ara_mobile/providers/store_provider.dart';
import 'package:toko_ara_mobile/services/rust_pos_engine.dart';
import 'package:toko_ara_mobile/services/security_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('TokoAra Login supports Admin, Kasir, and Pelanggan Berlevel', (
    tester,
  ) async {
    await tester.pumpWidget(const TokoAraApp());
    await tester.pumpAndSettle();

    expect(find.text('TokoAra'), findsOneWidget);
    expect(find.text('Masuk Sebagai'), findsNothing);

    await tester.enterText(find.byKey(const Key('login_username_field')), 'admin');
    await tester.enterText(find.byKey(const Key('login_password_field')), 'admin');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk ke TokoAra'));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard TOKO SEMBAKO'), findsOneWidget);

    await tester.tap(find.text('Kasir'));
    await tester.pumpAndSettle();
    expect(find.text('ABC ALKALINE A3'), findsWidgets);

    await tester.tap(find.text('Barang'));
    await tester.pumpAndSettle();
    expect(find.text('ABC ALKALINE A3'), findsWidgets);
  });

  testWidgets('Pelanggan Reseller sees customer shopping portal with level price', (
    tester,
  ) async {
    await tester.pumpWidget(const TokoAraApp());
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('login_username_field')), 'reseler');
    await tester.enterText(find.byKey(const Key('login_password_field')), 'reseler');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk ke TokoAra'));
    await tester.pumpAndSettle();

    expect(find.text('Member Level RESELER'), findsOneWidget);
    expect(find.text('Belanja'), findsOneWidget);
    expect(find.text('Pesanan Saya'), findsOneWidget);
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
    final tampered = backupJson.replaceFirst('TokoAra', 'TamperedApp').replaceFirst('"ARA-SATU"', '"HACKED"');
    final badRestore = await store2.restoreFromVerifiedBackupJson(tampered);
    expect(badRestore.ok, isFalse);

    final goodRestore = await store2.restoreFromVerifiedBackupJson(backupJson);
    expect(goodRestore.ok, isTrue);

    // 5. Simulate app restart/update -> orders & data persist intact!
    final storeAfterUpdate = StoreProvider();
    await storeAfterUpdate.init();
    expect(
      storeAfterUpdate.orders.any((o) => o.orderNo == ord.orderNo),
      isTrue,
    );
  });
}
