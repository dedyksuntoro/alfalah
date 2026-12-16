import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';
import '../../utils/formatters.dart';
import '../../utils/app_theme.dart';

class ProyekScreen extends StatefulWidget {
  const ProyekScreen({super.key});

  @override
  State<ProyekScreen> createState() => _ProyekScreenState();
}

class _ProyekScreenState extends State<ProyekScreen> {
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
      final posRows = await ApiService.getPosKeuangan();
      if (!mounted) return;
      setState(() {
        _posList =
            posRows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    } catch (_) {}
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.getProyek(),
        ApiService.getPosKeuangan().catchError((_) => <dynamic>[]),
      ]);
      if (!mounted) return;
      final rows = results[0];
      final posRows = results[1];
      setState(() {
        _items = rows;
        if (posRows.isNotEmpty) {
          _posList =
              posRows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat proyek: $e')),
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
    return 'Kas #$posId';
  }

  double _getSaldoPos(int posId) {
    for (final p in _posList) {
      if (int.tryParse(p['id'].toString()) == posId) {
        return double.tryParse(p['saldo_pos']?.toString() ?? '0') ?? 0;
      }
    }
    return 0;
  }

  String _getStatusLabel(String? val) {
    if (val == null || val.isEmpty) return '';
    switch (val) {
      case 'perencanaan':
        return 'Perencanaan';
      case 'selesai':
        return 'Selesai';
      case 'tertunda':
        return 'Tertunda';
      case 'pengerjaan':
      case 'berjalan':
      default:
        return 'Pengerjaan';
    }
  }

  String _getMetodeLabel(String val) {
    switch (val) {
      case 'transfer':
        return 'Transfer Bank';
      case 'qris':
        return 'QRIS';
      case 'tunai':
      default:
        return 'Tunai / Cash';
    }
  }

  Future<String?> _showPilihStatusProyekBottomSheet(
      BuildContext parentCtx, String currentStatus) async {
    final options = [
      {
        'value': 'pengerjaan',
        'title': 'Pengerjaan',
        'desc': 'Proyek aktif dan sedang dalam tahap pengerjaan',
        'icon': Icons.trending_up_rounded,
        'color': AppTheme.info,
      },
      {
        'value': 'perencanaan',
        'title': 'Perencanaan',
        'desc': 'Tahap perancangan dan persiapan anggaran',
        'icon': Icons.pending_actions_rounded,
        'color': const Color(0xFF8B5CF6),
      },
      {
        'value': 'selesai',
        'title': 'Selesai',
        'desc': 'Pengerjaan proyek telah dinyatakan rampung',
        'icon': Icons.check_circle_outline_rounded,
        'color': AppTheme.success,
      },
      {
        'value': 'tertunda',
        'title': 'Tertunda',
        'desc': 'Pengerjaan ditangguhkan sementara waktu',
        'icon': Icons.pause_circle_outline_rounded,
        'color': AppTheme.danger,
      },
    ];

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
                const Expanded(
                  child: Text(
                    'Pilih Status Proyek',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close,
                      size: 20, color: AppTheme.textMuted),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...options.map((opt) {
              final val = opt['value'] as String;
              final isSelected = (val == currentStatus) ||
                  (val == 'pengerjaan' && currentStatus == 'berjalan');
              final color = opt['color'] as Color;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? color.withValues(alpha: 0.08)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? color : AppTheme.cardBorder,
                  ),
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child:
                          Icon(opt['icon'] as IconData, size: 18, color: color),
                    ),
                    title: Text(
                      opt['title'] as String,
                      style: TextStyle(
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w600,
                        fontSize: 14,
                        color: isSelected ? color : AppTheme.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      opt['desc'] as String,
                      style: const TextStyle(
                          fontSize: 12, color: AppTheme.textMuted),
                    ),
                    trailing: isSelected
                        ? Icon(Icons.check_circle_rounded,
                            color: color, size: 20)
                        : null,
                    onTap: () => Navigator.pop(ctx, val),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // ==================== BOTTOM SHEET: PILIH KAS PENAMPUNG PROYEK ====================
  Future<int?> _showPilihPosKasBottomSheet(
      BuildContext parentCtx, int? currentPosId) async {
    await _loadPosKas();
    if (!parentCtx.mounted) return null;

    return await showModalBottomSheet<int>(
      context: parentCtx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = _posList.where((p) {
              final nama = (p['nama_pos'] ?? '').toString().toLowerCase();
              final kode = (p['kode_pos'] ?? '').toString().toLowerCase();
              final q = query.toLowerCase().trim();
              return q.isEmpty || nama.contains(q) || kode.contains(q);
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
                bottom: MediaQuery.of(ctx).viewInsets.bottom +
                    MediaQuery.of(ctx).padding.bottom +
                    20,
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
                              'Pilih Kas Penampung Proyek',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Dana wakaf masuk & biaya proyek otomatis tercatat di buku kas ini',
                              style: TextStyle(
                                  fontSize: 12, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close,
                            size: 20, color: AppTheme.textMuted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Cari nama kas atau kode kas...',
                      prefixIcon: const Icon(Icons.search,
                          size: 20, color: AppTheme.textMuted),
                      isDense: true,
                      filled: true,
                      fillColor: AppTheme.background,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            const BorderSide(color: AppTheme.cardBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            const BorderSide(color: AppTheme.cardBorder),
                      ),
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                        borderSide:
                            BorderSide(color: AppTheme.primary, width: 1.5),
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
                              child: Text('Kas tidak ditemukan',
                                  style: TextStyle(color: AppTheme.textMuted)),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, index) {
                              final p = filtered[index];
                              final id = int.parse(p['id'].toString());
                              final nama = p['nama_pos']?.toString() ?? '-';
                              final kode = p['kode_pos']?.toString() ?? '';
                              final saldo = double.tryParse(
                                      p['saldo_pos']?.toString() ?? '0') ??
                                  0;
                              final isSelected =
                                  currentPosId != null && id == currentPosId;

                              return InkWell(
                                onTap: () => Navigator.pop(ctx, id),
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppTheme.primary
                                            .withValues(alpha: 0.06)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppTheme.primary
                                          : AppTheme.cardBorder,
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? AppTheme.primary
                                              : AppTheme.background,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Icon(
                                          Icons.account_balance_wallet_rounded,
                                          size: 18,
                                          color: isSelected
                                              ? Colors.white
                                              : AppTheme.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    nama,
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 14,
                                                      color: isSelected
                                                          ? AppTheme.primary
                                                          : AppTheme
                                                              .textPrimary,
                                                    ),
                                                  ),
                                                ),
                                                if (kode.isNotEmpty)
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 6,
                                                        vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          AppTheme.background,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              6),
                                                    ),
                                                    child: Text(
                                                      kode,
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color: AppTheme
                                                            .textSecondary,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              saldo > 0
                                                  ? 'Saldo kas saat ini: ${AppFormatters.rupiah(saldo)}'
                                                  : 'Saldo kas saat ini: Rp 0 (Siap menampung dana masuk)',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: saldo > 0
                                                    ? AppTheme.success
                                                    : AppTheme.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      if (isSelected)
                                        const Icon(Icons.check_circle_rounded,
                                            color: AppTheme.primary, size: 20)
                                      else
                                        Icon(Icons.radio_button_unchecked,
                                            color: Colors.grey.shade400,
                                            size: 20),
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

  // ==================== BOTTOM SHEET: PILIH METODE PEMBAYARAN ====================
  Future<String?> _showPilihMetodeBottomSheet(
      BuildContext parentCtx, String currentMetode) async {
    final options = [
      {
        'value': 'tunai',
        'label': 'Tunai / Cash',
        'desc': 'Penyerahan uang tunai langsung'
      },
      {
        'value': 'transfer',
        'label': 'Transfer Bank',
        'desc': 'Transfer rekening bank masjid'
      },
      {'value': 'qris', 'label': 'QRIS', 'desc': 'Scan barcode QRIS masjid'},
    ];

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
                const Expanded(
                  child: Text(
                    'Pilih Metode Pembayaran',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close,
                      size: 20, color: AppTheme.textMuted),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...options.map((opt) {
              final val = opt['value']!;
              final isSelected = val == currentMetode;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppTheme.primary.withValues(alpha: 0.08)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color:
                          isSelected ? AppTheme.primary : AppTheme.cardBorder),
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    title: Text(
                      opt['label']!,
                      style: TextStyle(
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.w600,
                          fontSize: 14),
                    ),
                    subtitle: Text(opt['desc']!,
                        style: const TextStyle(
                            fontSize: 12, color: AppTheme.textMuted)),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle_rounded,
                            color: AppTheme.primary, size: 20)
                        : null,
                    onTap: () => Navigator.pop(ctx, val),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // ==================== MODAL TERIMA WAKAF/DANA ATAU CATAT BIAYA PROYEK ====================
  Future<void> _showCatatMutasiForm(Map<String, dynamic> item,
      {required bool isPengeluaran}) async {
    if (_posList.isEmpty) {
      await _loadPosKas();
    }
    if (!mounted) return;

    final proyekId = int.parse(item['id'].toString());
    final namaProyek = item['nama_proyek']?.toString() ?? 'Proyek';
    final pjDefault =
        item['penanggung_jawab']?.toString() ?? 'Panitia Pembangunan';
    final sisaDana =
        double.tryParse(item['sisa_dana_proyek']?.toString() ?? '0') ?? 0;
    final posId = int.tryParse(item['pos_id']?.toString() ?? '') ?? 2;
    final namaPos = item['nama_pos']?.toString() ?? _getNamaPosLabel(posId);
    final saldoKas = _getSaldoPos(posId);
    final isDanaKosong = isPengeluaran && (sisaDana <= 0 || saldoKas <= 0);

    final nominalCtrl = TextEditingController();
    final pihakCtrl =
        TextEditingController(text: isPengeluaran ? pjDefault : '');
    final tanggalCtrl = TextEditingController(
        text: DateTime.now().toIso8601String().substring(0, 10));
    String metode = 'tunai';
    final metodeCtrl = TextEditingController(text: _getMetodeLabel(metode));
    final ketCtrl = TextEditingController();

    String? nominalError;
    String? pihakError;
    String? submitError;
    bool isSaving = false;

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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isPengeluaran
                                ? 'Catat Biaya Proyek'
                                : 'Terima Wakaf / Dana Proyek',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            namaProyek,
                            style: const TextStyle(
                                fontSize: 12, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close,
                          size: 20, color: AppTheme.textMuted),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDanaKosong
                        ? AppTheme.dangerBg
                        : (isPengeluaran
                            ? AppTheme.warningBg
                            : AppTheme.successBg),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isDanaKosong
                            ? Icons.warning_amber_rounded
                            : (isPengeluaran
                                ? Icons.construction_rounded
                                : Icons.volunteer_activism_rounded),
                        color: isDanaKosong
                            ? AppTheme.danger
                            : (isPengeluaran
                                ? AppTheme.warning
                                : AppTheme.success),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isPengeluaran
                              ? (sisaDana <= 0
                                  ? 'Belum ada dana proyek yang masuk (Sisa dana: Rp 0). Silakan terima wakaf/dana terlebih dahulu.'
                                  : 'Sisa dana proyek: ${AppFormatters.rupiah(sisaDana)} • Saldo $namaPos: ${AppFormatters.rupiah(saldoKas)}')
                              : 'Otomatis menambah dana terkumpul proyek & masuk ke $namaPos',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDanaKosong
                                ? AppTheme.danger
                                : (isPengeluaran
                                    ? AppTheme.warning
                                    : AppTheme.success),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nominalCtrl,
                  keyboardType: TextInputType.number,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: isPengeluaran
                        ? 'Nominal Biaya / Pengeluaran (Rp) *'
                        : 'Nominal Wakaf / Dana (Rp) *',
                    hintText: 'Cth: 1000000',
                    errorText: nominalError,
                  ),
                  onChanged: (v) {
                    setModalState(() {
                      if (v.contains('.') || v.contains(',')) {
                        nominalError = 'Tanpa titik atau koma';
                      } else {
                        final nom = double.tryParse(v.trim()) ?? 0;
                        if (isPengeluaran && sisaDana <= 0) {
                          nominalError =
                              'Belum ada dana proyek yang masuk (Sisa dana: Rp 0)';
                        } else if (isPengeluaran && saldoKas <= 0) {
                          nominalError =
                              'Kas $namaPos belum memiliki saldo dana masuk (Rp 0)';
                        } else if (isPengeluaran && nom > sisaDana) {
                          nominalError =
                              'Melebihi sisa dana proyek (${AppFormatters.rupiah(sisaDana)})';
                        } else if (isPengeluaran && nom > saldoKas) {
                          nominalError =
                              'Melebihi saldo $namaPos (${AppFormatters.rupiah(saldoKas)})';
                        } else {
                          nominalError = null;
                        }
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pihakCtrl,
                  decoration: InputDecoration(
                    labelText: isPengeluaran
                        ? 'Penerima / Toko / Tukang *'
                        : 'Nama Wakif / Donatur (Kosongi jika Hamba Allah)',
                    hintText: isPengeluaran
                        ? 'Cth: TB. Sumber Bangunan / Tukang'
                        : 'Cth: Bpk. H. Sulaiman / Hamba Allah',
                    errorText: pihakError,
                  ),
                  onChanged: (_) {
                    if (pihakError != null) {
                      setModalState(() => pihakError = null);
                    }
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: metodeCtrl,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: 'Metode',
                          suffixIcon: Icon(Icons.keyboard_arrow_down_rounded,
                              color: AppTheme.textMuted),
                        ),
                        onTap: () async {
                          final picked =
                              await _showPilihMetodeBottomSheet(ctx, metode);
                          if (picked != null) {
                            setModalState(() {
                              metode = picked;
                              metodeCtrl.text = _getMetodeLabel(picked);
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
                        decoration: const InputDecoration(
                          labelText: 'Tanggal',
                          suffixIcon: Icon(Icons.calendar_today_outlined,
                              size: 18, color: AppTheme.textMuted),
                        ),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: DateTime.tryParse(tanggalCtrl.text) ??
                                DateTime.now(),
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
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ketCtrl,
                  maxLines: 2,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: InputDecoration(
                    labelText: isPengeluaran
                        ? 'Rincian Penggunaan Dana'
                        : 'Catatan Wakaf (Opsional)',
                    hintText: isPengeluaran
                        ? 'Cth: Pembelian 50 sak semen & pasir cor'
                        : 'Cth: Wakaf atas nama keluarga besar Bpk. Sulaiman',
                    alignLabelWithHint: true,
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
                      border: Border.all(
                          color: AppTheme.danger.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      submitError!,
                      style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.danger,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isPengeluaran ? AppTheme.warning : AppTheme.primary,
                    ),
                    onPressed: isSaving
                        ? null
                        : () async {
                            final rawNom = nominalCtrl.text.trim();
                            if (rawNom.isEmpty ||
                                rawNom.contains('.') ||
                                rawNom.contains(',')) {
                              setModalState(() => nominalError =
                                  'Masukkan angka nominal tanpa titik/koma');
                              return;
                            }
                            final nom = double.tryParse(rawNom) ?? 0;
                            if (nom <= 0) {
                              setModalState(() =>
                                  nominalError = 'Nominal harus lebih dari 0');
                              return;
                            }
                            if (isPengeluaran && sisaDana <= 0) {
                              setModalState(() {
                                nominalError =
                                    'Belum ada dana proyek yang masuk (Sisa dana: Rp 0)';
                              });
                              return;
                            }
                            if (isPengeluaran && saldoKas <= 0) {
                              setModalState(() {
                                nominalError =
                                    'Kas $namaPos belum memiliki saldo dana masuk (Rp 0)';
                              });
                              return;
                            }
                            if (isPengeluaran && nom > sisaDana) {
                              setModalState(() {
                                nominalError =
                                    'Melebihi sisa dana proyek (${AppFormatters.rupiah(sisaDana)})';
                              });
                              return;
                            }
                            if (isPengeluaran && nom > saldoKas) {
                              setModalState(() {
                                nominalError =
                                    'Melebihi saldo $namaPos (${AppFormatters.rupiah(saldoKas)})';
                              });
                              return;
                            }
                            if (isPengeluaran &&
                                pihakCtrl.text.trim().isEmpty) {
                              setModalState(() => pihakError =
                                  'Penerima / toko / tukang wajib diisi');
                              return;
                            }

                            setModalState(() {
                              isSaving = true;
                              submitError = null;
                            });

                            try {
                              await ApiService.catatTransaksiProyek(proyekId, {
                                'tipe':
                                    isPengeluaran ? 'pengeluaran' : 'pemasukan',
                                'nominal': nom,
                                'donatur_atau_penerima':
                                    pihakCtrl.text.trim().isNotEmpty
                                        ? pihakCtrl.text.trim()
                                        : (isPengeluaran
                                            ? pjDefault
                                            : 'Hamba Allah (Wakif)'),
                                'metode_pembayaran': metode,
                                'tanggal': tanggalCtrl.text.trim(),
                                'keterangan': ketCtrl.text.trim(),
                              });
                              if (ctx.mounted) Navigator.pop(ctx);
                              await _loadData();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isPengeluaran
                                          ? 'Biaya proyek berhasil dicatat & saldo kas terpotong'
                                          : 'Dana proyek berhasil dicatat & masuk ke kas keuangan',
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
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : Text(isPengeluaran
                            ? 'Simpan Biaya Proyek'
                            : 'Simpan Dana Masuk'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==================== BOTTOM SHEET: RIWAYAT WAKIF & BIAYA PROYEK ====================
  Future<void> _showRiwayatMutasiBottomSheet(Map<String, dynamic> item) async {
    final proyekId = int.parse(item['id'].toString());
    final namaProyek = item['nama_proyek']?.toString() ?? 'Proyek';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FutureBuilder<List<dynamic>>(
        future: ApiService.getMutasiProyek(proyekId),
        builder: (ctx, snap) {
          final list = snap.data ?? [];
          return Container(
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Riwayat Wakif & Biaya Proyek',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary),
                          ),
                          const SizedBox(height: 2),
                          Text(namaProyek,
                              style: const TextStyle(
                                  fontSize: 12, color: AppTheme.textMuted)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close,
                          size: 20, color: AppTheme.textMuted),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.55,
                  ),
                  child: snap.connectionState == ConnectionState.waiting
                      ? const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      : list.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(32),
                              child: Center(
                                child: Text(
                                  'Belum ada catatan dana wakaf masuk maupun pengeluaran biaya proyek.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: AppTheme.textMuted, fontSize: 13),
                                ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: list.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 12),
                              itemBuilder: (_, idx) {
                                final m = list[idx];
                                final isMasuk =
                                    (m['tipe'] ?? 'pemasukan') == 'pemasukan';
                                final pihak =
                                    m['donatur_atau_penerima']?.toString() ??
                                        (isMasuk ? 'Hamba Allah' : '-');
                                final tgl = AppFormatters.tanggalIndo(
                                    m['tanggal']?.toString());
                                final ket = m['keterangan']?.toString() ?? '';
                                final metode =
                                    (m['metode_pembayaran'] ?? 'tunai')
                                        .toString()
                                        .toUpperCase();

                                return Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: isMasuk
                                            ? AppTheme.successBg
                                            : AppTheme.warningBg,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        isMasuk
                                            ? Icons.south_west_rounded
                                            : Icons.north_east_rounded,
                                        size: 16,
                                        color: isMasuk
                                            ? AppTheme.success
                                            : AppTheme.warning,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            isMasuk
                                                ? 'Wakif/Donatur: $pihak'
                                                : 'Penerima/Biaya: $pihak',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13),
                                          ),
                                          if (ket.isNotEmpty)
                                            Text(
                                              ket,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontSize: 11,
                                                  color:
                                                      AppTheme.textSecondary),
                                            ),
                                          Text(
                                            '$tgl • $metode',
                                            style: const TextStyle(
                                                fontSize: 10,
                                                color: AppTheme.textMuted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${isMasuk ? '+' : '-'} ${AppFormatters.rupiah(m['nominal'])}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: isMasuk
                                            ? AppTheme.success
                                            : AppTheme.warning,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ==================== FORM TAMBAH / EDIT PROYEK ====================
  Future<void> _showForm({Map<String, dynamic>? item}) async {
    if (_posList.isEmpty) {
      await _loadPosKas();
    }
    if (!mounted) return;

    final isEdit = item != null;
    final namaCtrl =
        TextEditingController(text: item?['nama_proyek']?.toString() ?? '');
    final targetCtrl = TextEditingController(
      text: isEdit ? AppFormatters.formatNominalInput(item['target_dana']) : '',
    );
    final pjCtrl = TextEditingController(
        text: item?['penanggung_jawab']?.toString() ?? '');
    final tanggalMulaiCtrl = TextEditingController(
      text: isEdit ? (item['tanggal_mulai']?.toString() ?? '') : '',
    );
    final targetSelesaiCtrl = TextEditingController(
      text: isEdit ? (item['target_selesai']?.toString() ?? '') : '',
    );
    final deskripsiCtrl =
        TextEditingController(text: item?['deskripsi']?.toString() ?? '');
    String? status =
        isEdit ? (item['status']?.toString() ?? 'pengerjaan') : null;
    final statusCtrl = TextEditingController(
      text: status != null ? _getStatusLabel(status) : '',
    );
    int? selectedPosId =
        isEdit ? int.tryParse(item['pos_id']?.toString() ?? '') : null;
    final posCtrl = TextEditingController(
      text: selectedPosId != null
          ? (item?['nama_pos']?.toString() ?? _getNamaPosLabel(selectedPosId))
          : '',
    );
    bool tampilTv = (item?['tampil_di_tv'] ?? 1).toString() == '1';

    String? namaError;
    String? targetError;
    String? statusError;
    String? tglMulaiError;
    String? posError;
    String? submitError;
    bool isSaving = false;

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
                    Expanded(
                      child: Text(
                        isEdit
                            ? 'Edit Proyek Pembangunan'
                            : 'Tambah Proyek Pembangunan',
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close,
                          size: 20, color: AppTheme.textMuted),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: namaCtrl,
                  decoration: InputDecoration(
                    labelText: 'Nama Proyek / Renovasi *',
                    hintText: 'Cth: Renovasi Tempat Wudhu & Toilet',
                    errorText: namaError,
                  ),
                  onChanged: (v) {
                    if (namaError != null) {
                      setModalState(() => namaError = null);
                    }
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: targetCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Target Dana (Rp) *',
                          hintText: 'Cth: 50000000',
                          errorText: targetError,
                        ),
                        onChanged: (v) {
                          setModalState(() {
                            if (v.contains('.') || v.contains(',')) {
                              targetError = 'Tanpa titik atau koma';
                            } else {
                              targetError = null;
                            }
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: statusCtrl,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Status Proyek *',
                          hintText: 'Pilih status...',
                          errorText: statusError,
                          suffixIcon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: AppTheme.textMuted),
                        ),
                        onTap: () async {
                          final picked =
                              await _showPilihStatusProyekBottomSheet(
                                  ctx, status ?? '');
                          if (picked != null) {
                            setModalState(() {
                              status = picked;
                              statusCtrl.text = _getStatusLabel(picked);
                              statusError = null;
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: posCtrl,
                  readOnly: true,
                  decoration: InputDecoration(
                    labelText: 'Kas Penampung Proyek *',
                    hintText: 'Pilih buku kas penampung dana proyek',
                    helperText:
                        'Keluar masuk biaya proyek otomatis tercatat di kas ini',
                    errorText: posError,
                    prefixIcon: const Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 18,
                        color: AppTheme.primary),
                    suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded,
                        color: AppTheme.textMuted),
                  ),
                  onTap: () async {
                    final pickedPos =
                        await _showPilihPosKasBottomSheet(ctx, selectedPosId);
                    if (pickedPos != null) {
                      setModalState(() {
                        selectedPosId = pickedPos;
                        posCtrl.text = _getNamaPosLabel(pickedPos);
                        posError = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pjCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ketua / PJ Proyek',
                    hintText: 'Cth: H. Ahmad Fauzi, ST.',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: tanggalMulaiCtrl,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Tanggal Mulai *',
                          hintText: 'Pilih tanggal',
                          errorText: tglMulaiError,
                          suffixIcon: const Icon(Icons.calendar_today_outlined,
                              size: 18, color: AppTheme.textMuted),
                        ),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate:
                                DateTime.tryParse(tanggalMulaiCtrl.text) ??
                                    DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setModalState(() {
                              tanggalMulaiCtrl.text =
                                  picked.toIso8601String().substring(0, 10);
                              tglMulaiError = null;
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: targetSelesaiCtrl,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: 'Target Selesai (Opsional)',
                          hintText: 'Pilih target',
                          suffixIcon: Icon(Icons.event_available_outlined,
                              size: 18, color: AppTheme.textMuted),
                        ),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate:
                                DateTime.tryParse(targetSelesaiCtrl.text) ??
                                    DateTime.now()
                                        .add(const Duration(days: 60)),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setModalState(() {
                              targetSelesaiCtrl.text =
                                  picked.toIso8601String().substring(0, 10);
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: deskripsiCtrl,
                  maxLines: 3,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi & Sasaran Pembangunan',
                    hintText:
                        'Rincian pekerjaan fisik atau sarana yang dibangun...',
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
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 4),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Tampilkan di TV Masjid',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Progres dana & pengerjaan akan ditampilkan di slide TV',
                          style: TextStyle(
                              fontSize: 11, color: AppTheme.textMuted),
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
                      border: Border.all(
                          color: AppTheme.danger.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      submitError!,
                      style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.danger,
                          fontWeight: FontWeight.w600),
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
                            bool hasErr = false;
                            final targetNom =
                                double.tryParse(targetCtrl.text.trim()) ?? 0;

                            setModalState(() {
                              if (namaCtrl.text.trim().isEmpty) {
                                namaError = 'Nama proyek wajib diisi';
                                hasErr = true;
                              }
                              if (targetCtrl.text.contains('.') ||
                                  targetCtrl.text.contains(',')) {
                                targetError = 'Tanpa titik atau koma';
                                hasErr = true;
                              } else if (targetNom <= 0) {
                                targetError = 'Target dana wajib > 0';
                                hasErr = true;
                              }
                              if (status == null || status!.trim().isEmpty) {
                                statusError = 'Wajib dipilih';
                                hasErr = true;
                              }
                              if (selectedPosId == null) {
                                posError = 'Kas penampung proyek wajib dipilih';
                                hasErr = true;
                              }
                              if (tanggalMulaiCtrl.text.trim().isEmpty) {
                                tglMulaiError = 'Wajib diisi';
                                hasErr = true;
                              }
                            });

                            if (hasErr) return;

                            setModalState(() {
                              isSaving = true;
                              submitError = null;
                            });

                            final payload = {
                              'nama_proyek': namaCtrl.text.trim(),
                              'target_dana': targetNom,
                              'pos_id': selectedPosId,
                              'penanggung_jawab': pjCtrl.text.trim(),
                              'tanggal_mulai': tanggalMulaiCtrl.text.trim(),
                              'target_selesai': targetSelesaiCtrl.text.trim(),
                              'deskripsi': deskripsiCtrl.text.trim(),
                              'status': status!,
                              'tampil_di_tv': tampilTv ? 1 : 0,
                            };
                            try {
                              if (isEdit) {
                                await ApiService.updateProyek(
                                    int.parse(item['id'].toString()), payload);
                              } else {
                                await ApiService.createProyek(payload);
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                              await _loadData();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isEdit
                                          ? 'Perubahan proyek berhasil disimpan'
                                          : 'Proyek pembangunan baru berhasil ditambahkan',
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
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : Text(isEdit ? 'Simpan Perubahan' : 'Tambah Proyek'),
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
    final canCreate = ApiService.can('proyek', action: 'create');
    final canUpdate = ApiService.can('proyek', action: 'update');
    final canDelete = ApiService.can('proyek', action: 'delete');

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('Proyek & Wakaf Masjid'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Segarkan',
            onPressed: _loadData,
          ),
        ],
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () => _showForm(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah Proyek'),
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
                                color: AppTheme.infoBg,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.engineering_rounded,
                                  size: 40, color: AppTheme.info),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Belum Ada Proyek Pembangunan',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: AppTheme.textPrimary),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Buat proyek renovasi, pengadaan sarana, atau program wakaf pembangunan masjid.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: AppTheme.textMuted, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(
                          left: 16, right: 16, top: 14, bottom: 96),
                      itemCount: _items.length,
                      itemBuilder: (ctx, i) {
                        final item = _items[i] as Map<String, dynamic>;
                        final double pctDana = double.tryParse(
                                item['persentase_dana']?.toString() ?? '0') ??
                            0;
                        final int pctPengerjaan = int.tryParse(
                                (item['persentase_pengerjaan'] ??
                                            item['persentase_fisik'])
                                        ?.toString() ??
                                    '0') ??
                            0;
                        final double sisaDana = double.tryParse(
                                item['sisa_dana_proyek']?.toString() ?? '0') ??
                            0;
                        final double realisasi = double.tryParse(
                                item['realisasi_biaya_proyek']?.toString() ??
                                    '0') ??
                            0;
                        final int wakifCount = int.tryParse(
                                item['jumlah_wakif']?.toString() ?? '0') ??
                            0;
                        final onTv = item['tampil_di_tv'].toString() == '1';
                        final status =
                            (item['status'] ?? 'pengerjaan').toString();

                        Color statusBg = AppTheme.infoBg;
                        Color statusColor = AppTheme.info;
                        String statusLabel = 'PENGERJAAN';

                        if (status == 'selesai') {
                          statusBg = AppTheme.successBg;
                          statusColor = AppTheme.success;
                          statusLabel = 'SELESAI';
                        } else if (status == 'perencanaan') {
                          statusBg =
                              const Color(0xFF8B5CF6).withValues(alpha: 0.12);
                          statusColor = const Color(0xFF8B5CF6);
                          statusLabel = 'PERENCANAAN';
                        } else if (status == 'tertunda') {
                          statusBg = AppTheme.dangerBg;
                          statusColor = AppTheme.danger;
                          statusLabel = 'TERTUNDA';
                        }

                        return Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppTheme.cardBorder),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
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
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: statusBg,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        statusLabel,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: statusColor,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (item['nama_pos'] != null)
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppTheme.background,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            item['nama_pos'].toString(),
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    const Spacer(),
                                    if (onTv)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF065F46)
                                              .withValues(alpha: 0.08),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: const Row(
                                          children: [
                                            Icon(Icons.tv,
                                                size: 12,
                                                color: AppTheme.primary),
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
                                  item['nama_proyek']?.toString() ?? '-',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                if (item['deskripsi'] != null &&
                                    item['deskripsi']
                                        .toString()
                                        .isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    item['deskripsi'].toString(),
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textSecondary),
                                  ),
                                ],
                                const SizedBox(height: 14),

                                // Progress Dana Ala Kitabisa / Donasi
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: (pctDana / 100).clamp(0.0, 1.0),
                                    minHeight: 8,
                                    backgroundColor: AppTheme.background,
                                    color: AppTheme.success,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Dana Terkumpul',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: AppTheme.textMuted),
                                        ),
                                        Text(
                                          AppFormatters.rupiah(
                                              item['dana_terkumpul']),
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: AppTheme.success,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          'Target: ${AppFormatters.rupiah(item['target_dana'])} (${pctDana.toStringAsFixed(1)}%)',
                                          style: const TextStyle(
                                              fontSize: 11,
                                              color: AppTheme.textSecondary),
                                        ),
                                        Text(
                                          '$wakifCount Transaksi Wakif • Kurang: ${AppFormatters.rupiah(item['kekurangan_dana'])}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.danger,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),

                                // Ringkasan Biaya Terpakai & Sisa Dana Proyek
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: AppTheme.background,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Biaya Terpakai: ${AppFormatters.rupiah(realisasi)}',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.textSecondary),
                                      ),
                                      Text(
                                        'Sisa Dana: ${AppFormatters.rupiah(sisaDana)}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),

                                // Progres Pengerjaan Bar
                                Row(
                                  children: [
                                    const Text(
                                      'Progres Waktu: ',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.textSecondary),
                                    ),
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: (pctPengerjaan / 100)
                                              .clamp(0.0, 1.0),
                                          minHeight: 6,
                                          backgroundColor: Colors.grey.shade200,
                                          color: AppTheme.accent,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$pctPengerjaan%',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.accent,
                                      ),
                                    ),
                                  ],
                                ),
                                if (item['tanggal_mulai'] != null ||
                                    item['target_selesai'] != null) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.date_range_outlined,
                                          size: 13, color: AppTheme.textMuted),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Periode: ${item['tanggal_mulai'] ?? '-'} s/d ${item['target_selesai'] ?? '-'}',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.textMuted),
                                      ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 12),

                                // Tombol Aksi Cepat (Terima Wakaf / Catat Biaya)
                                if (canUpdate) ...[
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppTheme.primary,
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 10),
                                          ),
                                          onPressed: () => _showCatatMutasiForm(
                                              item,
                                              isPengeluaran: false),
                                          icon: const Icon(
                                              Icons.add_circle_outline_rounded,
                                              size: 16),
                                          label: const Text(
                                              'Terima Wakaf / Dana',
                                              style: TextStyle(fontSize: 12)),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: AppTheme.warning,
                                            disabledForegroundColor:
                                                AppTheme.textMuted,
                                            backgroundColor: sisaDana > 0
                                                ? Colors.transparent
                                                : AppTheme.background,
                                            side: BorderSide(
                                              color: sisaDana > 0
                                                  ? AppTheme.warning
                                                  : AppTheme.cardBorder,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 10),
                                          ),
                                          onPressed: sisaDana > 0
                                              ? () => _showCatatMutasiForm(item,
                                                  isPengeluaran: true)
                                              : null,
                                          icon: const Icon(
                                              Icons.construction_rounded,
                                              size: 16),
                                          label: const Text('Catat Biaya',
                                              style: TextStyle(fontSize: 12)),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                const Divider(
                                    height: 20, color: AppTheme.cardBorder),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () =>
                                          _showRiwayatMutasiBottomSheet(item),
                                      icon: const Icon(Icons.history_rounded,
                                          size: 16),
                                      label: const Text('Riwayat Wakif & Biaya',
                                          style: TextStyle(fontSize: 12)),
                                    ),
                                    Row(
                                      children: [
                                        if (canUpdate)
                                          IconButton(
                                            icon: const Icon(
                                                Icons.edit_outlined,
                                                size: 18,
                                                color: AppTheme.primary),
                                            tooltip: 'Edit Proyek',
                                            onPressed: () =>
                                                _showForm(item: item),
                                          ),
                                        if (canDelete)
                                          IconButton(
                                            icon: const Icon(
                                                Icons.delete_outline,
                                                color: AppTheme.danger,
                                                size: 18),
                                            tooltip: 'Hapus Proyek',
                                            onPressed: () async {
                                              final ok = await showDialog<bool>(
                                                context: context,
                                                builder: (c) => AlertDialog(
                                                  title: const Text(
                                                      'Hapus Proyek?'),
                                                  content: Text(
                                                    'Hapus proyek "${item['nama_proyek']}"? Riwayat mutasi terkait di buku kas juga akan dihapus.',
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                              c, false),
                                                      child:
                                                          const Text('Batal'),
                                                    ),
                                                    ElevatedButton(
                                                      style: ElevatedButton
                                                          .styleFrom(
                                                              backgroundColor:
                                                                  AppTheme
                                                                      .danger),
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                              c, true),
                                                      child:
                                                          const Text('Hapus'),
                                                    ),
                                                  ],
                                                ),
                                              );
                                              if (ok == true) {
                                                await ApiService.deleteProyek(
                                                    int.parse(
                                                        item['id'].toString()));
                                                _loadData();
                                              }
                                            },
                                          ),
                                      ],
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
