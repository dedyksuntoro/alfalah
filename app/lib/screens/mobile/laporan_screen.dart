import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../services/api_service.dart';
import '../../utils/formatters.dart';
import '../../utils/app_theme.dart';

class LaporanScreen extends StatefulWidget {
  const LaporanScreen({super.key});

  @override
  State<LaporanScreen> createState() => _LaporanScreenState();
}

class _LaporanScreenState extends State<LaporanScreen> {
  bool _loading = true;
  bool _exporting = false;
  String _bulan = DateTime.now().toIso8601String().substring(0, 7);
  Map<String, dynamic> _laporan = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.getLaporan(bulan: _bulan);
      if (!mounted) return;
      setState(() => _laporan = res);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat laporan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<String> _resolveDownloadDirectory() async {
    final candidates = <String>[];
    final home =
        Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    if (home != null && home.isNotEmpty) {
      candidates.add('$home/Unduhan');
      candidates.add('$home/Downloads');
      candidates.add(home);
    }
    candidates.add('/storage/emulated/0/Download');
    candidates.add(Directory.systemTemp.path);

    for (final path in candidates) {
      try {
        final dir = Directory(path);
        if (await dir.exists()) {
          return dir.path;
        }
      } catch (_) {}
    }
    return Directory.systemTemp.path;
  }

  String _buildShareSummaryText(String fullPath) {
    final keu = (_laporan['keuangan'] as Map<String, dynamic>?) ?? {};
    final donasiMap = (_laporan['donasi'] as Map<String, dynamic>?) ?? {};
    final donasiSum =
        (donasiMap['ringkasan'] as Map<String, dynamic>?) ?? {};
    final labelBulan = _formatBulanLabel(_bulan);

    return '📊 *LAPORAN REKAPITULASI MASJID AL-FALAH*\n'
        '📅 Periode: *$labelBulan*\n\n'
        '💰 *Ringkasan Arus Kas:*\n'
        '• Saldo Awal: ${AppFormatters.rupiah(keu['saldo_awal_bulan'])}\n'
        '• Total Pemasukan: + ${AppFormatters.rupiah(keu['pemasukan_bulan'])}\n'
        '• Total Pengeluaran: - ${AppFormatters.rupiah(keu['pengeluaran_bulan'])}\n'
        '• Surplus/Defisit: ${AppFormatters.rupiah(keu['surplus_defisit'])}\n'
        '• Saldo Akhir Bulan: *${AppFormatters.rupiah(keu['saldo_akhir_bulan'])}*\n'
        '• Total Saldo Kas Masjid: *${AppFormatters.rupiah(keu['saldo_kas_total'])}*\n\n'
        '🤝 *Galang Dana Sosial:*\n'
        '• Terkumpul: ${AppFormatters.rupiah(donasiSum['total_terkumpul'])}\n'
        '• Tersalurkan: ${AppFormatters.rupiah(donasiSum['total_tersalurkan'])}\n\n'
        '📁 File Excel Lengkap:\n$fullPath';
  }

