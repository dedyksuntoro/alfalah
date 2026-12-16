import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../services/api_service.dart';
import '../../utils/formatters.dart';
import '../../utils/app_theme.dart';

class KeuanganScreen extends StatefulWidget {
  const KeuanganScreen({super.key});

  @override
  State<KeuanganScreen> createState() => _KeuanganScreenState();
}

class _KeuanganScreenState extends State<KeuanganScreen> {
  bool _loading = true;
  String? _filterTipe;
  int? _selectedPosId; // null = Semua Pos Kas
  String? _filterTanggal;
  int? _filterKategoriId;
  String? _filterMetode;
  Map<String, dynamic> _ringkasan = {};
  List<dynamic> _transaksi = [];
  List<dynamic> _kategoriList = [];
  List<dynamic> _posList = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final posRes = await ApiService.getPosKeuangan();
      final res = await ApiService.getKeuangan(
        tipe: _filterTipe,
        posId: _selectedPosId,
        kategoriId: _filterKategoriId,
        metode: _filterMetode,
        tanggal: _filterTanggal,
      );
      final kat = await ApiService.getKategoriKeuangan();

      if (!mounted) return;
      setState(() {
        _posList = posRes;
        _ringkasan = (res['ringkasan'] as Map<String, dynamic>?) ?? {};
        _transaksi = (res['transaksi'] as List<dynamic>?) ?? [];
        _kategoriList = kat;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat keuangan: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ==========================================
  // DIALOG MASTER: PENGATURAN KAS, KATEGORI & REKENING
  // ==========================================
  Future<void> _showManageMasterDialog() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DefaultTabController(
        length: 3,
        child: Container(
          height: MediaQuery.of(ctx).size.height * 0.86,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 12,
            bottom: MediaQuery.of(ctx).viewInsets.bottom +
                MediaQuery.of(ctx).padding.bottom +
                16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pengaturan Kas & Rekening',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Buku kas, kategori, dan rekening bank',
                        style:
                            TextStyle(fontSize: 12, color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close,
                        size: 20, color: AppTheme.textMuted),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const TabBar(
                labelColor: AppTheme.primary,
                unselectedLabelColor: AppTheme.textMuted,
                indicatorColor: AppTheme.primary,
                indicatorWeight: 3,
                tabs: [
                  Tab(text: 'Daftar Kas'),
                  Tab(text: 'Kategori'),
                  Tab(text: 'Rekening & QRIS'),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: TabBarView(
                  children: [
                    // Tab 1: Kas
                    _buildPosKasTab(ctx),
                    // Tab 2: Kategori Transaksi
                    _buildKategoriTab(ctx),
                    // Tab 3: Rekening Bank
                    _buildBankTvTab(ctx),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPosKasTab(BuildContext modalCtx) {
    String posQuery = '';
    return StatefulBuilder(
      builder: (ctx, setTabState) {
        final filteredPos = _posList.where((p) {
          if (posQuery.isEmpty) return true;
          final nama = (p['nama_pos'] ?? '').toString().toLowerCase();
          final kode = (p['kode_pos'] ?? '').toString().toLowerCase();
          return nama.contains(posQuery) || kode.contains(posQuery);
        }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Cari nama kas atau kode...',
                  prefixIcon: const Icon(Icons.search, size: 20, color: AppTheme.textMuted),
                  isDense: true,
                  filled: true,
                  fillColor: AppTheme.background,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.cardBorder),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                    borderSide: BorderSide(color: AppTheme.primary, width: 1.5),
                  ),
                ),
                onChanged: (v) => setTabState(() => posQuery = v.trim().toLowerCase()),
              ),
            ),
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: filteredPos.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Tidak ada kas yang sesuai pencarian',
                            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filteredPos.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (listCtx, i) {
                          final pos = filteredPos[i];
                          final nama = pos['nama_pos']?.toString() ?? '';
                          final kode = pos['kode_pos']?.toString() ?? '';
                          final saldo = pos['saldo_pos'] ?? 0;
                          final isDefault = pos['id'] == 1;

                          return ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            title: Text(
                              nama,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                            subtitle: Text(
                              '${kode.isNotEmpty ? "[$kode] " : ""}Saldo: ${AppFormatters.rupiah(saldo)}',
                              style: const TextStyle(
                                  fontSize: 12, color: AppTheme.textMuted),
                            ),
                            trailing: (ApiService.can('keuangan', action: 'update') ||
                                    (!isDefault &&
                                        ApiService.can('keuangan', action: 'delete')))
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (ApiService.can('keuangan', action: 'update'))
                                        IconButton(
                                          icon: const Icon(Icons.edit_outlined,
                                              size: 18, color: AppTheme.primary),
                                          onPressed: () async {
                                            await _showAddEditPosDialog(
                                                item: pos as Map<String, dynamic>,
                                                parentCtx: modalCtx);
                                            setTabState(() {});
                                          },
                                        ),
                                      if (!isDefault &&
                                          ApiService.can('keuangan', action: 'delete'))
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline,
                                              size: 18, color: AppTheme.danger),
                                          onPressed: () async {
                                            final confirm = await showDialog<bool>(
                                              context: context,
                                              builder: (c) => AlertDialog(
                                                title: const Text('Hapus Kas?'),
                                                content: Text(
                                                    'Hapus kas "$nama"? Transaksi di kas ini akan dipindahkan ke kas utama.'),
                                                actions: [
                                                  TextButton(
                                                      onPressed: () =>
                                                          Navigator.pop(c, false),
                                                      child: const Text('Batal')),
                                                  ElevatedButton(
                                                    style: ElevatedButton.styleFrom(
                                                        backgroundColor: AppTheme.danger),
                                                    onPressed: () =>
                                                        Navigator.pop(c, true),
                                                    child: const Text('Hapus'),
                                                  ),
                                                ],
                                              ),
                                            );
                                            if (confirm == true) {
                                              await ApiService.deletePosKeuangan(
                                                  int.parse(pos['id'].toString()));
                                              await _loadData();
                                              setTabState(() {});
                                            }
                                          },
                                        ),
                                    ],
                                  )
                                : null,
                          );
                        },
                      ),
              ),
            ),
            if (ApiService.can('keuangan', action: 'create'))
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await _showAddEditPosDialog(parentCtx: modalCtx);
                      setTabState(() {});
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Tambah Kas Baru'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primary,
                      side: const BorderSide(color: AppTheme.primary),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildKategoriTab(BuildContext modalCtx) {
    String katQuery = '';
    return StatefulBuilder(
      builder: (ctx, setTabState) {
        final filteredKat = _kategoriList.where((k) {
          if (katQuery.isEmpty) return true;
          final nama = (k['nama_kategori'] ?? '').toString().toLowerCase();
          final tipe = (k['tipe'] ?? '').toString().toLowerCase();
          return nama.contains(katQuery) || tipe.contains(katQuery);
        }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Cari kategori transaksi...',
                  prefixIcon: const Icon(Icons.search, size: 20, color: AppTheme.textMuted),
                  isDense: true,
                  filled: true,
                  fillColor: AppTheme.background,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.cardBorder),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                    borderSide: BorderSide(color: AppTheme.primary, width: 1.5),
                  ),
                ),
                onChanged: (v) => setTabState(() => katQuery = v.trim().toLowerCase()),
              ),
            ),
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: filteredKat.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Tidak ada kategori yang sesuai pencarian',
                            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filteredKat.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (listCtx, i) {
                          final kat = filteredKat[i];
                          final nama = kat['nama_kategori']?.toString() ?? '';
                          final tipe = kat['tipe']?.toString() ?? 'pemasukan';
                          final isMasuk = tipe == 'pemasukan';

                          return ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            leading: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: isMasuk ? AppTheme.successBg : AppTheme.dangerBg,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isMasuk ? Icons.arrow_downward : Icons.arrow_upward,
                                color: isMasuk ? AppTheme.success : AppTheme.danger,
                                size: 14,
                              ),
                            ),
                            title: Text(nama,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 14)),
                            subtitle: Text(
                              isMasuk ? 'Pemasukan' : 'Pengeluaran',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: isMasuk ? AppTheme.success : AppTheme.danger),
                            ),
                            trailing: ApiService.can('keuangan', action: 'delete')
                                ? IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        size: 18, color: AppTheme.danger),
                                    onPressed: () async {
                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        builder: (c) => AlertDialog(
                                          title: const Text('Hapus Kategori?'),
                                          content: Text('Hapus kategori "$nama"?'),
                                          actions: [
                                            TextButton(
                                                onPressed: () => Navigator.pop(c, false),
                                                child: const Text('Batal')),
                                            ElevatedButton(
                                              style: ElevatedButton.styleFrom(
                                                  backgroundColor: AppTheme.danger),
                                              onPressed: () => Navigator.pop(c, true),
                                              child: const Text('Hapus'),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirm == true) {
                                        await ApiService.deleteKategoriKeuangan(
                                            int.parse(kat['id'].toString()));
                                        await _loadData();
                                        setTabState(() {});
                                      }
                                    },
                                  )
                                : null,
                          );
                        },
                      ),
              ),
            ),
            if (ApiService.can('keuangan', action: 'create'))
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await _showAddKategoriDialog(parentCtx: modalCtx);
                      setTabState(() {});
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Tambah Kategori Baru'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primary,
                      side: const BorderSide(color: AppTheme.primary),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  // ==========================================
  // TAB PENGATURAN REKENING BANK TV
  // ==========================================
  Widget _buildBankTvTab(BuildContext modalCtx) {
    return _BankTvTabWidget(modalCtx: modalCtx);
  }

  // ==========================================
  // DIALOG TAMBAH/EDIT KAS
  // ==========================================
  Future<void> _showAddEditPosDialog(
      {Map<String, dynamic>? item, BuildContext? parentCtx}) async {
    final isEdit = item != null;
    final namaCtrl =
        TextEditingController(text: item?['nama_pos']?.toString() ?? '');
    final targetCtrl = TextEditingController(
      text: item != null &&
              item['target_anggaran'] != null &&
              AppFormatters.parseUang(item['target_anggaran']) > 0
          ? AppFormatters.formatNominalInput(item['target_anggaran'])
          : '',
    );
    final ketCtrl =
        TextEditingController(text: item?['keterangan']?.toString() ?? '');
    String? namaError;
    String? targetError;

    await showDialog(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setDState) => AlertDialog(
          title: Text(isEdit ? 'Edit Kas' : 'Tambah Kas Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: namaCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Nama Kas *',
                    hintText: 'Misal: Kas Pembangunan, Kas Ambulans',
                    errorText: namaError,
                  ),
                  onChanged: (v) {
                    if (namaError != null) setDState(() => namaError = null);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: targetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Target Anggaran (Opsional)',
                    hintText: 'Rp 0',
                    errorText: targetError,
                  ),
                  onChanged: (v) {
                    setDState(() {
                      if (v.contains('.') || v.contains(',')) {
                        targetError = 'Tanpa titik atau koma';
                      } else {
                        targetError = null;
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ketCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Keterangan',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c), child: const Text('Batal')),
            ElevatedButton(
              onPressed: () async {
                final nama = namaCtrl.text.trim();
                if (nama.isEmpty) {
                  setDState(() => namaError = 'Nama kas wajib diisi');
                  return;
                }
                if (targetCtrl.text.contains('.') ||
                    targetCtrl.text.contains(',')) {
                  setDState(() => targetError = 'Tanpa titik atau koma');
                  return;
                }
                final payload = {
                  'nama_pos': nama,
                  'target_anggaran':
                      double.tryParse(targetCtrl.text.trim()) ?? 0,
                  'keterangan': ketCtrl.text.trim(),
                };
                try {
                  if (isEdit) {
                    await ApiService.updatePosKeuangan(
                        int.parse(item['id'].toString()), payload);
                  } else {
                    await ApiService.createPosKeuangan(payload);
                  }
                  if (c.mounted) Navigator.pop(c);
                  await _loadData();
                  if (parentCtx != null && parentCtx.mounted) {
                    (parentCtx as Element).markNeedsBuild();
                  }
                } catch (e) {
                  if (c.mounted) {
                    ScaffoldMessenger.of(c)
                        .showSnackBar(SnackBar(content: Text('Gagal: $e')));
                  }
                }
              },
              child: Text(isEdit ? 'Simpan' : 'Tambah Kas'),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // DIALOG TAMBAH KATEGORI CEPAT
  // ==========================================
  Future<void> _showAddKategoriDialog(
      {String? initialTipe, BuildContext? parentCtx}) async {
    final namaCtrl = TextEditingController();
    String? tipe = initialTipe;
    String? namaError;
    String? tipeError;

    await showDialog(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setDState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Tambah Kategori Baru',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: namaCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Nama Kategori *',
                  hintText: 'Misal: Kotak Amal Jumat, Listrik, Kebersihan',
                  errorText: namaError,
                ),
                onChanged: (v) {
                  if (namaError != null) setDState(() => namaError = null);
                },
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Text(
                    'Jenis Transaksi',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  Text(' *',
                      style: TextStyle(
                          color: AppTheme.danger, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const SizedBox(
                        width: double.infinity,
                        child: Text('Pemasukan', textAlign: TextAlign.center),
                      ),
                      selected: tipe == 'pemasukan',
                      selectedColor: AppTheme.successBg,
                      side: BorderSide(
                        color: tipe == 'pemasukan'
                            ? AppTheme.success
                            : (tipeError != null
                                ? AppTheme.danger
                                : AppTheme.cardBorder),
                        width: tipe == 'pemasukan' ? 1.5 : 1,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: tipe == 'pemasukan'
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: tipe == 'pemasukan'
                            ? AppTheme.success
                            : AppTheme.textSecondary,
                      ),
                      onSelected: (s) {
                        setDState(() {
                          tipe = 'pemasukan';
                          tipeError = null;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const SizedBox(
                        width: double.infinity,
                        child: Text('Pengeluaran', textAlign: TextAlign.center),
                      ),
                      selected: tipe == 'pengeluaran',
                      selectedColor: AppTheme.dangerBg,
                      side: BorderSide(
                        color: tipe == 'pengeluaran'
                            ? AppTheme.danger
                            : (tipeError != null
                                ? AppTheme.danger
                                : AppTheme.cardBorder),
                        width: tipe == 'pengeluaran' ? 1.5 : 1,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: tipe == 'pengeluaran'
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: tipe == 'pengeluaran'
                            ? AppTheme.danger
                            : AppTheme.textSecondary,
                      ),
                      onSelected: (s) {
                        setDState(() {
                          tipe = 'pengeluaran';
                          tipeError = null;
                        });
                      },
                    ),
                  ),
                ],
              ),
              if (tipeError != null) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    tipeError!,
                    style:
                        const TextStyle(fontSize: 12, color: AppTheme.danger),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                final nama = namaCtrl.text.trim();
                bool isValid = true;
                if (nama.isEmpty) {
                  setDState(() => namaError = 'Nama kategori wajib diisi');
                  isValid = false;
                }
                if (tipe == null) {
                  setDState(() => tipeError = 'Jenis transaksi wajib dipilih');
                  isValid = false;
                }
                if (!isValid) return;

                try {
                  await ApiService.createKategoriKeuangan({
                    'nama_kategori': nama,
                    'tipe': tipe!,
                  });
                  if (c.mounted) Navigator.pop(c);
                  await _loadData();
                  if (parentCtx != null && parentCtx.mounted) {
                    (parentCtx as Element).markNeedsBuild();
                  }
                } catch (e) {
                  if (c.mounted) {
                    ScaffoldMessenger.of(c)
                        .showSnackBar(SnackBar(content: Text('Gagal: $e')));
                  }
                }
              },
              child: const Text('Simpan Kategori'),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // BOTTOM SHEET: PILIH KAS DENGAN PENCARIAN
  // ==========================================
  Future<Map<String, dynamic>?> _showPilihKasBottomSheet(
      BuildContext parentCtx, int? currentId) async {
    return await showModalBottomSheet<Map<String, dynamic>>(
      context: parentCtx,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = _posList.where((p) {
              final q = searchQuery.toLowerCase();
              final n = (p['nama_pos'] ?? '').toString().toLowerCase();
              final k = (p['kode_pos'] ?? '').toString().toLowerCase();
              return n.contains(q) || k.contains(q);
            }).toList();

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.72,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 12,
                bottom: MediaQuery.of(ctx).viewInsets.bottom +
                    MediaQuery.of(ctx).padding.bottom +
                    16,
              ),
              child: Column(
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Pilih Kas',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close,
                            size: 20, color: AppTheme.textMuted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Search Box
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Cari nama atau kode kas...',
                      prefixIcon: const Icon(Icons.search,
                          size: 20, color: AppTheme.textMuted),
                      suffixIcon: searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear,
                                  size: 18, color: AppTheme.textMuted),
                              onPressed: () =>
                                  setSheetState(() => searchQuery = ''),
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      filled: true,
                      fillColor: AppTheme.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) => setSheetState(() => searchQuery = val),
                  ),
                  const SizedBox(height: 12),
                  // List Kas
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              searchQuery.isEmpty
                                  ? 'Belum ada kas'
                                  : 'Kas "$searchQuery" tidak ditemukan',
                              style: const TextStyle(
                                  color: AppTheme.textMuted, fontSize: 13),
                            ),
                          )
                        : Material(
                            color: Colors.transparent,
                            child: ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (_, idx) {
                                final p = filtered[idx];
                                final pId = int.tryParse(p['id'].toString());
                                final isSelected = pId == currentId;
                                final nama = p['nama_pos']?.toString() ?? '';
                                final kode = p['kode_pos']?.toString() ?? '';
                                final saldo = p['saldo_pos'] ?? 0;

                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 4, vertical: 4),
                                  leading: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppTheme.primary
                                              .withValues(alpha: 0.15)
                                          : AppTheme.background,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.account_balance_wallet_outlined,
                                      size: 18,
                                      color: isSelected
                                          ? AppTheme.primary
                                          : AppTheme.textMuted,
                                    ),
                                  ),
                                  title: Text(
                                    nama,
                                    style: TextStyle(
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w600,
                                      fontSize: 14,
                                      color: isSelected
                                          ? AppTheme.primary
                                          : AppTheme.textPrimary,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${kode.isNotEmpty ? "[$kode] " : ""}Saldo: ${AppFormatters.rupiah(saldo)}',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted),
                                  ),
                                  trailing: isSelected
                                      ? const Icon(Icons.check_circle_rounded,
                                          color: AppTheme.primary, size: 20)
                                      : null,
                                  onTap: () => Navigator.pop(
                                      ctx, p as Map<String, dynamic>),
                                );
                              },
                            ),
                          ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await _showAddEditPosDialog(parentCtx: ctx);
                        setSheetState(() {});
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Tambah Kas Baru'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primary,
                        side: const BorderSide(color: AppTheme.primary),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // BOTTOM SHEET: PILIH KATEGORI DENGAN PENCARIAN
  // ==========================================
  Future<Map<String, dynamic>?> _showPilihKategoriBottomSheet(
    BuildContext parentCtx,
    String? tipe,
    int? currentId,
  ) async {
    return await showModalBottomSheet<Map<String, dynamic>>(
      context: parentCtx,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final listForTipe =
                (tipe != null && tipe.isNotEmpty && tipe != 'semua')
                    ? _kategoriList.where((k) => k['tipe'] == tipe).toList()
                    : _kategoriList;
            final filtered = listForTipe.where((k) {
              final q = searchQuery.toLowerCase();
              final n = (k['nama_kategori'] ?? '').toString().toLowerCase();
              return n.contains(q);
            }).toList();

            final hasExactMatch = filtered.any(
              (k) =>
                  (k['nama_kategori'] ?? '').toString().trim().toLowerCase() ==
                  searchQuery.trim().toLowerCase(),
            );

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.72,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 12,
                bottom: MediaQuery.of(ctx).viewInsets.bottom +
                    MediaQuery.of(ctx).padding.bottom +
                    16,
              ),
              child: Column(
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        (tipe != null && tipe.isNotEmpty && tipe != 'semua')
                            ? 'Pilih Kategori (${tipe == 'pemasukan' ? 'Pemasukan' : 'Pengeluaran'})'
                            : 'Pilih Kategori Kas',
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close,
                            size: 20, color: AppTheme.textMuted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Search Box
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Cari kategori kas...',
                      prefixIcon: const Icon(Icons.search,
                          size: 20, color: AppTheme.textMuted),
                      suffixIcon: searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear,
                                  size: 18, color: AppTheme.textMuted),
                              onPressed: () =>
                                  setSheetState(() => searchQuery = ''),
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      filled: true,
                      fillColor: AppTheme.background,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) => setSheetState(() => searchQuery = val),
                  ),
                  const SizedBox(height: 12),
                  // List Kategori
                  Expanded(
                    child: Material(
                      color: Colors.transparent,
                      child: ListView(
                        children: [
                          if (searchQuery.trim().isNotEmpty &&
                              !hasExactMatch) ...[
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color: AppTheme.primary.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: AppTheme.primary
                                        .withValues(alpha: 0.3)),
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: ListTile(
                                  leading: const Icon(Icons.add_circle_outline,
                                      color: AppTheme.primary),
                                  title: Text(
                                    'Gunakan "${searchQuery.trim()}"',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.primary,
                                        fontSize: 14),
                                  ),
                                  subtitle: const Text(
                                    'Kategori baru langsung disimpan saat transaksi dicatat',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.textSecondary),
                                  ),
                                  onTap: () {
                                    Navigator.pop(ctx, {
                                      'id': null,
                                      'nama': searchQuery.trim(),
                                      'isNew': true,
                                    });
                                  },
                                ),
                              ),
                            ),
                          ],
                          if (filtered.isEmpty && searchQuery.trim().isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 40),
                              child: Center(
                                child: Text('Belum ada kategori untuk tipe ini',
                                    style: TextStyle(
                                        color: AppTheme.textMuted,
                                        fontSize: 13)),
                              ),
                            )
                          else
                            ...filtered.map((k) {
                              final kId = int.tryParse(k['id'].toString());
                              final isSelected = kId == currentId;
                              final nama = k['nama_kategori']?.toString() ?? '';
                              final itemTipe =
                                  k['tipe']?.toString() ?? 'pemasukan';
                              final isMasuk = itemTipe == 'pemasukan';

                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 4, vertical: 2),
                                leading: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: isMasuk
                                        ? AppTheme.successBg
                                        : AppTheme.dangerBg,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isMasuk
                                        ? Icons.arrow_downward
                                        : Icons.arrow_upward,
                                    size: 14,
                                    color: isMasuk
                                        ? AppTheme.success
                                        : AppTheme.danger,
                                  ),
                                ),
                                title: Text(
                                  nama,
                                  style: TextStyle(
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.w600,
                                    fontSize: 14,
                                    color: isSelected
                                        ? AppTheme.primary
                                        : AppTheme.textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  isMasuk ? 'Pemasukan' : 'Pengeluaran',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isMasuk
                                        ? AppTheme.success
                                        : AppTheme.danger,
                                  ),
                                ),
                                trailing: isSelected
                                    ? const Icon(Icons.check_circle_rounded,
                                        color: AppTheme.primary, size: 20)
                                    : null,
                                onTap: () {
                                  Navigator.pop(ctx, {
                                    'id': kId,
                                    'nama': nama,
                                    'isNew': false,
                                  });
                                },
                              );
                            }),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await _showAddKategoriDialog(parentCtx: ctx);
                        setSheetState(() {});
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Tambah Kategori Baru'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primary,
                        side: const BorderSide(color: AppTheme.primary),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ==========================================
  // BOTTOM SHEET: PILIH JENIS MUTASI
  // ==========================================
  Future<String?> _showPilihJenisMutasiBottomSheet(
      BuildContext parentCtx, String? currentTipe) async {
    return await showModalBottomSheet<String>(
      context: parentCtx,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: MediaQuery.of(ctx).padding.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Pilih Jenis Mutasi',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary),
                ),
                IconButton(
                  icon: const Icon(Icons.close,
                      size: 20, color: AppTheme.textMuted),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildJenisMutasiItem(
              ctx,
              'semua',
              'Semua Mutasi',
              'Tampilkan seluruh transaksi pemasukan dan pengeluaran',
              Icons.all_inclusive_rounded,
              AppTheme.primary,
              currentTipe ?? 'semua',
            ),
            _buildJenisMutasiItem(
              ctx,
              'pemasukan',
              'Pemasukan',
              'Hanya transaksi penerimaan uang, infaq, dan donasi',
              Icons.arrow_downward_rounded,
              AppTheme.success,
              currentTipe ?? 'semua',
            ),
            _buildJenisMutasiItem(
              ctx,
              'pengeluaran',
              'Pengeluaran',
              'Hanya transaksi pengeluaran uang, belanja, dan biaya',
              Icons.arrow_upward_rounded,
              AppTheme.danger,
              currentTipe ?? 'semua',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJenisMutasiItem(
    BuildContext ctx,
    String val,
    String title,
    String desc,
    IconData icon,
    Color iconColor,
    String current,
  ) {
    final isSelected = val == current;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected
            ? AppTheme.primary.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? AppTheme.primary : AppTheme.cardBorder,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          title: Text(title,
              style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  fontSize: 14)),
          subtitle: Text(desc,
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
          trailing: isSelected
              ? const Icon(Icons.check_circle_rounded,
                  color: AppTheme.primary, size: 20)
              : null,
          onTap: () => Navigator.pop(ctx, val),
        ),
      ),
    );
  }

  // ==========================================
  // BOTTOM SHEET: PILIH METODE PEMBAYARAN
  // ==========================================
  Future<String?> _showPilihMetodeBottomSheet(
      BuildContext parentCtx, String currentMetode) async {
    return await showModalBottomSheet<String>(
      context: parentCtx,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: MediaQuery.of(ctx).padding.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Pilih Metode Pembayaran',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary),
                ),
                IconButton(
                  icon: const Icon(Icons.close,
                      size: 20, color: AppTheme.textMuted),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildMetodeItem(ctx, 'tunai', 'Tunai / Cash',
                'Pembayaran tunai langsung ke kasir/kotak', currentMetode),
            _buildMetodeItem(ctx, 'transfer', 'Transfer Bank',
                'Transfer ke rekening bank resmi masjid', currentMetode),
            _buildMetodeItem(
                ctx,
                'qris',
                'QRIS',
                'Pembayaran non-tunai melalui scan barcode QRIS',
                currentMetode),
          ],
        ),
      ),
    );
  }

  Widget _buildMetodeItem(
      BuildContext ctx, String val, String title, String desc, String current) {
    final isSelected = val == current;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected
            ? AppTheme.primary.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? AppTheme.primary : AppTheme.cardBorder,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(title,
              style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  fontSize: 14)),
          subtitle: Text(desc,
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
          trailing: isSelected
              ? const Icon(Icons.check_circle_rounded,
                  color: AppTheme.primary, size: 20)
              : null,
          onTap: () => Navigator.pop(ctx, val),
        ),
      ),
    );
  }

  // ==========================================
  // DIALOG CATAT / EDIT TRANSAKSI KAS
  // ==========================================
  Future<void> _showFormDialog({Map<String, dynamic>? item}) async {
    if (!ApiService.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Silakan login terlebih dahulu untuk mencatat keuangan.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final isEdit = item != null;
    String tipe = (item?['tipe'] ?? 'pemasukan').toString();
    int? posId = item?['pos_id'] != null
        ? int.tryParse(item!['pos_id'].toString())
        : null;

    String? selectedPosNama = isEdit
        ? (item['nama_pos']?.toString() ??
            _posList
                .firstWhere(
                  (p) => int.tryParse(p['id'].toString()) == posId,
                  orElse: () => null,
                )?['nama_pos']
                ?.toString())
        : null;

    int? kategoriId = item?['kategori_id'] != null
        ? int.tryParse(item!['kategori_id'].toString())
        : null;
    String? selectedKatNama = item?['nama_kategori']?.toString() ??
        _kategoriList
            .firstWhere(
              (k) => int.tryParse(k['id'].toString()) == kategoriId,
              orElse: () => null,
            )?['nama_kategori']
            ?.toString();

    bool isCustomKategori = false;
    String? customKatNama;
    String? posError;
    String? katError;
    String? nominalError;

    String metode = (item?['metode_pembayaran'] ?? 'tunai').toString();
    final nominalCtrl = TextEditingController(
      text:
          item != null ? AppFormatters.formatNominalInput(item['nominal']) : '',
    );
    final tanggalCtrl = TextEditingController(
      text: item?['tanggal']?.toString() ??
          DateTime.now().toIso8601String().substring(0, 10),
    );
    final donaturCtrl = TextEditingController(
        text: item?['donatur_atau_penerima']?.toString() ?? '');
    final ketCtrl =
        TextEditingController(text: item?['keterangan']?.toString() ?? '');

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              bottom: MediaQuery.of(ctx).viewInsets.bottom +
                  MediaQuery.of(ctx).padding.bottom +
                  24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isEdit ? 'Edit Transaksi Kas' : 'Catat Transaksi Kas',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isEdit)
                            IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  size: 20, color: AppTheme.danger),
                              tooltip: 'Hapus Transaksi',
                              onPressed: () async {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (c) => AlertDialog(
                                    title: const Text('Hapus Transaksi?'),
                                    content: Text(
                                        'Hapus "${item['judul']}" secara permanen?'),
                                    actions: [
                                      TextButton(
                                          onPressed: () =>
                                              Navigator.pop(c, false),
                                          child: const Text('Batal')),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                            backgroundColor: AppTheme.danger),
                                        onPressed: () => Navigator.pop(c, true),
                                        child: const Text('Hapus'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm == true) {
                                  await ApiService.deleteTransaksi(
                                      int.parse(item['id'].toString()));
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  _loadData();
                                }
                              },
                            ),
                          IconButton(
                            icon: const Icon(Icons.close,
                                size: 20, color: AppTheme.textMuted),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Segmented Choice Pemasukan / Pengeluaran
                  Container(
                    decoration: BoxDecoration(
                      color: AppTheme.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setModalState(() {
                              tipe = 'pemasukan';
                              kategoriId = null;
                              selectedKatNama = null;
                              isCustomKategori = false;
                              customKatNama = null;
                            }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: tipe == 'pemasukan'
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: tipe == 'pemasukan'
                                    ? [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.05),
                                          blurRadius: 4,
                                          offset: const Offset(0, 2),
                                        )
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.south_west_rounded,
                                    size: 16,
                                    color: tipe == 'pemasukan'
                                        ? AppTheme.success
                                        : AppTheme.textMuted,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Pemasukan',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                      color: tipe == 'pemasukan'
                                          ? AppTheme.textPrimary
                                          : AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setModalState(() {
                              tipe = 'pengeluaran';
                              kategoriId = null;
                              selectedKatNama = null;
                              isCustomKategori = false;
                              customKatNama = null;
                            }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: tipe == 'pengeluaran'
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: tipe == 'pengeluaran'
                                    ? [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.05),
                                          blurRadius: 4,
                                          offset: const Offset(0, 2),
                                        )
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.north_east_rounded,
                                    size: 16,
                                    color: tipe == 'pengeluaran'
                                        ? AppTheme.danger
                                        : AppTheme.textMuted,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Pengeluaran',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                      color: tipe == 'pengeluaran'
                                          ? AppTheme.textPrimary
                                          : AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 1. Selector Pilih Kas (Popup Bottom Sheet dengan Pencarian)
                  InkWell(
                    onTap: () async {
                      final picked = await _showPilihKasBottomSheet(ctx, posId);
                      if (picked != null) {
                        setModalState(() {
                          posId = int.tryParse(picked['id'].toString());
                          selectedPosNama = picked['nama_pos'].toString();
                          posError = null;
                        });
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Pilih Kas *',
                        errorText: posError,
                        suffixIcon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: AppTheme.textMuted),
                      ),
                      child: Text(
                        selectedPosNama ?? 'Sentuh untuk memilih kas...',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: selectedPosNama != null
                              ? AppTheme.textPrimary
                              : AppTheme.textMuted,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2. Selector Kategori Kas (Popup Bottom Sheet dengan Pencarian)
                  InkWell(
                    onTap: () async {
                      final picked = await _showPilihKategoriBottomSheet(
                          ctx, tipe, kategoriId);
                      if (picked != null) {
                        setModalState(() {
                          if (picked['isNew'] == true) {
                            isCustomKategori = true;
                            kategoriId = null;
                            customKatNama = picked['nama'].toString();
                            selectedKatNama =
                                '${picked['nama']} (Kategori Baru)';
                          } else {
                            isCustomKategori = false;
                            kategoriId = int.tryParse(picked['id'].toString());
                            customKatNama = null;
                            selectedKatNama = picked['nama'].toString();
                          }
                          katError = null;
                        });
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: 'Kategori Kas *',
                        errorText: katError,
                        suffixIcon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: AppTheme.textMuted),
                      ),
                      child: Text(
                        selectedKatNama ?? 'Sentuh untuk memilih kategori...',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: selectedKatNama != null
                              ? AppTheme.textPrimary
                              : AppTheme.textMuted,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Nominal & Metode Pembayaran
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: nominalCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Nominal (Rp) *',
                            errorText: nominalError,
                          ),
                          onChanged: (v) {
                            setModalState(() {
                              if (v.contains('.') || v.contains(',')) {
                                nominalError = 'Tanpa titik atau koma';
                              } else {
                                nominalError = null;
                              }
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: InkWell(
                          onTap: () async {
                            final picked =
                                await _showPilihMetodeBottomSheet(ctx, metode);
                            if (picked != null) {
                              setModalState(() => metode = picked);
                            }
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Metode',
                              suffixIcon: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: AppTheme.textMuted),
                            ),
                            child: Text(
                              metode == 'tunai'
                                  ? 'Tunai'
                                  : (metode == 'transfer'
                                      ? 'Transfer'
                                      : 'QRIS'),
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Tanggal & Donatur/Penerima
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: tanggalCtrl,
                          readOnly: true,
                          decoration: const InputDecoration(
                            labelText: 'Tanggal Transaksi',
                            suffixIcon: Icon(Icons.calendar_today_outlined,
                                size: 18, color: AppTheme.textMuted),
                          ),
                          onTap: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate:
                                  DateTime.tryParse(tanggalCtrl.text) ?? now,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setModalState(() {
                                tanggalCtrl.text =
                                    picked.toIso8601String().substring(0, 10);
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: donaturCtrl,
                          decoration: InputDecoration(
                            labelText:
                                tipe == 'pemasukan' ? 'Donatur' : 'Penerima',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Catatan Tambahan (Lebar 3-5 lines, tanpa icon)
                  TextField(
                    controller: ketCtrl,
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Catatan Tambahan',
                      hintText: 'Tulis rincian atau catatan kas...',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 18),

                  if ((isEdit &&
                          ApiService.can('keuangan', action: 'update')) ||
                      (!isEdit && ApiService.can('keuangan', action: 'create')))
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () async {
                          bool isValid = true;
                          if (posId == null) {
                            setModalState(
                                () => posError = 'Pilih kas terlebih dahulu');
                            isValid = false;
                          }
                          if (kategoriId == null &&
                              (customKatNama == null ||
                                  customKatNama!.trim().isEmpty)) {
                            setModalState(
                                () => katError = 'Kategori kas wajib dipilih');
                            isValid = false;
                          }
                          if (nominalCtrl.text.trim().isEmpty) {
                            setModalState(
                                () => nominalError = 'Nominal wajib diisi');
                            isValid = false;
                          } else if (nominalCtrl.text.contains('.') ||
                              nominalCtrl.text.contains(',')) {
                            setModalState(
                                () => nominalError = 'Tanpa titik atau koma');
                            isValid = false;
                          } else {
                            final nom =
                                double.tryParse(nominalCtrl.text.trim()) ?? 0;
                            if (nom <= 0) {
                              setModalState(() =>
                                  nominalError = 'Nominal harus lebih dari 0');
                              isValid = false;
                            }
                          }

                          if (!isValid) return;

                          final nom =
                              double.tryParse(nominalCtrl.text.trim()) ?? 0;

                          // Judul otomatis menggunakan nama kategori kas atau fallback
                          final judul = (isCustomKategori
                                  ? customKatNama
                                  : selectedKatNama) ??
                              (tipe == 'pemasukan'
                                  ? 'Pemasukan Kas'
                                  : 'Pengeluaran Kas');

                          final payload = <String, dynamic>{
                            'tipe': tipe,
                            'pos_id': posId!,
                            'kategori_id': isCustomKategori ? null : kategoriId,
                            'new_kategori_nama':
                                isCustomKategori ? customKatNama : null,
                            'judul': judul,
                            'nominal': nom,
                            'tanggal': tanggalCtrl.text.trim(),
                            'metode_pembayaran': metode,
                            'donatur_atau_penerima': donaturCtrl.text.trim(),
                            'keterangan': ketCtrl.text.trim(),
                          };

                          try {
                            if (isEdit) {
                              await ApiService.updateTransaksi(
                                  int.parse(item['id'].toString()), payload);
                            } else {
                              await ApiService.createTransaksi(payload);
                            }
                            if (ctx.mounted) Navigator.pop(ctx);
                            _loadData();
                          } catch (e) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text('Gagal: $e')),
                              );
                            }
                          }
                        },
                        child: Text(
                            isEdit ? 'Simpan Perubahan' : 'Catat Transaksi'),
                      ),
                    ),
                  if (isEdit &&
                      ApiService.can('keuangan', action: 'delete')) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.danger,
                          side: const BorderSide(color: AppTheme.danger),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Hapus Transaksi Ini',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                        onPressed: () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (c) => AlertDialog(
                              title: const Text('Hapus Transaksi?'),
                              content: Text(
                                  'Hapus "${item['judul']}" secara permanen?'),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.pop(c, false),
                                    child: const Text('Batal')),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.danger),
                                  onPressed: () => Navigator.pop(c, true),
                                  child: const Text('Hapus'),
                                ),
                              ],
                            ),
                          );
                          if (confirm == true) {
                            await ApiService.deleteTransaksi(
                                int.parse(item['id'].toString()));
                            if (ctx.mounted) Navigator.pop(ctx);
                            _loadData();
                          }
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Cari nama pos yang sedang aktif difilter
    String labelPos = 'TOTAL SALDO KAS KESELURUHAN';
    if (_selectedPosId != null) {
      final activePos = _posList.firstWhere(
        (p) => int.tryParse(p['id'].toString()) == _selectedPosId,
        orElse: () => null,
      );
      if (activePos != null) {
        labelPos = 'SALDO ${activePos['nama_pos'].toString().toUpperCase()}';
      }
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('Keuangan & Kas Masjid'),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Pengaturan Kas & Rekening',
            onPressed: _showManageMasterDialog,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Segarkan',
            onPressed: _loadData,
          ),
        ],
      ),
      floatingActionButton: ApiService.can('keuangan', action: 'create')
          ? FloatingActionButton.extended(
              onPressed: () => _showFormDialog(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Catat Kas'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                children: [
                  // Modern Gradient Header Card
                  Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF064E3B),
                          Color(0xFF047857),
                          Color(0xFF065F46)
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF065F46).withValues(alpha: 0.25),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                labelPos,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.shield_outlined,
                                      size: 12, color: Colors.white),
                                  SizedBox(width: 4),
                                  Text(
                                    'Kas Terverifikasi',
                                    style: TextStyle(
                                        color: Colors.white, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            AppFormatters.rupiah(_ringkasan['saldo_akhir']),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(Icons.arrow_downward_rounded,
                                            size: 14, color: Color(0xFF6EE7B7)),
                                        SizedBox(width: 4),
                                        Text('Masuk Bulan Ini',
                                            style: TextStyle(
                                                color: Colors.white70,
                                                fontSize: 11)),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        AppFormatters.rupiah(
                                            _ringkasan['pemasukan_bulan_ini']),
                                        style: const TextStyle(
                                          color: Color(0xFF6EE7B7),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                  height: 28, width: 1, color: Colors.white24),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(Icons.arrow_upward_rounded,
                                            size: 14, color: Color(0xFFFCA5A5)),
                                        SizedBox(width: 4),
                                        Text('Keluar Bulan Ini',
                                            style: TextStyle(
                                                color: Colors.white70,
                                                fontSize: 11)),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        AppFormatters.rupiah(_ringkasan[
                                            'pengeluaran_bulan_ini']),
                                        style: const TextStyle(
                                          color: Color(0xFFFCA5A5),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // ==========================================
                  // DAFTAR KAS SELECTOR
                  // ==========================================
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Daftar Kas',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildPosPill(
                            title: 'Semua Kas',
                            subtitle:
                                AppFormatters.rupiah(_ringkasan['saldo_akhir']),
                            selected: _selectedPosId == null,
                            onTap: () {
                              setState(() => _selectedPosId = null);
                              _loadData();
                            },
                          ),
                          ..._posList.map((pos) {
                            final id = int.tryParse(pos['id'].toString());
                            final nama = pos['nama_pos']?.toString() ?? '-';
                            final selected = _selectedPosId == id;
                            return Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: _buildPosPill(
                                title: nama,
                                subtitle:
                                    AppFormatters.rupiah(pos['saldo_pos']),
                                selected: selected,
                                onTap: () {
                                  setState(() => _selectedPosId = id);
                                  _loadData();
                                },
                              ),
                            );
                          }),
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: Tooltip(
                              message: 'Tambah Kas Baru',
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _showAddEditPosDialog(),
                                child: Container(
                                  width: 50,
                                  decoration: BoxDecoration(
                                    color: AppTheme.primary
                                        .withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                        color: AppTheme.primary
                                            .withValues(alpha: 0.3)),
                                  ),
                                  child: const Center(
                                    child: Icon(Icons.add_rounded,
                                        size: 24, color: AppTheme.primary),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Filter Bar (Mutasi, Tanggal, Kategori, Metode, Reset)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        // Filter Jenis Mutasi
                        _buildDropdownFilterChip(
                          label: _filterTipe == null
                              ? 'Semua Mutasi'
                              : (_filterTipe == 'pemasukan'
                                  ? 'Pemasukan'
                                  : 'Pengeluaran'),
                          isActive: _filterTipe != null,
                          icon: Icons.swap_vert_rounded,
                          onTap: () async {
                            final picked =
                                await _showPilihJenisMutasiBottomSheet(
                                    context, _filterTipe);
                            if (picked != null) {
                              setState(() => _filterTipe =
                                  picked == 'semua' ? null : picked);
                              _loadData();
                            }
                          },
                          onClear: _filterTipe != null
                              ? () {
                                  setState(() => _filterTipe = null);
                                  _loadData();
                                }
                              : null,
                        ),
                        const SizedBox(width: 8),

                        // Filter Tanggal
                        _buildDropdownFilterChip(
                          label: _filterTanggal != null
                              ? AppFormatters.tanggalIndo(_filterTanggal)
                              : 'Tanggal',
                          isActive: _filterTanggal != null,
                          icon: Icons.calendar_today_outlined,
                          onTap: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _filterTanggal != null
                                  ? (DateTime.tryParse(_filterTanggal!) ?? now)
                                  : now,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setState(() => _filterTanggal =
                                  picked.toIso8601String().substring(0, 10));
                              _loadData();
                            }
                          },
                          onClear: _filterTanggal != null
                              ? () {
                                  setState(() => _filterTanggal = null);
                                  _loadData();
                                }
                              : null,
                        ),
                        const SizedBox(width: 8),

                        // Filter Kategori
                        _buildDropdownFilterChip(
                          label: _filterKategoriId != null
                              ? (_kategoriList
                                      .firstWhere(
                                        (k) =>
                                            int.tryParse(k['id'].toString()) ==
                                            _filterKategoriId,
                                        orElse: () => null,
                                      )?['nama_kategori']
                                      ?.toString() ??
                                  'Kategori')
                              : 'Kategori',
                          isActive: _filterKategoriId != null,
                          icon: Icons.category_outlined,
                          onTap: () async {
                            final picked = await _showPilihKategoriBottomSheet(
                              context,
                              _filterTipe,
                              _filterKategoriId,
                            );
                            if (picked != null && picked['id'] != null) {
                              setState(() => _filterKategoriId =
                                  int.tryParse(picked['id'].toString()));
                              _loadData();
                            }
                          },
                          onClear: _filterKategoriId != null
                              ? () {
                                  setState(() => _filterKategoriId = null);
                                  _loadData();
                                }
                              : null,
                        ),
                        const SizedBox(width: 8),

                        // Filter Metode
                        _buildDropdownFilterChip(
                          label: _filterMetode != null
                              ? (_filterMetode == 'tunai'
                                  ? 'Tunai'
                                  : (_filterMetode == 'transfer'
                                      ? 'Transfer'
                                      : 'QRIS'))
                              : 'Metode',
                          isActive: _filterMetode != null,
                          icon: Icons.payments_outlined,
                          onTap: () async {
                            final picked = await _showPilihMetodeBottomSheet(
                                context, _filterMetode ?? 'tunai');
                            if (picked != null) {
                              setState(() => _filterMetode = picked);
                              _loadData();
                            }
                          },
                          onClear: _filterMetode != null
                              ? () {
                                  setState(() => _filterMetode = null);
                                  _loadData();
                                }
                              : null,
                        ),
                        // Tombol Reset Filter jika ada yang aktif
                        if (_filterTanggal != null ||
                            _filterKategoriId != null ||
                            _filterMetode != null ||
                            _filterTipe != null) ...[
                          const SizedBox(width: 8),
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () {
                              setState(() {
                                _filterTipe = null;
                                _filterTanggal = null;
                                _filterKategoriId = null;
                                _filterMetode = null;
                              });
                              _loadData();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                color: AppTheme.danger.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.refresh_rounded,
                                      size: 14, color: AppTheme.danger),
                                  SizedBox(width: 4),
                                  Text(
                                    'Reset',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.danger),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Daftar Transaksi
                  if (_transaksi.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 40, horizontal: 20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.cardBorder),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.receipt_long_outlined,
                              size: 48, color: AppTheme.textMuted),
                          SizedBox(height: 10),
                          Text(
                            'Belum ada transaksi pada kas ini',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textSecondary),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Tekan tombol "Catat Kas" untuk menambah transaksi baru',
                            style: TextStyle(
                                fontSize: 12, color: AppTheme.textMuted),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    ..._transaksi.map((item) {
                      final isMasuk = item['tipe'] == 'pemasukan';
                      final posNama = item['nama_pos']?.toString();
                      final proyekNama = item['nama_proyek']?.toString();

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppTheme.cardBorder),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _showFormDialog(
                                item: item as Map<String, dynamic>),
                            onLongPress: ApiService.can('keuangan',
                                    action: 'delete')
                                ? () async {
                                    final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (c) => AlertDialog(
                                        title: const Text('Hapus Transaksi?'),
                                        content: Text(
                                            'Hapus "${item['judul']}" secara permanen?'),
                                        actions: [
                                          TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(c, false),
                                              child: const Text('Batal')),
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    AppTheme.danger),
                                            onPressed: () =>
                                                Navigator.pop(c, true),
                                            child: const Text('Hapus'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirm == true) {
                                      await ApiService.deleteTransaksi(
                                          int.parse(item['id'].toString()));
                                      _loadData();
                                    }
                                  }
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: isMasuk
                                          ? AppTheme.successBg
                                          : AppTheme.dangerBg,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      isMasuk
                                          ? Icons.south_west_rounded
                                          : Icons.north_east_rounded,
                                      color: isMasuk
                                          ? AppTheme.success
                                          : AppTheme.danger,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item['judul']?.toString() ?? '-',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Text(
                                              AppFormatters.tanggalIndo(
                                                  item['tanggal']?.toString()),
                                              style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppTheme.textMuted),
                                            ),
                                            if (item['nama_kategori'] !=
                                                null) ...[
                                              const Text(' • ',
                                                  style: TextStyle(
                                                      color: AppTheme.textMuted,
                                                      fontSize: 12)),
                                              Expanded(
                                                child: Text(
                                                  item['nama_kategori']
                                                      .toString(),
                                                  style: const TextStyle(
                                                      fontSize: 12,
                                                      color: AppTheme
                                                          .textSecondary),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        if ((posNama != null &&
                                                posNama.isNotEmpty) ||
                                            (proyekNama != null &&
                                                proyekNama.isNotEmpty)) ...[
                                          const SizedBox(height: 4),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            children: [
                                              if (posNama != null &&
                                                  posNama.isNotEmpty)
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: AppTheme.primary
                                                        .withValues(
                                                            alpha: 0.08),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            4),
                                                  ),
                                                  child: Text(
                                                    posNama,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AppTheme.primary,
                                                    ),
                                                  ),
                                                ),
                                              if (proyekNama != null &&
                                                  proyekNama.isNotEmpty)
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: Colors.amber.shade700
                                                        .withValues(
                                                            alpha: 0.12),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            4),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                          Icons
                                                              .engineering_rounded,
                                                          size: 11,
                                                          color: Colors
                                                              .amber.shade900),
                                                      const SizedBox(width: 3),
                                                      Flexible(
                                                        child: Text(
                                                          proyekNama,
                                                          maxLines: 1,
                                                          overflow:
                                                              TextOverflow
                                                                  .ellipsis,
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color: Colors
                                                                .amber.shade900,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${isMasuk ? "+" : "-"} ${AppFormatters.rupiah(item['nominal'])}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: isMasuk
                                              ? AppTheme.success
                                              : AppTheme.danger,
                                        ),
                                      ),
                                      if (item['metode_pembayaran'] != null)
                                        Container(
                                          margin: const EdgeInsets.only(top: 4),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppTheme.background,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            item['metode_pembayaran']
                                                .toString()
                                                .toUpperCase(),
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.textSecondary,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 70),
                ],
              ),
            ),
    );
  }

  Widget _buildPosPill({
    required String title,
    String? subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.cardBorder,
            width: selected ? 1.5 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  )
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: selected ? Colors.white : AppTheme.textPrimary,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: selected ? Colors.white70 : AppTheme.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDropdownFilterChip({
    required String label,
    required bool isActive,
    required IconData icon,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isActive
              ? AppTheme.primary.withValues(alpha: 0.12)
              : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive ? AppTheme.primary : AppTheme.cardBorder,
            width: isActive ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 14,
                color: isActive ? AppTheme.primary : AppTheme.textMuted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                color: isActive ? AppTheme.primary : AppTheme.textPrimary,
              ),
            ),
            if (onClear != null) ...[
              const SizedBox(width: 6),
              InkWell(
                onTap: onClear,
                child:
                    const Icon(Icons.close, size: 14, color: AppTheme.primary),
              ),
            ] else ...[
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_down_rounded,
                  size: 16, color: AppTheme.textMuted),
            ],
          ],
        ),
      ),
    );
  }
}

