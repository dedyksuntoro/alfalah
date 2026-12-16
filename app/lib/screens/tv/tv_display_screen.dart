import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../services/api_service.dart';
import '../../utils/formatters.dart';
import 'tv_pairing_screen.dart';
import 'widgets/continuous_marquee.dart';
import 'widgets/seamless_auto_scroll.dart';

class TvDisplayScreen extends StatefulWidget {
  const TvDisplayScreen({super.key});

  @override
  State<TvDisplayScreen> createState() => _TvDisplayScreenState();
}

class _TvDisplayScreenState extends State<TvDisplayScreen> {
  static const _deviceChannel = MethodChannel('masjid_alfalah/device');

  Timer? _clockTimer;
  Timer? _pollTimer;
  final FocusNode _tvFocusNode = FocusNode();

  DateTime _now = DateTime.now();
  Map<String, dynamic> _state = {};
  bool _loading = true;

  int _currentSlide = 0;
  int _lastCommandCounter = -1;
  int _adzanRemainingSeconds = 0;
  int _pendingIqomahSeconds = 0;
  int _iqomahRemainingSeconds = 0;
  int _iqomahArrivedAlertSeconds = 0;
  String _activePrayerLabel = '';
  String _lastTriggeredPrayerId = '';
  int _slideSecondsLeft = 12;
  int _configuredSlideDuration = 12;

  Future<void> _playTvAlarm(String type) async {
    try {
      if (type == 'sholat') {
        for (int i = 0; i < 5; i++) {
          if (!mounted) return;
          await _deviceChannel.invokeMethod('playAlarm', {'type': 'tick'});
          if (i < 4) {
            await Future.delayed(const Duration(milliseconds: 350));
          }
        }
      } else if (type == 'iqomah') {
        for (int i = 0; i < 8; i++) {
          if (!mounted) return;
          await _deviceChannel.invokeMethod('playAlarm', {'type': 'tick'});
          if (i < 7) {
            await Future.delayed(const Duration(milliseconds: 220));
          }
        }
      } else {
        await _deviceChannel.invokeMethod('playAlarm', {'type': 'tick'});
      }
    } catch (_) {
      SystemSound.play(SystemSoundType.alert);
    }
  }

