import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toko_ara_mobile/main.dart';
import 'package:toko_ara_mobile/providers/store_provider.dart';
import 'package:toko_ara_mobile/services/rust_pos_engine.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('LoginScreen logs in as admin and navigates Dashboard -> Kasir -> Produk', (
    tester,
  ) async {
    await tester.pumpWidget(const TokoAraApp());
    await tester.pumpAndSettle();

    expect(find.text('GRIYA SARANA INFORMATIKA'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);

    await tester.tap(find.text('admin / admin'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard TOKO SEMBAKO'), findsOneWidget);
    expect(find.text('Penjualan Hari Ini'), findsWidgets);

    await tester.tap(find.text('Kasir'));
    await tester.pumpAndSettle();
    expect(find.text('ABC ALKALINE A3'), findsWidgets);

    await tester.tap(find.text('Barang'));
    await tester.pumpAndSettle();
    expect(find.text('ABC ALKALINE A3'), findsWidgets);
  });

  test('RustPosEngine & StoreProvider handle calculations, EAN-13, login & checkout', () async {
    expect(RustPosEngine.calcLineTotal(2, 14000, 10), 25200);
    expect(RustPosEngine.calcMarginPct(100000, 78000), 22.0);
    expect(RustPosEngine.calcChange(14000, 20000), 6000);
    expect(RustPosEngine.calcStockValue(48, 10800), 518400);
    expect(RustPosEngine.verifyEan13('8886022941512'), isTrue);
    expect(RustPosEngine.verifyEan13('8886022941519'), isFalse);

    final store = StoreProvider();
    await store.init();

    expect(await store.login(username: 'kasir', password: 'kasir'), isTrue);
    expect(store.isAdmin, isFalse);
    expect(store.attendance.first.action, 'MASUK');

    await store.logout();
    expect(store.isLoggedIn, isFalse);
    expect(store.attendance.first.action, 'PULANG');

    expect(await store.login(username: 'demo', password: 'demo'), isTrue);
    expect(store.isAdmin, isTrue);

    final alkaline = store.products.firstWhere((p) => p.id == 'prod-1');
    final initialStock = alkaline.stockBase;

    store.addToCart(alkaline);
    expect(store.cartTotal, 14000);

    store.setActiveCustomer('cust-warung-berkah');
    expect(store.cartTotal, 12500);

    final tx = await store.completeSale(paymentMethod: 'TUNAI', paidAmount: 20000);
    expect(tx.total, 12500);
    expect(tx.changeAmount, 7500);

    final updated = store.products.firstWhere((p) => p.id == 'prod-1');
    expect(updated.stockBase, initialStock - 1);
  });
}
