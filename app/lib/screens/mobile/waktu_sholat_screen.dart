import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';
import '../../utils/app_theme.dart';

class WaktuSholatScreen extends StatefulWidget {
  const WaktuSholatScreen({super.key});

  @override
  State<WaktuSholatScreen> createState() => _WaktuSholatScreenState();
}

class _WaktuSholatScreenState extends State<WaktuSholatScreen> {
  bool _loading = true;
  bool _saving = false;
  Map<String, dynamic> _data = {};

  String _mode = 'otomatis';
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();

  final Map<String, int> _koreksi = {
    'subuh': 0,
    'syuruq': 0,
    'dzuhur': 0,
    'ashar': 0,
    'maghrib': 0,
    'isya': 0,
  };

  final Map<String, TextEditingController> _manualCtrl = {
    'imsak': TextEditingController(),
    'subuh': TextEditingController(),
    'syuruq': TextEditingController(),
    'dzuhur': TextEditingController(),
    'ashar': TextEditingController(),
    'maghrib': TextEditingController(),
    'isya': TextEditingController(),
  };

  final Map<String, int> _iqomah = {
    'subuh': 12,
    'dzuhur': 10,
    'ashar': 10,
    'maghrib': 7,
    'isya': 10,
  };

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.getWaktuSholat();
      if (!mounted) return;
      final cfg = (res['config_detail'] as Map<String, dynamic>?) ?? {};

