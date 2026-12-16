import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../services/api_service.dart';
import '../../utils/formatters.dart';
import '../../utils/app_theme.dart';

class JamaahScreen extends StatefulWidget {
  const JamaahScreen({super.key});

  @override
  State<JamaahScreen> createState() => _JamaahScreenState();
}

class _JamaahScreenState extends State<JamaahScreen> {
  bool _loading = true;
  List<dynamic> _items = [];
  List<Map<String, dynamic>> _asnafList = [];
  String _filterStatus = 'semua';
  final TextEditingController _searchCtrl = TextEditingController();

  // Master status jamaah (value disimpan ke database dalam huruf kecil)
  static const List<Map<String, dynamic>> _statusOptions = [
    {
      'value': 'jamaah',
      'label': 'Jamaah',
      'desc': 'Jamaah umum / warga sekitar masjid',
      'icon': Icons.person_rounded,
      'color': AppTheme.info,
      'bg': AppTheme.infoBg,
    },
    {
      'value': 'takmir',
      'label': 'Takmir',
      'desc': 'Pengurus / takmir masjid',
      'icon': Icons.mosque_rounded,
      'color': AppTheme.success,
      'bg': AppTheme.successBg,
    },
    {
      'value': 'donatur',
      'label': 'Donatur',
      'desc': 'Donatur tetap / dermawan masjid',
      'icon': Icons.volunteer_activism_rounded,
      'color': Color(0xFF7C3AED),
      'bg': Color(0xFFF5F3FF),
    },
    {
      'value': 'yatim_dhuafa',
      'label': 'Yatim / Dhuafa',
      'desc': 'Anak yatim, piatu, atau keluarga dhuafa',
      'icon': Icons.child_care_rounded,
      'color': Color(0xFFE11D48),
      'bg': Color(0xFFFFF1F2),
    },
    {
      'value': 'mustahik',
      'label': 'Mustahik',
      'desc': 'Penerima zakat sesuai kategori asnaf',
      'icon': Icons.handshake_rounded,
      'color': AppTheme.accent,
      'bg': AppTheme.warningBg,
    },
  ];

  static const List<Map<String, dynamic>> _statusOrtuOptions = [
    {'value': 'Yatim (Ayah wafat)', 'label': 'Yatim', 'desc': 'Ayah sudah wafat', 'icon': Icons.man_rounded},
    {'value': 'Piatu (Ibu wafat)', 'label': 'Piatu', 'desc': 'Ibu sudah wafat', 'icon': Icons.woman_rounded},
    {
      'value': 'Yatim Piatu',
      'label': 'Yatim Piatu',
      'desc': 'Ayah dan ibu sudah wafat',
      'icon': Icons.family_restroom_rounded
    },
    {'value': 'Dhuafa', 'label': 'Dhuafa', 'desc': 'Orang tua lengkap, kondisi ekonomi lemah', 'icon': Icons.home_rounded},
  ];

