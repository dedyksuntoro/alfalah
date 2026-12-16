import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';
import '../../utils/formatters.dart';
import '../../utils/app_theme.dart';

class AcaraScreen extends StatefulWidget {
  const AcaraScreen({super.key});

  @override
  State<AcaraScreen> createState() => _AcaraScreenState();
}

class _AcaraScreenState extends State<AcaraScreen> {
  bool _loading = true;
  List<dynamic> _items = [];
  List<Map<String, dynamic>> _posList = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadPosKas() async {
    try {
      final rows = await ApiService.getPosKeuangan();
      if (mounted) {
        setState(() {
          _posList = rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.getAcara(),
        ApiService.getPosKeuangan().catchError((_) => <dynamic>[]),
      ]);
      if (!mounted) return;
      final rows = results[0];
      final posRows = results[1];
      setState(() {
        _items = rows;
        if (posRows.isNotEmpty) {
          _posList = posRows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat acara: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _getNamaPosLabel(int posId) {
    for (final p in _posList) {
      if (int.tryParse(p['id'].toString()) == posId) {
        return p['nama_pos']?.toString() ?? 'Kas #$posId';
      }
    }
    return _posList.isNotEmpty
        ? (_posList.first['nama_pos']?.toString() ?? 'Kas Operasional')
        : 'Kas Operasional & Harian Masjid';
  }

  double _getAvailableSaldoPos(int posId, {int? oldPosId, double oldAnggaran = 0}) {
    double saldo = 0;
    for (final p in _posList) {
      if (int.tryParse(p['id'].toString()) == posId) {
        saldo = double.tryParse(p['saldo_pos']?.toString() ?? '0') ?? 0;
        break;
      }
    }
    if (oldPosId != null && oldPosId == posId && oldAnggaran > 0) {
      saldo += oldAnggaran;
    }
    return saldo;
  }

  Future<int?> _showPilihPosKasBottomSheet(
    BuildContext parentCtx,
    int? currentPosId, {
    double requiredAnggaran = 0,
    int? oldPosId,
    double oldAnggaran = 0,
  }) async {
    await _loadPosKas();
    if (!parentCtx.mounted) return null;

    return await showModalBottomSheet<int>(
      context: parentCtx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String query = '';
        String? sheetError;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = _posList.where((p) {
              final nama = (p['nama_pos'] ?? '').toString().toLowerCase();
              final kode = (p['kode_pos'] ?? '').toString().toLowerCase();
              final ket = (p['keterangan'] ?? '').toString().toLowerCase();
              final q = query.toLowerCase().trim();
              return q.isEmpty || nama.contains(q) || kode.contains(q) || ket.contains(q);
            }).toList();

            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 12,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 20,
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
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pilih Sumber Kas Anggaran',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Anggaran acara otomatis tercatat sebagai pengeluaran kas ini',
                              style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20, color: AppTheme.textMuted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  if (sheetError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppTheme.dangerBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.danger.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded, size: 16, color: AppTheme.danger),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              sheetError!,
                              style: const TextStyle(fontSize: 12, color: AppTheme.danger, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Cari nama kas atau kode kas...',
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
                    onChanged: (val) => setSheetState(() => query = val),
                  ),
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(ctx).size.height * 0.45,
                    ),
                    child: filtered.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Text(
                                'Sumber kas tidak ditemukan',
                                style: TextStyle(color: AppTheme.textMuted),
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (_, index) {
                              final p = filtered[index];
                              final id = int.parse(p['id'].toString());
                              final nama = p['nama_pos']?.toString() ?? '-';
                              final kode = p['kode_pos']?.toString() ?? '';
                              final saldo = _getAvailableSaldoPos(
                                id,
                                oldPosId: oldPosId,
                                oldAnggaran: oldAnggaran,
                              );
                              final isSelected = id == currentPosId;
                              final isInsufficient = requiredAnggaran > 0 && saldo < requiredAnggaran;

                              return InkWell(
                                onTap: () {
                                  if (isInsufficient) {
                                    setSheetState(() {
                                      sheetError =
                                          'Saldo $nama (${AppFormatters.rupiah(saldo)}) tidak cukup untuk anggaran ${AppFormatters.rupiah(requiredAnggaran)}.';
                                    });
                                    return;
                                  }
                                  Navigator.pop(ctx, id);
                                },
                                borderRadius: BorderRadius.circular(14),
                                child: Opacity(
                                  opacity: isInsufficient ? 0.65 : 1.0,
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppTheme.primary.withValues(alpha: 0.06)
                                          : (isInsufficient ? Colors.grey.shade50 : Colors.white),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isSelected
                                            ? AppTheme.primary
                                            : (isInsufficient ? AppTheme.danger.withValues(alpha: 0.35) : AppTheme.cardBorder),
                                        width: isSelected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: isSelected ? AppTheme.primary : AppTheme.background,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Icon(
                                            Icons.account_balance_wallet_rounded,
                                            size: 18,
                                            color: isSelected ? Colors.white : AppTheme.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      nama,
                                                      style: TextStyle(
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 14,
                                                        color: isSelected ? AppTheme.primary : AppTheme.textPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                  if (kode.isNotEmpty)
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: AppTheme.background,
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        kode,
                                                        style: const TextStyle(
                                                          fontSize: 10,
                                                          fontWeight: FontWeight.bold,
                                                          color: AppTheme.textSecondary,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      'Saldo tersedia: ${AppFormatters.rupiah(saldo)}',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w600,
                                                        color: (saldo > 0 && !isInsufficient)
                                                            ? AppTheme.success
                                                            : AppTheme.danger,
                                                      ),
                                                    ),
                                                  ),
                                                  if (isInsufficient) ...[
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                                      decoration: BoxDecoration(
                                                        color: AppTheme.dangerBg,
                                                        borderRadius: BorderRadius.circular(4),
                                                      ),
                                                      child: const Text(
                                                        'Tidak Cukup',
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          fontWeight: FontWeight.bold,
                                                          color: AppTheme.danger,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        if (isSelected)
                                          const Icon(Icons.check_circle_rounded, color: AppTheme.primary, size: 20)
                                        else if (isInsufficient)
                                          const Icon(Icons.block_rounded, color: AppTheme.danger, size: 20)
                                        else
                                          Icon(Icons.radio_button_unchecked, color: Colors.grey.shade400, size: 20),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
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

  String _getKategoriAcaraLabel(String val) {
    switch (val) {
      case 'sosial':
        return 'Sosial / Santunan';
      case 'phbi':
        return 'PHBI';
      case 'ramadhan':
        return 'Ramadhan';
      case 'qurban':
        return 'Idul Adha & Qurban';
      case 'pemuda':
        return 'Remaja Masjid / RISMA';
      case 'lainnya':
        return 'Lainnya';
      default:
        return val.toUpperCase();
    }
  }

  Future<String?> _showPilihKategoriAcaraBottomSheet(BuildContext parentCtx, String currentKategori) async {
    final list = [
      {
        'value': 'sosial',
        'label': 'Sosial / Santunan',
        'desc': 'Kegiatan santunan yatim, dhuafa, dan bakti sosial',
        'icon': Icons.volunteer_activism_rounded,
      },
      {
        'value': 'phbi',
        'label': 'PHBI',
        'desc': 'Peringatan Hari Besar Islam (Maulid, Isra Mi\'raj, dll)',
        'icon': Icons.event_available_rounded,
      },
      {
        'value': 'ramadhan',
        'label': 'Ramadhan',
        'desc': 'Agenda buka bersama, tarawih, itikaf, & semarak Ramadhan',
        'icon': Icons.nights_stay_rounded,
      },
      {
        'value': 'qurban',
        'label': 'Idul Adha & Qurban',
        'desc': 'Pelaksanaan kurban & perayaan Idul Adha',
        'icon': Icons.celebration_rounded,
      },
      {
        'value': 'pemuda',
        'label': 'Remaja Masjid / RISMA',
        'desc': 'Kegiatan pemuda, pelatihan, kajian remaja, & olahraga',
        'icon': Icons.groups_rounded,
      },
      {
        'value': 'lainnya',
        'label': 'Lainnya',
        'desc': 'Kegiatan umum, musyawarah, dan gotong royong warga',
        'icon': Icons.more_horiz_rounded,
      },
    ];

    return await showModalBottomSheet<String>(
      context: parentCtx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = list.where((item) {
              final label = item['label'] as String;
              final desc = item['desc'] as String;
              final q = query.toLowerCase().trim();
              return q.isEmpty || label.toLowerCase().contains(q) || desc.toLowerCase().contains(q);
            }).toList();

            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 12,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 20,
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
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pilih Kategori Acara',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Pilih kategori untuk mempermudah klasifikasi acara',
                              style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20, color: AppTheme.textMuted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Cari kategori acara...',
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
                    onChanged: (val) {
                      setSheetState(() => query = val);
                    },
                  ),
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(ctx).size.height * 0.45,
                    ),
                    child: filtered.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Text(
                                'Kategori acara tidak ditemukan',
                                style: TextStyle(color: AppTheme.textMuted),
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (_, index) {
                              final item = filtered[index];
                              final val = item['value'] as String;
                              final label = item['label'] as String;
                              final desc = item['desc'] as String;
                              final icon = item['icon'] as IconData;
                              final isSelected = val == currentKategori;

                              return InkWell(
                                onTap: () => Navigator.pop(ctx, val),
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isSelected ? AppTheme.primary.withValues(alpha: 0.06) : Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected ? AppTheme.primary : AppTheme.cardBorder,
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: isSelected ? AppTheme.primary : AppTheme.background,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Icon(
                                          icon,
                                          size: 18,
                                          color: isSelected ? Colors.white : AppTheme.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              label,
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: isSelected ? AppTheme.primary : AppTheme.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              desc,
                                              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isSelected)
                                        const Icon(Icons.check_circle_rounded, color: AppTheme.primary, size: 20)
                                      else
                                        Icon(Icons.radio_button_unchecked, color: Colors.grey.shade400, size: 20),
                                    ],
                                  ),
                                ),
                              );
                            },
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

  Future<void> _showForm({Map<String, dynamic>? item}) async {
    if (_posList.isEmpty) {
      await _loadPosKas();
    }
    if (!mounted) return;

    final isEdit = item != null;
    final int? oldPosId = isEdit ? int.tryParse(item['pos_id']?.toString() ?? '') : null;
    final double oldAnggaran = isEdit ? (double.tryParse(item['anggaran']?.toString() ?? '0') ?? 0) : 0;

    final namaCtrl = TextEditingController(text: item?['nama_acara']?.toString() ?? '');
    final tanggalCtrl = TextEditingController(
      text: item != null ? (item['tanggal_mulai']?.toString() ?? '') : '',
    );
    final waktuCtrl = TextEditingController(text: item?['waktu']?.toString() ?? '');
    final lokasiCtrl = TextEditingController(text: item?['lokasi']?.toString() ?? '');
    final pjCtrl = TextEditingController(text: item?['penanggung_jawab']?.toString() ?? '');
    final anggaranCtrl = TextEditingController(
      text: item != null ? AppFormatters.formatNominalInput(item['anggaran']) : '0',
    );

    int? selectedPosId = item != null ? int.tryParse(item['pos_id']?.toString() ?? '') : null;
    final posCtrl = TextEditingController(
      text: selectedPosId != null ? (item?['nama_pos']?.toString() ?? _getNamaPosLabel(selectedPosId)) : '',
    );
    final deskripsiCtrl = TextEditingController(text: item?['deskripsi']?.toString() ?? '');
    String kategori = item != null ? (item['kategori'] ?? 'sosial').toString() : '';
    final kategoriCtrl = TextEditingController(
      text: kategori.isNotEmpty ? _getKategoriAcaraLabel(kategori) : '',
    );
    bool tampilTv = (item?['tampil_di_tv'] ?? 1).toString() == '1';
    String? namaError;
    String? kategoriError;
    String? tanggalError;
    String? waktuError;
    String? lokasiError;
    String? anggaranError;
    String? posError;
    String? submitError;
    bool isSaving = false;

    void revalidateAnggaranAndKas() {
      final raw = anggaranCtrl.text.trim();
      if (raw.contains('.') || raw.contains(',')) {
        anggaranError = 'Tanpa titik atau koma';
        posError = null;
        return;
      }
      final nom = double.tryParse(raw) ?? 0;
      if (nom <= 0) {
        anggaranError = null;
        posError = null;
        return;
      }
      if (selectedPosId == null) {
        anggaranError = null;
        posError = null;
        return;
      }
      final saldoTersedia = _getAvailableSaldoPos(
        selectedPosId!,
        oldPosId: oldPosId,
        oldAnggaran: oldAnggaran,
      );
      if (nom > saldoTersedia) {
        anggaranError = 'Melebihi saldo kas';
        posError = 'Saldo kas tidak mencukupi (Tersedia: ${AppFormatters.rupiah(saldoTersedia)})';
      } else {
        anggaranError = null;
        posError = null;
      }
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 12,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + MediaQuery.of(ctx).padding.bottom + 24,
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
                      isEdit ? 'Edit Agenda Acara' : 'Tambah Agenda Acara',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20, color: AppTheme.textMuted),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: namaCtrl,
                  decoration: InputDecoration(
                    labelText: 'Nama Kegiatan / Acara *',
                    errorText: namaError,
                  ),
                  onChanged: (v) {
                    if (namaError != null) setModalState(() => namaError = null);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: kategoriCtrl,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Kategori Acara *',
                          hintText: 'Pilih kategori',
                          errorText: kategoriError,
                          suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textMuted),
                        ),
                        onTap: () async {
                          final selected = await _showPilihKategoriAcaraBottomSheet(ctx, kategori);
                          if (selected != null) {
                            setModalState(() {
                              kategori = selected;
                              kategoriCtrl.text = _getKategoriAcaraLabel(selected);
                              kategoriError = null;
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: tanggalCtrl,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Tanggal Mulai *',
                          hintText: 'Pilih tanggal',
                          errorText: tanggalError,
                          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18, color: AppTheme.textMuted),
                        ),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: DateTime.tryParse(tanggalCtrl.text) ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setModalState(() {
                              tanggalCtrl.text = picked.toIso8601String().substring(0, 10);
                              tanggalError = null;
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: waktuCtrl,
                        decoration: InputDecoration(
                          labelText: 'Waktu Pelaksanaan *',
                          hintText: 'Cth: 08:00 WIB - Selesai',
                          errorText: waktuError,
                        ),
                        onChanged: (v) {
                          if (waktuError != null) setModalState(() => waktuError = null);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: lokasiCtrl,
                        decoration: InputDecoration(
                          labelText: 'Lokasi Acara *',
                          hintText: 'Cth: Kompleks Masjid Al-Falah',
                          errorText: lokasiError,
                        ),
                        onChanged: (v) {
                          if (lokasiError != null) setModalState(() => lokasiError = null);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: pjCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Penanggung Jawab',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: anggaranCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Anggaran (Rp)',
                          errorText: anggaranError,
                        ),
                        onChanged: (v) {
                          setModalState(() {
                            revalidateAnggaranAndKas();
                            if (submitError != null) submitError = null;
                          });
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Builder(
                  builder: (_) {
                    final currentNominal = double.tryParse(anggaranCtrl.text.trim()) ?? 0;
                    final isKasRequired = currentNominal > 0;
                    final helper = selectedPosId != null
                        ? 'Saldo tersedia: ${AppFormatters.rupiah(_getAvailableSaldoPos(selectedPosId!, oldPosId: oldPosId, oldAnggaran: oldAnggaran))}'
                        : (isKasRequired
                            ? 'Wajib dipilih karena anggaran > Rp 0'
                            : 'Opsional jika anggaran Rp 0');

                    return TextField(
                      controller: posCtrl,
                      readOnly: true,
                      decoration: InputDecoration(
                        labelText: isKasRequired ? 'Sumber Kas Anggaran *' : 'Sumber Kas Anggaran',
                        hintText: 'Pilih sumber kas anggaran',
                        helperText: helper,
                        errorText: posError,
                        prefixIcon: const Icon(Icons.account_balance_wallet_outlined, size: 18, color: AppTheme.primary),
                        suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textMuted),
                      ),
                      onTap: () async {
                        final pickedPos = await _showPilihPosKasBottomSheet(
                          ctx,
                          selectedPosId,
                          requiredAnggaran: currentNominal,
                          oldPosId: oldPosId,
                          oldAnggaran: oldAnggaran,
                        );
                        if (pickedPos != null) {
                          setModalState(() {
                            selectedPosId = pickedPos;
                            posCtrl.text = _getNamaPosLabel(pickedPos);
                            revalidateAnggaranAndKas();
                            if (submitError != null) submitError = null;
                          });
                        }
                      },
                    );
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: deskripsiCtrl,
                  maxLines: 2,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: const InputDecoration(
                    labelText: 'Keterangan Acara',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Tampilkan di TV Masjid',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Agenda acara akan ditampilkan pada slide Smart TV',
                          style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                        ),
                        value: tampilTv,
                        activeTrackColor: AppTheme.primary,
                        onChanged: (v) => setModalState(() => tampilTv = v),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (submitError != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: AppTheme.dangerBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.danger.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      submitError!,
                      style: const TextStyle(fontSize: 12, color: AppTheme.danger, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: isSaving
                        ? null
                        : () async {
                            bool hasError = false;
                            setModalState(() {
                              if (namaCtrl.text.trim().isEmpty) {
                                namaError = 'Nama kegiatan / acara wajib diisi';
                                hasError = true;
                              }
                              if (kategori.trim().isEmpty) {
                                kategoriError = 'Wajib dipilih';
                                hasError = true;
                              }
                              if (tanggalCtrl.text.trim().isEmpty) {
                                tanggalError = 'Wajib diisi';
                                hasError = true;
                              }
                              if (waktuCtrl.text.trim().isEmpty) {
                                waktuError = 'Wajib diisi';
                                hasError = true;
                              }
                              if (lokasiCtrl.text.trim().isEmpty) {
                                lokasiError = 'Wajib diisi';
                                hasError = true;
                              }
                              if (anggaranCtrl.text.contains('.') || anggaranCtrl.text.contains(',')) {
                                anggaranError = 'Tanpa titik atau koma';
                                hasError = true;
                              }
                            });

                            if (hasError) return;

                            final nominalAnggaran = double.tryParse(anggaranCtrl.text.trim()) ?? 0;
                            if (nominalAnggaran > 0 && selectedPosId == null) {
                              setModalState(() {
                                posError = 'Sumber kas anggaran wajib dipilih jika anggaran > Rp 0';
                              });
                              return;
                            }

                            if (nominalAnggaran > 0 && selectedPosId != null) {
                              final saldoTersedia = _getAvailableSaldoPos(
                                selectedPosId!,
                                oldPosId: oldPosId,
                                oldAnggaran: oldAnggaran,
                              );

                              if (nominalAnggaran > saldoTersedia) {
                                setModalState(() {
                                  revalidateAnggaranAndKas();
                                  submitError =
                                      'Anggaran (${AppFormatters.rupiah(nominalAnggaran)}) tidak boleh melebihi saldo ${_getNamaPosLabel(selectedPosId!)} (${AppFormatters.rupiah(saldoTersedia)}).';
                                });
                                return;
                              }
                            }

                            setModalState(() {
                              isSaving = true;
                              submitError = null;
                            });

                            final payload = {
                              'nama_acara': namaCtrl.text.trim(),
                              'kategori': kategori,
                              'tanggal_mulai': tanggalCtrl.text.trim(),
                              'waktu': waktuCtrl.text.trim(),
                              'lokasi': lokasiCtrl.text.trim(),
                              'penanggung_jawab': pjCtrl.text.trim(),
                              'anggaran': nominalAnggaran,
                              'pos_id': selectedPosId,
                              'deskripsi': deskripsiCtrl.text.trim(),
                              'tampil_di_tv': tampilTv ? 1 : 0,
                            };
                            try {
                              if (isEdit) {
                                await ApiService.updateAcara(int.parse(item['id'].toString()), payload);
                              } else {
                                await ApiService.createAcara(payload);
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                              await _loadData();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isEdit
                                          ? 'Perubahan acara & anggaran berhasil disimpan'
                                          : 'Acara baru berhasil ditambahkan',
                                    ),
                                  ),
                                );
                              }
                            } catch (e) {
                              if (ctx.mounted) {
                                setModalState(() {
                                  isSaving = false;
                                  submitError = 'Gagal menyimpan: $e';
                                });
                              }
                            }
                          },
                    child: isSaving
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              ),
                              SizedBox(width: 10),
                              Text('Menyimpan...'),
                            ],
                          )
                        : Text(isEdit ? 'Simpan Perubahan' : 'Tambah Acara'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('Agenda & Acara Masjid'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Segarkan',
            onPressed: _loadData,
          ),
        ],
      ),
      floatingActionButton: ApiService.can('acara', action: 'create')
          ? FloatingActionButton.extended(
              onPressed: () => _showForm(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah Acara'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: _items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: const BoxDecoration(
                                color: AppTheme.warningBg,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.event_available_rounded, size: 40, color: AppTheme.warning),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Belum Ada Agenda Acara',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.textPrimary),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Catat kegiatan PHBI, santunan sosial, atau program qurban/ramadhan.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                      itemCount: _items.length,
                      itemBuilder: (ctx, i) {
                        final item = _items[i] as Map<String, dynamic>;
                        final onTv = item['tampil_di_tv'].toString() == '1';
                        final double anggaran = double.tryParse(item['anggaran']?.toString() ?? '0') ?? 0;
                        final String namaPos = item['nama_pos']?.toString() ??
                            _getNamaPosLabel(int.tryParse(item['pos_id']?.toString() ?? '1') ?? 1);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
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
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppTheme.warningBg,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        (item['kategori'] ?? 'sosial').toString().toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.accent,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    if (onTv)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF065F46).withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: const Row(
                                          children: [
                                            Icon(Icons.tv, size: 12, color: AppTheme.primary),
                                            SizedBox(width: 4),
                                            Text(
                                              'Tampil di TV',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: AppTheme.primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  item['nama_acara']?.toString() ?? '-',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.calendar_today, size: 15, color: AppTheme.accent),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${AppFormatters.tanggalIndo(item['tanggal_mulai']?.toString())} • ${item['waktu']}',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(Icons.location_on_outlined, size: 15, color: AppTheme.textMuted),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        '${item['lokasi']} • PJ: ${item['penanggung_jawab'] ?? "-"}',
                                        style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                                      ),
                                    ),
                                  ],
                                ),
                                if (anggaran > 0) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: AppTheme.successBg,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.account_balance_wallet_outlined,
                                          size: 14,
                                          color: AppTheme.success,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            'Anggaran: ${AppFormatters.rupiah(anggaran)} • $namaPos',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.success,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const Divider(height: 22, color: AppTheme.cardBorder),
                                if (ApiService.can('acara', action: 'update') || ApiService.can('acara', action: 'delete'))
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      if (ApiService.can('acara', action: 'update'))
                                        TextButton.icon(
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          ),
                                          onPressed: () => _showForm(item: item),
                                          icon: const Icon(Icons.edit_outlined, size: 16),
                                          label: const Text('Ubah'),
                                        ),
                                      if (ApiService.can('acara', action: 'update') && ApiService.can('acara', action: 'delete'))
                                        const SizedBox(width: 6),
                                      if (ApiService.can('acara', action: 'delete'))
                                        TextButton.icon(
                                          style: TextButton.styleFrom(
                                            foregroundColor: AppTheme.danger,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          ),
                                          onPressed: () async {
                                            final ok = await showDialog<bool>(
                                              context: context,
                                              builder: (c) => AlertDialog(
                                                title: const Text('Hapus Acara?'),
                                                content: Text(
                                                  anggaran > 0
                                                      ? 'Hapus acara "${item['nama_acara']}"?\n\nCatatan pengeluaran anggaran acara ini di modul Keuangan juga akan ikut dihapus otomatis.'
                                                      : 'Hapus acara "${item['nama_acara']}"?',
                                                ),
                                                actions: [
                                                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
                                                  ElevatedButton(
                                                    style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
                                                    onPressed: () => Navigator.pop(c, true),
                                                    child: const Text('Hapus'),
                                                  ),
                                                ],
                                              ),
                                            );
                                            if (ok == true) {
                                              await ApiService.deleteAcara(int.parse(item['id'].toString()));
                                              _loadData();
                                            }
                                          },
                                          icon: const Icon(Icons.delete_outline, size: 16),
                                          label: const Text('Hapus'),
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
