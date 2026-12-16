import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toko_ara_mobile/main.dart';
import 'package:toko_ara_mobile/providers/store_provider.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('TokoAraApp renders Dashboard and navigates tabs', (tester) async {
    await tester.pumpWidget(const TokoAraApp());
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

  test('StoreProvider handles multi-tier pricing, multi-unit & checkout', () async {
    final store = StoreProvider();
    await store.init();

    final alkaline = store.products.firstWhere((p) => p.id == 'prod-1');
    final initialStock = alkaline.stockBase;

    // Add as UMUM customer (14,000)
    store.addToCart(alkaline);
    expect(store.cartTotal, 14000);

    // Switch customer to RESELER -> automatically recalculates to 12,500
    store.setActiveCustomer('cust-warung-berkah');
    expect(store.cartTotal, 12500);

    // Complete sale -> stock decreases by 1
    final tx = await store.completeSale(paymentMethod: 'TUNAI', paidAmount: 20000);
    expect(tx.total, 12500);
    expect(tx.changeAmount, 7500);

    final updated = store.products.firstWhere((p) => p.id == 'prod-1');
    expect(updated.stockBase, initialStock - 1);
  });
}