      setState(() {
        _data = res;
        _mode = (res['mode'] ?? 'otomatis').toString();
        _latCtrl.text = (cfg['latitude'] ?? '-8.0185000').toString();
        _lngCtrl.text = (cfg['longitude'] ?? '112.6275000').toString();

        for (final k in _koreksi.keys) {
          _koreksi[k] = int.tryParse((cfg['koreksi_$k'] ?? 0).toString()) ?? 0;
        }
        for (final k in _manualCtrl.keys) {
          _manualCtrl[k]!.text = (cfg['manual_$k'] ?? '00:00').toString();
        }
        for (final k in _iqomah.keys) {
          _iqomah[k] = int.tryParse((cfg['iqomah_$k'] ?? 10).toString()) ?? 10;
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat jadwal: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveConfig() async {
    setState(() => _saving = true);
    try {
      final payload = <String, dynamic>{
        'mode': _mode,
        'latitude': double.tryParse(_latCtrl.text.trim()) ?? -8.0185000,
        'longitude': double.tryParse(_lngCtrl.text.trim()) ?? 112.6275000,
      };
      for (final k in _koreksi.keys) {
        payload['koreksi_$k'] = _koreksi[k] ?? 0;
      }
      for (final k in _manualCtrl.keys) {
        payload['manual_$k'] = _manualCtrl[k]!.text.trim();
      }
      for (final k in _iqomah.keys) {
        payload['iqomah_$k'] = _iqomah[k] ?? 10;
      }

      await ApiService.updateWaktuSholat(payload);
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pengaturan waktu sholat & jeda iqomah berhasil disimpan ke TV!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final jadwal = (_data['jadwal'] as Map<String, dynamic>?) ?? {};

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('Waktu Sholat & Iqomah'),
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
          : ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              children: [
                // Modern Hero Prayer Schedule Card
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF065F46).withValues(alpha: 0.25),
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
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_data['hari'] ?? ''}, ${_data['tanggal'] ?? ''}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                (_data['hijriah'] ?? '').toString(),
                                style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 13),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.location_on, size: 12, color: Colors.white),
                                const SizedBox(width: 4),
                                Text(
                                  _mode == 'otomatis' ? 'Kota Malang' : 'Manual',
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      // Kotak Waktu Sholat Horizontal Scroll (Satu Baris)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: [
                            _buildModernPrayerChip('Imsak', jadwal['imsak']),
                            const SizedBox(width: 8),
                            _buildModernPrayerChip('Subuh', jadwal['subuh']),
                            const SizedBox(width: 8),
                            _buildModernPrayerChip('Syuruq', jadwal['syuruq']),
                            const SizedBox(width: 8),
                            _buildModernPrayerChip('Dzuhur', jadwal['dzuhur']),
                            const SizedBox(width: 8),
                            _buildModernPrayerChip('Ashar', jadwal['ashar']),
                            const SizedBox(width: 8),
                            _buildModernPrayerChip('Maghrib', jadwal['maghrib']),
                            const SizedBox(width: 8),
                            _buildModernPrayerChip('Isya', jadwal['isya']),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Section 1: Mode Switcher
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Metode Hitung Jadwal Sholat',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Pilih metode hisab otomatis Kemenag RI atau sesuaikan jam manual.',
                        style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildModeTab(
                              title: 'Otomatis (Hisab)',
                              icon: Icons.auto_awesome,
                              selected: _mode == 'otomatis',
                              onTap: () => setState(() => _mode = 'otomatis'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildModeTab(
                              title: 'Jam Manual',
                              icon: Icons.edit_calendar_rounded,
                              selected: _mode == 'manual',
                              onTap: () => setState(() => _mode = 'manual'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_mode == 'otomatis') ...[
                        const Text(
                          'Koreksi Ihtiyat Waktu Sholat (+/- menit):',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Tekan tombol [+] untuk memajukan, atau [-] untuk memundurkan jam sholat.',
                          style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                        ),
                        const SizedBox(height: 12),
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _koreksi.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (ctx, i) {
                            final entry = _koreksi.entries.elementAt(i);
                            final key = entry.key;
                            final val = entry.value;
                            final label = key == 'syuruq'
                                ? 'Syuruq (Terbit)'
                                : 'Sholat ${key[0].toUpperCase()}${key.substring(1)}';

                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: AppTheme.background,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.cardBorder),
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  const Spacer(),
                                  _buildStepperCounter(
                                    value: val,
                                    min: -30,
                                    max: 30,
                                    isKoreksi: true,
                                    onChanged: (newVal) {
                                      setState(() => _koreksi[key] = newVal);
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ] else ...[
                        const Text(
                          'Atur Jam Sholat Manual (Format 24 Jam, misal 04:35):',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                        ),
                        const SizedBox(height: 10),
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 2.4,
                          children: _manualCtrl.entries.map((e) {
                            return TextField(
                              controller: e.value,
                              decoration: InputDecoration(
                                labelText: 'Jam ${e.key.toUpperCase()}',
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Section 2: Jeda Iqomah
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.timer_outlined, size: 20, color: AppTheme.accent),
                          SizedBox(width: 8),
                          Text(
                            'Jeda Hitung Mundur Iqomah (Menit)',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.textPrimary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Durasi jeda adzan ke iqomah yang tampil pada Smart TV masjid.',
                        style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _iqomah.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (ctx, i) {
                          final entry = _iqomah.entries.elementAt(i);
                          final key = entry.key;
                          final val = entry.value;
                          final label = 'Sholat ${key[0].toUpperCase()}${key.substring(1)}';

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppTheme.background,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.cardBorder),
                            ),
                            child: Row(
                              children: [
                                Text(
                                  label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const Spacer(),
                                _buildStepperCounter(
                                  value: val,
                                  min: 0,
                                  max: 30,
                                  isKoreksi: false,
                                  onChanged: (newVal) {
                                    setState(() => _iqomah[key] = newVal);
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
      bottomNavigationBar: _loading
          ? null
          : Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: const Border(top: BorderSide(color: AppTheme.cardBorder)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: SafeArea(
                top: false,
                child: ApiService.can('waktu_sholat', action: 'update')
                    ? SizedBox(
                        height: 50,
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _saving ? null : _saveConfig,
                          icon: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : const Icon(Icons.check_circle_outline_rounded),
                          label: Text(_saving ? 'Menyimpan...' : 'Simpan Pengaturan Jadwal & TV'),
                        ),
                      )
                    : Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.infoBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.lock_outline_rounded, color: AppTheme.info, size: 20),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Akun Anda hanya memiliki izin lihat (read-only) untuk konfigurasi waktu sholat.',
                                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
    );
  }

  Widget _buildModernPrayerChip(String label, dynamic time) {
    return Container(
      constraints: const BoxConstraints(minWidth: 82),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            (time ?? '--:--').toString(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepperCounter({
    required int value,
    required ValueChanged<int> onChanged,
    int min = -30,
    int max = 30,
    bool isKoreksi = false,
  }) {
    final canDecrease = value > min;
    final canIncrease = value < max;

    String displayStr;
    Color textColor = AppTheme.textPrimary;
    Color badgeBg = Colors.grey.shade100;

    if (isKoreksi) {
      if (value > 0) {
        displayStr = '+$value mnt';
        textColor = const Color(0xFF047857);
        badgeBg = const Color(0xFF047857).withValues(alpha: 0.1);
      } else if (value < 0) {
        displayStr = '$value mnt';
        textColor = const Color(0xFFDC2626);
        badgeBg = const Color(0xFFDC2626).withValues(alpha: 0.1);
      } else {
        displayStr = '0 mnt';
        textColor = AppTheme.textSecondary;
        badgeBg = Colors.grey.shade100;
      }
    } else {
      displayStr = '$value menit';
      textColor = AppTheme.textPrimary;
      badgeBg = AppTheme.primaryBg;
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Tombol Kurang (-)
          Material(
            color: canDecrease ? AppTheme.background : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: canDecrease ? () => onChanged(value - 1) : null,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  Icons.remove_rounded,
                  size: 18,
                  color: canDecrease ? AppTheme.textPrimary : Colors.grey.shade300,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          // Indikator Nilai Menit
          Container(
            constraints: const BoxConstraints(minWidth: 74),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Text(
              displayStr,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
          ),
          const SizedBox(width: 4),
          // Tombol Tambah (+)
          Material(
            color: canIncrease ? AppTheme.background : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: canIncrease ? () => onChanged(value + 1) : null,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  Icons.add_rounded,
                  size: 18,
                  color: canIncrease ? AppTheme.textPrimary : Colors.grey.shade300,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeTab({
    required String title,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : AppTheme.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? AppTheme.primary : AppTheme.cardBorder),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? Colors.white : AppTheme.textSecondary),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
