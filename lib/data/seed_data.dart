import '../models/app_user.dart';
import '../models/partner.dart';
import '../models/product.dart';
import '../models/transaction.dart';

class SeedData {
  static const List<String> allBranchNames = [
    'GSI PUSAT',
  ];

  static const List<String> salesList = [
    'UMUM',
  ];

  static const List<String> unitOptions = [
    'PCS',
    'PAK',
    'BOX',
    'RTG',
    'DUS',
    'KG',
    'LTR',
    'LSN',
  ];

  /// Database bersih: HANYA menyisakan akun Admin (Master / Developer).
  static List<AppUser> users() => const [
        AppUser(
          id: 'usr-admin',
          username: 'admin',
          password: 'admin',
          fullName: 'ADMIN GSI',
          role: UserRole.admin,
          defaultBranch: 'GSI PUSAT',
          storeName: 'GSI PUSAT',
        ),
      ];

  static List<Branch> branches() => const [
        Branch(
          code: 'GSI PUSAT',
          name: 'GSI PUSAT',
          address: 'Griya Sarana Informatika',
          phone: '-',
        ),
      ];

  static List<Customer> customers() => const [];

  static List<Supplier> suppliers() => const [];

  static List<Product> products() => const [];

  static List<SaleTransaction> initialSales() => const [];

  static List<PurchaseTransaction> initialPurchases() => const [];

  static List<StockMovement> initialMovements() => const [];

  static List<DebtPaymentRecord> initialDebtPayments() => const [];

  static List<CustomerOrder> initialOrders() => const [];
}
