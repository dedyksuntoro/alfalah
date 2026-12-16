import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';
import '../../utils/app_theme.dart';
import 'tv_devices_screen.dart';

class TvRemoteScreen extends StatefulWidget {
  const TvRemoteScreen({super.key});

  @override
  State<TvRemoteScreen> createState() => _TvRemoteScreenState();
}

class _TvRemoteScreenState extends State<TvRemoteScreen> {
  bool _loading = true;
  bool _sending = false;
  Map<String, dynamic> _tvConfig = {};
  List<dynamic> _tvDevices = [];

  final _runningTextCtrl = TextEditingController();
  final _pengumumanJudulCtrl = TextEditingController();
  final _pengumumanIsiCtrl = TextEditingController();
  int _durasiSlide = 12;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.getTvState(isTvClient: false);
      if (!mounted) return;
      final cfg = (res['tv_config'] as Map<String, dynamic>?) ?? {};
      setState(() {
        _tvConfig = cfg;
        final rawRunning = (cfg['running_text'] ?? '').toString();
        _runningTextCtrl.text = rawRunning.isNotEmpty
            ? rawRunning
            : 'Selamat Datang di Masjid Al-Falah Malang • Luruskan dan rapatkan shaf saat sholat berjamaah • Mohon heningkan nada dering ponsel Anda • Rekening Infaq BSI: 7123456789 a.n. DKM Masjid Al-Falah';

        final rawJudul = (cfg['pengumuman_judul'] ?? '').toString();
        _pengumumanJudulCtrl.text = rawJudul.isNotEmpty
            ? rawJudul
            : 'Luruskan & Rapatkan Shaf';

        final rawIsi = (cfg['pengumuman_isi'] ?? '').toString();
        _pengumumanIsiCtrl.text = rawIsi.isNotEmpty
            ? rawIsi
            : 'Sesungguhnya lurus dan rapatnya barisan shaf merupakan bagian dari kesempurnaan sholat berjamaah.';

        _durasiSlide = int.tryParse(cfg['durasi_slide_detik']?.toString() ?? '12') ?? 12;
      });
      await _loadDevices();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat status TV: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveMessageConfig() async {
    await _saveConfig({
      'running_text': _runningTextCtrl.text.trim(),
      'pengumuman_judul': _pengumumanJudulCtrl.text.trim(),
      'pengumuman_isi': _pengumumanIsiCtrl.text.trim(),
      'durasi_slide_detik': _durasiSlide,
    });
  }

  Future<void> _loadDevices() async {
    try {
      final list = await ApiService.getTvDevices();
      if (!mounted) return;
      setState(() => _tvDevices = list);
    } catch (_) {}
  }

