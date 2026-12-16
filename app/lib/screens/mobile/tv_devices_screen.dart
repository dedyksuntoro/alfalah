import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';
import '../../utils/app_theme.dart';

class TvDevicesScreen extends StatefulWidget {
  final bool autoOpenPairingDialog;

  const TvDevicesScreen({super.key, this.autoOpenPairingDialog = false});

  @override
  State<TvDevicesScreen> createState() => _TvDevicesScreenState();
}

class _TvDevicesScreenState extends State<TvDevicesScreen> {
  bool _loading = true;
  List<dynamic> _devices = [];

  @override
  void initState() {
    super.initState();
    _loadDevices();
    if (widget.autoOpenPairingDialog) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (ApiService.can('tv_remote', action: 'update')) {
          _showPairingDialog();
        }
      });
    }
  }

  Future<void> _loadDevices() async {
    setState(() => _loading = true);
    try {
      final list = await ApiService.getTvDevices();
      if (!mounted) return;
      setState(() => _devices = list);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat daftar perangkat TV: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showPairingDialog() {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController(text: 'Smart TV Layar Utama');
    bool submitting = false;

    showDialog(
      context: context,
      barrierDismissible: !submitting,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.add_to_home_screen_rounded, color: AppTheme.primary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Hubungkan Layar TV',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Masukkan 6 digit kode pairing yang tampil di layar Smart TV masjid.',
                      style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: codeCtrl,
                      keyboardType: TextInputType.text,
                      textCapitalization: TextCapitalization.characters,
                      textAlign: TextAlign.center,
                      maxLength: 6,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 8,
                        fontFamily: 'monospace',
                        color: AppTheme.primary,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: '000000',
                        hintStyle: TextStyle(
                          fontSize: 26,
                          letterSpacing: 8,
                          color: Colors.grey.shade400,
                        ),
                        filled: true,
                        fillColor: AppTheme.primary.withValues(alpha: 0.05),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Nama / Lokasi Layar TV :',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        hintText: 'Contoh: TV Ruang Sholat / TV Selasar',
                        prefixIcon: const Icon(Icons.tv_rounded, size: 20),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: submitting ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: submitting
                      ? null
                      : () async {
                          final code = codeCtrl.text.trim().replaceAll(' ', '');
                          if (code.length < 6) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Masukkan 6 digit kode dengan lengkap.')),
                            );
                            return;
                          }
                          setDialogState(() => submitting = true);
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            await ApiService.approveTvPairing(
                              code,
                              deviceName: nameCtrl.text.trim(),
                            );
                            if (!dialogCtx.mounted) return;
                            Navigator.pop(dialogCtx);
                            messenger.showSnackBar(
                              const SnackBar(
                                backgroundColor: AppTheme.primary,
                                content: Text('Layar Smart TV berhasil dihubungkan!'),
                              ),
                            );
                            _loadDevices();
                          } catch (e) {
                            setDialogState(() => submitting = false);
                            if (!mounted) return;
                            messenger.showSnackBar(
                              SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                            );
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Hubungkan'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _confirmRevokeDevice(Map<String, dynamic> device) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Cabut Akses TV Masjid?'),
          content: Text(
            'Apakah Anda yakin ingin mencabut izin untuk "${device['device_name']}"?\n\n'
            'Layar TV tersebut akan otomatis berhenti menampilkan informasi masjid dan kembali ke layar pairing.',
            style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await ApiService.revokeTvDevice(int.parse(device['id'].toString()));
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Akses TV berhasil dicabut.')),
                  );
                  _loadDevices();
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Gagal mencabut akses: $e')),
                  );
                }
              },
              child: const Text('Cabut Akses'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('Layar TV Terdaftar'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Segarkan Daftar TV',
            onPressed: _loadDevices,
          ),
        ],
      ),
      floatingActionButton: ApiService.can('tv_remote', action: 'update')
          ? FloatingActionButton.extended(
              onPressed: _showPairingDialog,
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_to_home_screen_rounded),
              label: const Text('Hubungkan TV Baru'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadDevices,
              child: _devices.isEmpty ? _buildEmptyState() : _buildDeviceList(),
            ),
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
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
          'Belum Ada Layar TV Terdaftar',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Buka aplikasi di Smart TV masjid Al-Falah Anda. Layar TV akan menampilkan 6 digit kode sambung. Masukkan kode tersebut di aplikasi ini untuk menghubungkan.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: AppTheme.textSecondary,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 28),
        if (ApiService.can('tv_remote', action: 'update'))
          Center(
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _showPairingDialog,
              icon: const Icon(Icons.add_to_home_screen_rounded),
              label: const Text(
                'Hubungkan Layar TV Sekarang',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDeviceList() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.primary.withValues(alpha: 0.15)),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, color: AppTheme.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Total terdaftar: ${_devices.length} perangkat Smart TV masjid. TV yang aktif akan merespon perintah remote secara seketika.',
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary, height: 1.3),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ..._devices.map((item) {
          final d = item as Map<String, dynamic>;
          final bool deviceOnline = d['is_online'] == true;
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: (deviceOnline ? AppTheme.success : Colors.grey).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.connected_tv_rounded,
                    color: deviceOnline ? AppTheme.success : Colors.grey.shade600,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              d['device_name']?.toString() ?? 'Smart TV Masjid',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: AppTheme.textPrimary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: (deviceOnline ? AppTheme.success : Colors.grey).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: deviceOnline ? AppTheme.success : Colors.grey,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  deviceOnline ? 'Online' : 'Standby',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: deviceOnline ? AppTheme.success : Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Kode Pairing: ${d['pairing_code']}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'monospace',
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (d['paired_by_nama'] != null)
                        Text(
                          'Dihubungkan oleh: ${d['paired_by_nama']}',
                          style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                        ),
                      if (d['paired_at'] != null)
                        Text(
                          'Waktu sambung: ${d['paired_at']}',
                          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                        ),
                      if (d['ip_address'] != null && d['ip_address'].toString().isNotEmpty)
                        Text(
                          'IP: ${d['ip_address']}',
                          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                        ),
                    ],
                  ),
                ),
                if (ApiService.can('tv_remote', action: 'update'))
                  IconButton(
                    icon: const Icon(Icons.link_off_rounded, color: Colors.red, size: 22),
                    tooltip: 'Cabut Otorisasi TV',
                    onPressed: () => _confirmRevokeDevice(d),
                  ),
              ],
            ),
          );
        }),
        const SizedBox(height: 60),
      ],
    );
  }
}

