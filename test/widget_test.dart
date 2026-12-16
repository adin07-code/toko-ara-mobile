import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toko_ara_mobile/main.dart';
import 'package:toko_ara_mobile/models/product.dart';
import 'package:toko_ara_mobile/providers/store_provider.dart';
import 'package:toko_ara_mobile/services/rust_pos_engine.dart';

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
    expect(find.text('Admin'), findsOneWidget);
    expect(find.text('Kasir'), findsOneWidget);
    expect(find.text('Pelanggan'), findsOneWidget);

    // Login as Admin (pre-selected)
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

    await tester.tap(find.text('Pelanggan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reseller'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk ke TokoAra'));
    await tester.pumpAndSettle();

    expect(find.text('Member Level RESELER'), findsOneWidget);
    expect(find.text('Belanja'), findsOneWidget);
    expect(find.text('Pesanan Saya'), findsOneWidget);
  });

  test('RustPosEngine & StoreProvider support Admin, Kasir, and Pelanggan levels', () async {
    expect(RustPosEngine.calcLineTotal(2, 14000, 10), 25200);
    expect(RustPosEngine.calcMarginPct(100000, 78000), 22.0);
    expect(RustPosEngine.calcChange(14000, 20000), 6000);
    expect(RustPosEngine.calcStockValue(48, 10800), 518400);
    expect(RustPosEngine.verifyEan13('8886022941512'), isTrue);

    final store = StoreProvider();
    await store.init();

    // Pelanggan Khusus login & self-order flows to store.orders
    expect(await store.login(username: 'khusus', password: 'khusus'), isTrue);
    expect(store.isPelanggan, isTrue);
    expect(store.activeCustomerLevel, PriceTier.khusus);

    final alkaline = store.products.firstWhere((p) => p.id == 'prod-1');
    store.addToCart(alkaline);
    expect(store.cartTotal, 12500); // Harga KHUSUS

    final ord = await store.submitCustomerSelfOrder();
    expect(store.orders.first.orderNo, ord.orderNo);

    // Kasir login & checkout
    await store.logout();
    expect(await store.login(username: 'kasir', password: 'kasir'), isTrue);
    expect(store.isKasir, isTrue);
    expect(store.attendance.first.action, 'MASUK');
  });
}
