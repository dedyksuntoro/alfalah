import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';

class TvPairingScreen extends StatefulWidget {
  final VoidCallback? onPaired;

  const TvPairingScreen({super.key, this.onPaired});

  @override
  State<TvPairingScreen> createState() => _TvPairingScreenState();
}

class _TvPairingScreenState extends State<TvPairingScreen> with SingleTickerProviderStateMixin {
  String? _pairingCode;
  bool _loading = true;
  String? _errorMessage;
  bool _isSuccess = false;
  Timer? _checkTimer;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _generatePairingCode();
  }

  @override
  void dispose() {
    _checkTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _generatePairingCode() async {
    _checkTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final res = await ApiService.requestTvPairing(
        deviceName: 'Smart TV Masjid Al-Falah',
      );
      if (!mounted) return;
      final code = res['pairing_code']?.toString() ?? '';
      setState(() {
        _pairingCode = code;
        _loading = false;
      });

      // Mulai polling backend setiap 3 detik untuk mengecek apakah pengurus sudah approve
      _startPolling(code);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _startPolling(String code) {
    _checkTimer?.cancel();
    _checkTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      try {
        final res = await ApiService.checkTvPairing(code);
        if (!mounted) return;

        if (res['is_paired'] == true && res['device_token'] != null) {
          _checkTimer?.cancel();
          final token = res['device_token'].toString();
          await ApiService.setTvDeviceToken(token);

          setState(() => _isSuccess = true);

          await Future.delayed(const Duration(milliseconds: 1200));
          if (!mounted) return;
          if (widget.onPaired != null) {
            widget.onPaired!();
          }
        }
      } catch (_) {
        // Polling retry
      }
    });
  }

  String _formatCode(String? code) {
    if (code == null || code.length != 6) return code ?? '------';
    return '${code.substring(0, 3)}  ${code.substring(3, 6)}';
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isLandscape = screenSize.width > screenSize.height;

    return Scaffold(
      backgroundColor: const Color(0xFF071410),
      body: Stack(
        children: [
          // Background Gradient & Glow Islami
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.0, -0.2),
                  radius: 1.2,
                  colors: [
                    Color(0xFF0F382A),
                    Color(0xFF092018),
                    Color(0xFF05110D),
                  ],
                ),
              ),
            ),
          ),

          // Motif Ornamen Halus
          Positioned(
            top: -100,
            right: -100,
            child: Opacity(
              opacity: 0.08,
              child: Container(
                width: 450,
                height: 450,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF10B981), width: 40),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -150,
            left: -150,
            child: Opacity(
              opacity: 0.06,
              child: Container(
                width: 500,
                height: 500,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFBBF24), width: 50),
                ),
              ),
            ),
          ),

          // Konten Utama
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isLandscape ? 980 : 820),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header Masjid Al-Falah dengan Icon/Logo Aplikasi
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset(
                          'assets/images/logo.png',
                          height: isLandscape ? 64 : 48,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(width: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MASJID AL-FALAH',
                              style: TextStyle(
                                color: Colors.amber.shade200,
                                fontSize: isLandscape ? 28 : 22,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 3,
                              ),
                            ),
                            Text(
                              'SISTEM INFORMASI DIGITAL & JADWAL SHOLAT',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: isLandscape ? 12 : 10,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 2,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),

                    // Kotak Pairing Glassmorphism
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      padding: EdgeInsets.symmetric(
                        horizontal: isLandscape ? 36 : 24,
                        vertical: isLandscape ? 32 : 28,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: _isSuccess
                              ? const Color(0xFF10B981)
                              : Colors.white.withValues(alpha: 0.12),
                          width: _isSuccess ? 2.5 : 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.5),
                            blurRadius: 30,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: _isSuccess
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: Color(0xFF10B981),
                                  size: 72,
                                ),
                                const SizedBox(height: 20),
                                const Text(
                                  'Smart TV Berhasil Terhubung!',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Menyiapkan tampilan informasi masjid...',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.7),
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFBBF24).withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: const Color(0xFFFBBF24).withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.security_rounded,
                                            size: 16,
                                            color: Color(0xFFFBBF24),
                                          ),
                                          SizedBox(width: 6),
                                          Text(
                                            'OTORISASI PERANGKAT BARU',
                                            style: TextStyle(
                                              color: Color(0xFFFBBF24),
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 1.2,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Hubungkan Layar Smart TV',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Layar ini memerlukan otorisasi dari pengurus DKM Al-Falah sebelum menampilkan data.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.7),
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 28),

                                if (_loading)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 36),
                                    child: CircularProgressIndicator(
                                      color: Color(0xFF10B981),
                                    ),
                                  )
                                else if (_errorMessage != null)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 20),
                                    child: Column(
                                      children: [
                                        Icon(
                                          Icons.cloud_off_rounded,
                                          size: 48,
                                          color: Colors.red.shade300,
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          _errorMessage!,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        ElevatedButton.icon(
                                          onPressed: _generatePairingCode,
                                          icon: const Icon(Icons.refresh_rounded),
                                          label: const Text('Coba Lagi'),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF059669),
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 24,
                                              vertical: 12,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else if (isLandscape) ...[
                                  // Tata Letak Kiri (Kode) & Kanan (Tutorial) untuk Layar TV Landscape
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      // KOLOM KIRI: Kotak Kode & Status
                                      Expanded(
                                        flex: 5,
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 28,
                                                vertical: 20,
                                              ),
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    const Color(0xFF062A1F),
                                                    const Color(0xFF0B3B2B).withValues(alpha: 0.9),
                                                  ],
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                ),
                                                borderRadius: BorderRadius.circular(20),
                                                border: Border.all(
                                                  color: const Color(0xFF10B981).withValues(alpha: 0.6),
                                                  width: 1.5,
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: const Color(0xFF10B981).withValues(alpha: 0.2),
                                                    blurRadius: 20,
                                                  ),
                                                ],
                                              ),
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  _formatCode(_pairingCode),
                                                  style: TextStyle(
                                                    color: Colors.amber.shade300,
                                                    fontSize: 50,
                                                    fontWeight: FontWeight.w900,
                                                    letterSpacing: 8,
                                                    fontFamily: 'monospace',
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 14),

                                            // Status Polling Pulsing
                                            FadeTransition(
                                              opacity: Tween(begin: 0.4, end: 1.0).animate(_pulseController),
                                              child: Row(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  Container(
                                                    width: 8,
                                                    height: 8,
                                                    decoration: const BoxDecoration(
                                                      color: Color(0xFF10B981),
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  const Flexible(
                                                    child: Text(
                                                      'Menunggu persetujuan pengurus...',
                                                      style: TextStyle(
                                                        color: Colors.white70,
                                                        fontSize: 13,
                                                        fontWeight: FontWeight.w500,
                                                      ),
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(height: 8),

                                            // Tombol Minta Kode Baru
                                            TextButton.icon(
                                              onPressed: _generatePairingCode,
                                              icon: const Icon(Icons.refresh_rounded, size: 16, color: Colors.white54),
                                              label: const Text(
                                                'Minta Kode Baru',
                                                style: TextStyle(color: Colors.white54, fontSize: 13),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Divider Vertikal Pemisah Kiri & Kanan
                                      Container(
                                        height: 180,
                                        width: 1,
                                        margin: const EdgeInsets.symmetric(horizontal: 24),
                                        color: Colors.white.withValues(alpha: 0.12),
                                      ),

                                      // KOLOM KANAN: Tutorial Cara Sambung
                                      Expanded(
                                        flex: 5,
                                        child: Container(
                                          padding: const EdgeInsets.all(20),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(alpha: 0.04),
                                            borderRadius: BorderRadius.circular(18),
                                            border: Border.all(
                                              color: Colors.white.withValues(alpha: 0.08),
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.touch_app_rounded,
                                                    size: 18,
                                                    color: Colors.amber.shade300,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    'CARA MENGHUBUNGKAN :',
                                                    style: TextStyle(
                                                      color: Colors.amber.shade300,
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.bold,
                                                      letterSpacing: 1,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 12),
                                              _buildStepItem(
                                                step: '1',
                                                text: 'Buka aplikasi Masjid Al-Falah di smartphone Pengurus DKM.',
                                              ),
                                              _buildStepItem(
                                                step: '2',
                                                text: 'Buka menu "Remote Smart TV" dari Beranda.',
                                              ),
                                              _buildStepItem(
                                                step: '3',
                                                text: 'Pilih "Hubungkan TV Baru", lalu masukkan 6 digit kode di samping kiri.',
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ] else ...[
                                  // Fallback layout vertikal (jika dibuka di perangkat potret)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 32,
                                      vertical: 18,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          const Color(0xFF062A1F),
                                          const Color(0xFF0B3B2B).withValues(alpha: 0.9),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: const Color(0xFF10B981).withValues(alpha: 0.6),
                                        width: 1.5,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF10B981).withValues(alpha: 0.2),
                                          blurRadius: 20,
                                        ),
                                      ],
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        _formatCode(_pairingCode),
                                        style: TextStyle(
                                          color: Colors.amber.shade300,
                                          fontSize: 40,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 8,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),

                                  FadeTransition(
                                    opacity: Tween(begin: 0.4, end: 1.0).animate(_pulseController),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF10B981),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Flexible(
                                          child: Text(
                                            'Menunggu persetujuan pengurus di smartphone...',
                                            style: TextStyle(
                                              color: Colors.white70,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 24),

                                  Container(
                                    padding: const EdgeInsets.all(18),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.04),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.08),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.touch_app_rounded,
                                              size: 18,
                                              color: Colors.amber.shade300,
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              'CARA MENGHUBUNGKAN :',
                                              style: TextStyle(
                                                color: Colors.amber.shade300,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                letterSpacing: 1,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        _buildStepItem(
                                          step: '1',
                                          text: 'Buka aplikasi Masjid Al-Falah di smartphone Pengurus DKM.',
                                        ),
                                        _buildStepItem(
                                          step: '2',
                                          text: 'Buka menu "Remote Smart TV" dari Beranda.',
                                        ),
                                        _buildStepItem(
                                          step: '3',
                                          text: 'Pilih "Hubungkan TV Baru", lalu masukkan 6 digit kode di atas.',
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),

                                  TextButton.icon(
                                    onPressed: _generatePairingCode,
                                    icon: const Icon(Icons.refresh_rounded, size: 16, color: Colors.white54),
                                    label: const Text(
                                      'Minta Kode Baru',
                                      style: TextStyle(color: Colors.white54, fontSize: 13),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepItem({required String step, required String text}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.2),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.5)),
            ),
            child: Text(
              step,
              style: const TextStyle(
                color: Color(0xFF10B981),
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 13,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

