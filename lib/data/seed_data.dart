import '../models/app_user.dart';
import '../models/partner.dart';
import '../models/product.dart';
import '../models/transaction.dart';

class SeedData {
  static const List<String> allBranchNames = [
    'GSI PUSAT',
    'CBG-01',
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

  /// 1 akun dummy per peran & tingkatan:
  /// Admin, Kepala Cabang, Kasir Internal (SoD), Kurir COD/POD, Reseller B2B, 5 Tingkat Member, & Pembeli Biasa.
  static List<AppUser> users() => const [
        AppUser(
          id: 'usr-admin',
          username: 'admin',
          password: 'admin',
          fullName: 'ADMIN GSI',
          role: UserRole.admin,
          defaultBranch: 'GSI PUSAT',
          storeName: 'GSI PUSAT',
          terminalId: 'ADM-01',
          canReceivingRestock: true,
          canStockOpname: true,
          canRequestVoid: true,
          maxDiscountPercent: 100,
        ),
        AppUser(
          id: 'usr-dummy-kacab',
          username: 'kacab',
          password: 'kacab',
          fullName: 'KEPALA CABANG 1',
          role: UserRole.kepalaCabang,
          defaultBranch: 'CBG-01',
          storeName: 'GSI CABANG 1',
          terminalId: 'KCB-01',
          email: 'kacab@gsi.local',
          phone: '081200000009',
          canReceivingRestock: true,
          canStockOpname: true,
          canRequestVoid: true,
          maxDiscountPercent: 25,
        ),
        AppUser(
          id: 'usr-dummy-kasir',
          username: 'kasir',
          password: 'kasir',
          fullName: 'KASIR SHIFT GSI',
          role: UserRole.kasir,
          defaultBranch: 'GSI PUSAT',
          storeName: 'GSI PUSAT',
          terminalId: 'POS-01',
          email: 'kasir@gsi.local',
          phone: '081200000010',
          canReceivingRestock: false,
          canStockOpname: false,
          canRequestVoid: true,
          maxDiscountPercent: 5,
        ),
        AppUser(
          id: 'usr-dummy-kurir',
          username: 'kurir',
          password: 'kurir',
          fullName: 'KURIR GSI',
          role: UserRole.kurir,
          defaultBranch: 'GSI PUSAT',
          storeName: 'ARMADA GSI',
          email: 'kurir@gsi.local',
          phone: '081200000011',
        ),
        AppUser(
          id: 'usr-dummy-reseller',
          username: 'reseller',
          password: 'reseller',
          fullName: 'TOKO BERKAH GSI',
          role: UserRole.reseller,
          defaultBranch: 'GSI PUSAT',
          customerLevel: PriceTier.reseler,
          isMember: true,
          memberStatus: MemberStatus.approved,
          memberTier: MemberTier.platinum,
          totalSpent: 7500000,
          memberNo: 'MBR-RES-001',
          memberApprovedBy: 'ADMIN GSI (@admin)',
          memberApprovedByStore: 'GSI PUSAT',
          email: 'reseller@gsi.local',
          phone: '081200000001',
          address: 'Jl. Merdeka No. 10',
          resellerStatus: ResellerStatus.approved,
          storeName: 'TOKO BERKAH GSI',
          storeAddress: 'Jl. Merdeka No. 10',
          storeGmapsUrl: 'https://maps.google.com/?q=Toko+Berkah+GSI',
          storePhone: '081200000001',
          businessType: 'Warung Sembako',
          creditLimit: 5000000,
          usedCredit: 0,
          contractDiscountPercent: 2,
        ),
        AppUser(
          id: 'usr-dummy-member-biasa',
          username: 'member',
          password: 'member',
          fullName: 'MEMBER BIASA',
          role: UserRole.pelanggan,
          defaultBranch: 'GSI PUSAT',
          customerLevel: PriceTier.umum,
          isMember: true,
          memberStatus: MemberStatus.approved,
          memberTier: MemberTier.biasa,
          totalSpent: 0,
          memberNo: 'MBR-BSA-001',
          memberApprovedBy: 'ADMIN GSI (@admin)',
          memberApprovedByStore: 'GSI PUSAT',
          email: 'member@gsi.local',
          phone: '081200000002',
          address: 'Jl. Melati No. 1',
        ),
        AppUser(
          id: 'usr-dummy-member-bronze',
          username: 'bronze',
          password: 'bronze',
          fullName: 'MEMBER BRONZE',
          role: UserRole.pelanggan,
          defaultBranch: 'GSI PUSAT',
          customerLevel: PriceTier.umum,
          isMember: true,
          memberStatus: MemberStatus.approved,
          memberTier: MemberTier.bronze,
          totalSpent: 500000,
          memberNo: 'MBR-BRZ-001',
          memberApprovedBy: 'ADMIN GSI (@admin)',
          memberApprovedByStore: 'GSI PUSAT',
          email: 'bronze@gsi.local',
          phone: '081200000003',
          address: 'Jl. Melati No. 2',
        ),
        AppUser(
          id: 'usr-dummy-member-silver',
          username: 'silver',
          password: 'silver',
          fullName: 'MEMBER SILVER',
          role: UserRole.pelanggan,
          defaultBranch: 'GSI PUSAT',
          customerLevel: PriceTier.umum,
          isMember: true,
          memberStatus: MemberStatus.approved,
          memberTier: MemberTier.silver,
          totalSpent: 1500000,
          memberNo: 'MBR-SLV-001',
          memberApprovedBy: 'ADMIN GSI (@admin)',
          memberApprovedByStore: 'GSI PUSAT',
          email: 'silver@gsi.local',
          phone: '081200000004',
          address: 'Jl. Melati No. 3',
        ),
        AppUser(
          id: 'usr-dummy-member-gold',
          username: 'gold',
          password: 'gold',
          fullName: 'MEMBER GOLD',
          role: UserRole.pelanggan,
          defaultBranch: 'GSI PUSAT',
          customerLevel: PriceTier.umum,
          isMember: true,
          memberStatus: MemberStatus.approved,
          memberTier: MemberTier.gold,
          totalSpent: 3500000,
          memberNo: 'MBR-GLD-001',
          memberApprovedBy: 'ADMIN GSI (@admin)',
          memberApprovedByStore: 'GSI PUSAT',
          email: 'gold@gsi.local',
          phone: '081200000005',
          address: 'Jl. Melati No. 4',
        ),
        AppUser(
          id: 'usr-dummy-member-platinum',
          username: 'platinum',
          password: 'platinum',
          fullName: 'MEMBER PLATINUM',
          role: UserRole.pelanggan,
          defaultBranch: 'GSI PUSAT',
          customerLevel: PriceTier.umum,
          isMember: true,
          memberStatus: MemberStatus.approved,
          memberTier: MemberTier.platinum,
          totalSpent: 7000000,
          memberNo: 'MBR-PLT-001',
          memberApprovedBy: 'ADMIN GSI (@admin)',
          memberApprovedByStore: 'GSI PUSAT',
          email: 'platinum@gsi.local',
          phone: '081200000006',
          address: 'Jl. Melati No. 5',
        ),
        AppUser(
          id: 'usr-dummy-pembeli',
          username: 'pembeli',
          password: 'pembeli',
          fullName: 'PEMBELI BIASA',
          role: UserRole.pelanggan,
          defaultBranch: 'GSI PUSAT',
          customerLevel: PriceTier.umum,
          isMember: false,
          memberStatus: MemberStatus.none,
          memberTier: MemberTier.biasa,
          totalSpent: 0,
          email: 'pembeli@gsi.local',
          phone: '081200000007',
          address: 'Jl. Melati No. 6',
        ),
      ];

  static List<Branch> branches() => const [
        Branch(
          code: 'GSI PUSAT',
          name: 'GSI PUSAT',
          address: 'Gudang Induk & Toko Pusat GSI',
          phone: '-',
        ),
        Branch(
          code: 'CBG-01',
          name: 'GSI CABANG 1',
          address: 'Toko Cabang 1 GSI',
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
