import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';
import '../../utils/formatters.dart';
import '../../utils/app_theme.dart';
import 'keuangan_screen.dart';
import 'waktu_sholat_screen.dart';
import 'kajian_screen.dart';
import 'acara_screen.dart';
import 'proyek_screen.dart';
import 'donasi_screen.dart';
import 'jamaah_screen.dart';
import 'banner_screen.dart';
import 'laporan_screen.dart';
import 'tv_remote_screen.dart';
import 'user_management_screen.dart';

class MobileHomeScreen extends StatefulWidget {
  final VoidCallback onLogout;

  const MobileHomeScreen({super.key, required this.onLogout});

  @override
  State<MobileHomeScreen> createState() => _MobileHomeScreenState();
}

class _MobileHomeScreenState extends State<MobileHomeScreen> {
  bool _loading = true;
  Map<String, dynamic> _tvState = {};

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() => _loading = true);
    try {
      await ApiService.refreshCurrentUser();
      final res = await ApiService.getTvState(isTvClient: false);
      if (!mounted) return;
      setState(() => _tvState = res);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openScreen(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _loadDashboard();
  }

  void _showChangePasswordDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _ChangePasswordDialog(
        onSuccess: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Password berhasil diperbarui!'),
              backgroundColor: AppTheme.primary,
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
      ),
    );
  }

  void _confirmResetDataBerjalan() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _ResetDataBerjalanDialog(
        onResetSuccess: () async {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Data berjalan berhasil dikosongkan dan di-reset!'),
              backgroundColor: AppTheme.success,
              behavior: SnackBarBehavior.floating,
            ),
          );
          await _loadDashboard();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final masjid = (_tvState['masjid'] as Map<String, dynamic>?) ?? {};
    final sholat = (_tvState['waktu_sholat'] as Map<String, dynamic>?) ?? {};
    final jadwal = (sholat['jadwal'] as Map<String, dynamic>?) ?? {};
    final keuangan = (_tvState['keuangan'] as Map<String, dynamic>?) ?? {};
    final nextPrayer = AppFormatters.getNextPrayer(jadwal);
    final user = ApiService.currentUser;

    final allModules = [
      {
        'key': 'keuangan',
        'title': 'Keuangan',
        'subtitle': 'Buku Kas & Infaq',
        'icon': Icons.account_balance_wallet_rounded,
        'color': const Color(0xFF059669),
        'bg': const Color(0xFFECFDF5),
        'page': const KeuanganScreen(),
      },
      {
        'key': 'waktu_sholat',
        'title': 'Waktu Sholat',
        'subtitle': 'Hisab & Iqomah TV',
        'icon': Icons.access_time_filled_rounded,
        'color': const Color(0xFFD97706),
        'bg': const Color(0xFFFFFBEB),
        'page': const WaktuSholatScreen(),
      },
      {
        'key': 'kajian',
        'title': 'Kajian',
        'subtitle': 'Jadwal & Pemateri',
        'icon': Icons.menu_book_rounded,
        'color': const Color(0xFF2563EB),
        'bg': const Color(0xFFEFF6FF),
        'page': const KajianScreen(),
      },
      {
        'key': 'acara',
        'title': 'Agenda Acara',
        'subtitle': 'PHBI & Kegiatan',
        'icon': Icons.event_available_rounded,
        'color': const Color(0xFF7C3AED),
        'bg': const Color(0xFFF5F3FF),
        'page': const AcaraScreen(),
      },
      {
        'key': 'proyek',
        'title': 'Proyek',
        'subtitle': 'Pembangunan & Wakaf',
        'icon': Icons.engineering_rounded,
        'color': const Color(0xFFEA580C),
        'bg': const Color(0xFFFFF7ED),
        'page': const ProyekScreen(),
      },
      {
        'key': 'donasi',
        'title': 'Galang Dana',
        'subtitle': 'Donasi & Bantuan Sosial',
        'icon': Icons.volunteer_activism_rounded,
        'color': const Color(0xFFE11D48),
        'bg': const Color(0xFFFFF1F2),
        'page': const DonasiScreen(),
      },
      {
        'key': 'jamaah',
        'title': 'Data Jamaah',
        'subtitle': 'Mustahik & Warga',
        'icon': Icons.groups_rounded,
        'color': const Color(0xFF4F46E5),
        'bg': const Color(0xFFEEF2FF),
        'page': const JamaahScreen(),
      },
      {
        'key': 'banner',
        'title': 'Banner TV',
        'subtitle': 'Poster & Gambar Info',
        'icon': Icons.wallpaper_rounded,
        'color': const Color(0xFF0284C7),
        'bg': const Color(0xFFF0F9FF),
        'page': const BannerScreen(),
      },
      {
        'key': 'laporan',
        'title': 'Laporan',
        'subtitle': 'Rekap Arus Kas',
        'icon': Icons.pie_chart_rounded,
        'color': const Color(0xFF0D9488),
        'bg': const Color(0xFFF0FDFA),
        'page': const LaporanScreen(),
      },
      if (ApiService.isSuperAdmin || ApiService.can('users'))
        {
          'key': 'users',
          'title': 'Pengguna & Hak Akses',
          'subtitle': 'Kelola Akun & Peran',
          'icon': Icons.admin_panel_settings_rounded,
          'color': const Color(0xFFB91C1C),
          'bg': const Color(0xFFFEF2F2),
          'page': const UserManagementScreen(),
        },
    ];

    final modules = allModules
        .where((m) => m['key'] == 'users' || ApiService.hasPermission(m['key'].toString()))
        .toList();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            const SizedBox(width: 16),
            Image.asset(
              'assets/images/logo.png',
              height: 40,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (masjid['nama_masjid'] ?? 'Masjid Al-Falah')
                        .toString()
                        .replaceAll("Jami' ", ''),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.2),
                  ),
                  Text(
                    '${user?['nama'] ?? 'Admin'} • ${(user?['role'] ?? 'admin').toString().toUpperCase()}',
                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (ApiService.isStrictSuperAdmin)
            IconButton(
              tooltip: 'Reset Data Berjalan (Super Admin)',
              icon: const Icon(Icons.restart_alt_rounded, color: Colors.amberAccent),
              onPressed: _confirmResetDataBerjalan,
            ),
          IconButton(
            tooltip: 'Ganti Password',
            icon: const Icon(Icons.key_rounded),
            onPressed: _showChangePasswordDialog,
          ),
          IconButton(
            tooltip: 'Keluar (Logout)',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Keluar Aplikasi?'),
                  content: const Text('Apakah Anda yakin ingin logout dari sesi pengurus?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('Logout'),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                await ApiService.logout();
                widget.onLogout();
              }
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadDashboard,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                children: [
                  // Modern Banner Waktu Sholat & Saldo Kas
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
                            Text(
                              '${sholat['hari'] ?? ''}, ${sholat['hijriah'] ?? ''}',
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD97706),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                (sholat['mode'] ?? 'otomatis').toString().toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Menuju ${nextPrayer['nama']} (${nextPrayer['waktu']})',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(Icons.timer_outlined, size: 14, color: Color(0xFFFDE68A)),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Hitung mundur: ${nextPrayer['countdown']}',
                                      style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text(
                                  'Saldo Kas',
                                  style: TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  AppFormatters.rupiah(keuangan['saldo_akhir']),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Remote Control TV Card
                  if (ApiService.hasPermission('tv_remote')) ...[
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
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => _openScreen(const TvRemoteScreen()),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppTheme.accent.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(Icons.settings_remote_rounded, color: AppTheme.accentLight, size: 26),
                                ),
                                const SizedBox(width: 14),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Remote Smart TV Masjid',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                      ),
                                      SizedBox(height: 3),
                                      Text(
                                        'Kontrol slide, pemicu iqomah & running text',
                                        style: TextStyle(color: Colors.white70, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white70, size: 14),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Modul Manajemen Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Modul Manajemen Masjid',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                      ),
                      Text(
                        '${modules.length} Modul Aktif',
                        style: const TextStyle(fontSize: 12, color: AppTheme.textMuted, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Modern Grid 6 Modul Utama
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: modules.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.38,
                    ),
                    itemBuilder: (ctx, i) {
                      final m = modules[i];
                      final color = m['color'] as Color;
                      final bg = m['bg'] as Color;
                      return Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppTheme.cardBorder),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(18),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => _openScreen(m['page'] as Widget),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: bg,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Icon(m['icon'] as IconData, color: color, size: 22),
                                      ),
                                      const Icon(Icons.arrow_outward_rounded, size: 16, color: AppTheme.textMuted),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m['title'].toString(),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        m['subtitle'].toString(),
                                        style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  final VoidCallback onSuccess;

  const _ChangePasswordDialog({required this.onSuccess});

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _oldPassController;
  late final TextEditingController _newPassController;
  late final TextEditingController _confirmPassController;

  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _oldPassController = TextEditingController();
    _newPassController = TextEditingController();
    _confirmPassController = TextEditingController();
  }

  @override
  void dispose() {
    _oldPassController.dispose();
    _newPassController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    final nav = Navigator.of(context);
    try {
      await ApiService.changePassword(
        oldPassword: _oldPassController.text.trim(),
        newPassword: _newPassController.text.trim(),
        confirmPassword: _confirmPassController.text.trim(),
      );
      if (!mounted) return;
      nav.pop();
      widget.onSuccess();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.lock_reset_rounded, color: AppTheme.primary),
          SizedBox(width: 8),
          Text('Ganti Password', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Masukkan password lama dan tentukan password baru yang aman.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.danger.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.danger.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline_rounded, size: 18, color: AppTheme.danger),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(fontSize: 12, color: AppTheme.danger),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                TextFormField(
                  controller: _oldPassController,
                  obscureText: _obscureOld,
                  decoration: InputDecoration(
                    labelText: 'Password Lama',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(_obscureOld ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscureOld = !_obscureOld),
                    ),
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Password lama wajib diisi';
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _newPassController,
                  obscureText: _obscureNew,
                  decoration: InputDecoration(
                    labelText: 'Password Baru',
                    prefixIcon: const Icon(Icons.key_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(_obscureNew ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscureNew = !_obscureNew),
                    ),
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Password baru wajib diisi';
                    if (v.length < 6) return 'Password minimal 6 karakter';
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _confirmPassController,
                  obscureText: _obscureConfirm,
                  decoration: InputDecoration(
                    labelText: 'Konfirmasi Password Baru',
                    prefixIcon: const Icon(Icons.check_circle_outline_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(_obscureConfirm ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                    ),
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Konfirmasi password wajib diisi';
                    if (v != _newPassController.text) return 'Password baru tidak cocok';
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton.icon(
          icon: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.save_rounded, size: 18),
          label: Text(_submitting ? 'Menyimpan...' : 'Simpan Password'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primary,
            foregroundColor: Colors.white,
          ),
          onPressed: _submitting ? null : _submit,
        ),
      ],
    );
  }
}

class _ResetDataBerjalanDialog extends StatefulWidget {
  final Future<void> Function() onResetSuccess;

  const _ResetDataBerjalanDialog({required this.onResetSuccess});

  @override
  State<_ResetDataBerjalanDialog> createState() => _ResetDataBerjalanDialogState();
}

class _ResetDataBerjalanDialogState extends State<_ResetDataBerjalanDialog> {
  late final TextEditingController _confirmCtrl;
  bool _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _confirmCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_confirmCtrl.text.trim().toUpperCase() != 'RESET') {
      setState(() {
        _errorText = 'Ketik "RESET" dengan tepat untuk konfirmasi';
      });
      return;
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });

    final nav = Navigator.of(context);
    try {
      await ApiService.resetDataBerjalan();
      if (!mounted) return;
      nav.pop();
      await widget.onResetSuccess();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorText = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: AppTheme.danger, size: 28),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Reset Data Berjalan',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.danger),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.danger.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.danger.withValues(alpha: 0.2)),
              ),
              child: const Text(
                'PERHATIAN: Modul ini KHUSUS SUPER ADMIN!\n\n'
                'Tindakan ini akan mengosongkan seluruh data berjalan (transaksi keuangan, proyek, donasi, kajian, acara, banner TV, dan data jamaah) hingga bersih.\n\n'
                'Data akun pengguna, hak akses peran, profil masjid, dan master kategori tidak akan terhapus.',
                style: TextStyle(fontSize: 12, color: AppTheme.danger, height: 1.4),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Ketik kata "RESET" di bawah ini untuk konfirmasi:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _confirmCtrl,
              decoration: InputDecoration(
                hintText: 'RESET',
                errorText: _errorText,
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
              textCapitalization: TextCapitalization.characters,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.danger,
            foregroundColor: Colors.white,
          ),
          icon: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.restart_alt_rounded, size: 18),
          label: Text(_submitting ? 'Mereset Data...' : 'Reset Sekarang'),
          onPressed: _submitting ? null : _submit,
        ),
      ],
    );
  }
}
