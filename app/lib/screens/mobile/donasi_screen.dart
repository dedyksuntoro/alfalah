import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';
import '../../utils/formatters.dart';
import '../../utils/app_theme.dart';

class DonasiScreen extends StatefulWidget {
  const DonasiScreen({super.key});

  @override
  State<DonasiScreen> createState() => _DonasiScreenState();
}

class _DonasiScreenState extends State<DonasiScreen> {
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
        _posList = posRows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    } catch (_) {}
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.getDonasi(),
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
          SnackBar(content: Text('Gagal memuat galang dana: $e')),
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

  String _getKategoriLabel(String val) {
    switch (val) {
      case 'kesehatan':
        return 'Kesehatan / Medis';
      case 'bencana':
        return 'Darurat & Bencana';
      case 'pendidikan':
        return 'Pendidikan & Yatim';
      case 'kemanusiaan':
        return 'Kemanusiaan & Dhuafa';
      case 'lainnya':
        return 'Sosial Lainnya';
      default:
        return val.isNotEmpty ? val.toUpperCase() : '';
    }
  }

  Color _getKategoriColor(String val) {
    switch (val) {
      case 'kesehatan':
        return const Color(0xFFE11D48);
      case 'bencana':
        return const Color(0xFFD97706);
      case 'pendidikan':
        return const Color(0xFF2563EB);
      case 'kemanusiaan':
        return const Color(0xFF059669);
      default:
        return const Color(0xFF7C3AED);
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

  // ==================== BOTTOM SHEET: PILIH KATEGORI GALANG DANA ====================
  Future<String?> _showPilihKategoriBottomSheet(BuildContext parentCtx, String currentKategori) async {
    final list = [
      {
        'value': 'kesehatan',
        'label': 'Kesehatan / Medis',
        'desc': 'Bantuan biaya pengobatan, operasi, atau rawat inap jamaah sakit keras',
        'icon': Icons.medical_services_rounded,
      },
      {
        'value': 'kemanusiaan',
        'label': 'Kemanusiaan & Dhuafa',
        'desc': 'Bantuan darurat ekonomi keluarga dhuafa, lansia, atau janda kurang mampu',
        'icon': Icons.volunteer_activism_rounded,
      },
      {
        'value': 'bencana',
        'label': 'Darurat & Bencana',
        'desc': 'Bantuan musibah kebakaran, banjir, rumah roboh, atau bencana alam',
        'icon': Icons.warning_amber_rounded,
      },
      {
        'value': 'pendidikan',
        'label': 'Pendidikan & Yatim',
        'desc': 'Beasiswa yatim piatu, tunggakan sekolah, atau perlengkapan santri',
        'icon': Icons.school_rounded,
      },
      {
        'value': 'lainnya',
        'label': 'Sosial Lainnya',
        'desc': 'Penggalangan dana solidaritas jamaah dan lingkungan sekitar masjid',
        'icon': Icons.favorite_border_rounded,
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
                              'Pilih Kategori Galang Dana',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Tentukan jenis bantuan sosial atau kemanusiaan',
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
                      hintText: 'Cari kategori bantuan...',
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
                    child: ListView.separated(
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

  // ==================== BOTTOM SHEET: PILIH KAS PENAMPUNG DONASI ====================
  Future<int?> _showPilihPosKasBottomSheet(BuildContext parentCtx, int? currentPosId) async {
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
                              'Pilih Kas Penampung Donasi',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Semua donasi masuk dan penyaluran akan tercatat di buku kas ini',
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
                              child: Text('Kas tidak ditemukan', style: TextStyle(color: AppTheme.textMuted)),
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
                              final saldo = double.tryParse(p['saldo_pos']?.toString() ?? '0') ?? 0;
                              final isSelected = currentPosId != null && id == currentPosId;

                              return InkWell(
                                onTap: () => Navigator.pop(ctx, id),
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

  // ==================== BOTTOM SHEET: PILIH PENERIMA DARI DATA JAMAAH ====================
  Future<Map<String, dynamic>?> _showPilihJamaahBottomSheet(BuildContext parentCtx, int? currentJamaahId) async {
    List<dynamic> rawJamaah = [];
    bool isLoading = true;
    String? loadError;

    return await showModalBottomSheet<Map<String, dynamic>>(
      context: parentCtx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String query = '';
        String filterTab = 'semua'; // 'semua', 'mustahik', 'yatim_dhuafa', 'lainnya'

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            if (isLoading && loadError == null && rawJamaah.isEmpty) {
              ApiService.getJamaah().then((rows) {
                if (ctx.mounted) {
                  setSheetState(() {
                    rawJamaah = rows;
                    isLoading = false;
                  });
                }
              }).catchError((err) {
                if (ctx.mounted) {
                  setSheetState(() {
                    loadError = err.toString();
                    isLoading = false;
                  });
                }
              });
            }

            final filtered = rawJamaah.where((item) {
              final status = (item['status'] ?? '').toString().toLowerCase().trim();
              final nama = (item['nama'] ?? '').toString().toLowerCase();
              final alamat = (item['alamat'] ?? '').toString().toLowerCase();
              final asnaf = (item['kategori_asnaf'] ?? '').toString().toLowerCase();
              final q = query.toLowerCase().trim();

              // Tab filter
              if (filterTab == 'mustahik' && status != 'mustahik') return false;
              if (filterTab == 'yatim_dhuafa' && (status != 'yatim_dhuafa' && status != 'yatim / dhuafa')) return false;
              if (filterTab == 'lainnya' && (status == 'mustahik' || status == 'yatim_dhuafa' || status == 'yatim / dhuafa')) return false;

              // Query filter
              if (q.isNotEmpty) {
                final match = nama.contains(q) || alamat.contains(q) || asnaf.contains(q) || status.contains(q);
                if (!match) return false;
              }
              return true;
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
                              'Pilih Penerima dari Jamaah',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Pilih mustahik, yatim, atau warga binaan masjid',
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
                  const SizedBox(height: 12),

                  // Search Field
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Cari nama, asnaf, status, alamat...',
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
                  const SizedBox(height: 10),

                  // Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildJamaahFilterChip('Semua', filterTab == 'semua', () {
                          setSheetState(() => filterTab = 'semua');
                        }),
                        _buildJamaahFilterChip('Mustahik', filterTab == 'mustahik', () {
                          setSheetState(() => filterTab = 'mustahik');
                        }),
                        _buildJamaahFilterChip('Yatim / Dhuafa', filterTab == 'yatim_dhuafa', () {
                          setSheetState(() => filterTab = 'yatim_dhuafa');
                        }),
                        _buildJamaahFilterChip('Warga Lainnya', filterTab == 'lainnya', () {
                          setSheetState(() => filterTab = 'lainnya');
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Opsi Input Manual Bebas
                  InkWell(
                    onTap: () => Navigator.pop(ctx, {'id': null, 'nama': ''}),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.edit_note_rounded, size: 20, color: AppTheme.primary),
                          SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Input Manual Bebas',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.primary),
                                ),
                                Text(
                                  'Ketik nama penerima sendiri tanpa menghubungkan data jamaah',
                                  style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, size: 18, color: AppTheme.primary),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // List Jamaah
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(ctx).size.height * 0.42,
                    ),
                    child: isLoading
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: CircularProgressIndicator(),
                            ),
                          )
                        : loadError != null
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text('Gagal memuat: $loadError', style: const TextStyle(color: AppTheme.danger)),
                                ),
                              )
                            : filtered.isEmpty
                                ? const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 24),
                                    child: Center(
                                      child: Text(
                                        'Tidak ada data jamaah yang cocok',
                                        style: TextStyle(color: AppTheme.textMuted),
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    shrinkWrap: true,
                                    itemCount: filtered.length,
                                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                                    itemBuilder: (_, index) {
                                      final j = Map<String, dynamic>.from(filtered[index] as Map);
                                      final jId = int.tryParse(j['id'].toString());
                                      final isSelected = jId != null && jId == currentJamaahId;
                                      final status = (j['status'] ?? 'jamaah').toString();
                                      final asnaf = j['kategori_asnaf']?.toString();
                                      final statusOrtu = j['status_orang_tua']?.toString();
                                      final alamat = j['alamat']?.toString() ?? '';

                                      String subtitle = '';
                                      if (asnaf != null && asnaf.isNotEmpty) {
                                        subtitle = 'Asnaf: $asnaf';
                                        if (j['jumlah_tanggungan'] != null && j['jumlah_tanggungan'] > 0) {
                                          subtitle += ' • ${j['jumlah_tanggungan']} tanggungan';
                                        }
                                      } else if (statusOrtu != null && statusOrtu.isNotEmpty) {
                                        subtitle = statusOrtu;
                                        if (j['pendidikan'] != null && j['pendidikan'].toString().isNotEmpty) {
                                          subtitle += ' • ${j['pendidikan']}';
                                        }
                                      } else if (alamat.isNotEmpty) {
                                        subtitle = alamat;
                                      }

                                      return InkWell(
                                        onTap: () => Navigator.pop(ctx, j),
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
                                                  _getJamaahIcon(status),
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
                                                            j['nama']?.toString() ?? '-',
                                                            style: TextStyle(
                                                              fontWeight: FontWeight.bold,
                                                              fontSize: 14,
                                                              color: isSelected ? AppTheme.primary : AppTheme.textPrimary,
                                                            ),
                                                          ),
                                                        ),
                                                        _buildJamaahStatusBadge(status),
                                                      ],
                                                    ),
                                                    if (subtitle.isNotEmpty) ...[
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        subtitle,
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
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

  Widget _buildJamaahFilterChip(String label, bool isSelected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primaryBg : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? AppTheme.primary : AppTheme.cardBorder,
              width: isSelected ? 1.4 : 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              color: isSelected ? AppTheme.primary : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  IconData _getJamaahIcon(String status) {
    final s = status.toLowerCase().trim();
    if (s == 'mustahik') return Icons.handshake_rounded;
    if (s == 'yatim_dhuafa' || s == 'yatim / dhuafa') return Icons.child_care_rounded;
    if (s == 'donatur') return Icons.volunteer_activism_rounded;
    if (s == 'takmir') return Icons.mosque_rounded;
    return Icons.person_rounded;
  }

  Widget _buildJamaahStatusBadge(String status) {
    final s = status.toLowerCase().trim();
    Color color = AppTheme.info;
    Color bg = AppTheme.infoBg;
    String label = status;

    if (s == 'mustahik') {
      color = AppTheme.accent;
      bg = AppTheme.warningBg;
      label = 'Mustahik';
    } else if (s == 'yatim_dhuafa' || s == 'yatim / dhuafa') {
      color = const Color(0xFFE11D48);
      bg = const Color(0xFFFFF1F2);
      label = 'Yatim/Dhuafa';
    } else if (s == 'donatur') {
      color = const Color(0xFF7C3AED);
      bg = const Color(0xFFF5F3FF);
      label = 'Donatur';
    } else if (s == 'takmir') {
      color = AppTheme.success;
      bg = AppTheme.successBg;
      label = 'Takmir';
    } else {
      label = 'Jamaah';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }
  Future<String?> _showPilihMetodeBottomSheet(BuildContext parentCtx, String currentMetode) async {
    final options = [
      {'value': 'tunai', 'label': 'Tunai / Cash', 'desc': 'Penyerahan uang tunai langsung'},
      {'value': 'transfer', 'label': 'Transfer Bank', 'desc': 'Transfer rekening bank masjid'},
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
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20, color: AppTheme.textMuted),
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
                  color: isSelected ? AppTheme.primary.withValues(alpha: 0.08) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isSelected ? AppTheme.primary : AppTheme.cardBorder),
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    title: Text(
                      opt['label']!,
                      style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.w600, fontSize: 14),
                    ),
                    subtitle: Text(opt['desc']!, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle_rounded, color: AppTheme.primary, size: 20)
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

  // ==================== MODAL CATAT DONASI MASUK / SALURKAN DANA ====================
  Future<void> _showCatatMutasiForm(Map<String, dynamic> item, {required bool isPenyaluran}) async {
    if (_posList.isEmpty) {
      await _loadPosKas();
    }
    if (!mounted) return;

    final donasiId = int.parse(item['id'].toString());
    final judulCampaign = item['judul']?.toString() ?? 'Galang Dana';
    final penerimaDefault = item['penerima_manfaat']?.toString() ?? '';
    final sisaSiapSalur = double.tryParse(item['sisa_dana']?.toString() ?? '0') ?? 0;
    final posId = int.tryParse(item['pos_id']?.toString() ?? '') ?? 3;
    final namaPos = item['nama_pos']?.toString() ?? _getNamaPosLabel(posId);
    final saldoKas = _getSaldoPos(posId);
    final isDanaKosong = isPenyaluran && (sisaSiapSalur <= 0 || saldoKas <= 0);

    final nominalCtrl = TextEditingController();
    final pihakCtrl = TextEditingController(text: isPenyaluran ? penerimaDefault : '');
    final tanggalCtrl = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isPenyaluran ? 'Salurkan Dana Bantuan' : 'Catat Donasi Masuk',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            judulCampaign,
                            style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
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
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDanaKosong
                        ? AppTheme.dangerBg
                        : (isPenyaluran ? AppTheme.warningBg : AppTheme.successBg),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isDanaKosong
                            ? Icons.warning_amber_rounded
                            : (isPenyaluran ? Icons.outbox_rounded : Icons.volunteer_activism_rounded),
                        color: isDanaKosong
                            ? AppTheme.danger
                            : (isPenyaluran ? AppTheme.warning : AppTheme.success),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isPenyaluran
                              ? (sisaSiapSalur <= 0
                                  ? 'Belum ada dana donasi yang terkumpul (Siap salur: Rp 0). Silakan terima donasi terlebih dahulu.'
                                  : 'Dana siap salur: ${AppFormatters.rupiah(sisaSiapSalur)} • Saldo $namaPos: ${AppFormatters.rupiah(saldoKas)}')
                              : 'Otomatis menambah dana terkumpul & masuk ke $namaPos',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDanaKosong
                                ? AppTheme.danger
                                : (isPenyaluran ? AppTheme.warning : AppTheme.success),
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
                    labelText: isPenyaluran ? 'Nominal Penyaluran (Rp) *' : 'Nominal Donasi (Rp) *',
                    hintText: 'Cth: 500000',
                    errorText: nominalError,
                  ),
                  onChanged: (v) {
                    setModalState(() {
                      if (v.contains('.') || v.contains(',')) {
                        nominalError = 'Tanpa titik atau koma';
                      } else {
                        final nom = double.tryParse(v.trim()) ?? 0;
                        if (isPenyaluran && sisaSiapSalur <= 0) {
                          nominalError = 'Belum ada dana donasi yang terkumpul (Siap salur: Rp 0)';
                        } else if (isPenyaluran && saldoKas <= 0) {
                          nominalError = 'Kas $namaPos belum memiliki saldo dana masuk (Rp 0)';
                        } else if (isPenyaluran && nom > sisaSiapSalur) {
                          nominalError = 'Melebihi dana siap salur (${AppFormatters.rupiah(sisaSiapSalur)})';
                        } else if (isPenyaluran && nom > saldoKas) {
                          nominalError = 'Melebihi saldo $namaPos (${AppFormatters.rupiah(saldoKas)})';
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
                    labelText: isPenyaluran ? 'Penerima Penyaluran *' : 'Nama Donatur (Kosongi jika Hamba Allah)',
                    hintText: isPenyaluran ? 'Cth: Keluarga Bpk. Ahmad' : 'Cth: Bpk. Abdullah / Hamba Allah',
                    errorText: pihakError,
                  ),
                  onChanged: (_) {
                    if (pihakError != null) setModalState(() => pihakError = null);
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
                          suffixIcon: Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textMuted),
                        ),
                        onTap: () async {
                          final picked = await _showPilihMetodeBottomSheet(ctx, metode);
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
                          suffixIcon: Icon(Icons.calendar_today_outlined, size: 18, color: AppTheme.textMuted),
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
                    labelText: 'Catatan / Doa (Opsional)',
                    hintText: isPenyaluran
                        ? 'Cth: Penyerahan tahap 1 untuk biaya rawat inap RS'
                        : 'Cth: Semoga lekas sembuh dan diangkat penyakitnya',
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
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isPenyaluran ? AppTheme.warning : AppTheme.primary,
                    ),
                    onPressed: isSaving
                        ? null
                        : () async {
                            final rawNom = nominalCtrl.text.trim();
                            if (rawNom.isEmpty || rawNom.contains('.') || rawNom.contains(',')) {
                              setModalState(() => nominalError = 'Masukkan angka nominal tanpa titik/koma');
                              return;
                            }
                            final nom = double.tryParse(rawNom) ?? 0;
                            if (nom <= 0) {
                              setModalState(() => nominalError = 'Nominal harus lebih dari 0');
                              return;
                            }
                            if (isPenyaluran && sisaSiapSalur <= 0) {
                              setModalState(() {
                                nominalError = 'Belum ada dana donasi yang terkumpul (Siap salur: Rp 0)';
                              });
                              return;
                            }
                            if (isPenyaluran && saldoKas <= 0) {
                              setModalState(() {
                                nominalError = 'Kas $namaPos belum memiliki saldo dana masuk (Rp 0)';
                              });
                              return;
                            }
                            if (isPenyaluran && nom > sisaSiapSalur) {
                              setModalState(() {
                                nominalError = 'Melebihi dana siap salur (${AppFormatters.rupiah(sisaSiapSalur)})';
                              });
                              return;
                            }
                            if (isPenyaluran && nom > saldoKas) {
                              setModalState(() {
                                nominalError = 'Melebihi saldo $namaPos (${AppFormatters.rupiah(saldoKas)})';
                              });
                              return;
                            }
                            if (isPenyaluran && pihakCtrl.text.trim().isEmpty) {
                              setModalState(() => pihakError = 'Penerima penyaluran wajib diisi');
                              return;
                            }

                            setModalState(() {
                              isSaving = true;
                              submitError = null;
                            });

                            try {
                              await ApiService.catatTransaksiDonasi(donasiId, {
                                'tipe': isPenyaluran ? 'pengeluaran' : 'pemasukan',
                                'nominal': nom,
                                'donatur_atau_penerima': pihakCtrl.text.trim().isNotEmpty
                                    ? pihakCtrl.text.trim()
                                    : (isPenyaluran ? penerimaDefault : 'Hamba Allah'),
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
                                      isPenyaluran
                                          ? 'Penyaluran dana berhasil dicatat & saldo kas terpotong'
                                          : 'Donasi berhasil dicatat & masuk ke kas keuangan',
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
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(isPenyaluran ? 'Simpan Penyaluran Dana' : 'Simpan Donasi Masuk'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==================== BOTTOM SHEET: RIWAYAT DONATUR & PENYALURAN ====================
  Future<void> _showRiwayatMutasiBottomSheet(Map<String, dynamic> item) async {
    final donasiId = int.parse(item['id'].toString());
    final judul = item['judul']?.toString() ?? 'Galang Dana';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FutureBuilder<List<dynamic>>(
        future: ApiService.getMutasiDonasi(donasiId),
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
                            'Riwayat Donatur & Penyaluran',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                          ),
                          const SizedBox(height: 2),
                          Text(judul, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20, color: AppTheme.textMuted),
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
                                  'Belum ada catatan donasi masuk maupun penyaluran dana.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                                ),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: list.length,
                              separatorBuilder: (_, __) => const Divider(height: 12),
                              itemBuilder: (_, idx) {
                                final m = list[idx];
                                final isMasuk = (m['tipe'] ?? 'pemasukan') == 'pemasukan';
                                final pihak = m['donatur_atau_penerima']?.toString() ?? (isMasuk ? 'Hamba Allah' : '-');
                                final tgl = AppFormatters.tanggalIndo(m['tanggal']?.toString());
                                final ket = m['keterangan']?.toString() ?? '';
                                final metode = (m['metode_pembayaran'] ?? 'tunai').toString().toUpperCase();

                                return Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: isMasuk ? AppTheme.successBg : AppTheme.warningBg,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        isMasuk ? Icons.south_west_rounded : Icons.north_east_rounded,
                                        size: 16,
                                        color: isMasuk ? AppTheme.success : AppTheme.warning,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            isMasuk ? 'Donatur: $pihak' : 'Disalurkan ke: $pihak',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                          if (ket.isNotEmpty)
                                            Text(
                                              ket,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                                            ),
                                          Text(
                                            '$tgl • $metode',
                                            style: const TextStyle(fontSize: 10, color: AppTheme.textMuted),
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
                                        color: isMasuk ? AppTheme.success : AppTheme.warning,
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

  // ==================== FORM TAMBAH / EDIT PROGRAM GALANG DANA ====================
  Future<void> _showForm({Map<String, dynamic>? item}) async {
    if (_posList.isEmpty) {
      await _loadPosKas();
    }
    if (!mounted) return;

    final isEdit = item != null;
    final judulCtrl = TextEditingController(text: item?['judul']?.toString() ?? '');
    String kategori = isEdit ? (item['kategori'] ?? 'kesehatan').toString() : '';
    final kategoriCtrl = TextEditingController(text: kategori.isNotEmpty ? _getKategoriLabel(kategori) : '');
    final penerimaCtrl = TextEditingController(text: item?['penerima_manfaat']?.toString() ?? '');
    int? selectedJamaahId = item?['jamaah_id'] != null ? int.tryParse(item!['jamaah_id'].toString()) : null;
    String? selectedJamaahNama = item?['jamaah_nama']?.toString();
    String? selectedJamaahStatus = item?['jamaah_status']?.toString();
    final pjCtrl = TextEditingController(text: item?['penanggung_jawab']?.toString() ?? '');
    final targetCtrl = TextEditingController(
      text: isEdit ? AppFormatters.formatNominalInput(item['target_dana']) : '',
    );
    final tglMulaiCtrl = TextEditingController(text: isEdit ? (item['tanggal_mulai']?.toString() ?? '') : '');
    final batasWaktuCtrl = TextEditingController(text: isEdit ? (item['batas_waktu']?.toString() ?? '') : '');
    int? selectedPosId = isEdit ? int.tryParse(item['pos_id']?.toString() ?? '') : null;
    final posCtrl = TextEditingController(
      text: selectedPosId != null ? (item?['nama_pos']?.toString() ?? _getNamaPosLabel(selectedPosId)) : '',
    );
    final ceritaCtrl = TextEditingController(text: item?['cerita']?.toString() ?? '');
    bool tampilTv = (item?['tampil_di_tv'] ?? 1).toString() == '1';

    String? judulError;
    String? kategoriError;
    String? penerimaError;
    String? targetError;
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
                    Expanded(
                      child: Text(
                        isEdit ? 'Edit Program Galang Dana' : 'Buka Galang Dana Baru',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20, color: AppTheme.textMuted),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: judulCtrl,
                  decoration: InputDecoration(
                    labelText: 'Judul Galang Dana / Bantuan *',
                    hintText: 'Cth: Bantuan Biaya Operasi Anak Bpk. Ahmad',
                    errorText: judulError,
                  ),
                  onChanged: (_) {
                    if (judulError != null) setModalState(() => judulError = null);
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
                          labelText: 'Kategori Bantuan *',
                          hintText: 'Pilih kategori',
                          errorText: kategoriError,
                          suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textMuted),
                        ),
                        onTap: () async {
                          final picked = await _showPilihKategoriBottomSheet(ctx, kategori);
                          if (picked != null) {
                            setModalState(() {
                              kategori = picked;
                              kategoriCtrl.text = _getKategoriLabel(picked);
                              kategoriError = null;
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: penerimaCtrl,
                        decoration: InputDecoration(
                          labelText: 'Penerima Manfaat *',
                          hintText: 'Cth: Kel. Bpk. Ahmad (RT 04)',
                          errorText: penerimaError,
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.person_search_rounded, size: 20, color: AppTheme.primary),
                            tooltip: 'Pilih dari Data Jamaah',
                            onPressed: () async {
                              final picked = await _showPilihJamaahBottomSheet(ctx, selectedJamaahId);
                              if (picked != null) {
                                setModalState(() {
                                  if (picked['id'] != null) {
                                    selectedJamaahId = int.tryParse(picked['id'].toString());
                                    selectedJamaahNama = picked['nama']?.toString();
                                    selectedJamaahStatus = picked['status']?.toString();
                                    penerimaCtrl.text = picked['nama']?.toString() ?? '';
                                  } else {
                                    selectedJamaahId = null;
                                    selectedJamaahNama = null;
                                    selectedJamaahStatus = null;
                                  }
                                  penerimaError = null;
                                });
                              }
                            },
                          ),
                        ),
                        onChanged: (_) {
                          if (penerimaError != null) setModalState(() => penerimaError = null);
                        },
                      ),
                    ),
                  ],
                ),
                if (selectedJamaahId != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.primary.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.link_rounded, size: 15, color: AppTheme.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Tersambung ke Data Jamaah: ${selectedJamaahNama ?? penerimaCtrl.text}${selectedJamaahStatus != null ? " ($selectedJamaahStatus)" : ""}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Tooltip(
                          message: 'Lepas tautan data jamaah (tetap manual)',
                          child: InkWell(
                            onTap: () {
                              setModalState(() {
                                selectedJamaahId = null;
                                selectedJamaahNama = null;
                                selectedJamaahStatus = null;
                              });
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(2),
                              child: Icon(Icons.close_rounded, size: 14, color: AppTheme.primary),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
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
                          hintText: 'Cth: 15000000',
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
                        controller: pjCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Koordinator / PJ',
                          hintText: 'Cth: Seksi Sosial DKM',
                        ),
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
                        controller: tglMulaiCtrl,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Tanggal Mulai *',
                          hintText: 'Pilih tanggal',
                          errorText: tglMulaiError,
                          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18, color: AppTheme.textMuted),
                        ),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: DateTime.tryParse(tglMulaiCtrl.text) ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setModalState(() {
                              tglMulaiCtrl.text = picked.toIso8601String().substring(0, 10);
                              tglMulaiError = null;
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: batasWaktuCtrl,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: 'Batas Waktu (Opsional)',
                          hintText: 'Pilih batas tanggal',
                          suffixIcon: Icon(Icons.event_rounded, size: 18, color: AppTheme.textMuted),
                        ),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: DateTime.tryParse(batasWaktuCtrl.text) ??
                                DateTime.now().add(const Duration(days: 30)),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setModalState(() {
                              batasWaktuCtrl.text = picked.toIso8601String().substring(0, 10);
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
                    labelText: 'Kas Penampung Donasi *',
                    hintText: 'Pilih buku kas penampung donasi',
                    helperText: 'Donasi masuk & penyaluran otomatis tercatat di kas ini',
                    errorText: posError,
                    prefixIcon: const Icon(Icons.account_balance_wallet_outlined, size: 18, color: AppTheme.primary),
                    suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textMuted),
                  ),
                  onTap: () async {
                    final pickedPos = await _showPilihPosKasBottomSheet(ctx, selectedPosId);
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
                  controller: ceritaCtrl,
                  maxLines: 3,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: const InputDecoration(
                    labelText: 'Cerita / Keterangan Kondisi Penerima',
                    hintText: 'Jelaskan kondisi penerima manfaat & rincian kebutuhan dana bantuan...',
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
                          'Tampilkan di Layar TV Masjid',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Ajak jamaah berdonasi melalui informasi di layar Smart TV',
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
                            bool hasErr = false;
                            final targetNom = double.tryParse(targetCtrl.text.trim()) ?? 0;

                            setModalState(() {
                              if (judulCtrl.text.trim().isEmpty) {
                                judulError = 'Judul galang dana wajib diisi';
                                hasErr = true;
                              }
                              if (kategori.trim().isEmpty) {
                                kategoriError = 'Wajib dipilih';
                                hasErr = true;
                              }
                              if (penerimaCtrl.text.trim().isEmpty) {
                                penerimaError = 'Wajib diisi';
                                hasErr = true;
                              }
                              if (targetCtrl.text.contains('.') || targetCtrl.text.contains(',')) {
                                targetError = 'Tanpa titik atau koma';
                                hasErr = true;
                              } else if (targetNom <= 0) {
                                targetError = 'Target dana wajib > 0';
                                hasErr = true;
                              }
                              if (tglMulaiCtrl.text.trim().isEmpty) {
                                tglMulaiError = 'Wajib diisi';
                                hasErr = true;
                              }
                              if (selectedPosId == null) {
                                posError = 'Kas penampung donasi wajib dipilih';
                                hasErr = true;
                              }
                            });

                            if (hasErr) return;

                            setModalState(() {
                              isSaving = true;
                              submitError = null;
                            });

                            final payload = {
                              'judul': judulCtrl.text.trim(),
                              'kategori': kategori,
                              'penerima_manfaat': penerimaCtrl.text.trim(),
                              'jamaah_id': selectedJamaahId,
                              'penanggung_jawab': pjCtrl.text.trim(),
                              'target_dana': targetNom,
                              'pos_id': selectedPosId,
                              'tanggal_mulai': tglMulaiCtrl.text.trim(),
                              'batas_waktu': batasWaktuCtrl.text.trim(),
                              'cerita': ceritaCtrl.text.trim(),
                              'tampil_di_tv': tampilTv ? 1 : 0,
                            };

                            try {
                              if (isEdit) {
                                await ApiService.updateDonasi(int.parse(item['id'].toString()), payload);
                              } else {
                                await ApiService.createDonasi(payload);
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                              await _loadData();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isEdit
                                          ? 'Program galang dana berhasil diperbarui'
                                          : 'Program galang dana baru berhasil dibuka',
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
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(isEdit ? 'Simpan Perubahan' : 'Buka Galang Dana'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Map<String, dynamic> item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Galang Dana?'),
        content: Text(
          'Hapus program "${item['judul']}"? Catatan mutasi donasi terkait di buku kas juga akan dihapus.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (ok == true) {
      try {
        await ApiService.deleteDonasi(int.parse(item['id'].toString()));
        await _loadData();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = ApiService.can('donasi', action: 'create');
    final canUpdate = ApiService.can('donasi', action: 'update');
    final canDelete = ApiService.can('donasi', action: 'delete');

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('Galang Dana & Donasi Sosial'),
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
              icon: const Icon(Icons.volunteer_activism_rounded),
              label: const Text('Buka Galang Dana'),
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
                              decoration: BoxDecoration(
                                color: const Color(0xFFE11D48).withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.volunteer_activism_rounded,
                                size: 42,
                                color: Color(0xFFE11D48),
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Belum Ada Program Galang Dana',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.textPrimary),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Buka penggalangan dana untuk membantu jamaah yang sakit keras, darurat musibah, atau santunan dhuafa.',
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
                      itemBuilder: (context, index) {
                        final item = _items[index] as Map<String, dynamic>;
                        final kat = (item['kategori'] ?? 'kesehatan').toString();
                        final katColor = _getKategoriColor(kat);
                        final target = double.tryParse(item['target_dana']?.toString() ?? '0') ?? 0;
                        final terkumpul = double.tryParse(item['dana_terkumpul']?.toString() ?? '0') ?? 0;
                        final tersalurkan = double.tryParse(item['dana_tersalurkan']?.toString() ?? '0') ?? 0;
                        final sisaDana = double.tryParse(item['sisa_dana']?.toString() ?? '0') ?? 0;
                        final pct = double.tryParse(item['persentase_dana']?.toString() ?? '0') ?? 0;
                        final donaturCount = int.tryParse(item['jumlah_donatur']?.toString() ?? '0') ?? 0;
                        final sisaHari = item['sisa_hari'];
                        final cerita = item['cerita']?.toString() ?? '';
                        final onTv = (item['tampil_di_tv'] ?? 1).toString() == '1';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppTheme.cardBorder),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Baris Kategori, Kas & Indikator Tampil di TV
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: katColor.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        _getKategoriLabel(kat),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: katColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (item['nama_pos'] != null)
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppTheme.background,
                                            borderRadius: BorderRadius.circular(8),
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
                                // Judul & Penerima Manfaat
                                Text(
                                  item['judul']?.toString() ?? '-',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(Icons.person_pin_circle_outlined, size: 15, color: AppTheme.textMuted),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              'Penerima: ${item['penerima_manfaat'] ?? '-'}',
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppTheme.textSecondary,
                                              ),
                                            ),
                                          ),
                                          if (item['jamaah_id'] != null) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                              decoration: BoxDecoration(
                                                color: AppTheme.primaryBg,
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                (item['jamaah_status'] ?? 'JAMAAH').toString().toUpperCase(),
                                                style: const TextStyle(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppTheme.primary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (sisaHari != null) ...[
                                      const SizedBox(width: 8),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.schedule_rounded,
                                            size: 13,
                                            color: sisaHari == 0 ? AppTheme.danger : AppTheme.textMuted,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            sisaHari == 0 ? 'Batas waktu berakhir' : '$sisaHari hari lagi',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: sisaHari == 0 ? AppTheme.danger : AppTheme.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                                if (cerita.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    cerita,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                                  ),
                                ],
                                const SizedBox(height: 14),
                                // Progress Bar Ala Kitabisa
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: (pct / 100).clamp(0.0, 1.0),
                                    minHeight: 8,
                                    backgroundColor: AppTheme.background,
                                    valueColor: AlwaysStoppedAnimation<Color>(katColor),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Dana Terkumpul',
                                          style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                        ),
                                        Text(
                                          AppFormatters.rupiah(terkumpul),
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: katColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          'Target: ${AppFormatters.rupiah(target)} ($pct%)',
                                          style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                                        ),
                                        Text(
                                          '$donaturCount Donatur',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                // Info Penyaluran & Siap Salur
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: AppTheme.background,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Tersalurkan: ${AppFormatters.rupiah(tersalurkan)}',
                                        style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                                      ),
                                      Text(
                                        'Siap Salur: ${AppFormatters.rupiah(sisaDana)}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.success,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                // Tombol Aksi Cepat
                                Row(
                                  children: [
                                    if (canUpdate) ...[
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppTheme.primary,
                                            padding: const EdgeInsets.symmetric(vertical: 10),
                                          ),
                                          onPressed: () => _showCatatMutasiForm(item, isPenyaluran: false),
                                          icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                                          label: const Text('Terima Donasi', style: TextStyle(fontSize: 12)),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: AppTheme.warning,
                                            disabledForegroundColor: AppTheme.textMuted,
                                            backgroundColor: sisaDana > 0
                                                ? Colors.transparent
                                                : AppTheme.background,
                                            side: BorderSide(
                                              color: sisaDana > 0
                                                  ? AppTheme.warning
                                                  : AppTheme.cardBorder,
                                            ),
                                            padding: const EdgeInsets.symmetric(vertical: 10),
                                          ),
                                          onPressed: sisaDana > 0
                                              ? () => _showCatatMutasiForm(item, isPenyaluran: true)
                                              : null,
                                          icon: const Icon(Icons.outbox_rounded, size: 16),
                                          label: const Text('Salurkan', style: TextStyle(fontSize: 12)),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const Divider(height: 20),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () => _showRiwayatMutasiBottomSheet(item),
                                      icon: const Icon(Icons.history_rounded, size: 16),
                                      label: const Text('Riwayat Donatur & Penyaluran', style: TextStyle(fontSize: 12)),
                                    ),
                                    Row(
                                      children: [
                                        if (canUpdate)
                                          IconButton(
                                            icon: const Icon(Icons.edit_outlined, size: 18, color: AppTheme.primary),
                                            tooltip: 'Edit Galang Dana',
                                            onPressed: () => _showForm(item: item),
                                          ),
                                        if (canDelete)
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppTheme.danger),
                                            tooltip: 'Hapus Galang Dana',
                                            onPressed: () => _confirmDelete(item),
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