class _BankTvTabWidget extends StatefulWidget {
  final BuildContext modalCtx;
  const _BankTvTabWidget({required this.modalCtx});

  @override
  State<_BankTvTabWidget> createState() => _BankTvTabWidgetState();
}

class _BankTvTabWidgetState extends State<_BankTvTabWidget> {
  static const _deviceChannel = MethodChannel('masjid_alfalah/device');

  late final TextEditingController _bankNamaCtrl;
  late final TextEditingController _bankNomorCtrl;
  late final TextEditingController _bankAtasNamaCtrl;
  bool _loading = true;
  bool _isSaving = false;
  bool _processingQris = false;
  bool _hasExistingQris = false;
  bool _removeQris = false;
  String? _qrisUpdatedAt;
  Uint8List? _newQrisBytes;
  String _newQrisMime = 'image/jpeg';
  String? _saveError;

  final List<String> _bankSuggestions = const [
    'BSI',
    'Bank Mandiri',
    'BCA',
    'BRI',
    'BNI',
    'Muamalat',
    'Jatim Syariah',
  ];

  @override
  void initState() {
    super.initState();
    _bankNamaCtrl = TextEditingController();
    _bankNomorCtrl = TextEditingController();
    _bankAtasNamaCtrl = TextEditingController();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await ApiService.getMasjidProfile();
      if (!mounted) return;

      String bankNama = profile['bank_nama']?.toString() ?? '';
      String bankNomor = profile['bank_nomor']?.toString() ?? '';
      String bankAtasNama = profile['bank_atas_nama']?.toString() ?? '';

      if (bankNama.isEmpty &&
          bankNomor.isEmpty &&
          profile['rekening_infaq'] != null) {
        final raw = profile['rekening_infaq'].toString();
        final parts = raw.split(' ');
        if (parts.length >= 2) {
          bankNama = parts[0];
          bankNomor = parts[1];
          final idxAn = raw.indexOf('a.n.');
          if (idxAn != -1) {
            bankAtasNama = raw.substring(idxAn + 4).trim();
          }
        }
      }

      if (bankNama.isEmpty) bankNama = 'BSI';
      if (bankNomor.isEmpty) bankNomor = '7123456789';
      if (bankAtasNama.isEmpty) bankAtasNama = 'DKM Masjid Al-Falah';

      setState(() {
        _bankNamaCtrl.text = bankNama;
        _bankNomorCtrl.text = bankNomor;
        _bankAtasNamaCtrl.text = bankAtasNama;
        _hasExistingQris = profile['has_qris'].toString() == '1';
        _qrisUpdatedAt = profile['updated_at']?.toString();
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _saveError = 'Gagal memuat pengaturan rekening: $e';
        });
      }
    }
  }

  Future<void> _pickQrisImage() async {
    setState(() => _saveError = null);
    try {
      final res =
          await _deviceChannel.invokeMapMethod<String, dynamic>('pickImage');
      if (res == null) return;
      final bytes = res['bytes'] as Uint8List?;
      if (bytes == null || bytes.isEmpty) return;

      setState(() => _processingQris = true);
      Uint8List finalBytes = bytes;
      String finalMime = (res['mimeType'] as String?) ?? 'image/jpeg';

      try {
        final comp = await _deviceChannel
            .invokeMapMethod<String, dynamic>('compressQris', {'bytes': bytes});
        if (comp != null && comp['bytes'] != null) {
          finalBytes = comp['bytes'] as Uint8List;
          finalMime = (comp['mimeType'] as String?) ?? 'image/jpeg';
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _newQrisBytes = finalBytes;
        _newQrisMime = finalMime;
        _removeQris = false;
        _processingQris = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _processingQris = false;
          _saveError = 'Gagal memilih gambar QRIS: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    _bankNamaCtrl.dispose();
    _bankNomorCtrl.dispose();
    _bankAtasNamaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pilihan Cepat Bank:',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _bankSuggestions.map((b) {
                final isSelected =
                    _bankNamaCtrl.text.trim().toLowerCase() == b.toLowerCase();
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(b),
                    selected: isSelected,
                    showCheckmark: false,
                    selectedColor: AppTheme.primaryBg,
                    backgroundColor: Colors.white,
                    side: BorderSide(
                      color: isSelected
                          ? AppTheme.primary
                          : AppTheme.cardBorder,
                      width: isSelected ? 1.4 : 1,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 11,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.w600,
                      color: isSelected
                          ? AppTheme.primary
                          : AppTheme.textSecondary,
                    ),
                    onSelected: (_) {
                      setState(() {
                        _bankNamaCtrl.text = b;
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          // Input Nama Bank
          TextField(
            controller: _bankNamaCtrl,
            decoration: const InputDecoration(
              labelText: 'Nama Bank *',
              hintText: 'Cth: BSI, Bank Mandiri, BCA',
              prefixIcon:
                  Icon(Icons.account_balance_outlined, size: 20),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),

          // Input Nomor Rekening
          TextField(
            controller: _bankNomorCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Nomor Rekening *',
              hintText: 'Cth: 7123456789',
              prefixIcon: Icon(Icons.pin_outlined, size: 20),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),

          // Input Atas Nama
          TextField(
            controller: _bankAtasNamaCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Atas Nama Rekening (a.n.) *',
              hintText: 'Cth: DKM Masjid Al-Falah',
              prefixIcon: Icon(Icons.badge_outlined, size: 20),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),

          // Bagian Upload Gambar QRIS TV
          const Text(
            'Gambar Kode QRIS Masjid (Tampil di Smart TV):',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            child: Row(
              children: [
                // Kotak Preview QRIS
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: _processingQris
                        ? const Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : _newQrisBytes != null
                            ? Image.memory(_newQrisBytes!, fit: BoxFit.contain)
                            : (_hasExistingQris && !_removeQris)
                                ? Image.network(
                                    ApiService.getQrisImageUrl(
                                        cacheKey: _qrisUpdatedAt),
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.qr_code_2_rounded,
                                      size: 44,
                                      color: AppTheme.textMuted,
                                    ),
                                  )
                                : const Icon(
                                    Icons.qr_code_2_rounded,
                                    size: 44,
                                    color: AppTheme.textMuted,
                                  ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _newQrisBytes != null
                            ? 'QRIS Baru Siap Disimpan (${(_newQrisBytes!.lengthInBytes / 1024).round()} KB)'
                            : (_hasExistingQris && !_removeQris)
                                ? 'QRIS Aktif Tampil di TV'
                                : 'Belum Ada Gambar QRIS',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Ditampilkan berdampingan di sebelah kiri nomor rekening pada layar Smart TV.',
                        style: TextStyle(
                            fontSize: 11, color: AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: AppTheme.primary,
                              side: const BorderSide(color: AppTheme.primary),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                            ),
                            onPressed: _processingQris ? null : _pickQrisImage,
                            icon: const Icon(Icons.qr_code_scanner_rounded,
                                size: 15),
                            label: Text(
                              (_newQrisBytes != null ||
                                      (_hasExistingQris && !_removeQris))
                                  ? 'Ganti QRIS'
                                  : 'Upload QRIS',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                          if (_newQrisBytes != null ||
                              (_hasExistingQris && !_removeQris))
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: AppTheme.danger,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                              ),
                              onPressed: () {
                                setState(() {
                                  _newQrisBytes = null;
                                  _removeQris = true;
                                });
                              },
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 15),
                              label: const Text('Hapus',
                                  style: TextStyle(fontSize: 11)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 16, color: AppTheme.textMuted),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Rekening & QRIS ini akan ditampilkan berjajar kiri-kanan pada panel informasi infaq & wakaf di layar Smart TV masjid.',
                    style: TextStyle(
                        fontSize: 11, color: AppTheme.textMuted),
                  ),
                ),
              ],
            ),
          ),
          if (_saveError != null) ...[
            const SizedBox(height: 10),
            Text(
              _saveError!,
              style: const TextStyle(fontSize: 12, color: AppTheme.danger),
            ),
          ],
          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _isSaving ||
                      _processingQris ||
                      !ApiService.can('keuangan', action: 'update')
                  ? null
                  : () async {
                      final nama = _bankNamaCtrl.text.trim();
                      final nomor = _bankNomorCtrl.text.trim();
                      final an = _bankAtasNamaCtrl.text.trim();

                      if (nama.isEmpty || nomor.isEmpty || an.isEmpty) {
                        setState(() {
                          _saveError = 'Semua field rekening wajib diisi.';
                        });
                        return;
                      }

                      setState(() {
                        _isSaving = true;
                        _saveError = null;
                      });

                      try {
                        final combined = '$nama $nomor a.n. $an';
                        final payload = <String, dynamic>{
                          'bank_nama': nama,
                          'bank_nomor': nomor,
                          'bank_atas_nama': an,
                          'rekening_infaq': combined,
                        };
                        if (_newQrisBytes != null) {
                          payload['qris_base64'] =
                              base64Encode(_newQrisBytes!);
                          payload['qris_mime'] = _newQrisMime;
                        } else if (_removeQris) {
                          payload['remove_qris'] = true;
                        }

                        await ApiService.updateMasjidProfile(payload);

                        if (mounted && widget.modalCtx.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'Pengaturan rekening & QRIS berhasil disimpan.'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                          Navigator.pop(widget.modalCtx);
                        }
                      } catch (e) {
                        if (mounted) {
                          setState(() {
                            _isSaving = false;
                            _saveError = 'Gagal menyimpan: $e';
                          });
                        }
                      }
                    },
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save_rounded, size: 20),
              label: Text(
                  _isSaving ? 'Menyimpan...' : 'Simpan Rekening & QRIS'),
            ),
          ),
        ],
      ),
    );
  }
}
