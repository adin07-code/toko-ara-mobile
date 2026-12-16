import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/seed_data.dart';
import '../models/product.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';

class ProductFormScreen extends StatefulWidget {
  final Product? existingProduct;

  const ProductFormScreen({super.key, this.existingProduct});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _UnitRowData {
  final TextEditingController barcodeCtrl;
  String satuan;
  final TextEditingController isiCtrl;
  final TextEditingController beliBrutoCtrl;
  final TextEditingController beliBersihCtrl;
  final TextEditingController umumCtrl;
  final TextEditingController reselerCtrl;
  final TextEditingController khususCtrl;

  _UnitRowData({
    String barcode = '',
    this.satuan = 'PCS',
    int isi = 1,
    double beliBruto = 0,
    double beliBersih = 0,
    double umum = 0,
    double reseler = 0,
    double khusus = 0,
  })  : barcodeCtrl = TextEditingController(text: barcode),
        isiCtrl = TextEditingController(text: isi.toString()),
        beliBrutoCtrl = TextEditingController(text: beliBruto.toStringAsFixed(0)),
        beliBersihCtrl = TextEditingController(text: beliBersih.toStringAsFixed(0)),
        umumCtrl = TextEditingController(text: umum.toStringAsFixed(0)),
        reselerCtrl = TextEditingController(text: reseler.toStringAsFixed(0)),
        khususCtrl = TextEditingController(text: khusus.toStringAsFixed(0));

  void dispose() {
    barcodeCtrl.dispose();
    isiCtrl.dispose();
    beliBrutoCtrl.dispose();
    beliBersihCtrl.dispose();
    umumCtrl.dispose();
    reselerCtrl.dispose();
    khususCtrl.dispose();
  }
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _namaCtrl;
  late TextEditingController _namaLainCtrl;
  late TextEditingController _rakCtrl;
  late TextEditingController _bakiCtrl;
  late TextEditingController _stockCtrl;

  bool _flagPenting = false;
  bool _noDiscount = false;
  bool _lock = false;
  bool _tampil = true;
  bool _jualKurangPokok = false;
  bool _jasa = false;

  late Set<String> _selectedBranches;
  String _supplier = 'PT ABC PRESIDENT INDONESIA';
  String _gudangDo = 'GUDANG ARA';
  String _coa = '1-1400 Persediaan Barang';
  String _produkGroup = 'SEMBAKO';
  String _jenisProduk = 'BARANG DAGANG';

  final List<_UnitRowData> _unitRows = [];

  @override
  void initState() {
    super.initState();
    final p = widget.existingProduct;
    _namaCtrl = TextEditingController(text: p?.namaProduk ?? '');
    _namaLainCtrl = TextEditingController(text: p?.namaLain ?? '');
    _rakCtrl = TextEditingController(text: p?.rak ?? 'RAK-A1');
    _bakiCtrl = TextEditingController(text: p?.baki ?? 'BAKI-1');
    _stockCtrl = TextEditingController(text: (p?.stockBase ?? 20).toString());

    _flagPenting = p?.flagPenting ?? false;
    _noDiscount = p?.noDiscount ?? false;
    _lock = p?.lock ?? false;
    _tampil = p?.tampil ?? true;
    _jualKurangPokok = p?.jualKurangPokok ?? false;
    _jasa = p?.jasa ?? false;
    _selectedBranches = Set<String>.from(
      p?.cabangList ?? ['ARA-SATU', 'CEMARA INDAH'],
    );
    _supplier = p?.supplier ?? 'PT ABC PRESIDENT INDONESIA';
    _gudangDo = p?.gudangDo ?? 'GUDANG ARA';
    _coa = p?.coa ?? '1-1400 Persediaan Barang';
    _produkGroup = p?.produkGroup ?? 'SEMBAKO';
    _jenisProduk = p?.jenisProduk ?? 'BARANG DAGANG';

    if (p != null && p.units.isNotEmpty) {
      for (final u in p.units) {
        _unitRows.add(
          _UnitRowData(
            barcode: u.barcode,
            satuan: u.satuan,
            isi: u.isiPacking,
            beliBruto: u.beliBruto,
            beliBersih: u.beliBersih,
            umum: u.hargaUmum,
            reseler: u.hargaReseler,
            khusus: u.hargaKhusus,
          ),
        );
      }
    } else {
      _unitRows.add(_UnitRowData(barcode: '899${DateTime.now().millisecondsSinceEpoch % 10000000}'));
    }
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _namaLainCtrl.dispose();
    _rakCtrl.dispose();
    _bakiCtrl.dispose();
    _stockCtrl.dispose();
    for (final row in _unitRows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_unitRows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Minimal harus ada 1 baris satuan harga')),
      );
      return;
    }

    final store = context.read<StoreProvider>();
    final units = _unitRows.map((r) {
      return ProductUnit(
        barcode: r.barcodeCtrl.text.trim().isEmpty
            ? 'PRD-${DateTime.now().millisecondsSinceEpoch % 100000}'
            : r.barcodeCtrl.text.trim(),
        satuan: r.satuan,
        isiPacking: int.tryParse(r.isiCtrl.text) ?? 1,
        beliBruto: double.tryParse(r.beliBrutoCtrl.text) ?? 0,
        beliBersih: double.tryParse(r.beliBersihCtrl.text) ?? 0,
        hargaUmum: double.tryParse(r.umumCtrl.text) ?? 0,
        hargaReseler: double.tryParse(r.reselerCtrl.text) ?? 0,
        hargaKhusus: double.tryParse(r.khususCtrl.text) ?? 0,
      );
    }).toList();

    final product = Product(
      id: widget.existingProduct?.id ??
          'prod-${DateTime.now().millisecondsSinceEpoch}',
      namaProduk: _namaCtrl.text.trim().toUpperCase(),
      namaLain: _namaLainCtrl.text.trim(),
      flagPenting: _flagPenting,
      rak: _rakCtrl.text.trim(),
      baki: _bakiCtrl.text.trim(),
      cabangList: _selectedBranches.isEmpty
          ? ['ARA-SATU']
          : _selectedBranches.toList(),
      supplier: _supplier,
      gudangDo: _gudangDo,
      noDiscount: _noDiscount,
      lock: _lock,
      tampil: _tampil,
      jualKurangPokok: _jualKurangPokok,
      jasa: _jasa,
      coa: _coa,
      produkGroup: _produkGroup,
      jenisProduk: _jenisProduk,
      stockBase: int.tryParse(_stockCtrl.text) ?? 0,
      units: units,
    );

    await store.saveProduct(product);
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.existingProduct == null
              ? 'Produk ${product.namaProduk} berhasil ditambahkan'
              : 'Produk ${product.namaProduk} berhasil diperbarui',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final supplierNames = {
      ...store.suppliers.map((s) => s.nama),
      _supplier,
    }.toList();

    const groups = [
      'SEMBAKO',
      'BATERAI & ELEKTRONIK',
      'MINUMAN & KOPI',
      'BUMBU DAPUR',
      'MAKANAN INSTAN',
      'KEBUTUHAN RUMAH TANGGA',
    ];
    const jenisList = ['BARANG DAGANG', 'KONSINYASI', 'JASA', 'PAKET PROMO'];
    const coaList = [
      '1-1400 Persediaan Barang',
      '1-1410 Persediaan Sembako',
      '4-1100 Pendapatan Jasa',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existingProduct == null ? 'New Product' : 'Edit Product',
        ),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            icon: const Icon(Icons.save_outlined),
            label: const Text('SIMPAN'),
            onPressed: _save,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
          children: [
            // Section 1: PRODUK
            _SectionCard(
              title: 'PRODUK',
              child: Column(
                children: [
                  TextFormField(
                    controller: _namaCtrl,
                    decoration: const InputDecoration(labelText: 'Nama Produk *'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _namaLainCtrl,
                    decoration: const InputDecoration(labelText: 'Nama Lain'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _stockCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Stok Awal (Satuan Terkecil)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Flag Penting'),
                        selected: _flagPenting,
                        onSelected: (v) => setState(() => _flagPenting = v),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Section 2: INFO PRODUK (matching Screenshot 12)
            _SectionCard(
              title: 'INFO PRODUK',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _rakCtrl,
                          decoration: const InputDecoration(labelText: 'Rak'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _bakiCtrl,
                          decoration: const InputDecoration(labelText: 'Baki'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Cabang / Gudang Aktif',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: SeedData.allBranchNames.map((branch) {
                      final checked = _selectedBranches.contains(branch);
                      return FilterChip(
                        label: Text(branch, style: const TextStyle(fontSize: 11)),
                        selected: checked,
                        onSelected: (sel) {
                          setState(() {
                            if (sel) {
                              _selectedBranches.add(branch);
                            } else {
                              _selectedBranches.remove(branch);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _supplier,
                    decoration: const InputDecoration(labelText: 'SUPPLIER'),
                    items: supplierNames
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _supplier = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _gudangDo,
                    decoration: const InputDecoration(labelText: 'GUDANG DO'),
                    items: SeedData.allBranchNames
                        .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _gudangDo = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      FilterChip(
                        label: const Text('No Discount', style: TextStyle(fontSize: 11.5)),
                        selected: _noDiscount,
                        onSelected: (v) => setState(() => _noDiscount = v),
                      ),
                      FilterChip(
                        label: const Text('Lock', style: TextStyle(fontSize: 11.5)),
                        selected: _lock,
                        onSelected: (v) => setState(() => _lock = v),
                      ),
                      FilterChip(
                        label: const Text('Tampil', style: TextStyle(fontSize: 11.5)),
                        selected: _tampil,
                        onSelected: (v) => setState(() => _tampil = v),
                      ),
                      FilterChip(
                        label: const Text(
                          'Jual Boleh Kurang Dari Pokok',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        selected: _jualKurangPokok,
                        onSelected: (v) => setState(() => _jualKurangPokok = v),
                      ),
                      FilterChip(
                        label: const Text('Jasa', style: TextStyle(fontSize: 11.5)),
                        selected: _jasa,
                        onSelected: (v) => setState(() => _jasa = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: coaList.contains(_coa) ? _coa : coaList.first,
                    decoration: const InputDecoration(labelText: 'COA'),
                    items: coaList
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _coa = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: groups.contains(_produkGroup)
                              ? _produkGroup
                              : groups.first,
                          decoration: const InputDecoration(labelText: 'Produk Group'),
                          items: groups
                              .map(
                                (g) => DropdownMenuItem(
                                  value: g,
                                  child: Text(g, overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _produkGroup = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: jenisList.contains(_jenisProduk)
                              ? _jenisProduk
                              : jenisList.first,
                          decoration: const InputDecoration(labelText: 'Jenis Produk'),
                          items: jenisList
                              .map(
                                (j) => DropdownMenuItem(
                                  value: j,
                                  child: Text(j, overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _jenisProduk = v);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Section 3: Multi-Satuan & Harga Table (matching bottom grid of Screenshot 12)
            _SectionCard(
              title: 'SATUAN, BARCODE & MULTI-HARGA',
              trailing: TextButton.icon(
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: const Text('Tambah Satuan'),
                onPressed: () {
                  setState(() {
                    _unitRows.add(_UnitRowData(satuan: 'BOX', isi: 12));
                  });
                },
              ),
              child: Column(
                children: List.generate(_unitRows.length, (i) {
                  final row = _unitRows[i];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Text(
                              'Satuan #${i + 1}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppTheme.primaryNavy,
                              ),
                            ),
                            const Spacer(),
                            if (_unitRows.length > 1)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.delete_outline, color: Colors.red, size: 19),
                                onPressed: () {
                                  setState(() {
                                    row.dispose();
                                    _unitRows.removeAt(i);
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: row.barcodeCtrl,
                                decoration: const InputDecoration(labelText: 'Barcode'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: SeedData.unitOptions.contains(row.satuan)
                                    ? row.satuan
                                    : 'PCS',
                                decoration: const InputDecoration(labelText: 'Satuan'),
                                items: SeedData.unitOptions
                                    .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) setState(() => row.satuan = v);
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: row.isiCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'Isi'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: row.beliBrutoCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'Beli Bruto'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: row.beliBersihCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'Beli Bersih'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: row.umumCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'UMUM',
                                  fillColor: AppTheme.umumHighlight,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextFormField(
                                controller: row.reselerCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'RESELER',
                                  fillColor: AppTheme.reselerHighlight,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextFormField(
                                controller: row.khususCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'KHUSUS',
                                  fillColor: AppTheme.khususHighlight,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.posGreen,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.save),
                    label: const Text('Simpan Produk'),
                    onPressed: _save,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const _SectionCard({
    required this.title,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primaryNavy,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const Divider(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}