  Future<void> _openTvDevicesScreen({bool autoOpenPairing = false}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TvDevicesScreen(autoOpenPairingDialog: autoOpenPairing),
      ),
    );
    _loadState();
  }

  Future<void> _sendCommand(String cmd, {String? payload, String? feedback}) async {
    setState(() => _sending = true);
    try {
      final updated = await ApiService.sendTvCommand(cmd, payload: payload);
      if (!mounted) return;
      setState(() => _tvConfig = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 1),
          content: Text(feedback ?? 'Perintah "$cmd" terkirim ke TV!'),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengirim perintah: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _saveConfig(Map<String, dynamic> updates) async {
    setState(() => _sending = true);
    try {
      final updated = await ApiService.updateTvConfig(updates);
      if (!mounted) return;
      setState(() => _tvConfig = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 1),
          content: Text('Pengaturan Smart TV berhasil diperbarui!'),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan ke TV: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String activeMode = (_tvConfig['mode_tampilan'] ?? 'auto_slide').toString();
    final bool isOnline = _tvConfig['is_tv_online'] == true;

    final modes = [
      {'id': 'auto_slide', 'label': 'Auto-Slide Semua', 'icon': Icons.autorenew_rounded},
      {'id': 'fokus_sholat', 'label': 'Fokus Jam Sholat', 'icon': Icons.access_time_filled_rounded},
      {'id': 'fokus_keuangan', 'label': 'Fokus Keuangan', 'icon': Icons.account_balance_wallet_rounded},
      {'id': 'fokus_kajian', 'label': 'Fokus Kajian', 'icon': Icons.menu_book_rounded},
      {'id': 'fokus_proyek', 'label': 'Fokus Proyek', 'icon': Icons.engineering_rounded},
      {'id': 'fokus_acara', 'label': 'Fokus Acara', 'icon': Icons.event_rounded},
      {'id': 'fokus_donasi', 'label': 'Fokus Donasi', 'icon': Icons.volunteer_activism_rounded},
      {'id': 'fokus_qris', 'label': 'Fokus QRIS & Infaq', 'icon': Icons.qr_code_2_rounded},
      {'id': 'fokus_banner', 'label': 'Fokus Banner', 'icon': Icons.wallpaper_rounded},
      {'id': 'pengumuman_penuh', 'label': 'Layar Pengumuman', 'icon': Icons.campaign_rounded},
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('Remote Smart TV Masjid'),
        actions: [
          IconButton(
            icon: Badge(
              isLabelVisible: _tvDevices.isNotEmpty,
              label: Text('${_tvDevices.length}'),
              backgroundColor: AppTheme.primary,
              child: const Icon(Icons.connected_tv_rounded),
            ),
            tooltip: 'Layar TV Terdaftar',
            onPressed: () => _openTvDevicesScreen(),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Segarkan Status',
            onPressed: _loadState,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _tvDevices.isEmpty
              ? _buildEmptyState()
              : _buildRemoteControls(isOnline, activeMode, modes),
      bottomNavigationBar: (_loading || _tvDevices.isEmpty || !ApiService.can('tv_remote', action: 'update'))
          ? null
          : AnimatedPadding(
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: const Border(top: BorderSide(color: AppTheme.cardBorder)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 2,
                      ),
                      onPressed: _sending ? null : _saveMessageConfig,
                      icon: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.send_rounded),
                      label: Text(
                        _sending ? 'Mengirim ke Smart TV...' : 'Update Pesan ke Smart TV',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildEmptyState() {
    return RefreshIndicator(
      onRefresh: _loadState,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
        children: [
          Center(
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.tv_off_rounded,
                size: 50,
                color: AppTheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Belum Ada Smart TV Tersambung',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Kontrol remote dinonaktifkan sementara karena belum ada Smart TV masjid yang terhubung. Silakan hubungkan Smart TV terlebih dahulu untuk mengontrol tampilan slide, running text, dan countdown sholat.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: AppTheme.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 28),
          Center(
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 2,
              ),
              onPressed: () => _openTvDevicesScreen(autoOpenPairing: ApiService.can('tv_remote', action: 'update')),
              icon: const Icon(Icons.add_to_home_screen_rounded),
              label: const Text(
                'Tambah TV / Layar Terdaftar',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRemoteControls(bool isOnline, String activeMode, List<Map<String, dynamic>> modes) {
    return RefreshIndicator(
      onRefresh: _loadState,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        children: [
                if (!ApiService.can('tv_remote', action: 'update'))
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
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
                            'Akun Anda hanya memiliki izin lihat (read-only) untuk status TV.',
                            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                // Modern TV Status & Remote D-Pad Hub
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: isOnline ? AppTheme.success : AppTheme.warning,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: (isOnline ? AppTheme.success : AppTheme.warning).withValues(alpha: 0.6),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              isOnline ? 'Smart TV Online • Respon Real-time' : 'Smart TV Standby • Menunggu TV dinyalakan',
                              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                          ),
                          const Icon(Icons.tv_rounded, color: Colors.white70, size: 20),
                        ],
                      ),
                      const SizedBox(height: 18),
                      // Slide Navigation Controls
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white.withValues(alpha: 0.1),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: _sending ? null : () => _sendCommand('prev_slide', feedback: 'Slide TV Mundur'),
                              icon: const Icon(Icons.skip_previous_rounded, size: 20),
                              label: const Text('Prev Slide'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryLight,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: _sending ? null : () => _sendCommand('next_slide', feedback: 'Slide TV Maju'),
                              icon: const Icon(Icons.skip_next_rounded, size: 20),
                              label: const Text('Next Slide'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Quick Iqomah Trigger Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.accentLight,
                                side: const BorderSide(color: AppTheme.accentLight),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              onPressed: _sending
                                  ? null
                                  : () => _sendCommand(
                                        'trigger_iqomah',
                                        payload: '10',
                                        feedback: 'Countdown Iqomah 10 Menit dimulai di TV!',
                                      ),
                              icon: const Icon(Icons.timer_rounded, size: 18),
                              label: const Text('Mulai Iqomah (10m)', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red.shade300,
                                side: BorderSide(color: Colors.red.shade300),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              onPressed: _sending
                                  ? null
                                  : () => _sendCommand(
                                        'stop_iqomah',
                                        feedback: 'Countdown Iqomah TV dihentikan.',
                                      ),
                              icon: const Icon(Icons.stop_circle_outlined, size: 18),
                              label: const Text('Hentikan Iqomah', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Quick Test Alarm Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.tealAccent.shade100,
                                side: BorderSide(color: Colors.tealAccent.shade200.withValues(alpha: 0.6)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onPressed: _sending
                                  ? null
                                  : () => _sendCommand(
                                        'test_alarm_sholat',
                                        feedback: 'Membunyikan Alarm Adzan di TV...',
                                      ),
                              icon: const Icon(Icons.notifications_active_outlined, size: 16),
                              label: const Text('Tes Alarm Adzan', style: TextStyle(fontSize: 11)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.tealAccent.shade100,
                                side: BorderSide(color: Colors.tealAccent.shade200.withValues(alpha: 0.6)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onPressed: _sending
                                  ? null
                                  : () => _sendCommand(
                                        'test_alarm_iqomah',
                                        feedback: 'Membunyikan Alarm Iqomah di TV...',
                                      ),
                              icon: const Icon(Icons.volume_up_rounded, size: 16),
                              label: const Text('Tes Alarm Iqomah', style: TextStyle(fontSize: 11)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Mode Selector
                const Text(
                  'Kunci Tampilan Layar TV',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Sentuh salah satu mode untuk mengarahkan layar TV masjid secara langsung.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: modes.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.5,
                  ),
                  itemBuilder: (ctx, i) {
                    final m = modes[i];
                    final selected = activeMode == m['id'];
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _sending
                          ? null
                          : () => _sendCommand(
                                'set_mode',
                                payload: m['id'].toString(),
                                feedback: 'Mode TV: ${m['label']}',
                              ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: selected ? AppTheme.primary : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? AppTheme.primary : AppTheme.cardBorder,
                            width: selected ? 1.5 : 1,
                          ),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: AppTheme.primary.withValues(alpha: 0.2),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  )
                                ]
                              : null,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              m['icon'] as IconData,
                              color: selected ? Colors.white : AppTheme.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                m['label'].toString(),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: selected ? Colors.white : AppTheme.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),

                // Slide Carousel Toggles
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
                        'Modul yang Aktif di Carousel TV',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Pilih modul yang akan diputar otomatis saat TV berada pada mode auto-slide.',
                        style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      _buildSwitchRow('Slide Keuangan & Saldo Kas', _tvConfig['show_keuangan'].toString() == '1', (v) {
                        _saveConfig({'show_keuangan': v ? 1 : 0});
                      }),
                      _buildSwitchRow('Slide Jadwal Kajian', _tvConfig['show_kajian'].toString() == '1', (v) {
                        _saveConfig({'show_kajian': v ? 1 : 0});
                      }),
                      _buildSwitchRow('Slide Proyek Pembangunan', _tvConfig['show_proyek'].toString() == '1', (v) {
                        _saveConfig({'show_proyek': v ? 1 : 0});
                      }),
                      _buildSwitchRow('Slide Agenda Acara', _tvConfig['show_acara'].toString() == '1', (v) {
                        _saveConfig({'show_acara': v ? 1 : 0});
                      }),
                      _buildSwitchRow('Slide Program Donasi', _tvConfig['show_donasi'].toString() != '0', (v) {
                        _saveConfig({'show_donasi': v ? 1 : 0});
                      }),
                      _buildSwitchRow('Slide Banner & Gambar Info', _tvConfig['show_banner'].toString() != '0', (v) {
                        _saveConfig({'show_banner': v ? 1 : 0});
                      }),
                      const Divider(height: 24),
                      Row(
                        children: [
                          const Text('Durasi Slide: ', style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                          Expanded(
                            child: Slider(
                              value: _durasiSlide.toDouble(),
                              min: 5,
                              max: 30,
                              divisions: 5,
                              activeColor: AppTheme.primary,
                              label: '$_durasiSlide dtk',
                              onChanged: (v) => setState(() => _durasiSlide = v.round()),
                            ),
                          ),
                          Text('$_durasiSlide dtk', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Running Text & Pengumuman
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
                        'Running Text & Pengumuman TV',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.textPrimary),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _runningTextCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Teks Berjalan di Bawah Layar TV (Running Text)',
                          hintText: 'Contoh: Selamat Datang di Masjid Al-Falah Malang • Luruskan dan rapatkan shaf saat sholat berjamaah • Mohon heningkan nada dering ponsel Anda • Rekening Infaq BSI: 7123456789 a.n. DKM Masjid Al-Falah',
                          helperText: 'Teks ini akan berjalan dinamis di bagian bawah layar Smart TV masjid.',
                          helperMaxLines: 2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _pengumumanJudulCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Judul Himbauan / Shaf Sholat',
                          hintText: 'Contoh: Luruskan & Rapatkan Shaf Sholat',
                          helperText: 'Ditampilkan di layar countdown iqomah & mode pengumuman shaf.',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _pengumumanIsiCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Isi Pesan Himbauan',
                          hintText: 'Contoh: Sesungguhnya lurus dan rapatnya barisan shaf merupakan bagian dari kesempurnaan sholat berjamaah.',
                          helperText: 'Pesan panduan atau hadits pengingat untuk seluruh jamaah.',
                          helperMaxLines: 2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 80),
              ],
            ),
    );
  }

  Widget _buildSwitchRow(String title, bool value, ValueChanged<bool> onChanged) {
    return Material(
      color: Colors.transparent,
      child: SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
        value: value,
        activeTrackColor: AppTheme.primary,
        onChanged: onChanged,
      ),
    );
  }
}