  static const List<Map<String, dynamic>> _pendidikanOptions = [
    {'value': 'TK', 'label': 'TK', 'desc': 'Taman Kanak-kanak / PAUD', 'icon': Icons.toys_rounded},
    {'value': 'SD', 'label': 'SD', 'desc': 'Sekolah Dasar / MI (Kelas 1-6)', 'icon': Icons.school_outlined},
    {'value': 'SMP', 'label': 'SMP', 'desc': 'SMP / MTs (Kelas 7-9)', 'icon': Icons.school_outlined},
    {'value': 'SMA / SMK', 'label': 'SMA / SMK', 'desc': 'SMA / SMK / MA (Kelas 10-12)', 'icon': Icons.school_rounded},
    {
      'value': 'Perguruan Tinggi',
      'label': 'Perguruan Tinggi',
      'desc': 'Diploma / Sarjana',
      'icon': Icons.account_balance_rounded
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
    _loadAsnaf();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAsnaf() async {
    try {
      final res = await ApiService.getAsnaf();
      if (!mounted) return;
      setState(() {
        _asnafList = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    } catch (_) {}
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.getJamaah(
        status: _filterStatus == 'semua' ? null : _filterStatus,
        search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() => _items = res);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat data jamaah: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ==================== HELPER STATUS ====================
  Map<String, dynamic> _statusMeta(String? value) {
    final v = (value ?? '').toLowerCase().trim();
    final normalized = v == 'yatim / dhuafa' ? 'yatim_dhuafa' : v;
    return _statusOptions.firstWhere(
      (s) => s['value'] == normalized,
      orElse: () => _statusOptions.first,
    );
  }

  String _labelFrom(List<Map<String, dynamic>> options, String value) {
    final found = options.where((o) => o['value'] == value);
    return found.isNotEmpty ? found.first['label'] as String : value;
  }

  int? _calcAge(DateTime? dob) {
    if (dob == null) return null;
    final now = DateTime.now();
    int age = now.year - dob.year;
    if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) age--;
    return age < 0 ? 0 : age;
  }

  // ==================== BOTTOM SHEET PILIHAN (SERAGAM) ====================
  Future<String?> _showPilihanBottomSheet(
    BuildContext parentCtx, {
    required String title,
    required String subtitle,
    required List<Map<String, dynamic>> options,
    required String current,
    bool searchable = false,
    String searchHint = 'Cari...',
    Future<String?> Function(BuildContext ctx)? onTambah,
  }) async {
    return await showModalBottomSheet<String>(
      context: parentCtx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = options.where((item) {
              final q = query.toLowerCase().trim();
              if (q.isEmpty) return true;
              return (item['label'] as String).toLowerCase().contains(q) ||
                  (item['desc']?.toString() ?? '').toLowerCase().contains(q);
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
                  _dragHandle(),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(subtitle, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20, color: AppTheme.textMuted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  if (searchable || onTambah != null) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        if (searchable)
                          Expanded(
                            child: TextField(
                              decoration: InputDecoration(
                                hintText: searchHint,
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
                          )
                        else
                          const Spacer(),
                        if (onTambah != null) ...[
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              side: const BorderSide(color: AppTheme.primary, width: 1.2),
                              backgroundColor: AppTheme.primary.withValues(alpha: 0.04),
                            ),
                            onPressed: () async {
                              final newVal = await onTambah(ctx);
                              if (newVal != null && ctx.mounted) Navigator.pop(ctx, newVal);
                            },
                            icon: const Icon(Icons.add_rounded, size: 18, color: AppTheme.primary),
                            label: const Text(
                              'Tambah',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primary),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.5),
                    child: filtered.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Text('Pilihan tidak ditemukan', style: TextStyle(color: AppTheme.textMuted)),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (_, index) {
                              final item = filtered[index];
                              final val = item['value'] as String;
                              final isSelected = val == current;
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
                                          (item['icon'] as IconData?) ?? Icons.label_outline_rounded,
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
                                              item['label'] as String,
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: isSelected ? AppTheme.primary : AppTheme.textPrimary,
                                              ),
                                            ),
                                            if ((item['desc']?.toString() ?? '').isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                item['desc'].toString(),
                                                style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                                              ),
                                            ],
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

  Future<String?> _showTambahAsnafDialog(BuildContext parentContext) async {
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
              const Text('Tambah Kategori Asnaf', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Buat kategori asnaf baru untuk pendataan mustahik.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: namaCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Nama Asnaf *',
                    hintText: 'Cth: Muallaf, Riqab',
                    errorText: errorText,
                  ),
                  onChanged: (_) {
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
                    hintText: 'Cth: Orang yang baru masuk Islam',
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
                        setDialogState(() => errorText = 'Nama asnaf wajib diisi');
                        return;
                      }
                      setDialogState(() => saving = true);
                      try {
                        final res = await ApiService.createAsnaf(nama, deskripsi: descCtrl.text.trim());
                        await _loadAsnaf();
                        if (dialogCtx.mounted) {
                          Navigator.pop(dialogCtx, res['nama_asnaf']?.toString() ?? nama);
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

  // ==================== FORM TAMBAH / EDIT ====================
  Future<void> _showForm({Map<String, dynamic>? item}) async {
    final isEdit = item != null;

    final namaCtrl = TextEditingController(text: item?['nama']?.toString() ?? '');
    final noHpCtrl = TextEditingController(text: item?['no_hp']?.toString() ?? '');
    final alamatCtrl = TextEditingController(text: item?['alamat']?.toString() ?? '');
    final tglLahirCtrl = TextEditingController(text: item?['tanggal_lahir']?.toString() ?? '');
    final pekerjaanCtrl = TextEditingController(text: item?['pekerjaan']?.toString() ?? '');
    final keahlianCtrl = TextEditingController(text: item?['keahlian']?.toString() ?? '');

    String status = isEdit ? _statusMeta(item['status']?.toString())['value'] as String : '';
    final statusCtrl = TextEditingController(text: status.isNotEmpty ? _statusMeta(status)['label'] as String : '');

    // Mustahik
    final asnafCtrl = TextEditingController(text: item?['kategori_asnaf']?.toString() ?? '');
    final pMinCtrl = TextEditingController(text: AppFormatters.formatNominalInput(item?['penghasilan_min']));
    final pMaxCtrl = TextEditingController(text: AppFormatters.formatNominalInput(item?['penghasilan_max']));
    final tanggunganCtrl = TextEditingController(
      text: (item?['jumlah_tanggungan'] ?? 0).toString() == '0' ? '' : item!['jumlah_tanggungan'].toString(),
    );
    final bantuanCtrl = TextEditingController(text: item?['bantuan_pemerintah']?.toString() ?? '');
    final kondisiCtrl = TextEditingController(text: item?['kondisi_khusus']?.toString() ?? '');

    // Yatim / Dhuafa
    String statusOrtu = item?['status_orang_tua']?.toString() ?? '';
    final statusOrtuCtrl = TextEditingController(text: statusOrtu);
    String pendidikan = item?['pendidikan']?.toString() ?? '';
    final pendidikanCtrl = TextEditingController(text: pendidikan);
    final kebutuhanCtrl = TextEditingController(text: item?['kebutuhan_utama']?.toString() ?? '');

    // Data anak dinamis
    final List<_AnakForm> anakList = [];
    if (item?['anak'] is List) {
      for (final a in (item!['anak'] as List)) {
        final m = Map<String, dynamic>.from(a as Map);
        anakList.add(_AnakForm(
          nama: m['nama_anak']?.toString() ?? '',
          tglLahir: m['tanggal_lahir']?.toString() ?? '',
          umur: m['umur']?.toString() ?? '',
          sekolah: m['nama_sekolah']?.toString() ?? '',
        ));
      }
    }

    String? namaError;
    String? statusError;
    String? noHpError;
    String? alamatError;
    String? asnafError;
    String? pMinError;
    String? pMaxError;
    String? tanggunganError;
    String? statusOrtuError;
    String? pendidikanError;
    bool saving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final isMustahik = status == 'mustahik';
          final isYatim = status == 'yatim_dhuafa';

          return Container(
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
                  _dragHandle(),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isEdit ? 'Edit Data Jamaah' : 'Tambah Data Jamaah',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20, color: AppTheme.textMuted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ---------- DATA POKOK ----------
                  TextField(
                    controller: namaCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Nama Lengkap *',
                      hintText: 'Cth: Ahmad Fauzi',
                      errorText: namaError,
                    ),
                    onChanged: (_) {
                      if (namaError != null) setModalState(() => namaError = null);
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: statusCtrl,
                          readOnly: true,
                          decoration: InputDecoration(
                            labelText: 'Status *',
                            hintText: 'Pilih status',
                            errorText: statusError,
                            suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textMuted),
                          ),
                          onTap: () async {
                            final picked = await _showPilihanBottomSheet(
                              ctx,
                              title: 'Pilih Status Jamaah',
                              subtitle: 'Tentukan peran atau kondisi jamaah',
                              options: _statusOptions,
                              current: status,
                            );
                            if (picked != null) {
                              setModalState(() {
                                status = picked;
                                statusCtrl.text = _statusMeta(picked)['label'] as String;
                                statusError = null;
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: noHpCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: 'No. HP / WA *',
                            hintText: 'Cth: 081234567890',
                            errorText: noHpError,
                          ),
                          onChanged: (_) {
                            if (noHpError != null) setModalState(() => noHpError = null);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: alamatCtrl,
                    maxLines: 2,
                    textAlignVertical: TextAlignVertical.top,
                    decoration: InputDecoration(
                      labelText: 'Alamat *',
                      hintText: 'Cth: Jl. Masjid No. 5, RT 02/RW 03',
                      errorText: alamatError,
                      alignLabelWithHint: true,
                    ),
                    onChanged: (_) {
                      if (alamatError != null) setModalState(() => alamatError = null);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: tglLahirCtrl,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Tanggal Lahir',
                      hintText: 'Pilih tanggal',
                      suffixIcon: Icon(Icons.calendar_today_outlined, size: 18, color: AppTheme.textMuted),
                    ),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: DateTime.tryParse(tglLahirCtrl.text) ?? DateTime(1990, 1, 1),
                        firstDate: DateTime(1920),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setModalState(() => tglLahirCtrl.text = picked.toIso8601String().substring(0, 10));
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: pekerjaanCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Pekerjaan',
                            hintText: 'Cth: Wiraswasta',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: keahlianCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Keahlian',
                            hintText: 'Cth: Listrik, IT',
                          ),
                        ),
                      ),
                    ],
                  ),

                  // ---------- KONDISIONAL MUSTAHIK ----------
                  if (isMustahik) ...[
                    _sectionLabel('Data Mustahik'),
                    TextField(
                      controller: asnafCtrl,
                      readOnly: true,
                      decoration: InputDecoration(
                        labelText: 'Kategori Asnaf *',
                        hintText: 'Pilih kategori asnaf',
                        errorText: asnafError,
                        suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textMuted),
                      ),
                      onTap: () async {
                        final options = _asnafList
                            .map((a) => <String, dynamic>{
                                  'value': a['nama_asnaf']?.toString() ?? '',
                                  'label': a['nama_asnaf']?.toString() ?? '',
                                  'desc': a['keterangan']?.toString() ?? '',
                                  'icon': Icons.bookmark_outline_rounded,
                                })
                            .where((o) => (o['value'] as String).isNotEmpty)
                            .toList();
                        final picked = await _showPilihanBottomSheet(
                          ctx,
                          title: 'Pilih Kategori Asnaf',
                          subtitle: 'Golongan penerima zakat',
                          options: options,
                          current: asnafCtrl.text,
                          searchable: true,
                          searchHint: 'Cari kategori asnaf...',
                          onTambah: ApiService.can('jamaah', action: 'create') ? _showTambahAsnafDialog : null,
                        );
                        if (picked != null) {
                          setModalState(() {
                            asnafCtrl.text = picked;
                            asnafError = null;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: pMinCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Penghasilan Min (Rp) *',
                              hintText: 'Cth: 500000',
                              errorText: pMinError,
                            ),
                            onChanged: (_) {
                              if (pMinError != null) setModalState(() => pMinError = null);
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: pMaxCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Penghasilan Maks (Rp) *',
                              hintText: 'Cth: 1500000',
                              errorText: pMaxError,
                            ),
                            onChanged: (_) {
                              if (pMaxError != null) setModalState(() => pMaxError = null);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: tanggunganCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Jumlah Tanggungan *',
                        hintText: 'Cth: 4',
                        helperText: 'Berapa orang yang dinafkahi dalam satu rumah',
                        errorText: tanggunganError,
                      ),
                      onChanged: (_) {
                        if (tanggunganError != null) setModalState(() => tanggunganError = null);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: bantuanCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Bantuan Pemerintah',
                        hintText: 'Cth: PKH, BPNT, KIS (pernah/sedang diterima)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: kondisiCtrl,
                      maxLines: 2,
                      textAlignVertical: TextAlignVertical.top,
                      decoration: const InputDecoration(
                        labelText: 'Kondisi Khusus / Kesehatan',
                        hintText: 'Cth: Disabilitas, sakit kronis, lansia',
                        alignLabelWithHint: true,
                      ),
                    ),
                  ],

                  // ---------- KONDISIONAL YATIM / DHUAFA ----------
                  if (isYatim) ...[
                    _sectionLabel('Data Yatim / Dhuafa'),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: statusOrtuCtrl,
                            readOnly: true,
                            decoration: InputDecoration(
                              labelText: 'Status Orang Tua *',
                              hintText: 'Pilih status',
                              errorText: statusOrtuError,
                              suffixIcon:
                                  const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textMuted),
                            ),
                            onTap: () async {
                              final picked = await _showPilihanBottomSheet(
                                ctx,
                                title: 'Status Orang Tua',
                                subtitle: 'Kondisi orang tua penerima manfaat',
                                options: _statusOrtuOptions,
                                current: statusOrtu,
                              );
                              if (picked != null) {
                                setModalState(() {
                                  statusOrtu = picked;
                                  statusOrtuCtrl.text = picked;
                                  statusOrtuError = null;
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: pendidikanCtrl,
                            readOnly: true,
                            decoration: InputDecoration(
                              labelText: 'Pendidikan *',
                              hintText: 'Pilih jenjang',
                              errorText: pendidikanError,
                              suffixIcon:
                                  const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textMuted),
                            ),
                            onTap: () async {
                              final picked = await _showPilihanBottomSheet(
                                ctx,
                                title: 'Jenjang Pendidikan',
                                subtitle: 'Jenjang & tingkat kelas saat ini',
                                options: _pendidikanOptions,
                                current: pendidikan,
                              );
                              if (picked != null) {
                                setModalState(() {
                                  pendidikan = picked;
                                  pendidikanCtrl.text = _labelFrom(_pendidikanOptions, picked);
                                  pendidikanError = null;
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: kebutuhanCtrl,
                      maxLines: 2,
                      textAlignVertical: TextAlignVertical.top,
                      decoration: const InputDecoration(
                        labelText: 'Kebutuhan Mendesak',
                        hintText: 'Cth: Biaya SPP, seragam, buku sekolah',
                        alignLabelWithHint: true,
                      ),
                    ),
                  ],

                  // ---------- DATA ANAK (DINAMIS) ----------
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Data Anak (${anakList.length})',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        ),
                        onPressed: () => setModalState(() => anakList.add(_AnakForm())),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Tambah Anak'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (anakList.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.background,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Opsional. Tekan "Tambah Anak" jika jamaah memiliki anak.',
                        style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                      ),
                    )
                  else
                    ...List.generate(anakList.length, (idx) {
                      final anak = anakList[idx];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                        decoration: BoxDecoration(
                          color: AppTheme.background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Anak ke-${idx + 1}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Hapus anak',
                                  icon: const Icon(Icons.delete_outline, size: 18, color: AppTheme.danger),
                                  onPressed: () {
                                    final removed = anakList[idx];
                                    setModalState(() => anakList.removeAt(idx));
                                    WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
                                  },
                                ),
                              ],
                            ),
                            TextField(
                              controller: anak.namaCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText: 'Nama Anak *',
                                hintText: 'Cth: Muhammad Rizki',
                                errorText: anak.namaError,
                              ),
                              onChanged: (_) {
                                if (anak.namaError != null) setModalState(() => anak.namaError = null);
                              },
                            ),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: TextField(
                                    controller: anak.tglLahirCtrl,
                                    readOnly: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Tanggal Lahir',
                                      hintText: 'Pilih tanggal',
                                      suffixIcon: Icon(Icons.calendar_today_outlined,
                                          size: 18, color: AppTheme.textMuted),
                                    ),
                                    onTap: () async {
                                      final picked = await showDatePicker(
                                        context: ctx,
                                        initialDate: DateTime.tryParse(anak.tglLahirCtrl.text) ?? DateTime(2015),
                                        firstDate: DateTime(1970),
                                        lastDate: DateTime.now(),
                                      );
                                      if (picked != null) {
                                        setModalState(() {
                                          anak.tglLahirCtrl.text = picked.toIso8601String().substring(0, 10);
                                          anak.umurCtrl.text = (_calcAge(picked) ?? '').toString();
                                        });
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 2,
                                  child: TextField(
                                    controller: anak.umurCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'Umur',
                                      hintText: 'Tahun',
                                      suffixText: 'th',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: anak.sekolahCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Nama Sekolah',
                                hintText: 'Cth: SDN 1 Sukamaju',
                              ),
                            ),
                          ],
                        ),
                      );
                    }),

                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: saving
                          ? null
                          : () async {
                              bool isValid = true;
                              void fail(void Function() set) {
                                set();
                                isValid = false;
                              }

                              setModalState(() {
                                if (namaCtrl.text.trim().isEmpty) {
                                  fail(() => namaError = 'Nama lengkap wajib diisi');
                                }
                                if (status.isEmpty) fail(() => statusError = 'Status wajib dipilih');
                                if (noHpCtrl.text.trim().isEmpty) fail(() => noHpError = 'No. HP wajib diisi');
                                if (alamatCtrl.text.trim().isEmpty) fail(() => alamatError = 'Alamat wajib diisi');

                                if (status == 'mustahik') {
                                  if (asnafCtrl.text.trim().isEmpty) {
                                    fail(() => asnafError = 'Kategori asnaf wajib dipilih');
                                  }
                                  if (pMinCtrl.text.trim().isEmpty) fail(() => pMinError = 'Wajib diisi');
                                  if (pMaxCtrl.text.trim().isEmpty) {
                                    fail(() => pMaxError = 'Wajib diisi');
                                  } else if (AppFormatters.parseUang(pMaxCtrl.text) <
                                      AppFormatters.parseUang(pMinCtrl.text)) {
                                    fail(() => pMaxError = 'Harus ≥ minimal');
                                  }
                                  if (tanggunganCtrl.text.trim().isEmpty) {
                                    fail(() => tanggunganError = 'Jumlah tanggungan wajib diisi');
                                  }
                                }
                                if (status == 'yatim_dhuafa') {
                                  if (statusOrtu.isEmpty) fail(() => statusOrtuError = 'Wajib dipilih');
                                  if (pendidikan.isEmpty) fail(() => pendidikanError = 'Wajib dipilih');
                                }
                                for (final a in anakList) {
                                  if (a.namaCtrl.text.trim().isEmpty) {
                                    fail(() => a.namaError = 'Nama anak wajib diisi');
                                  }
                                }
                              });
                              if (!isValid) return;

                              final payload = <String, dynamic>{
                                'nama': namaCtrl.text.trim(),
                                'status': status,
                                'no_hp': noHpCtrl.text.trim(),
                                'alamat': alamatCtrl.text.trim(),
                                'tanggal_lahir': tglLahirCtrl.text.trim().isEmpty ? null : tglLahirCtrl.text.trim(),
                                'pekerjaan': pekerjaanCtrl.text.trim(),
                                'keahlian': keahlianCtrl.text.trim(),
                                if (status == 'mustahik') ...{
                                  'kategori_asnaf': asnafCtrl.text.trim(),
                                  'penghasilan_min': AppFormatters.parseUang(pMinCtrl.text),
                                  'penghasilan_max': AppFormatters.parseUang(pMaxCtrl.text),
                                  'jumlah_tanggungan': int.tryParse(tanggunganCtrl.text.trim()) ?? 0,
                                  'bantuan_pemerintah': bantuanCtrl.text.trim(),
                                  'kondisi_khusus': kondisiCtrl.text.trim(),
                                },
                                if (status == 'yatim_dhuafa') ...{
                                  'status_orang_tua': statusOrtu,
                                  'pendidikan': pendidikan,
                                  'kebutuhan_utama': kebutuhanCtrl.text.trim(),
                                },
                                'anak': anakList
                                    .map((a) => {
                                          'nama_anak': a.namaCtrl.text.trim(),
                                          'tanggal_lahir':
                                              a.tglLahirCtrl.text.trim().isEmpty ? null : a.tglLahirCtrl.text.trim(),
                                          'umur': int.tryParse(a.umurCtrl.text.trim()),
                                          'nama_sekolah': a.sekolahCtrl.text.trim(),
                                        })
                                    .toList(),
                              };

                              setModalState(() => saving = true);
                              try {
                                if (isEdit) {
                                  await ApiService.updateJamaah(int.parse(item['id'].toString()), payload);
                                } else {
                                  await ApiService.createJamaah(payload);
                                }
                                if (ctx.mounted) Navigator.pop(ctx);
                                _loadData();
                              } catch (e) {
                                setModalState(() => saving = false);
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(content: Text('Gagal menyimpan: $e')),
                                  );
                                }
                              }
                            },
                      child: saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(isEdit ? 'Simpan Perubahan' : 'Tambah Jamaah'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ==================== DETAIL ====================
  void _showDetail(Map<String, dynamic> item) {
    final meta = _statusMeta(item['status']?.toString());
    final status = meta['value'] as String;
    final anakList = (item['anak'] as List?) ?? [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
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
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _dragHandle(),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _statusBadge(meta),
                        const SizedBox(height: 8),
                        Text(
                          item['nama']?.toString() ?? '-',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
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
              const SizedBox(height: 8),
              _detailRow('No. HP / WA', item['no_hp']?.toString(), trailing: _copyButton(item['no_hp']?.toString())),
              _detailRow('Alamat', item['alamat']?.toString()),
              _detailRow('Tanggal Lahir', AppFormatters.tanggalIndo(item['tanggal_lahir']?.toString())),
              _detailRow('Pekerjaan', item['pekerjaan']?.toString()),
              _detailRow('Keahlian', item['keahlian']?.toString()),
              if (status == 'mustahik') ...[
                _sectionLabel('Data Mustahik'),
                _detailRow('Kategori Asnaf', item['kategori_asnaf']?.toString()),
                _detailRow(
                  'Penghasilan',
                  '${AppFormatters.rupiah(item['penghasilan_min'])} - ${AppFormatters.rupiah(item['penghasilan_max'])}',
                ),
                _detailRow('Tanggungan', '${item['jumlah_tanggungan'] ?? 0} orang'),
                _detailRow('Bantuan Pemerintah', item['bantuan_pemerintah']?.toString()),
                _detailRow('Kondisi Khusus', item['kondisi_khusus']?.toString()),
              ],
              if (status == 'yatim_dhuafa') ...[
                _sectionLabel('Data Yatim / Dhuafa'),
                _detailRow('Status Orang Tua', item['status_orang_tua']?.toString()),
                _detailRow('Pendidikan', item['pendidikan']?.toString()),
                _detailRow('Kebutuhan Mendesak', item['kebutuhan_utama']?.toString()),
              ],
              _sectionLabel('Data Anak (${anakList.length})'),
              if (anakList.isEmpty)
                const Text('Belum ada data anak.', style: TextStyle(fontSize: 12, color: AppTheme.textMuted))
              else
                ...anakList.map((a) {
                  final m = Map<String, dynamic>.from(a as Map);
                  final tgl = m['tanggal_lahir']?.toString();
                  final sekolah = m['nama_sekolah']?.toString() ?? '';
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${m['nama_anak'] ?? '-'}${m['umur'] != null ? ' • ${m['umur']} th' : ''}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (tgl != null && tgl.isNotEmpty) AppFormatters.tanggalIndo(tgl),
                            if (sekolah.isNotEmpty) sekolah,
                          ].join(' • ').ifEmpty('-'),
                          style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== WIDGET KECIL ====================
  Widget _dragHandle() {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.grey.shade300,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(
        text,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
      ),
    );
  }

  Widget _statusBadge(Map<String, dynamic> meta) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: meta['bg'] as Color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        (meta['label'] as String).toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: meta['color'] as Color,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget? _copyButton(String? text) {
    if (text == null || text.isEmpty) return null;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        Clipboard.setData(ClipboardData(text: text));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nomor HP disalin')),
        );
      },
      child: const Padding(
        padding: EdgeInsets.all(4),
        child: Icon(Icons.copy_rounded, size: 16, color: AppTheme.primary),
      ),
    );
  }

  Widget _detailRow(String label, String? value, {Widget? trailing}) {
    final v = (value == null || value.trim().isEmpty) ? '-' : value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: const TextStyle(fontSize: 13, color: AppTheme.textMuted)),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Future<void> _confirmDelete(Map<String, dynamic> item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus Jamaah?'),
        content: Text('Hapus data "${item['nama']}" beserta data anaknya?'),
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
    if (ok != true) return;
    try {
      await ApiService.deleteJamaah(int.parse(item['id'].toString()));
      _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
      }
    }
  }

  // ==================== BUILD ====================
  @override
  Widget build(BuildContext context) {
    final canUpdate = ApiService.can('jamaah', action: 'update');
    final canDelete = ApiService.can('jamaah', action: 'delete');

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('Data Jamaah'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Segarkan',
            onPressed: () {
              _loadData();
              _loadAsnaf();
            },
          ),
        ],
      ),
      floatingActionButton: ApiService.can('jamaah', action: 'create')
          ? FloatingActionButton.extended(
              onPressed: () => _showForm(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah Jamaah'),
            )
          : null,
      body: Column(
        children: [
          // Pencarian & filter status
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Cari nama, HP, alamat, keahlian...',
                    prefixIcon: const Icon(Icons.search, size: 20, color: AppTheme.textMuted),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close, size: 18, color: AppTheme.textMuted),
                            onPressed: () {
                              _searchCtrl.clear();
                              _loadData();
                            },
                          )
                        : null,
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
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _loadData(),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip('semua', 'Semua'),
                      ..._statusOptions.map((s) => _filterChip(s['value'] as String, s['label'] as String)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppTheme.cardBorder),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: _items.isEmpty
                        ? ListView(
                            children: [
                              SizedBox(height: MediaQuery.of(context).size.height * 0.12),
                              Padding(
                                padding: const EdgeInsets.all(32),
                                child: Column(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(20),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFEEF2FF),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.groups_rounded, size: 40, color: Color(0xFF4F46E5)),
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'Belum Ada Data Jamaah',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Tekan "Tambah Jamaah" untuk mulai mendata jamaah masjid.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                            itemCount: _items.length,
                            itemBuilder: (ctx, i) {
                              final item = Map<String, dynamic>.from(_items[i] as Map);
                              final meta = _statusMeta(item['status']?.toString());
                              final status = meta['value'] as String;
                              final jmlAnak = item['jumlah_anak'] ?? (item['anak'] as List?)?.length ?? 0;

                              String? info;
                              if (status == 'mustahik') {
                                info =
                                    '${item['kategori_asnaf'] ?? '-'} • Tanggungan ${item['jumlah_tanggungan'] ?? 0} orang';
                              } else if (status == 'yatim_dhuafa') {
                                info = '${item['status_orang_tua'] ?? '-'} • ${item['pendidikan'] ?? '-'}';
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
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () => _showDetail(item),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            _statusBadge(meta),
                                            const Spacer(),
                                            if (jmlAnak is int && jmlAnak > 0)
                                              Text(
                                                '$jmlAnak anak',
                                                style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          item['nama']?.toString() ?? '-',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            const Icon(Icons.phone_outlined, size: 15, color: AppTheme.textMuted),
                                            const SizedBox(width: 6),
                                            Text(
                                              item['no_hp']?.toString() ?? '-',
                                              style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Icon(Icons.location_on_outlined,
                                                size: 15, color: AppTheme.textMuted),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                item['alamat']?.toString() ?? '-',
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (info != null) ...[
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              const Icon(Icons.info_outline, size: 15, color: AppTheme.textMuted),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  info,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                        if (canUpdate || canDelete) ...[
                                          const Divider(height: 22, color: AppTheme.cardBorder),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.end,
                                            children: [
                                              if (canUpdate)
                                                TextButton.icon(
                                                  style: TextButton.styleFrom(
                                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                                  ),
                                                  onPressed: () => _showForm(item: item),
                                                  icon: const Icon(Icons.edit_outlined, size: 16),
                                                  label: const Text('Ubah'),
                                                ),
                                              if (canUpdate && canDelete) const SizedBox(width: 6),
                                              if (canDelete)
                                                TextButton.icon(
                                                  style: TextButton.styleFrom(
                                                    foregroundColor: AppTheme.danger,
                                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                                  ),
                                                  onPressed: () => _confirmDelete(item),
                                                  icon: const Icon(Icons.delete_outline, size: 16),
                                                  label: const Text('Hapus'),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String value, String label) {
    final selected = _filterStatus == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppTheme.primaryBg,
        backgroundColor: Colors.white,
        side: BorderSide(
          color: selected ? AppTheme.primary : AppTheme.cardBorder,
          width: selected ? 1.5 : 1,
        ),
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.bold : FontWeight.w600,
          color: selected ? AppTheme.primary : AppTheme.textSecondary,
        ),
        onSelected: (_) {
          if (selected) return;
          setState(() => _filterStatus = value);
          _loadData();
        },
      ),
    );
  }
}

extension _StringEmpty on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

class _AnakForm {
  final TextEditingController namaCtrl;
  final TextEditingController tglLahirCtrl;
  final TextEditingController umurCtrl;
  final TextEditingController sekolahCtrl;
  String? namaError;

  _AnakForm({String nama = '', String tglLahir = '', String umur = '', String sekolah = ''})
      : namaCtrl = TextEditingController(text: nama),
        tglLahirCtrl = TextEditingController(text: tglLahir),
        umurCtrl = TextEditingController(text: umur),
        sekolahCtrl = TextEditingController(text: sekolah);

  void dispose() {
    namaCtrl.dispose();
    tglLahirCtrl.dispose();
    umurCtrl.dispose();
    sekolahCtrl.dispose();
  }
}