  void _checkAutomaticPrayerTime() {
    if (_loading) return;
    final sholat = (_state['waktu_sholat'] as Map<String, dynamic>?) ?? {};
    final jadwal = (sholat['jadwal'] as Map<String, dynamic>?) ?? {};
    final iqomahMap = (sholat['iqomah'] as Map<String, dynamic>?) ?? {};
    if (jadwal.isEmpty) return;

    final hhmm =
        '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}';
    final todayKey = '${_now.year}-${_now.month}-${_now.day}';

    const obligatoryPrayers = {
      'subuh': 'SUBUH',
      'dzuhur': 'DZUHUR',
      'ashar': 'ASHAR',
      'maghrib': 'MAGHRIB',
      'isya': 'ISYA',
    };

    for (final entry in obligatoryPrayers.entries) {
      final k = entry.key;
      final label = entry.value;
      final jadwalTime = (jadwal[k] ?? '').toString().trim();
      final triggerId = '${todayKey}_${k}_$jadwalTime';

      if (jadwalTime == hhmm && _lastTriggeredPrayerId != triggerId) {
        _lastTriggeredPrayerId = triggerId;
        _activePrayerLabel = label;
        final int iqomahMinutes =
            (int.tryParse(iqomahMap[k]?.toString() ?? '10') ?? 10).clamp(1, 60);
        // Tahap 1: Tampilkan layar WAKTU ADZAN terlebih dahulu (standar ideal JWS Masjid: 4 menit / 240 detik)
        // Setelah fase Adzan selesai, otomatis masuk ke Tahap 2 (Hitung Mundur Iqomah)
        _adzanRemainingSeconds = 240;
        _pendingIqomahSeconds = iqomahMinutes * 60;
        _iqomahRemainingSeconds = 0;
        _iqomahArrivedAlertSeconds = 0;
        _playTvAlarm('sholat');
        break;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _fetchTvState();

    // Update jam setiap 1 detik + deteksi waktu sholat + kurangi timer iqomah + auto slide countdown
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final cfg = (_state['tv_config'] as Map<String, dynamic>?) ?? {};
      final String mode = (cfg['mode_tampilan'] ?? 'auto_slide').toString();

      setState(() {
        _now = DateTime.now();
        _checkAutomaticPrayerTime();

        if (_adzanRemainingSeconds > 0) {
          _adzanRemainingSeconds--;
          if (_adzanRemainingSeconds == 0 && _pendingIqomahSeconds > 0) {
            // Selesai kumandang Adzan -> otomatis mulai Hitung Mundur Iqomah
            _iqomahRemainingSeconds = _pendingIqomahSeconds;
            _pendingIqomahSeconds = 0;
          }
        } else if (_iqomahRemainingSeconds > 0) {
          _iqomahRemainingSeconds--;
          if (_iqomahRemainingSeconds == 3 ||
              _iqomahRemainingSeconds == 2 ||
              _iqomahRemainingSeconds == 1) {
            _playTvAlarm('tick');
          } else if (_iqomahRemainingSeconds == 0) {
            _iqomahArrivedAlertSeconds = 45;
            _playTvAlarm('iqomah');
          }
        } else if (_iqomahArrivedAlertSeconds > 0) {
          _iqomahArrivedAlertSeconds--;
        }

        // Jalankan pergantian slide otomatis jika mode auto_slide atau fokus_banner
        if ((mode == 'auto_slide' || mode == 'fokus_banner') && !_loading) {
          _slideSecondsLeft--;
          if (_slideSecondsLeft <= 0) {
            _advanceSlide(1, _state);
            _slideSecondsLeft = _configuredSlideDuration;
          }
        }
      });
    });

    // Polling ke backend setiap 3 detik untuk menangkap perintah Remote dari HP
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _fetchTvState();
    });
  }

  Future<void> _fetchTvState() async {
    try {
      final data = await ApiService.getTvState(isTvClient: true);
      if (!mounted) return;

      final cfg = (data['tv_config'] as Map<String, dynamic>?) ?? {};
      final int cmdCounter =
          int.tryParse(cfg['command_counter']?.toString() ?? '0') ?? 0;
      final String remoteCmd = (cfg['remote_command'] ?? 'none').toString();
      final String? payload = cfg['remote_payload']?.toString();

      final int durasiSlide =
          (int.tryParse(cfg['durasi_slide_detik']?.toString() ?? '12') ?? 12)
              .clamp(5, 60);
      if (_configuredSlideDuration != durasiSlide) {
        _configuredSlideDuration = durasiSlide;
        if (_slideSecondsLeft > _configuredSlideDuration) {
          _slideSecondsLeft = _configuredSlideDuration;
        }
      }

      // Jika ada instruksi baru dari Remote HP
      if (_lastCommandCounter != -1 && cmdCounter != _lastCommandCounter) {
        if (remoteCmd == 'next_slide') {
          _advanceSlide(1, data);
          _slideSecondsLeft = _configuredSlideDuration;
        } else if (remoteCmd == 'prev_slide') {
          _advanceSlide(-1, data);
          _slideSecondsLeft = _configuredSlideDuration;
        } else if (remoteCmd == 'trigger_iqomah') {
          final int mnt = int.tryParse(payload ?? '10') ?? 10;
          _adzanRemainingSeconds = 0;
          _pendingIqomahSeconds = 0;
          _iqomahRemainingSeconds = mnt * 60;
          _iqomahArrivedAlertSeconds = 0;
          _playTvAlarm('tick');
        } else if (remoteCmd == 'stop_iqomah') {
          _adzanRemainingSeconds = 0;
          _pendingIqomahSeconds = 0;
          _iqomahRemainingSeconds = 0;
          _iqomahArrivedAlertSeconds = 0;
        } else if (remoteCmd == 'test_alarm_sholat') {
          _playTvAlarm('sholat');
        } else if (remoteCmd == 'test_alarm_iqomah') {
          _playTvAlarm('iqomah');
        }
      }
      _lastCommandCounter = cmdCounter;

      setState(() {
        _state = data;
        _loading = false;
        _checkAutomaticPrayerTime();
      });
    } on TvUnauthorizedException catch (_) {
      if (!mounted) return;
      _pollTimer?.cancel();
      _clockTimer?.cancel();
      await ApiService.setTvDeviceToken(null);
      if (mounted) {
        final navigator = Navigator.of(context);
        navigator.pushReplacement(
          MaterialPageRoute(
            builder: (_) => TvPairingScreen(
              onPaired: () {
                navigator.pushReplacement(
                  MaterialPageRoute(builder: (_) => const TvDisplayScreen()),
                );
              },
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted && _loading) {
        setState(() => _loading = false);
      }
    }
  }

  List<String> _getActiveSlideTypes(Map<String, dynamic> data) {
    final cfg = (data['tv_config'] as Map<String, dynamic>?) ?? {};
    final masjid = (data['masjid'] as Map<String, dynamic>?) ?? {};
    final banners = (data['banners'] as List<dynamic>?) ?? [];
    final slides = <String>[];
    if (cfg['show_keuangan']?.toString() != '0') slides.add('keuangan');
    if (cfg['show_kajian']?.toString() != '0') slides.add('kajian');
    if (cfg['show_proyek']?.toString() != '0') slides.add('proyek');
    if (cfg['show_acara']?.toString() != '0') slides.add('acara');
    if (cfg['show_donasi']?.toString() != '0') slides.add('donasi');
    if (masjid['has_qris']?.toString() == '1') slides.add('qris');
    if (cfg['show_banner']?.toString() != '0' && banners.isNotEmpty) {
      for (int i = 0; i < banners.length; i++) {
        slides.add('banner:$i');
      }
    }
    if (slides.isEmpty) slides.add('keuangan');
    return slides;
  }

  void _advanceSlide(int delta, Map<String, dynamic> data) {
    final slides = _getActiveSlideTypes(data);
    _currentSlide = (_currentSlide + delta + slides.length) % slides.length;
  }

  void _handleRemoteKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight) {
      setState(() => _advanceSlide(1, _state));
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      setState(() => _advanceSlide(-1, _state));
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _pollTimer?.cancel();
    _tvFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Color(0xFF022C22),
        body: Center(
          child: CircularProgressIndicator(color: Colors.amber),
        ),
      );
    }

    final masjid = (_state['masjid'] as Map<String, dynamic>?) ?? {};
    final sholat = (_state['waktu_sholat'] as Map<String, dynamic>?) ?? {};
    final jadwal = (sholat['jadwal'] as Map<String, dynamic>?) ?? {};
    final tvConfig = (_state['tv_config'] as Map<String, dynamic>?) ?? {};
    final nextPrayer = AppFormatters.getNextPrayer(jadwal);

    final timeStr =
        '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}:${_now.second.toString().padLeft(2, '0')}';

    return KeyboardListener(
      focusNode: _tvFocusNode,
      autofocus: true,
      onKeyEvent: _handleRemoteKeyEvent,
      child: Scaffold(
        backgroundColor: const Color(0xFF022C22),
        body: SafeArea(
          child: Column(
            children: [
              // ==================== 1. TOP HEADER BAR ====================
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF064E3B), Color(0xFF022C22)],
                  ),
                  border: Border(
                      bottom: BorderSide(color: Color(0xFFD97706), width: 2)),
                ),
                child: Row(
                  children: [
                    Image.asset(
                      'assets/images/logo.png',
                      height: 54,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (masjid['nama_masjid'] ?? 'Masjid Al-Falah')
                                .toString()
                                .replaceAll("Jami' ", ''),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${masjid['alamat'] ?? 'Jl. Raya Gadang No.234, Gadang, Kec. Sukun'}, ${masjid['kota'] ?? 'Kota Malang'}, ${masjid['provinsi'] ?? 'Jawa Timur 65149'}',
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    // Tanggal Masehi & Hijriah
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${sholat['hari'] ?? ''}, ${AppFormatters.tanggalIndo(sholat['tanggal']?.toString())}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD97706),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            (sholat['hijriah'] ?? '').toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 16),
                    // Jam Digital Real-time
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black38,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: const Color(0xFFFBBF24), width: 1.5),
                      ),
                      child: Text(
                        timeStr,
                        style: const TextStyle(
                          color: Color(0xFFFBBF24),
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ==================== 2. MAIN CONTENT AREA ====================
              Expanded(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: _adzanRemainingSeconds > 0
                      ? _buildAdzanOverlay(tvConfig)
                      : _iqomahRemainingSeconds > 0
                          ? _buildIqomahOverlay(tvConfig)
                          : _iqomahArrivedAlertSeconds > 0
                              ? _buildIqomahArrivedOverlay(tvConfig)
                              : _buildDynamicBody(tvConfig, nextPrayer),
                ),
              ),

              // ==================== 3. JADWAL 7 WAKTU SHOLAT BAR ====================
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                color: const Color(0xFF064E3B),
                child: Row(
                  children: [
                    _buildPrayerBox(
                        'IMSAK', jadwal['imsak'], nextPrayer['key'] == 'imsak'),
                    _buildPrayerBox(
                        'SUBUH', jadwal['subuh'], nextPrayer['key'] == 'subuh'),
                    _buildPrayerBox('SYURUQ', jadwal['syuruq'],
                        nextPrayer['key'] == 'syuruq'),
                    _buildPrayerBox('DZUHUR', jadwal['dzuhur'],
                        nextPrayer['key'] == 'dzuhur'),
                    _buildPrayerBox(
                        'ASHAR', jadwal['ashar'], nextPrayer['key'] == 'ashar'),
                    _buildPrayerBox('MAGHRIB', jadwal['maghrib'],
                        nextPrayer['key'] == 'maghrib'),
                    _buildPrayerBox(
                        'ISYA', jadwal['isya'], nextPrayer['key'] == 'isya'),
                  ],
                ),
              ),

              // ==================== 4. RUNNING TEXT MARQUEE ====================
              Container(
                height: 38,
                color: const Color(0xFF0F172A),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'INFO MASJID',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ContinuousMarquee(
                        text: (tvConfig['running_text'] ?? '')
                                .toString()
                                .trim()
                                .isNotEmpty
                            ? (tvConfig['running_text']).toString()
                            : 'Selamat datang di Masjid Al-Falah • Menuju ${nextPrayer['nama']} (${nextPrayer['waktu']}) dalam ${nextPrayer['countdown']}',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 14),
                        pixelsPerSecond: 48.0,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAdzanOverlay(Map<String, dynamic> tvConfig) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const RadialGradient(
          colors: [Color(0xFF065F46), Color(0xFF022C22)],
          radius: 1.0,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFBBF24), width: 3),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFD97706).withValues(alpha: 0.25),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFBBF24), width: 2),
                ),
                child: const Icon(
                  Icons.campaign_rounded,
                  color: Color(0xFFFBBF24),
                  size: 56,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFD97706),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  _activePrayerLabel.isNotEmpty
                      ? 'TELAH MASUK WAKTU SHOLAT $_activePrayerLabel'
                      : 'TELAH MASUK WAKTU SHOLAT',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'SAATNYA ADZAN BERKUMANDANG',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Dengarkan dan jawablah seruan Muadzin, lalu panjatkan doa sesudah Adzan.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 17),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIqomahOverlay(Map<String, dynamic> tvConfig) {
    final m = (_iqomahRemainingSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_iqomahRemainingSeconds % 60).toString().padLeft(2, '0');
    final bool isNearZero = _iqomahRemainingSeconds <= 10;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: isNearZero
              ? const [Color(0xFF7F1D1D), Color(0xFF022C22)]
              : const [Color(0xFF065F46), Color(0xFF022C22)],
          radius: 1.0,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isNearZero ? Colors.redAccent : const Color(0xFFFBBF24),
          width: 3,
        ),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _activePrayerLabel.isNotEmpty
                    ? 'MENJELANG IQOMAH $_activePrayerLabel'
                    : 'MENJELANG IQOMAH',
                style: const TextStyle(
                  color: Color(0xFFFBBF24),
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '$m : $s',
                style: TextStyle(
                  color: isNearZero ? const Color(0xFFFCA5A5) : Colors.white,
                  fontSize: 84,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
              const SizedBox(height: 14),
              Text(
                (tvConfig['pengumuman_judul'] ??
                        'Luruskan dan Rapatkan Shaf Sholat')
                    .toString(),
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                (tvConfig['pengumuman_isi'] ?? '').toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIqomahArrivedOverlay(Map<String, dynamic> tvConfig) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const RadialGradient(
          colors: [Color(0xFF065F46), Color(0xFF022C22)],
          radius: 1.0,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFBBF24), width: 4),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFD97706).withValues(alpha: 0.25),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFBBF24), width: 2),
                ),
                child: const Icon(
                  Icons.mosque_rounded,
                  color: Color(0xFFFBBF24),
                  size: 58,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _activePrayerLabel.isNotEmpty
                    ? 'WAKTU IQOMAH $_activePrayerLabel TELAH TIBA'
                    : 'WAKTU IQOMAH TELAH TIBA',
                style: const TextStyle(
                  color: Color(0xFFFBBF24),
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2.5,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                (tvConfig['pengumuman_judul'] ??
                        'Luruskan & Rapatkan Barisan Shaf Sholat')
                    .toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                (tvConfig['pengumuman_isi'] ??
                        'Sesungguhnya lurus dan rapatnya barisan shaf merupakan bagian dari kesempurnaan sholat berjamaah.')
                    .toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDynamicBody(
      Map<String, dynamic> tvConfig, Map<String, dynamic> nextPrayer) {
    final mode = (tvConfig['mode_tampilan'] ?? 'auto_slide').toString();

    if (mode == 'pengumuman_penuh') {
      return _buildFullPengumuman(tvConfig);
    }
    if (mode == 'fokus_sholat') {
      return _buildFokusSholat(nextPrayer, tvConfig);
    }

    String activeType = 'keuangan';
    if (mode == 'fokus_keuangan') {
      activeType = 'keuangan';
    } else if (mode == 'fokus_kajian') {
      activeType = 'kajian';
    } else if (mode == 'fokus_proyek') {
      activeType = 'proyek';
    } else if (mode == 'fokus_acara') {
      activeType = 'acara';
    } else if (mode == 'fokus_donasi') {
      activeType = 'donasi';
    } else if (mode == 'fokus_qris') {
      activeType = 'qris';
    } else if (mode == 'fokus_banner') {
      final banners = (_state['banners'] as List<dynamic>?) ?? [];
      activeType = banners.isNotEmpty
          ? 'banner:${_currentSlide % banners.length}'
          : 'banner:0';
    } else {
      final slides = _getActiveSlideTypes(_state);
      activeType = slides[_currentSlide % slides.length];
    }

    return Row(
      children: [
        // Panel Kiri: Countdown Waktu Sholat Berikutnya (Anti-Overflow dengan FittedBox)
        Expanded(
          flex: 4,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white24),
            ),
            child: LayoutBuilder(
              builder: (ctx, constraints) => Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width:
                        constraints.maxWidth > 0 ? constraints.maxWidth : 260,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'WAKTU SHOLAT BERIKUTNYA',
                          style: TextStyle(
                              color: Colors.amberAccent,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.2),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          nextPrayer['nama'].toString().toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 40,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Pukul ${nextPrayer['waktu']} WIB',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 18),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD97706),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            '${nextPrayer['countdown']}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        // Panel Kanan: Konten Slide Dinamis (Keuangan / Kajian / Proyek / Acara / Donasi / QRIS / Banner)
        Expanded(
          flex: 7,
          child: Container(
            padding: activeType.startsWith('banner')
                ? EdgeInsets.zero
                : const EdgeInsets.all(14),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white24),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              reverseDuration: const Duration(milliseconds: 350),
              switchInCurve: Curves.easeInOutCubic,
              switchOutCurve: Curves.easeInOutCubic,
              transitionBuilder: (child, animation) {
                final slideAnimation = Tween<Offset>(
                  begin: const Offset(0.04, 0),
                  end: Offset.zero,
                ).animate(animation);

                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: slideAnimation,
                    child: child,
                  ),
                );
              },
              child: KeyedSubtree(
                key: ValueKey<String>(activeType),
                child: _buildSlideContent(activeType),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSlideContent(String type) {
    if (type == 'keuangan') {
      final keu = (_state['keuangan'] as Map<String, dynamic>?) ?? {};
      final txList = (keu['transaksi_terbaru'] as List<dynamic>?) ?? [];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.account_balance_wallet,
                  color: Color(0xFFFBBF24), size: 22),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'LAPORAN TRANSPARANSI KAS MASJID',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _statBox(
                  'SALDO KAS SAAT INI',
                  AppFormatters.rupiah(keu['saldo_akhir']),
                  const Color(0xFF10B981),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statBox(
                  'PEMASUKAN BULAN INI',
                  '+ ${AppFormatters.rupiah(keu['pemasukan_bulan_ini'])}',
                  const Color(0xFF34D399),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statBox(
                  'PENGELUARAN BULAN INI',
                  '- ${AppFormatters.rupiah(keu['pengeluaran_bulan_ini'])}',
                  const Color(0xFFF87171),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Mutasi Transaksi Terbaru:',
            style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: ListView.builder(
              itemCount: txList.length,
              itemBuilder: (ctx, i) {
                final t = txList[i] as Map<String, dynamic>;
                final isMasuk = t['tipe'] == 'pemasukan';
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Icon(
                        isMasuk
                            ? Icons.arrow_circle_up
                            : Icons.arrow_circle_down,
                        color: isMasuk ? Colors.greenAccent : Colors.redAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${t['judul']} (${AppFormatters.tanggalIndo(t['tanggal']?.toString())})',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 15),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${isMasuk ? "+" : "-"} ${AppFormatters.rupiah(t['nominal'])}',
                        style: TextStyle(
                          color: isMasuk
                              ? Colors.greenAccent
                              : Colors.redAccent.shade100,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      );
    }

    if (type == 'kajian') {
      final kajianList = (_state['kajian'] as List<dynamic>?) ?? [];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.menu_book, color: Color(0xFFFBBF24), size: 28),
              SizedBox(width: 10),
              Text(
                'JADWAL KAJIAN ILMU & DAKWAH',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: SeamlessVerticalScroll(
              itemCount: kajianList.length,
              itemBuilder: (ctx, i) {
                final k = kajianList[i] as Map<String, dynamic>;
                return _buildKajianCard(k);
              },
            ),
          ),
        ],
      );
    }

    if (type == 'proyek') {
      final proyekList = (_state['proyek'] as List<dynamic>?) ?? [];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.engineering, color: Color(0xFFFBBF24), size: 28),
              SizedBox(width: 10),
              Text(
                'PROGRES PROYEK PEMBANGUNAN & WAKAF MASJID',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: SeamlessVerticalScroll(
              itemCount: proyekList.length,
              itemBuilder: (ctx, i) {
                final p = proyekList[i] as Map<String, dynamic>;
                return _buildProyekCard(p);
              },
            ),
          ),
        ],
      );
    }

    if (type == 'donasi') {
      final donasiList = (_state['donasi'] as List<dynamic>?) ?? [];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.volunteer_activism,
                  color: Color(0xFFFBBF24), size: 28),
              SizedBox(width: 10),
              Text(
                'PROGRAM DONASI & SEDEKAH MASJID',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: SeamlessVerticalScroll(
              itemCount: donasiList.length,
              itemBuilder: (ctx, i) {
                final d = donasiList[i] as Map<String, dynamic>;
                return _buildDonasiCard(d);
              },
            ),
          ),
        ],
      );
    }

    if (type == 'qris') {
      final masjid = (_state['masjid'] as Map<String, dynamic>?) ?? {};
      final String atasNama = _getBankAtasNama(masjid);
      final bool hasQris = masjid['has_qris']?.toString() == '1';
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: Center(
              child: hasQris
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.network(
                        ApiService.getQrisImageUrl(
                          cacheKey: masjid['updated_at']?.toString(),
                        ),
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.qr_code_2,
                          color: Colors.white54,
                          size: 96,
                        ),
                      ),
                    )
                  : const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.qr_code_2,
                          color: Colors.white38,
                          size: 96,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'QRIS Belum Diunggah',
                          style: TextStyle(color: Colors.white54, fontSize: 14),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            flex: 5,
            child: LayoutBuilder(
              builder: (ctx, constraints) => Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width:
                        constraints.maxWidth > 0 ? constraints.maxWidth : 260,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.qr_code_scanner,
                                color: Color(0xFFFBBF24), size: 26),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'INFAQ & WAKAF DIGITAL',
                                style: TextStyle(
                                  color: Color(0xFFFBBF24),
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Scan QRIS\nuntuk Berinfaq',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Arahkan kamera aplikasi pembayaran atau mobile banking Anda ke kode QRIS di samping.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                        const Divider(color: Colors.white24, height: 28),
                        const Text(
                          'ATAU TRANSFER VIA REKENING',
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _formatBankRekening(masjid),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (atasNama.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            atasNama,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (type.startsWith('banner')) {
      final bannerList = (_state['banners'] as List<dynamic>?) ?? [];
      if (bannerList.isEmpty) {
        return const Center(
          child: Text(
            'Belum ada banner informasi yang diunggah.',
            style: TextStyle(color: Colors.white70, fontSize: 18),
          ),
        );
      }
      final parts = type.split(':');
      final int idx = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
      final b = bannerList[idx % bannerList.length] as Map<String, dynamic>;
      final int id = int.tryParse(b['id'].toString()) ?? 0;
      final String imgUrl = ApiService.getBannerImageUrl(
        id,
        cacheKey: b['updated_at']?.toString(),
      );

      return ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              imgUrl,
              width: double.infinity,
              height: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Center(
                child: Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white54,
                  size: 56,
                ),
              ),
            ),
            if (bannerList.length > 1)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${(idx % bannerList.length) + 1} / ${bannerList.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    // Default: Acara
    final acaraList = (_state['acara'] as List<dynamic>?) ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.event_available, color: Color(0xFFFBBF24), size: 28),
            SizedBox(width: 10),
            Text(
              'AGENDA KEGIATAN & ACARA MASJID',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Expanded(
          child: SeamlessVerticalScroll(
            itemCount: acaraList.length,
            itemBuilder: (ctx, i) {
              final a = acaraList[i] as Map<String, dynamic>;
              return _buildAcaraCard(a);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildKajianCard(Map<String, dynamic> k) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            k['judul']?.toString() ?? '-',
            style: const TextStyle(
              color: Color(0xFFFBBF24),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Pemateri: ${k['pemateri']}  •  Kitab/Tema: ${k['kitab_atau_tema'] ?? "-"}',
            style: const TextStyle(
                color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            '📅 ${AppFormatters.tanggalIndo(k['tanggal']?.toString())}  |  ⏰ ${k['waktu_mulai']} - ${k['waktu_selesai']}  |  📍 ${k['lokasi']}',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildProyekCard(Map<String, dynamic> p) {
    final double pctDana =
        double.tryParse(p['persentase_dana']?.toString() ?? '0') ?? 0;
    final int pctPengerjaan = int.tryParse(
            (p['persentase_pengerjaan'] ?? p['persentase_fisik'])?.toString() ??
                '0') ??
        0;
    final status = (p['status'] ?? 'pengerjaan').toString();
    final bool isSelesai = status == 'selesai' || pctPengerjaan >= 100;
    final bool isPerencanaan = status == 'perencanaan';
    Color badgeBg = const Color(0xFFD97706);
    String badgeText = 'Pengerjaan: $pctPengerjaan%';
    if (isSelesai) {
      badgeBg = const Color(0xFF10B981);
      badgeText = 'SELESAI (100%)';
    } else if (isPerencanaan) {
      badgeBg = const Color(0xFF8B5CF6);
      badgeText = 'Perencanaan';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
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
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badgeText,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Terkumpul: ${AppFormatters.rupiah(p['dana_terkumpul'])} (${pctDana.toStringAsFixed(1)}%)',
                style: const TextStyle(
                    color: Color(0xFF6EE7B7), fontWeight: FontWeight.bold),
              ),
              Text(
                'Target: ${AppFormatters.rupiah(p['target_dana'])}',
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (pctDana / 100).clamp(0.0, 1.0),
              minHeight: 12,
              backgroundColor: Colors.white12,
              color: const Color(0xFF10B981),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAcaraCard(Map<String, dynamic> a) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            a['nama_acara']?.toString() ?? '-',
            style: const TextStyle(
              color: Color(0xFFFBBF24),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '📅 ${AppFormatters.tanggalIndo(a['tanggal_mulai']?.toString())}  •  ⏰ ${a['waktu']}  •  📍 ${a['lokasi']}',
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
          if (a['deskripsi'] != null &&
              a['deskripsi'].toString().trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              a['deskripsi'].toString(),
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDonasiCard(Map<String, dynamic> d) {
    final double target =
        double.tryParse(d['target_dana']?.toString() ?? '0') ?? 0;
    final double terkumpul =
        double.tryParse(d['dana_terkumpul']?.toString() ?? '0') ?? 0;
    final double pctDana =
        target > 0 ? ((terkumpul / target) * 100).clamp(0.0, 100.0) : 0.0;
    final String namaPos =
        (d['nama_pos'] ?? d['kategori'] ?? 'Donasi').toString();
    final String penerima = (d['penerima_manfaat'] ?? '').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  d['judul']?.toString() ?? '-',
                  style: const TextStyle(
                    color: Color(0xFFFBBF24),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF047857),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  namaPos.toUpperCase(),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          if (penerima.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '🎯 Sasaran: $penerima',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Terkumpul: ${AppFormatters.rupiah(terkumpul)} (${pctDana.toStringAsFixed(1)}%)',
                style: const TextStyle(
                    color: Color(0xFF6EE7B7), fontWeight: FontWeight.bold),
              ),
              Text(
                'Target: ${AppFormatters.rupiah(target)}',
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (pctDana / 100).clamp(0.0, 1.0),
              minHeight: 12,
              backgroundColor: Colors.white12,
              color: const Color(0xFF10B981),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFullPengumuman(Map<String, dynamic> tvConfig) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFBBF24), width: 2),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.campaign, color: Color(0xFFFBBF24), size: 54),
              const SizedBox(height: 12),
              Text(
                (tvConfig['pengumuman_judul'] ?? 'Pengumuman Masjid')
                    .toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Text(
                (tvConfig['pengumuman_isi'] ?? '').toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFokusSholat(
      Map<String, dynamic> nextPrayer, Map<String, dynamic> tvConfig) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white24),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'MENANTI WAKTU SHOLAT BERIKUTNYA',
                style: TextStyle(
                    color: Color(0xFFFBBF24), fontSize: 18, letterSpacing: 2),
              ),
              const SizedBox(height: 10),
              Text(
                '${nextPrayer['nama']} — ${nextPrayer['waktu']} WIB',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 42,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Text(
                '- ${nextPrayer['countdown']}',
                style: const TextStyle(
                  color: Color(0xFF6EE7B7),
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statBox(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 10),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                  color: accent, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrayerBox(String label, dynamic time, bool isNext) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: isNext ? const Color(0xFFD97706) : Colors.black26,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isNext ? Colors.amberAccent : Colors.white12,
            width: isNext ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: isNext ? Colors.white : Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                (time ?? '--:--').toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatBankRekening(Map<String, dynamic>? masjid) {
    if (masjid == null) return 'BSI 7123456789';
    final nama = (masjid['bank_nama'] ?? '').toString().trim();
    final no = (masjid['bank_nomor'] ?? '').toString().trim();
    if (nama.isNotEmpty && no.isNotEmpty) {
      return '$nama $no';
    }
    final raw = (masjid['rekening_infaq'] ?? 'BSI 7123456789').toString();
    final idxAn = raw.indexOf(' a.n.');
    if (idxAn != -1) {
      return raw.substring(0, idxAn).trim();
    }
    return raw;
  }

  String _getBankAtasNama(Map<String, dynamic>? masjid) {
    if (masjid == null) return 'a.n. DKM Masjid Al-Falah';
    final an = (masjid['bank_atas_nama'] ?? '').toString().trim();
    if (an.isNotEmpty) {
      return an.startsWith('a.n.') ? an : 'a.n. $an';
    }
    final raw = (masjid['rekening_infaq'] ?? '').toString();
    final idxAn = raw.indexOf(' a.n.');
    if (idxAn != -1) {
      return raw.substring(idxAn + 1).trim();
    }
    return '';
  }
}