  Future<void> _shareExportedReport(String fullPath) async {
    final file = File(fullPath);
    final text = _buildShareSummaryText(fullPath);
    final labelBulan = _formatBulanLabel(_bulan);
    final subject = 'Laporan Excel Masjid Al-Falah - $labelBulan';

    await Clipboard.setData(ClipboardData(text: text));

    if (Platform.isAndroid) {
      try {
        const channel = MethodChannel('masjid_alfalah/device');
        await channel.invokeMethod('shareReport', {
          'filePath': fullPath,
          'subject': subject,
          'text': text,
        });
        return;
      } catch (_) {}
    }

    if (!mounted) return;

    // Tampilkan Popup Share Laporan Excel (termasuk untuk Desktop Linux/Windows/Mac)
    await showDialog(
      context: context,
      builder: (shareCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.share_rounded, color: AppTheme.primary, size: 22),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Bagikan Laporan Excel',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'File Excel (.xlsx) periode $labelBulan siap dibagikan:',
              style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.description_rounded, color: Color(0xFF15803D), size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          file.path.split('/').last,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    fullPath,
                    style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Ringkasan laporan & tautan file telah disalin ke clipboard.',
              style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(shareCtx),
            child: const Text('Tutup'),
          ),
          if (Platform.isLinux || Platform.isMacOS || Platform.isWindows)
            OutlinedButton.icon(
              icon: const Icon(Icons.folder_open_rounded, size: 16),
              label: const Text('Buka Folder'),
              onPressed: () async {
                try {
                  final dir = file.parent.path;
                  if (Platform.isLinux) {
                    await Process.run('xdg-open', [dir]);
                  } else if (Platform.isMacOS) {
                    await Process.run('open', [dir]);
                  } else if (Platform.isWindows) {
                    await Process.run('explorer', [dir]);
                  }
                } catch (_) {}
              },
            ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF15803D)),
            icon: const Icon(Icons.file_open_rounded, size: 16),
            label: const Text('Buka File Excel'),
            onPressed: () async {
              try {
                if (Platform.isLinux) {
                  await Process.run('xdg-open', [fullPath]);
                } else if (Platform.isMacOS) {
                  await Process.run('open', [fullPath]);
                } else if (Platform.isWindows) {
                  await Process.run('cmd', ['/c', 'start', '', fullPath]);
                }
              } catch (_) {}
            },
          ),
        ],
      ),
    );
  }

  Future<void> _exportToExcel() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final res = await ApiService.exportLaporanExcel(bulan: _bulan);
      final filename = res['filename']?.toString() ??
          'Laporan_Masjid_AlFalah_$_bulan.xlsx';
      final b64 = res['file_base64']?.toString() ?? '';
      if (b64.isEmpty) {
        throw Exception('Data file Excel kosong.');
      }

      final bytes = base64Decode(b64);
      final dirPath = await _resolveDownloadDirectory();
      final fullPath = '$dirPath/$filename';
      final file = File(fullPath);
      await file.writeAsBytes(bytes, flush: true);

      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.successBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.table_view_rounded,
                    color: AppTheme.success, size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Export Excel Berhasil',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'File laporan periode ${_formatBulanLabel(_bulan)} (5 Sheet: Ringkasan & Kas, Mutasi Transaksi, Proyek & Donasi, Kajian & Acara, Data Jamaah) berhasil disimpan ke:',
                style:
                    const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: SelectableText(
                  fullPath,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primary,
                side: const BorderSide(color: AppTheme.primary),
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                await _shareExportedReport(fullPath);
              },
              icon: const Icon(Icons.share_rounded, size: 16),
              label: const Text('Share'),
            ),
            if (Platform.isLinux || Platform.isMacOS || Platform.isWindows)
              ElevatedButton.icon(
                style:
                    ElevatedButton.styleFrom(backgroundColor: AppTheme.success),
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    if (Platform.isLinux) {
                      await Process.run('xdg-open', [fullPath]);
                    } else if (Platform.isMacOS) {
                      await Process.run('open', [fullPath]);
                    } else if (Platform.isWindows) {
                      await Process.run('cmd', ['/c', 'start', '', fullPath]);
                    }
                  } catch (_) {}
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Buka File'),
              ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengunduh Excel: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _formatBulanLabel(String yyyymm) {
    final parts = yyyymm.split('-');
    if (parts.length < 2) return yyyymm;
    const namaBulan = [
      '',
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember'
    ];
    final m = int.tryParse(parts[1]) ?? 1;
    final bName = (m >= 1 && m <= 12) ? namaBulan[m] : parts[1];
    return '$bName ${parts[0]}';
  }

  String _formatNominalSingkat(double val) {
    if (val >= 1000000000) {
      return '${(val / 1000000000).toStringAsFixed(1)}M';
    }
    if (val >= 1000000) {
      return '${(val / 1000000).toStringAsFixed(1)}Jt';
    }
    if (val >= 1000) {
      return '${(val / 1000).toStringAsFixed(0)}Rb';
    }
    return val.toInt().toString();
  }

  Future<void> _showPilihPeriodeBottomSheet() async {
    final now = DateTime.now();
    final List<Map<String, String>> periodeList = List.generate(24, (idx) {
      final d = DateTime(now.year, now.month - idx, 1);
      final val = '${d.year}-${d.month.toString().padLeft(2, '0')}';
      return {
        'value': val,
        'label': _formatBulanLabel(val),
        'year': d.year.toString(),
      };
    });

    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = periodeList.where((item) {
              final q = query.toLowerCase().trim();
              if (q.isEmpty) return true;
              return item['label']!.toLowerCase().contains(q) ||
                  item['value']!.toLowerCase().contains(q);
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
                              'Pilih Periode Laporan',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Pilih bulan & tahun rekapitulasi data',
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
                      hintText: 'Cari bulan atau tahun...',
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
                                'Periode tidak ditemukan',
                                style: TextStyle(color: AppTheme.textMuted),
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, index) {
                              final item = filtered[index];
                              final val = item['value']!;
                              final label = item['label']!;
                              final isSelected = val == _bulan;

                              return InkWell(
                                onTap: () => Navigator.pop(ctx, val),
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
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
                                          Icons.calendar_month_rounded,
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
                                            Text(
                                              label,
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: isSelected
                                                    ? AppTheme.primary
                                                    : AppTheme.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Format: $val',
                                              style: const TextStyle(
                                                  fontSize: 11,
                                                  color: AppTheme.textMuted),
                                            ),
                                          ],
                                        ),
                                      ),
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

    if (selected != null && selected != _bulan) {
      setState(() => _bulan = selected);
      _loadData();
    }
  }

  Widget _buildMonthlyBarChart(List<dynamic> trenBulanan, String tahun) {
    double maxVal = 0;
    for (final item in trenBulanan) {
      final masuk = double.tryParse(item['pemasukan']?.toString() ?? '0') ?? 0;
      final keluar =
          double.tryParse(item['pengeluaran']?.toString() ?? '0') ?? 0;
      if (masuk > maxVal) maxVal = masuk;
      if (keluar > maxVal) maxVal = keluar;
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bar_chart_rounded,
                  size: 20, color: AppTheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Grafik Tren Arus Kas Tahun $tahun',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppTheme.success,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 5),
              const Text('Pemasukan',
                  style:
                      TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
              const SizedBox(width: 14),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppTheme.danger,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 5),
              const Text('Pengeluaran',
                  style:
                      TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
            ],
          ),
          const Divider(height: 22, color: AppTheme.cardBorder),
          SizedBox(
            height: 170,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: trenBulanan.map((t) {
                final ym = t['periode_bulan']?.toString() ?? '';
                final label = t['label_bulan']?.toString() ?? ym;
                final masuk =
                    double.tryParse(t['pemasukan']?.toString() ?? '0') ?? 0;
                final keluar =
                    double.tryParse(t['pengeluaran']?.toString() ?? '0') ?? 0;
                final isSelectedMonth = ym == _bulan;

                final hMasuk = maxVal > 0
                    ? ((masuk / maxVal) * 110)
                        .clamp(masuk > 0 ? 6.0 : 2.0, 110.0)
                    : 2.0;
                final hKeluar = maxVal > 0
                    ? ((keluar / maxVal) * 110)
                        .clamp(keluar > 0 ? 6.0 : 2.0, 110.0)
                    : 2.0;

                return Expanded(
                  child: Tooltip(
                    message:
                        '$label $tahun\nMasuk: ${AppFormatters.rupiah(masuk)}\nKeluar: ${AppFormatters.rupiah(keluar)}',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        if (ym.isNotEmpty && ym != _bulan) {
                          setState(() => _bulan = ym);
                          _loadData();
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 4, horizontal: 2),
                        decoration: BoxDecoration(
                          color: isSelectedMonth
                              ? AppTheme.primary.withValues(alpha: 0.08)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (masuk > 0 || keluar > 0)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _formatNominalSingkat(
                                      masuk >= keluar ? masuk : keluar),
                                  style: const TextStyle(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 3),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Container(
                                  width: 6,
                                  height: hMasuk,
                                  decoration: BoxDecoration(
                                    color: masuk > 0
                                        ? AppTheme.success
                                        : Colors.grey.shade200,
                                    borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(3)),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Container(
                                  width: 6,
                                  height: hKeluar,
                                  decoration: BoxDecoration(
                                    color: keluar > 0
                                        ? AppTheme.danger
                                        : Colors.grey.shade200,
                                    borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(3)),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: isSelectedMonth
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: isSelectedMonth
                                    ? AppTheme.primary
                                    : AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 1: ARUS KAS & GRAFIK ====================
  Widget _buildTabKasDanGrafik(
      Map<String, dynamic> keu, List<dynamic> trenBulanan, String tahun) {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.account_balance_rounded,
                        size: 20, color: AppTheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Neraca Arus Kas (${_formatBulanLabel(_bulan)})',
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppTheme.cardBorder),
                _rowSummary('Saldo Awal Bulan',
                    AppFormatters.rupiah(keu['saldo_awal_bulan'])),
                _rowSummary(
                  'Total Pemasukan (${keu['jumlah_transaksi'] ?? 0} mutasi)',
                  '+ ${AppFormatters.rupiah(keu['pemasukan_bulan'])}',
                  color: AppTheme.success,
                ),
                _rowSummary(
                  'Total Pengeluaran',
                  '- ${AppFormatters.rupiah(keu['pengeluaran_bulan'])}',
                  color: AppTheme.danger,
                ),
                const Divider(height: 20, color: AppTheme.cardBorder),
                _rowSummary(
                  'Surplus / Defisit Periode',
                  AppFormatters.rupiah(keu['surplus_defisit']),
                  bold: true,
                ),
                Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      _rowSummary(
                        'Saldo Akhir Bulan Ini',
                        AppFormatters.rupiah(keu['saldo_akhir_bulan']),
                        bold: true,
                        color: AppTheme.primary,
                      ),
                      _rowSummary(
                        'Total Saldo Kas Keseluruhan',
                        AppFormatters.rupiah(keu['saldo_kas_total']),
                        bold: true,
                        color: AppTheme.textPrimary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (trenBulanan.isNotEmpty) _buildMonthlyBarChart(trenBulanan, tahun),
        ],
      ),
    );
  }

  // ==================== TAB 2: POS KAS & KATEGORI ====================
  Widget _buildTabPosDanKategori(
    List<dynamic> posList,
    List<dynamic> rekapKat,
    double totalMasukBulan,
    double totalKeluarBulan,
  ) {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.account_balance_wallet_outlined,
                        size: 20, color: AppTheme.primary),
                    SizedBox(width: 8),
                    Text(
                      'Rincian Saldo per Pos Kas',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppTheme.cardBorder),
                if (posList.isEmpty)
                  const Text('Belum ada pos kas.',
                      style:
                          TextStyle(color: AppTheme.textMuted, fontSize: 13))
                else
                  ...posList.map((pos) {
                    final nama = pos['nama_pos']?.toString() ?? '-';
                    final kode = pos['kode_pos']?.toString() ?? '';
                    final masuk = double.tryParse(
                            pos['total_pemasukan']?.toString() ?? '0') ??
                        0;
                    final keluar = double.tryParse(
                            pos['total_pengeluaran']?.toString() ?? '0') ??
                        0;
                    final saldo =
                        double.tryParse(pos['saldo_pos']?.toString() ?? '0') ??
                            0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    kode.isNotEmpty ? '$nama ($kode)' : nama,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13),
                                  ),
                                ),
                                Text(
                                  AppFormatters.rupiah(saldo),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Masuk: ${AppFormatters.rupiah(masuk)} • Keluar: ${AppFormatters.rupiah(keluar)}',
                              style: const TextStyle(
                                  fontSize: 11, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.pie_chart_outline_rounded,
                        size: 20, color: AppTheme.accent),
                    SizedBox(width: 8),
                    Text(
                      'Proporsi per Kategori Kas',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppTheme.cardBorder),
                if (rekapKat.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Tidak ada transaksi pada bulan yang dipilih.',
                      style:
                          TextStyle(color: AppTheme.textMuted, fontSize: 13),
                    ),
                  )
                else
                  ...rekapKat.map((r) {
                    final isMasuk = r['tipe'] == 'pemasukan';
                    final nom = double.tryParse(
                            r['total_nominal']?.toString() ?? '0') ??
                        0;
                    final baseTotal =
                        isMasuk ? totalMasukBulan : totalKeluarBulan;
                    final pct = baseTotal > 0
                        ? ((nom / baseTotal) * 100).clamp(0.0, 100.0)
                        : 0.0;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: isMasuk
                                      ? AppTheme.successBg
                                      : AppTheme.dangerBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  isMasuk
                                      ? Icons.arrow_downward_rounded
                                      : Icons.arrow_upward_rounded,
                                  size: 15,
                                  color: isMasuk
                                      ? AppTheme.success
                                      : AppTheme.danger,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r['nama_kategori'].toString(),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13),
                                    ),
                                    Text(
                                      '${r['jumlah_item']} transaksi (${pct.toStringAsFixed(1)}%)',
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                AppFormatters.rupiah(nom),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: isMasuk
                                      ? AppTheme.success
                                      : AppTheme.danger,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (pct / 100).clamp(0.0, 1.0),
                              minHeight: 5,
                              backgroundColor: AppTheme.background,
                              color:
                                  isMasuk ? AppTheme.success : AppTheme.danger,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 3: PROYEK & DONASI ====================
  Widget _buildTabProyekDanDonasi(
    List<dynamic> proyekList,
    Map<String, dynamic> donasiSummary,
    List<dynamic> donasiList,
  ) {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.engineering_outlined,
                        size: 20, color: AppTheme.info),
                    SizedBox(width: 8),
                    Text(
                      'Rekap Proyek & Pembangunan',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppTheme.cardBorder),
                if (proyekList.isEmpty)
                  const Text('Belum ada data proyek pembangunan.',
                      style:
                          TextStyle(color: AppTheme.textMuted, fontSize: 13))
                else
                  ...proyekList.map((p) {
                    final int pengerjaan = int.tryParse(
                            (p['persentase_pengerjaan'] ??
                                        p['persentase_fisik'])
                                    ?.toString() ??
                                '0') ??
                        0;
                    final double pctDana = double.tryParse(
                            p['persentase_dana']?.toString() ?? '0') ??
                        0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    p['nama_proyek']?.toString() ?? '-',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13),
                                  ),
                                ),
                                Text(
                                  'Waktu $pengerjaan% • Dana ${pctDana.toStringAsFixed(0)}%',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.accent),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Terkumpul: ${AppFormatters.rupiah(p['dana_terkumpul'])} / Target: ${AppFormatters.rupiah(p['target_dana'])}',
                              style: const TextStyle(
                                  fontSize: 11, color: AppTheme.textSecondary),
                            ),
                            Text(
                              'Biaya Terpakai: ${AppFormatters.rupiah(p['realisasi_biaya_proyek'])} • Sisa Dana: ${AppFormatters.rupiah(p['sisa_dana_proyek'])}',
                              style: const TextStyle(
                                  fontSize: 11, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.volunteer_activism_rounded,
                        size: 20, color: Color(0xFFE11D48)),
                    SizedBox(width: 8),
                    Text(
                      'Rekap Galang Dana & Donasi Sosial',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppTheme.cardBorder),
                _rowSummary('Program Galang Dana Aktif',
                    '${donasiSummary['program_aktif'] ?? 0} dari ${donasiSummary['total_program'] ?? 0} Program'),
                _rowSummary('Total Donasi Terkumpul',
                    AppFormatters.rupiah(donasiSummary['total_terkumpul']),
                    color: AppTheme.success),
                _rowSummary('Total Dana Tersalurkan',
                    AppFormatters.rupiah(donasiSummary['total_tersalurkan']),
                    color: AppTheme.warning),
                _rowSummary(
                    'Total Dana Siap Salur',
                    AppFormatters.rupiah(
                        donasiSummary['total_sisa_siap_salur']),
                    bold: true,
                    color: AppTheme.primary),
                if (donasiList.isNotEmpty) ...[
                  const Divider(height: 20, color: AppTheme.cardBorder),
                  ...donasiList.map((d) {
                    final pct = double.tryParse(
                            d['persentase_dana']?.toString() ?? '0') ??
                        0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    d['judul']?.toString() ?? '-',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13),
                                  ),
                                ),
                                Text(
                                  '${pct.toStringAsFixed(0)}%',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFFE11D48)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Penerima: ${d['penerima_manfaat'] ?? '-'} (${d['jumlah_donatur'] ?? 0} Donatur)',
                              style: const TextStyle(
                                  fontSize: 11, color: AppTheme.textSecondary),
                            ),
                            Text(
                              'Terkumpul: ${AppFormatters.rupiah(d['dana_terkumpul'])} • Tersalurkan: ${AppFormatters.rupiah(d['dana_tersalurkan'])} • Siap Salur: ${AppFormatters.rupiah(d['sisa_dana'])}',
                              style: const TextStyle(
                                  fontSize: 11, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 4: KAJIAN & ACARA ====================
  Widget _buildTabKajianDanAcara(
    Map<String, dynamic> kegiatan,
    List<dynamic> kajianList,
    List<dynamic> acaraList,
  ) {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.event_note_rounded,
                        size: 20, color: AppTheme.primary),
                    SizedBox(width: 8),
                    Text(
                      'Ringkasan Kegiatan Dakwah & Acara',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppTheme.cardBorder),
                _rowSummary('Jadwal Kajian Aktif',
                    '${kegiatan['kajian']?['kajian_aktif'] ?? 0} dari ${kegiatan['kajian']?['total_kajian'] ?? 0} Kajian'),
                _rowSummary('Agenda Acara Mendatang',
                    '${kegiatan['acara']?['acara_mendatang'] ?? 0} dari ${kegiatan['acara']?['total_acara'] ?? 0} Acara'),
                _rowSummary(
                  'Total Alokasi Anggaran Acara',
                  AppFormatters.rupiah(
                      kegiatan['acara']?['total_anggaran_acara']),
                  bold: true,
                  color: AppTheme.primary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.menu_book_rounded,
                        size: 20, color: AppTheme.primary),
                    SizedBox(width: 8),
                    Text(
                      'Daftar Jadwal Kajian',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppTheme.cardBorder),
                if (kajianList.isEmpty)
                  const Text('Belum ada jadwal kajian tercatat.',
                      style:
                          TextStyle(color: AppTheme.textMuted, fontSize: 13))
                else
                  ...kajianList.map((k) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.background,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                k['judul']?.toString() ?? '-',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Pemateri: ${k['pemateri'] ?? '-'} • Tema: ${k['kitab_atau_tema'] ?? '-'}',
                                style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textSecondary),
                              ),
                              Text(
                                '${AppFormatters.tanggalIndo(k['tanggal']?.toString())} (${k['waktu_mulai'] ?? '-'} - ${k['waktu_selesai'] ?? '-'}) • ${k['lokasi'] ?? '-'}',
                                style: const TextStyle(
                                    fontSize: 11, color: AppTheme.textMuted),
                              ),
                            ],
                          ),
                        ),
                      )),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.celebration_rounded,
                        size: 20, color: AppTheme.accent),
                    SizedBox(width: 8),
                    Text(
                      'Daftar Agenda Acara',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppTheme.cardBorder),
                if (acaraList.isEmpty)
                  const Text('Belum ada agenda acara tercatat.',
                      style:
                          TextStyle(color: AppTheme.textMuted, fontSize: 13))
                else
                  ...acaraList.map((a) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.background,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      a['nama_acara']?.toString() ?? '-',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                    ),
                                  ),
                                  Text(
                                    AppFormatters.rupiah(a['anggaran']),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${AppFormatters.tanggalIndo(a['tanggal_mulai']?.toString())} (${a['waktu'] ?? '-'}) • ${a['lokasi'] ?? '-'}',
                                style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textSecondary),
                              ),
                              if (a['nama_pos'] != null)
                                Text(
                                  'Sumber Kas: ${a['nama_pos']}',
                                  style: const TextStyle(
                                      fontSize: 11, color: AppTheme.textMuted),
                                ),
                            ],
                          ),
                        ),
                      )),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tahun = (_laporan['tahun'] ?? _bulan.substring(0, 4)).toString();
    final keu = (_laporan['keuangan'] as Map<String, dynamic>?) ?? {};
    final posList = (keu['saldo_per_pos'] as List<dynamic>?) ?? [];
    final rekapKat = (keu['rekap_per_kategori'] as List<dynamic>?) ?? [];
    final trenBulanan = (keu['tren_bulanan'] as List<dynamic>?) ?? [];
    final proyekList = (_laporan['proyek'] as List<dynamic>?) ?? [];
    final donasiMap = (_laporan['donasi'] as Map<String, dynamic>?) ?? {};
    final donasiSummary =
        (donasiMap['ringkasan'] as Map<String, dynamic>?) ?? {};
    final donasiList = (donasiMap['items'] as List<dynamic>?) ?? [];
    final kegiatan = (_laporan['kegiatan'] as Map<String, dynamic>?) ?? {};
    final kajianList = (kegiatan['kajian_list'] as List<dynamic>?) ?? [];
    final acaraList = (kegiatan['acara_list'] as List<dynamic>?) ?? [];
    final jamaah = (_laporan['jamaah'] as Map<String, dynamic>?) ?? {};

    final double totalMasukBulan =
        double.tryParse(keu['pemasukan_bulan']?.toString() ?? '0') ?? 0;
    final double totalKeluarBulan =
        double.tryParse(keu['pengeluaran_bulan']?.toString() ?? '0') ?? 0;

    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: const Text('Laporan & Rekapitulasi'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Segarkan',
              onPressed: _loadData,
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  // Top Bar: Pilih Periode + Tombol Export Excel + TabBar
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: _showPilihPeriodeBottomSheet,
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 9),
                                  decoration: BoxDecoration(
                                    color: AppTheme.background,
                                    borderRadius: BorderRadius.circular(10),
                                    border:
                                        Border.all(color: AppTheme.cardBorder),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.calendar_month_rounded,
                                          size: 16, color: AppTheme.info),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _formatBulanLabel(_bulan),
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                      ),
                                      const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 18,
                                          color: AppTheme.textSecondary),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF15803D),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: _exporting ? null : _exportToExcel,
                              icon: _exporting
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.download_rounded,
                                      size: 16),
                              label: Text(
                                _exporting ? 'Export...' : 'Export Excel',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const TabBar(
                          isScrollable: true,
                          tabAlignment: TabAlignment.start,
                          labelColor: AppTheme.primary,
                          unselectedLabelColor: AppTheme.textMuted,
                          indicatorColor: AppTheme.primary,
                          indicatorWeight: 3,
                          labelStyle: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                          tabs: [
                            Tab(text: 'Kas & Grafik'),
                            Tab(text: 'Pos & Kategori'),
                            Tab(text: 'Proyek & Donasi'),
                            Tab(text: 'Kajian & Acara'),
                            Tab(text: 'Data Jamaah'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: AppTheme.cardBorder),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _buildTabKasDanGrafik(keu, trenBulanan, tahun),
                        _buildTabPosDanKategori(posList, rekapKat,
                            totalMasukBulan, totalKeluarBulan),
                        _buildTabProyekDanDonasi(
                            proyekList, donasiSummary, donasiList),
                        _buildTabKajianDanAcara(
                            kegiatan, kajianList, acaraList),
                        _buildTabJamaah(jamaah),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  // ==================== TAB 5: DATA JAMAAH & MUSTAHIK ====================
  Widget _buildTabJamaah(Map<String, dynamic> jamaah) {
    final stat = (jamaah['statistik'] as Map<String, dynamic>?) ?? {};
    final asnafList = (jamaah['rekap_asnaf'] as List<dynamic>?) ?? [];
    final ortuList = (jamaah['rekap_ortu_yatim'] as List<dynamic>?) ?? [];
    final pendList = (jamaah['rekap_pendidikan'] as List<dynamic>?) ?? [];
    final items = (jamaah['items'] as List<dynamic>?) ?? [];

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          // 1. Grid KPI Statistik Demografi Jamaah
          Row(
            children: [
              Expanded(
                child: _buildJamaahKpiBox(
                  title: 'Total Jamaah',
                  value: '${stat['total_jamaah'] ?? 0}',
                  subtitle: '${stat['total_anak'] ?? 0} Anak Terdata',
                  icon: Icons.groups_rounded,
                  color: const Color(0xFF4F46E5),
                  bg: const Color(0xFFEEF2FF),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildJamaahKpiBox(
                  title: 'Mustahik Zakat',
                  value: '${stat['total_mustahik'] ?? 0}',
                  subtitle: 'Penerima Manfaat',
                  icon: Icons.favorite_rounded,
                  color: const Color(0xFFE11D48),
                  bg: const Color(0xFFFFF1F2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildJamaahKpiBox(
                  title: 'Yatim & Dhuafa',
                  value: '${stat['total_yatim'] ?? 0}',
                  subtitle: 'Santunan / Beasiswa',
                  icon: Icons.child_care_rounded,
                  color: const Color(0xFF0D9488),
                  bg: const Color(0xFFF0FDFA),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildJamaahKpiBox(
                  title: 'Donatur & Takmir',
                  value: '${(stat['total_donatur'] ?? 0) + (stat['total_takmir'] ?? 0)}',
                  subtitle: '${stat['total_donatur'] ?? 0} Donatur • ${stat['total_takmir'] ?? 0} Takmir',
                  icon: Icons.volunteer_activism_rounded,
                  color: const Color(0xFF059669),
                  bg: const Color(0xFFECFDF5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 2. Rekap Asnaf Mustahik
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.category_rounded, size: 20, color: Color(0xFFE11D48)),
                    SizedBox(width: 8),
                    Text(
                      'Rekap Mustahik per Kategori Asnaf',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppTheme.cardBorder),
                if (asnafList.isEmpty)
                  const Text('Belum ada data mustahik per kategori asnaf.',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 13))
                else
                  ...asnafList.map((as) {
                    final namaAsnaf = as['kategori_asnaf']?.toString() ?? '-';
                    final int jumlah = int.tryParse(as['jumlah']?.toString() ?? '0') ?? 0;
                    final int tanggungan = int.tryParse(as['total_tanggungan']?.toString() ?? '0') ?? 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppTheme.background,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Asnaf $namaAsnaf',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                Text(
                                  '$tanggungan Total Tanggungan Jiwa',
                                  style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE11D48).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '$jumlah Jiwa',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFE11D48),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Rekap Yatim & Dhuafa (Status Ortu & Pendidikan)
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.school_rounded, size: 20, color: Color(0xFF0D9488)),
                    SizedBox(width: 8),
                    Text(
                      'Rekap Status Orang Tua & Pendidikan Yatim',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppTheme.cardBorder),
                if (ortuList.isEmpty && pendList.isEmpty)
                  const Text('Belum ada data yatim/dhuafa tercatat.',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 13))
                else ...[
                  if (ortuList.isNotEmpty) ...[
                    const Text(
                      'Status Orang Tua:',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: ortuList.map((o) {
                        return Chip(
                          backgroundColor: AppTheme.background,
                          side: const BorderSide(color: AppTheme.cardBorder),
                          label: Text(
                            '${o['status_orang_tua']}: ${o['jumlah']}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (pendList.isNotEmpty) ...[
                    const Text(
                      'Jenjang Pendidikan:',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: pendList.map((p) {
                        return Chip(
                          backgroundColor: AppTheme.background,
                          side: const BorderSide(color: AppTheme.cardBorder),
                          label: Text(
                            '${p['pendidikan']}: ${p['jumlah']}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4. Daftar Rincian Data Jamaah & Mustahik
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.people_outline_rounded, size: 20, color: AppTheme.info),
                        SizedBox(width: 8),
                        Text(
                          'Daftar Jamaah & Mustahik',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${items.length} Data',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppTheme.cardBorder),
                if (items.isEmpty)
                  const Text('Belum ada data jamaah tersimpan.',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 13))
                else
                  ...items.map((jm) {
                    final status = (jm['status'] ?? '-').toString();
                    final bool isMustahik = status.toLowerCase() == 'mustahik';
                    final bool isYatim = status.toLowerCase().contains('yatim');
                    final Color badgeColor = isMustahik
                        ? const Color(0xFFE11D48)
                        : (isYatim
                            ? const Color(0xFF0D9488)
                            : (status == 'donatur'
                                ? const Color(0xFF059669)
                                : const Color(0xFF4F46E5)));

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.cardBorder.withValues(alpha: 0.6)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    jm['nama']?.toString() ?? '-',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: badgeColor.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    status.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: badgeColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'HP: ${jm['no_hp'] ?? '-'} • Alamat: ${jm['alamat'] ?? '-'}',
                              style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                            ),
                            if (isMustahik && jm['kategori_asnaf'] != null)
                              Text(
                                'Asnaf: ${jm['kategori_asnaf']} • Tanggungan: ${jm['jumlah_tanggungan'] ?? 0} jiwa',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFE11D48)),
                              ),
                            if (isYatim && jm['status_orang_tua'] != null)
                              Text(
                                'Status: ${jm['status_orang_tua']} • Pendidikan: ${jm['pendidikan'] ?? '-'}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF0D9488)),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJamaahKpiBox({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(icon, size: 14, color: color),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 10, color: AppTheme.textMuted),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _rowSummary(String label, String value,
      {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              fontSize: 13,
              color: color ?? AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
