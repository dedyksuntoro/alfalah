import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';
import '../../utils/formatters.dart';
import '../../utils/app_theme.dart';

class KajianScreen extends StatefulWidget {
  const KajianScreen({super.key});

  @override
  State<KajianScreen> createState() => _KajianScreenState();
}

class _KajianScreenState extends State<KajianScreen> {
  bool _loading = true;
  List<dynamic> _items = [];
  List<Map<String, dynamic>> _jenisList = [];

  @override
  void initState() {
    super.initState();
    _loadData();
    _loadJenisKajian();
  }

  Future<void> _loadJenisKajian() async {
    try {
      final rows = await ApiService.getJenisKajian();
      if (mounted) {
        setState(() {
          _jenisList = rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final rows = await ApiService.getKajian();
      _loadJenisKajian();
      if (!mounted) return;
      setState(() => _items = rows);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat kajian: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _getTipeKajianLabel(String val) {
    switch (val.toLowerCase()) {
      case 'rutin':
        return 'Kajian Rutin';
      case 'tematik':
        return 'Tematik';
      case 'tabligh_akbar':
        return 'Tabligh Akbar';
      default:
        for (final j in _jenisList) {
          final n = j['nama_jenis']?.toString();
          if (n != null && (n.toLowerCase() == val.toLowerCase() || n == val)) {
            return n;
          }
        }
        return val.replaceAll('_', ' ');
    }
  }

  Future<String?> _showTambahJenisKajianDialog(BuildContext parentContext) async {
    final namaCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String? errorText;
    bool saving = false;

    return await showDialog<String>(
      context: parentContext,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.bookmark_add_rounded, color: AppTheme.primary, size: 20),
              ),
              const SizedBox(width: 10),
              const Text('Tambah Jenis Kajian', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Buat kategori format kajian baru untuk kegiatan dakwah masjid.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: namaCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Nama Jenis Kajian *',
                    hintText: 'Cth: Kajian Muslimah, Subuh Berkah',
                    errorText: errorText,
                  ),
                  onChanged: (v) {
                    if (errorText != null) setDialogState(() => errorText = null);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: const InputDecoration(
                    labelText: 'Keterangan (Opsional)',
                    hintText: 'Cth: Khusus jamaah muslimah akhwat',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final nama = namaCtrl.text.trim();
                      if (nama.isEmpty) {
                        setDialogState(() => errorText = 'Nama jenis kajian wajib diisi');
                        return;
                      }
                      setDialogState(() => saving = true);
                      try {
                        final res = await ApiService.createJenisKajian(
                          namaJenis: nama,
                          deskripsi: descCtrl.text.trim().isNotEmpty ? descCtrl.text.trim() : null,
                        );
                        await _loadJenisKajian();
                        if (dialogCtx.mounted) {
                          final valName = res['nama_jenis']?.toString() ?? nama;
                          Navigator.pop(dialogCtx, valName);
                        }
                      } catch (e) {
                        if (dialogCtx.mounted) {
                          setDialogState(() {
                            saving = false;
                            errorText = 'Gagal menyimpan: $e';
                          });
                        }
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _showPilihTipeKajianBottomSheet(BuildContext parentCtx, String currentTipe) async {
    return await showModalBottomSheet<String>(
      context: parentCtx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            // Gabungkan default list dengan _jenisList dinamis dari API/Database
            final Map<String, Map<String, dynamic>> combined = {};

            // Opsi bawaan
            combined['rutin'] = {
              'value': 'rutin',
              'label': 'Kajian Rutin',
              'desc': 'Kajian berkala/harian/mingguan untuk jamaah masjid',
              'icon': Icons.repeat_rounded,
            };
            combined['tematik'] = {
              'value': 'tematik',
              'label': 'Tematik',
              'desc': 'Kajian dengan topik khusus atau pembahasan tertentu',
              'icon': Icons.auto_stories_rounded,
            };
            combined['tabligh_akbar'] = {
              'value': 'tabligh_akbar',
              'label': 'Tabligh Akbar',
              'desc': 'Kajian akbar berskala luas, umum, dan undangan massal',
              'icon': Icons.groups_rounded,
            };

            // Masukkan dari _jenisList
            for (final j in _jenisList) {
              final nama = j['nama_jenis']?.toString() ?? '';
              if (nama.isEmpty) continue;
              final key = nama.toLowerCase().replaceAll(' ', '_');
              if (key == 'rutin' || key == 'kajian_rutin') {
                continue; // Sudah ada di bawaan
              } else if (key == 'tematik') {
                continue;
              } else if (key == 'tabligh_akbar') {
                continue;
              } else {
                combined[nama] = {
                  'value': nama,
                  'label': nama,
                  'desc': j['deskripsi']?.toString() ?? 'Format kajian dakwah',
                  'icon': Icons.bookmark_outline_rounded,
                };
              }
            }

            final list = combined.values.toList();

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
                              'Pilih Jenis Kajian',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Tentukan format pelaksanaan jadwal kajian',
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
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: 'Cari jenis kajian...',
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
                      ),
                      const SizedBox(width: 8),
                      // Tombol Tambah Jenis Baru oleh Pengguna
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          side: const BorderSide(color: AppTheme.primary, width: 1.2),
                          backgroundColor: AppTheme.primary.withValues(alpha: 0.04),
                        ),
                        onPressed: () async {
                          final newTipe = await _showTambahJenisKajianDialog(ctx);
                          if (newTipe != null && ctx.mounted) {
                            Navigator.pop(ctx, newTipe);
                          }
                        },
                        icon: const Icon(Icons.add_rounded, size: 18, color: AppTheme.primary),
                        label: const Text(
                          'Tambah',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(ctx).size.height * 0.45,
                    ),
                    child: filtered.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'Jenis kajian tidak ditemukan',
                                    style: TextStyle(color: AppTheme.textMuted),
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton.icon(
                                    onPressed: () async {
                                      final newTipe = await _showTambahJenisKajianDialog(ctx);
                                      if (newTipe != null && ctx.mounted) {
                                        Navigator.pop(ctx, newTipe);
                                      }
                                    },
                                    icon: const Icon(Icons.add_circle_outline, size: 16),
                                    label: const Text('Buat jenis kajian ini'),
                                  ),
                                ],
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
                              final isSelected = val.toLowerCase() == currentTipe.toLowerCase() ||
                                  (val == 'rutin' && currentTipe == 'Kajian Rutin') ||
                                  (val == 'Kajian Rutin' && currentTipe == 'rutin');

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
    final isEdit = item != null;
    final judulCtrl = TextEditingController(text: item?['judul']?.toString() ?? '');
    final pemateriCtrl = TextEditingController(text: item?['pemateri']?.toString() ?? '');
    final kitabCtrl = TextEditingController(text: item?['kitab_atau_tema']?.toString() ?? '');
    final tanggalCtrl = TextEditingController(
      text: isEdit ? (item['tanggal']?.toString() ?? '') : '',
    );
    final mulaiCtrl = TextEditingController(
      text: isEdit ? (item['waktu_mulai']?.toString() ?? '') : '',
    );
    final selesaiCtrl = TextEditingController(
      text: isEdit ? (item['waktu_selesai']?.toString() ?? '') : '',
    );
    final lokasiCtrl = TextEditingController(
      text: isEdit ? (item['lokasi']?.toString() ?? '') : '',
    );
    final deskripsiCtrl = TextEditingController(text: item?['deskripsi']?.toString() ?? '');
    String tipe = isEdit ? (item['tipe']?.toString() ?? '') : '';
    final tipeCtrl = TextEditingController(
      text: tipe.isNotEmpty ? _getTipeKajianLabel(tipe) : '',
    );
    bool tampilTv = (item?['tampil_di_tv'] ?? 1).toString() == '1';

    String? judulError;
    String? pemateriError;
    String? kitabError;
    String? tipeError;
    String? tanggalError;
    String? mulaiError;
    String? selesaiError;
    String? lokasiError;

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
                        isEdit ? 'Edit Jadwal Kajian' : 'Tambah Jadwal Kajian',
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
                    labelText: 'Judul Kajian *',
                    hintText: 'Cth: Kajian Rutin Maghrib',
                    errorText: judulError,
                  ),
                  onChanged: (v) {
                    if (judulError != null) setModalState(() => judulError = null);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pemateriCtrl,
                  decoration: InputDecoration(
                    labelText: 'Nama Ustadz / Pemateri *',
                    hintText: 'Cth: Ust. H. Ahmad Fauzi, Lc.',
                    errorText: pemateriError,
                  ),
                  onChanged: (v) {
                    if (pemateriError != null) setModalState(() => pemateriError = null);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: kitabCtrl,
                        decoration: InputDecoration(
                          labelText: 'Kitab / Tema Kajian *',
                          hintText: 'Cth: Kitab Riyadhus Shalihin',
                          errorText: kitabError,
                        ),
                        onChanged: (v) {
                          if (kitabError != null) setModalState(() => kitabError = null);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: tipeCtrl,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Jenis Kajian *',
                          hintText: 'Pilih jenis kajian',
                          errorText: tipeError,
                          suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textMuted),
                        ),
                        onTap: () async {
                          final selected = await _showPilihTipeKajianBottomSheet(ctx, tipe);
                          if (selected != null) {
                            setModalState(() {
                              tipe = selected;
                              tipeCtrl.text = _getTipeKajianLabel(selected);
                              tipeError = null;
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
                        controller: tanggalCtrl,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Tanggal Kajian *',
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
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: mulaiCtrl,
                        decoration: InputDecoration(
                          labelText: 'Waktu Mulai *',
                          hintText: 'Cth: Ba\'da Maghrib / 18:00',
                          errorText: mulaiError,
                        ),
                        onChanged: (v) {
                          if (mulaiError != null) setModalState(() => mulaiError = null);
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
                        controller: selesaiCtrl,
                        decoration: InputDecoration(
                          labelText: 'Waktu Selesai *',
                          hintText: 'Cth: Isya / 19:30',
                          errorText: selesaiError,
                        ),
                        onChanged: (v) {
                          if (selesaiError != null) setModalState(() => selesaiError = null);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: lokasiCtrl,
                        decoration: InputDecoration(
                          labelText: 'Lokasi *',
                          hintText: 'Cth: Ruang Utama Masjid Al-Falah',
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
                TextField(
                  controller: deskripsiCtrl,
                  maxLines: 3,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: const InputDecoration(
                    labelText: 'Ringkasan / Catatan Kajian',
                    hintText: 'Catatan tambahan mengenai kajian (opsional)...',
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
                          'Slide kajian akan ikut tampil di layar TV',
                          style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                        ),
                        value: tampilTv,
                        activeTrackColor: AppTheme.primary,
                        onChanged: (val) => setModalState(() => tampilTv = val),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () async {
                      bool isValid = true;
                      if (judulCtrl.text.trim().isEmpty) {
                        setModalState(() => judulError = 'Judul kajian wajib diisi');
                        isValid = false;
                      }
                      if (pemateriCtrl.text.trim().isEmpty) {
                        setModalState(() => pemateriError = 'Nama pemateri wajib diisi');
                        isValid = false;
                      }
                      if (kitabCtrl.text.trim().isEmpty) {
                        setModalState(() => kitabError = 'Tema / kitab kajian wajib diisi');
                        isValid = false;
                      }
                      if (tipe.trim().isEmpty) {
                        setModalState(() => tipeError = 'Jenis kajian wajib dipilih');
                        isValid = false;
                      }
                      if (tanggalCtrl.text.trim().isEmpty) {
                        setModalState(() => tanggalError = 'Tanggal kajian wajib dipilih');
                        isValid = false;
                      }
                      if (mulaiCtrl.text.trim().isEmpty) {
                        setModalState(() => mulaiError = 'Waktu mulai wajib diisi');
                        isValid = false;
                      }
                      if (selesaiCtrl.text.trim().isEmpty) {
                        setModalState(() => selesaiError = 'Waktu selesai wajib diisi');
                        isValid = false;
                      }
                      if (lokasiCtrl.text.trim().isEmpty) {
                        setModalState(() => lokasiError = 'Lokasi kajian wajib diisi');
                        isValid = false;
                      }
                      if (!isValid) return;

                      final payload = {
                        'judul': judulCtrl.text.trim(),
                        'pemateri': pemateriCtrl.text.trim(),
                        'kitab_atau_tema': kitabCtrl.text.trim(),
                        'tipe': tipe,
                        'tanggal': tanggalCtrl.text.trim(),
                        'waktu_mulai': mulaiCtrl.text.trim(),
                        'waktu_selesai': selesaiCtrl.text.trim(),
                        'lokasi': lokasiCtrl.text.trim(),
                        'deskripsi': deskripsiCtrl.text.trim(),
                        'tampil_di_tv': tampilTv ? 1 : 0,
                      };
                      try {
                        if (isEdit) {
                          await ApiService.updateKajian(int.parse(item['id'].toString()), payload);
                        } else {
                          await ApiService.createKajian(payload);
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        _loadData();
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text('Gagal menyimpan: $e')),
                          );
                        }
                      }
                    },
                    child: Text(isEdit ? 'Simpan Perubahan' : 'Tambah Kajian'),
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
        title: const Text('Jadwal Kajian Masjid'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Segarkan',
            onPressed: _loadData,
          ),
        ],
      ),
      floatingActionButton: ApiService.can('kajian', action: 'create')
          ? FloatingActionButton.extended(
              onPressed: () => _showForm(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah Kajian'),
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
                              child: const Icon(Icons.menu_book_rounded, size: 40, color: AppTheme.info),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Belum Ada Jadwal Kajian',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.textPrimary),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Tekan "Tambah Kajian" untuk menambahkan pemateri dan materi dakwah baru.',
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
                        final tipe = (item['tipe'] ?? 'rutin').toString();

                        Color badgeBg = AppTheme.infoBg;
                        Color badgeColor = AppTheme.info;
                        if (tipe.toLowerCase() == 'tematik') {
                          badgeBg = AppTheme.warningBg;
                          badgeColor = AppTheme.warning;
                        } else if (tipe.toLowerCase() == 'tabligh_akbar') {
                          badgeBg = AppTheme.successBg;
                          badgeColor = AppTheme.success;
                        } else if (tipe.toLowerCase() != 'rutin') {
                          badgeBg = const Color(0xFF7C3AED).withValues(alpha: 0.12);
                          badgeColor = const Color(0xFF7C3AED);
                        }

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
                                        color: badgeBg,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        _getTipeKajianLabel(tipe).toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: badgeColor,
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
                                  item['judul']?.toString() ?? '-',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.person, size: 16, color: AppTheme.accent),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        item['pemateri']?.toString() ?? '-',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.schedule, size: 15, color: AppTheme.textMuted),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${AppFormatters.tanggalIndo(item['tanggal']?.toString())} • ${item['waktu_mulai']} - ${item['waktu_selesai']}',
                                      style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                                    ),
                                  ],
                                ),
                                if (item['kitab_atau_tema'] != null && item['kitab_atau_tema'].toString().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.bookmark_border, size: 15, color: AppTheme.textMuted),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Kitab / Tema: ${item['kitab_atau_tema']}',
                                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                                      ),
                                    ],
                                  ),
                                ],
                                const Divider(height: 22, color: AppTheme.cardBorder),
                                if (ApiService.can('kajian', action: 'update') || ApiService.can('kajian', action: 'delete'))
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      if (ApiService.can('kajian', action: 'update'))
                                        TextButton.icon(
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          ),
                                          onPressed: () => _showForm(item: item),
                                          icon: const Icon(Icons.edit_outlined, size: 16),
                                          label: const Text('Ubah'),
                                        ),
                                      if (ApiService.can('kajian', action: 'update') && ApiService.can('kajian', action: 'delete'))
                                        const SizedBox(width: 6),
                                      if (ApiService.can('kajian', action: 'delete'))
                                        TextButton.icon(
                                          style: TextButton.styleFrom(
                                            foregroundColor: AppTheme.danger,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          ),
                                          onPressed: () async {
                                            final ok = await showDialog<bool>(
                                              context: context,
                                              builder: (c) => AlertDialog(
                                                title: const Text('Hapus Kajian?'),
                                                content: Text('Hapus kajian "${item['judul']}"?'),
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
                                              await ApiService.deleteKajian(int.parse(item['id'].toString()));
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
