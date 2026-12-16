import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toko_ara_mobile/main.dart';
import 'package:toko_ara_mobile/providers/store_provider.dart';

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
    expect(find.text('Log on'), findsWidgets);

    // Quick-fill admin / admin and submit
    await tester.tap(find.text('admin / admin'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Log on'));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard TOKO SEMBAKO'), findsOneWidget);
    expect(find.text('Penjualan Hari Ini'), findsOneWidget);

    await tester.tap(find.text('Kasir'));
    await tester.pumpAndSettle();
    expect(find.text('TOKO ARA 1'), findsOneWidget);

    await tester.tap(find.text('Produk'));
    await tester.pumpAndSettle();
    expect(find.text('ABC ALKALINE A3'), findsOneWidget);
  });

  test('StoreProvider handles admin/kasir/demo login, attendance, pricing & checkout', () async {
    final store = StoreProvider();
    await store.init();

    // Invalid login fails
    expect(await store.login(username: 'admin', password: 'wrong'), isFalse);

    // Kasir login succeeds with non-admin role and logs MASUK attendance
    expect(await store.login(username: 'kasir', password: 'kasir'), isTrue);
    expect(store.isAdmin, isFalse);
    expect(store.attendance.first.action, 'MASUK');

    // Logout logs PULANG
    await store.logout();
    expect(store.isLoggedIn, isFalse);
    expect(store.attendance.first.action, 'PULANG');

    // Demo login succeeds as admin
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
