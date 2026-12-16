import 'package:material_ui/material_ui.dart';
import '../../services/api_service.dart';
import '../../utils/app_theme.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _loading = true;
  List<dynamic> _users = [];
  List<dynamic> _roles = [];

  List<dynamic> get _displayedUsers {
    if (ApiService.isDeveloper) return _users;
    return _users.where((u) {
      final roleId = u['role_id'];
      final username = (u['username'] ?? '').toString().toLowerCase();
      final roleName =
          (u['role_name'] ?? u['role'] ?? '').toString().toLowerCase();
      return roleId != 1 &&
          username != 'superadmin' &&
          !roleName.contains('super');
    }).toList();
  }

  List<dynamic> get _displayedRoles {
    if (ApiService.isDeveloper) return _roles;
    return _roles.where((r) {
      final roleId = r['id'];
      final roleName = (r['nama_role'] ?? '').toString().toLowerCase();
      return roleId != 1 && !roleName.contains('super');
    }).toList();
  }

  static const List<Map<String, dynamic>> _modulesConfig = [
    {
      'key': 'keuangan',
      'label': 'Keuangan & Kas',
      'icon': Icons.account_balance_wallet_rounded,
      'color': Color(0xFF10B981),
      'actions': [
        {'key': 'read', 'label': 'Lihat / Baca'},
        {'key': 'create', 'label': 'Tambah Data'},
        {'key': 'update', 'label': 'Ubah / Edit'},
        {'key': 'delete', 'label': 'Hapus Data'},
      ],
    },
    {
      'key': 'proyek',
      'label': 'Proyek Pembangunan',
      'icon': Icons.engineering_rounded,
      'color': Color(0xFFD97706),
      'actions': [
        {'key': 'read', 'label': 'Lihat / Baca'},
        {'key': 'create', 'label': 'Tambah Data'},
        {'key': 'update', 'label': 'Ubah / Edit'},
        {'key': 'delete', 'label': 'Hapus Data'},
      ],
    },
    {
      'key': 'donasi',
      'label': 'Galang Dana & Donasi',
      'icon': Icons.volunteer_activism_rounded,
      'color': Color(0xFFE11D48),
      'actions': [
        {'key': 'read', 'label': 'Lihat / Baca'},
        {'key': 'create', 'label': 'Tambah Data'},
        {'key': 'update', 'label': 'Ubah / Salurkan'},
        {'key': 'delete', 'label': 'Hapus Data'},
      ],
    },
    {
      'key': 'kajian',
      'label': 'Jadwal Kajian',
      'icon': Icons.menu_book_rounded,
      'color': Color(0xFF3B82F6),
      'actions': [
        {'key': 'read', 'label': 'Lihat / Baca'},
        {'key': 'create', 'label': 'Tambah Data'},
        {'key': 'update', 'label': 'Ubah / Edit'},
        {'key': 'delete', 'label': 'Hapus Data'},
      ],
    },
    {
      'key': 'acara',
      'label': 'Agenda & Acara',
      'icon': Icons.event_available_rounded,
      'color': Color(0xFF8B5CF6),
      'actions': [
        {'key': 'read', 'label': 'Lihat / Baca'},
        {'key': 'create', 'label': 'Tambah Data'},
        {'key': 'update', 'label': 'Ubah / Edit'},
        {'key': 'delete', 'label': 'Hapus Data'},
      ],
    },
    {
      'key': 'jamaah',
      'label': 'Data Jamaah',
      'icon': Icons.groups_rounded,
      'color': Color(0xFF4F46E5),
      'actions': [
        {'key': 'read', 'label': 'Lihat / Baca'},
        {'key': 'create', 'label': 'Tambah Data'},
        {'key': 'update', 'label': 'Ubah / Edit'},
        {'key': 'delete', 'label': 'Hapus Data'},
      ],
    },
    {
      'key': 'banner',
      'label': 'Banner & Gambar TV',
      'icon': Icons.photo_library_rounded,
      'color': Color(0xFF0284C7),
      'actions': [
        {'key': 'read', 'label': 'Lihat / Baca'},
        {'key': 'create', 'label': 'Upload Banner'},
        {'key': 'update', 'label': 'Ubah / Edit'},
        {'key': 'delete', 'label': 'Hapus Banner'},
      ],
    },
    {
      'key': 'waktu_sholat',
      'label': 'Waktu Sholat & Iqomah',
      'icon': Icons.access_time_rounded,
      'color': Color(0xFF0D9488),
      'actions': [
        {'key': 'read', 'label': 'Lihat Jadwal'},
        {'key': 'update', 'label': 'Ubah / Koreksi'},
      ],
    },
    {
      'key': 'tv_remote',
      'label': 'Remote Control TV',
      'icon': Icons.tv_rounded,
      'color': Color(0xFF6366F1),
      'actions': [
        {'key': 'read', 'label': 'Lihat Status'},
        {'key': 'update', 'label': 'Ubah / Kontrol'},
      ],
    },
    {
      'key': 'laporan',
      'label': 'Laporan & Rekapitulasi',
      'icon': Icons.assessment_rounded,
      'color': Color(0xFF475569),
      'actions': [
        {'key': 'read', 'label': 'Lihat / Unduh'},
      ],
    },
    {
      'key': 'users',
      'label': 'Pengguna & Hak Akses',
      'icon': Icons.admin_panel_settings_rounded,
      'color': Color(0xFFB91C1C),
      'actions': [
        {'key': 'read', 'label': 'Lihat Pengguna'},
        {'key': 'create', 'label': 'Tambah Pengguna'},
        {'key': 'update', 'label': 'Ubah Pengguna'},
        {'key': 'delete', 'label': 'Hapus Pengguna'},
      ],
    },
  ];

  static Set<String> _normalizePermissions(dynamic raw) {
    final Set<String> result = {};
    if (raw is List) {
      for (final p in raw) {
        final str = p.toString();
        if (str.contains(':')) {
          result.add(str);
        } else {
          // Data modul penuh lama => pecah ke semua aksi yang tersedia
          final mod = _modulesConfig.firstWhere(
            (m) => m['key'] == str,
            orElse: () => {},
          );
          if (mod.isNotEmpty && mod['actions'] is List) {
            for (final act in (mod['actions'] as List)) {
              result.add('$str:${act['key']}');
            }
          } else {
            result.add('$str:read');
          }
        }
      }
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadAllData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.getUsers(),
        ApiService.getRoles(),
      ]);
      if (!mounted) return;
      setState(() {
        _users = results[0];
        _roles = results[1];
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat data pengguna & peran: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ==========================================
  // BOTTOM SHEET PILIH PERAN (POPUP DENGAN PENCARIAN)
  // ==========================================
  Future<int?> _showPilihRoleBottomSheet(
    BuildContext parentCtx,
    int? currentRoleId,
    List<dynamic> roles,
  ) async {
    String searchQuery = '';
    final searchCtrl = TextEditingController();

    return await showModalBottomSheet<int>(
      context: parentCtx,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = roles.where((r) {
            if (searchQuery.trim().isEmpty) return true;
            final q = searchQuery.toLowerCase().trim();
            final name = (r['nama_role'] ?? '').toString().toLowerCase();
            final desc = (r['deskripsi'] ?? '').toString().toLowerCase();
            return name.contains(q) || desc.contains(q);
          }).toList();

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.72,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              bottom: MediaQuery.of(ctx).padding.bottom + 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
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
                            'Pilih Peran Pengurus',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Hak akses modul mengikuti peran yang dipilih',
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
                const SizedBox(height: 12),

                // Input Pencarian Peran
                TextField(
                  controller: searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Cari nama peran atau tugas...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              setSheetState(() {
                                searchCtrl.clear();
                                searchQuery = '';
                              });
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                  onChanged: (v) => setSheetState(() => searchQuery = v),
                ),
                const SizedBox(height: 10),

                // Daftar Pilihan Peran
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.search_off_rounded,
                                    size: 40, color: AppTheme.textMuted),
                                const SizedBox(height: 8),
                                Text(
                                  'Peran "$searchQuery" tidak ditemukan',
                                  style: const TextStyle(
                                      color: AppTheme.textMuted, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Material(
                          color: Colors.transparent,
                          child: ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const Divider(
                                height: 1, color: AppTheme.cardBorder),
                            itemBuilder: (ctx, i) {
                            final r = filtered[i] as Map<String, dynamic>;
                            final rId = int.parse(r['id'].toString());
                            final rNama = r['nama_role']?.toString() ?? '-';
                            final deskripsi = r['deskripsi']?.toString();
                            final isSys = r['is_system'].toString() == '1';
                            final isDev = rId == 1;
                            final isSelected = currentRoleId == rId;

                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 4),
                              leading: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppTheme.primary.withValues(alpha: 0.15)
                                      : (isSys
                                          ? AppTheme.primaryBg
                                          : const Color(0xFF6366F1)
                                              .withValues(alpha: 0.1)),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isDev
                                      ? Icons.stars_rounded
                                      : (isSys
                                          ? Icons.shield_rounded
                                          : Icons.admin_panel_settings_rounded),
                                  color: isSelected
                                      ? AppTheme.primary
                                      : (isSys
                                          ? AppTheme.primary
                                          : const Color(0xFF6366F1)),
                                  size: 20,
                                ),
                              ),
                              title: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      rNama,
                                      style: TextStyle(
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.w600,
                                        fontSize: 14,
                                        color: isSelected
                                            ? AppTheme.primary
                                            : AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  if (isDev)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text('Developer',
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: Color(0xFF92400E),
                                              fontWeight: FontWeight.bold)),
                                    )
                                  else if (isSys)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade100,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text('Sistem',
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: AppTheme.textMuted,
                                              fontWeight: FontWeight.w600)),
                                    ),
                                ],
                              ),
                              subtitle:
                                  deskripsi != null && deskripsi.isNotEmpty
                                      ? Text(
                                          deskripsi,
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.textSecondary),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        )
                                      : null,
                              trailing: isSelected
                                  ? const Icon(Icons.check_circle_rounded,
                                      color: AppTheme.primary, size: 22)
                                  : const Icon(
                                      Icons.radio_button_unchecked_rounded,
                                      color: AppTheme.textMuted,
                                      size: 20),
                              onTap: () => Navigator.pop(ctx, rId),
                            );
                          },
                        ),
                      ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ==========================================
  // FORM MODAL PENGGUNA (TAMBAH / EDIT)
  // ==========================================
  Future<void> _showUserForm({Map<String, dynamic>? item}) async {
    final isEdit = item != null;
    final namaCtrl =
        TextEditingController(text: item?['nama']?.toString() ?? '');
    final usernameCtrl =
        TextEditingController(text: item?['username']?.toString() ?? '');
    final emailCtrl =
        TextEditingController(text: item?['email']?.toString() ?? '');
    final hpCtrl =
        TextEditingController(text: item?['no_hp']?.toString() ?? '');
    final passwordCtrl = TextEditingController();

    final availableRoles = _displayedRoles;

    int? selectedRoleId = item != null && item['role_id'] != null
        ? int.tryParse(item['role_id'].toString())
        : (availableRoles.isNotEmpty
            ? int.tryParse(availableRoles.first['id'].toString())
            : null);

    // Fallback jika role_id lama null tapi role string cocok
    if (selectedRoleId == null && item != null && item['role'] != null) {
      final matched = availableRoles.firstWhere(
        (r) =>
            (r['nama_role'] ?? '').toString().toLowerCase() ==
            item['role'].toString().toLowerCase(),
        orElse: () => null,
      );
      if (matched != null) {
        selectedRoleId = int.tryParse(matched['id'].toString());
      }
    }

    if (!ApiService.isDeveloper && selectedRoleId == 1) {
      selectedRoleId = availableRoles.isNotEmpty
          ? int.tryParse(availableRoles.first['id'].toString())
          : null;
    }

    String getRoleLabel(int? id) {
      if (id == null) return '';
      final found = availableRoles.firstWhere(
        (r) => int.tryParse(r['id'].toString()) == id,
        orElse: () => null,
      );
      if (found == null) return '';
      final isSys = found['is_system'].toString() == '1';
      final isDev = found['id'].toString() == '1';
      final nama = found['nama_role']?.toString() ?? '';
      return isDev ? '$nama (Developer)' : (isSys ? '$nama (Sistem)' : nama);
    }

    final roleCtrl = TextEditingController(text: getRoleLabel(selectedRoleId));

    bool isActive = (item?['is_active'] ?? 1).toString() == '1';
    String? namaError;
    String? usernameError;
    String? passwordError;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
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
                  24,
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
                      Text(
                        isEdit ? 'Ubah Akun Pengguna' : 'Tambah Pengguna Baru',
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close,
                            size: 20, color: AppTheme.textMuted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Nama Lengkap
                  TextField(
                    controller: namaCtrl,
                    decoration: InputDecoration(
                      labelText: 'Nama Lengkap Pengurus *',
                      errorText: namaError,
                      prefixIcon: const Icon(Icons.person_outline_rounded),
                    ),
                    onChanged: (v) {
                      if (namaError != null) {
                        setModalState(() => namaError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 12),

                  // Username Login
                  TextField(
                    controller: usernameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Username Login *',
                      errorText: usernameError,
                      prefixIcon: const Icon(Icons.alternate_email_rounded),
                    ),
                    onChanged: (v) {
                      if (usernameError != null) {
                        setModalState(() => usernameError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 12),

                  // Password
                  TextField(
                    controller: passwordCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: isEdit
                          ? 'Kata Sandi Baru (Kosongkan jika tetap)'
                          : 'Kata Sandi Login *',
                      errorText: passwordError,
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                    ),
                    onChanged: (v) {
                      if (passwordError != null) {
                        setModalState(() => passwordError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 12),

                  // Pilih Peran (Role) via Bottom Sheet Popup dengan Pencarian
                  TextField(
                    controller: roleCtrl,
                    readOnly: true,
                    decoration: const InputDecoration(
                      labelText: 'Pilih Peran (Role) *',
                      hintText: 'Ketuk untuk memilih peran...',
                      prefixIcon: Icon(Icons.admin_panel_settings_outlined),
                      suffixIcon: Icon(Icons.arrow_drop_down_rounded,
                          size: 28, color: AppTheme.textSecondary),
                      helperText:
                          'Hak akses modul otomatis mengikuti peran yang dipilih',
                    ),
                    onTap: () async {
                      final picked = await _showPilihRoleBottomSheet(
                          ctx, selectedRoleId, availableRoles);
                      if (picked != null) {
                        setModalState(() {
                          selectedRoleId = picked;
                          roleCtrl.text = getRoleLabel(picked);
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),

                  // No. HP / WhatsApp
                  TextField(
                    controller: hpCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'No. WhatsApp / HP (Opsional)',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Email
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Alamat Email (Opsional)',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Status Aktif Switch
                  Material(
                    color: Colors.transparent,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Status Akun Aktif',
                          style: TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: Text(
                        isActive
                            ? 'Pengguna dapat login ke aplikasi'
                            : 'Akses pengguna dinonaktifkan',
                        style: const TextStyle(
                            fontSize: 12, color: AppTheme.textMuted),
                      ),
                      value: isActive,
                      activeTrackColor: AppTheme.primary,
                      onChanged: (v) => setModalState(() => isActive = v),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label:
                          Text(isEdit ? 'Simpan Perubahan' : 'Tambah Pengguna'),
                      onPressed: () async {
                        bool valid = true;
                        if (namaCtrl.text.trim().isEmpty) {
                          setModalState(
                              () => namaError = 'Nama lengkap wajib diisi');
                          valid = false;
                        }
                        if (usernameCtrl.text.trim().isEmpty) {
                          setModalState(
                              () => usernameError = 'Username wajib diisi');
                          valid = false;
                        }
                        if (!isEdit && passwordCtrl.text.trim().isEmpty) {
                          setModalState(
                              () => passwordError = 'Kata sandi wajib diisi');
                          valid = false;
                        }
                        if (!valid) return;

                        final payload = <String, dynamic>{
                          'nama': namaCtrl.text.trim(),
                          'username': usernameCtrl.text.trim(),
                          'role_id': selectedRoleId,
                          'no_hp': hpCtrl.text.trim().isNotEmpty
                              ? hpCtrl.text.trim()
                              : null,
                          'email': emailCtrl.text.trim().isNotEmpty
                              ? emailCtrl.text.trim()
                              : null,
                          'is_active': isActive ? 1 : 0,
                        };

                        if (passwordCtrl.text.trim().isNotEmpty) {
                          payload['password'] = passwordCtrl.text.trim();
                        }

                        try {
                          if (isEdit) {
                            await ApiService.updateUser(
                                int.parse(item['id'].toString()), payload);
                          } else {
                            await ApiService.createUser(payload);
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          _loadAllData();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text(isEdit
                                      ? 'Akun pengguna berhasil diperbarui'
                                      : 'Pengguna baru berhasil ditambahkan')),
                            );
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                  content:
                                      Text('Gagal menyimpan pengguna: $e')),
                            );
                          }
                        }
                      },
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

  // ==========================================
  // FORM MODAL PERAN / ROLE (TAMBAH / EDIT)
  // ==========================================
  Future<void> _showRoleForm({Map<String, dynamic>? role}) async {
    final isEdit = role != null;
    final isSystem = isEdit &&
        (role['is_system'].toString() == '1' || role['id'].toString() == '1');
    final isSuperAdmin = isEdit && role['id'].toString() == '1';

    final namaCtrl =
        TextEditingController(text: role?['nama_role']?.toString() ?? '');
    final deskripsiCtrl =
        TextEditingController(text: role?['deskripsi']?.toString() ?? '');
    String? namaError;

    final Set<String> selectedPerms = role != null
        ? _normalizePermissions(role['permissions'])
        : {
            'keuangan:read',
            'proyek:read',
            'kajian:read',
            'acara:read',
            'waktu_sholat:read',
            'tv_remote:read',
            'laporan:read',
          };

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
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
                  24,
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
                      Text(
                        isEdit ? 'Ubah Peran & Hak Akses' : 'Tambah Peran Baru',
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close,
                            size: 20, color: AppTheme.textMuted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Nama Peran
                  TextField(
                    controller: namaCtrl,
                    enabled: !isSystem,
                    decoration: InputDecoration(
                      labelText: isSystem
                          ? 'Nama Peran (Sistem Bawaan)'
                          : 'Nama Peran (Role) *',
                      hintText: 'Contoh: Seksi Pembangunan, Bendahara Kas',
                      errorText: namaError,
                      prefixIcon: const Icon(Icons.badge_outlined),
                    ),
                    onChanged: (v) {
                      if (namaError != null) {
                        setModalState(() => namaError = null);
                      }
                      final c =
                          v.toLowerCase().replaceAll(RegExp(r'[\s_\-]'), '');
                      if (c == 'superadmin' || c.contains('superadmin')) {
                        setModalState(() => namaError =
                            'Peran Super Admin khusus untuk Developer');
                      }
                    },
                  ),
                  const SizedBox(height: 12),

                  // Deskripsi
                  TextField(
                    controller: deskripsiCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Keterangan / Deskripsi Tugas (Opsional)',
                      hintText:
                          'Penanggung jawab kegiatan dakwah dan kajian...',
                      prefixIcon: Icon(Icons.description_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (isSuperAdmin) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.warningBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppTheme.accent.withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.stars_rounded,
                              color: AppTheme.accent, size: 28),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Peran Super Admin selalu memiliki akses penuh tak terbatas (CRUD) ke seluruh modul sistem dan pengelolaan akun.',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF78350F)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ] else ...[
                    // Pengaturan CRUD Granular per Modul
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Hak Akses Tindakan (CRUD):',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            setModalState(() {
                              selectedPerms.clear();
                              for (final m in _modulesConfig) {
                                final modKey = m['key'];
                                for (final act in (m['actions'] as List)) {
                                  selectedPerms.add('$modKey:${act['key']}');
                                }
                              }
                            });
                          },
                          icon: const Icon(Icons.select_all_rounded, size: 16),
                          label: const Text('Centang Semua',
                              style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Daftar Modul & Checkboxes
                    ..._modulesConfig.map((mod) {
                      final modKey = mod['key'] as String;
                      final modLabel = mod['label'] as String;
                      final modIcon = mod['icon'] as IconData;
                      final modColor = mod['color'] as Color;
                      final actions =
                          mod['actions'] as List<Map<String, dynamic>>;

                      final activeActions = actions
                          .where((a) =>
                              selectedPerms.contains('$modKey:${a['key']}'))
                          .toList();
                      final isFull = activeActions.length == actions.length;
                      final isNone = activeActions.isEmpty;
                      final isReadOnly = activeActions.length == 1 &&
                          selectedPerms.contains('$modKey:read');

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: isNone
                              ? Colors.grey.shade50
                              : modColor.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isNone
                                ? AppTheme.cardBorder
                                : modColor.withValues(alpha: 0.35),
                            width: isNone ? 1 : 1.5,
                          ),
                        ),
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: modColor.withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  child:
                                      Icon(modIcon, size: 18, color: modColor),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    modLabel,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: isNone
                                          ? AppTheme.textMuted
                                          : AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                // Shortcut buttons
                                TextButton(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () {
                                    setModalState(() {
                                      for (final a in actions) {
                                        selectedPerms
                                            .remove('$modKey:${a['key']}');
                                      }
                                      selectedPerms.add('$modKey:read');
                                    });
                                  },
                                  child: Text(
                                    'Hanya Baca',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: isReadOnly
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      color: isReadOnly
                                          ? AppTheme.primary
                                          : AppTheme.textMuted,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                TextButton(
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () {
                                    setModalState(() {
                                      for (final a in actions) {
                                        selectedPerms
                                            .add('$modKey:${a['key']}');
                                      }
                                    });
                                  },
                                  child: Text(
                                    'Penuh',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: isFull
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      color: isFull
                                          ? AppTheme.primary
                                          : AppTheme.textMuted,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  icon: const Icon(Icons.close_rounded,
                                      size: 16, color: AppTheme.textMuted),
                                  tooltip: 'Hapus izin modul ini',
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () {
                                    setModalState(() {
                                      for (final a in actions) {
                                        selectedPerms
                                            .remove('$modKey:${a['key']}');
                                      }
                                    });
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: actions.map((act) {
                                final actKey = act['key'] as String;
                                final actLabel = act['label'] as String;
                                final permStr = '$modKey:$actKey';
                                final isSelected =
                                    selectedPerms.contains(permStr);

                                return FilterChip(
                                  label: Text(
                                    actLabel,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                      color: isSelected
                                          ? modColor
                                          : AppTheme.textSecondary,
                                    ),
                                  ),
                                  selected: isSelected,
                                  selectedColor:
                                      modColor.withValues(alpha: 0.15),
                                  checkmarkColor: modColor,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    side: BorderSide(
                                      color: isSelected
                                          ? modColor
                                          : AppTheme.cardBorder,
                                    ),
                                  ),
                                  onSelected: (val) {
                                    setModalState(() {
                                      if (val) {
                                        selectedPerms.add(permStr);
                                        // Aksi tambah/ubah/hapus otomatis menyertakan read
                                        if (actKey != 'read') {
                                          selectedPerms.add('$modKey:read');
                                        }
                                      } else {
                                        selectedPerms.remove(permStr);
                                        // Jika read dimatikan, matikan seluruh aksi write modul tersebut
                                        if (actKey == 'read') {
                                          for (final a in actions) {
                                            selectedPerms
                                                .remove('$modKey:${a['key']}');
                                          }
                                        }
                                      }
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 14),
                  ],

                  // Submit Role Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: Text(isEdit
                          ? 'Simpan Pengaturan Peran'
                          : 'Tambah Peran Baru'),
                      onPressed: () async {
                        if (namaCtrl.text.trim().isEmpty) {
                          setModalState(
                              () => namaError = 'Nama peran wajib diisi');
                          return;
                        }

                        final cleanName = namaCtrl.text
                            .toLowerCase()
                            .replaceAll(RegExp(r'[\s_\-]'), '');
                        if (cleanName == 'superadmin' ||
                            cleanName.contains('superadmin')) {
                          setModalState(() => namaError =
                              'Peran Super Admin khusus untuk Developer');
                          return;
                        }

                        final payload = <String, dynamic>{
                          'nama_role': namaCtrl.text.trim(),
                          'deskripsi': deskripsiCtrl.text.trim().isNotEmpty
                              ? deskripsiCtrl.text.trim()
                              : null,
                          'permissions': selectedPerms.toList(),
                        };

                        try {
                          if (isEdit) {
                            await ApiService.updateRole(
                                int.parse(role['id'].toString()), payload);
                          } else {
                            await ApiService.createRole(payload);
                          }
                          if (ctx.mounted) Navigator.pop(ctx);
                          _loadAllData();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text(isEdit
                                      ? 'Peran berhasil diperbarui'
                                      : 'Peran baru berhasil ditambahkan')),
                            );
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                  content: Text('Gagal menyimpan peran: $e')),
                            );
                          }
                        }
                      },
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

  // ==========================================
  // BADGES RINGKASAN HAK AKSES PER MODUL
  // ==========================================
  List<Widget> _buildPermissionBadges(List<dynamic> rawPerms) {
    final permsSet = _normalizePermissions(rawPerms);
    if (permsSet.isEmpty) {
      return [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(6),
          ),
          child: const Text('Belum ada izin modul',
              style: TextStyle(fontSize: 11, color: AppTheme.textMuted)),
        ),
      ];
    }

    final List<Widget> badges = [];
    for (final mod in _modulesConfig) {
      final modKey = mod['key'] as String;
      final modLabel = mod['label'] as String;
      final modColor = mod['color'] as Color;
      final actions = mod['actions'] as List<Map<String, dynamic>>;

      final activeActs = actions
          .where((a) => permsSet.contains('$modKey:${a['key']}'))
          .map((a) => a['key'] as String)
          .toList();
      if (activeActs.isEmpty) continue;

      String badgeText;
      if (activeActs.length == actions.length) {
        badgeText = '$modLabel (Penuh)';
      } else if (activeActs.length == 1 && activeActs.contains('read')) {
        badgeText = '$modLabel (Hanya Baca)';
      } else {
        final actionLabels = activeActs.map((k) {
          switch (k) {
            case 'read':
              return 'Baca';
            case 'create':
              return '+Tambah';
            case 'update':
              return '+Ubah';
            case 'delete':
              return '+Hapus';
            default:
              return k;
          }
        }).join(' ');
        badgeText = '$modLabel ($actionLabels)';
      }

      badges.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: modColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: modColor.withValues(alpha: 0.3)),
          ),
          child: Text(
            badgeText,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: modColor,
            ),
          ),
        ),
      );
    }
    return badges;
  }

  // ==========================================
  // TAB 1: DAFTAR AKUN PENGGUNA
  // ==========================================
  Widget _buildUsersTab() {
    final list = _displayedUsers;
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                    color: AppTheme.infoBg, shape: BoxShape.circle),
                child: const Icon(Icons.people_outline_rounded,
                    size: 40, color: AppTheme.info),
              ),
              const SizedBox(height: 16),
              const Text('Belum Ada Pengguna',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text(
                  'Klik tombol Tambah Pengguna di bawah untuk membuat akun baru.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 14, bottom: 96),
      itemCount: list.length,
      itemBuilder: (ctx, i) {
        final u = list[i] as Map<String, dynamic>;
        final roleName =
            (u['role_name'] ?? u['role'] ?? 'Takmir Operasional').toString();
        final roleId = u['role_id'];
        final isSuper = roleId == 1 ||
            roleName == 'Super Admin' ||
            roleName.toLowerCase() == 'super_admin';
        final active = u['is_active'].toString() == '1';
        final perms = (u['permissions'] as List<dynamic>?) ?? [];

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
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isSuper
                            ? AppTheme.warningBg
                            : const Color(0xFF065F46).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        isSuper
                            ? Icons.admin_panel_settings_rounded
                            : Icons.person_rounded,
                        color: isSuper ? AppTheme.accent : AppTheme.primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            u['nama']?.toString() ?? '-',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: AppTheme.textPrimary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '@${u['username']}${u['no_hp'] != null && u['no_hp'].toString().isNotEmpty ? " • ${u['no_hp']}" : ""}',
                            style: const TextStyle(
                                fontSize: 12, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: active ? AppTheme.successBg : AppTheme.dangerBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        active ? 'Aktif' : 'Nonaktif',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: active ? AppTheme.success : AppTheme.danger,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Badge Peran (Role)
                Row(
                  children: [
                    const Text('Peran Akun: ',
                        style:
                            TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color:
                            isSuper ? AppTheme.warningBg : AppTheme.primaryBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        roleName,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isSuper ? AppTheme.accent : AppTheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Izin yang dimiliki peran ini
                const Text(
                  'Izin Modul (Mengikuti Peran):',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: isSuper
                      ? [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppTheme.warningBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'AKSES PENUH SEMUA MODUL',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.accent,
                              ),
                            ),
                          )
                        ]
                      : _buildPermissionBadges(perms),
                ),
                const Divider(height: 22, color: AppTheme.cardBorder),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                      ),
                      onPressed: () => _showUserForm(item: u),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Ubah Akun'),
                    ),
                    if (!isSuper) ...[
                      const SizedBox(width: 6),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.danger,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                        ),
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (c) => AlertDialog(
                              title: const Text('Hapus Akun?'),
                              content: Text('Hapus akun "${u['nama']}"?'),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.pop(c, false),
                                    child: const Text('Batal')),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.danger),
                                  onPressed: () => Navigator.pop(c, true),
                                  child: const Text('Hapus'),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) {
                            await ApiService.deleteUser(
                                int.parse(u['id'].toString()));
                            _loadAllData();
                          }
                        },
                        icon: const Icon(Icons.delete_outline, size: 16),
                        label: const Text('Hapus'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==========================================
  // TAB 2: DAFTAR PERAN & HAK AKSES (ROLES)
  // ==========================================
  Widget _buildRolesTab() {
    return ListView(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 14, bottom: 96),
      children: [
        // Daftar Peran
        ..._displayedRoles.map((r) {
          final roleId = int.parse(r['id'].toString());
          final roleName = r['nama_role']?.toString() ?? '-';
          final deskripsi = r['deskripsi']?.toString();
          final isSys = r['is_system'].toString() == '1' || roleId == 1;
          final isSuper = roleId == 1;
          final userCount =
              int.tryParse(r['user_count']?.toString() ?? '0') ?? 0;
          final perms = (r['permissions'] as List<dynamic>?) ?? [];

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
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isSuper
                              ? AppTheme.warningBg
                              : (isSys
                                  ? AppTheme.primaryBg
                                  : const Color(0xFF6366F1)
                                      .withValues(alpha: 0.1)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          isSuper
                              ? Icons.stars_rounded
                              : (isSys
                                  ? Icons.shield_rounded
                                  : Icons.supervised_user_circle_rounded),
                          color: isSuper
                              ? AppTheme.accent
                              : (isSys
                                  ? AppTheme.primary
                                  : const Color(0xFF6366F1)),
                          size: 24,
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
                                    roleName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: AppTheme.textPrimary),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                if (isSuper)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF3C7),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text('Khusus Developer',
                                        style: TextStyle(
                                            fontSize: 10,
                                            color: Color(0xFF92400E),
                                            fontWeight: FontWeight.bold)),
                                  )
                                else if (isSys)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text('Sistem Bawaan',
                                        style: TextStyle(
                                            fontSize: 10,
                                            color: AppTheme.textMuted,
                                            fontWeight: FontWeight.w600)),
                                  )
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppTheme.infoBg,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text('Kustom',
                                        style: TextStyle(
                                            fontSize: 10,
                                            color: AppTheme.info,
                                            fontWeight: FontWeight.w600)),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$userCount Pengguna Menggunakan Peran Ini',
                              style: const TextStyle(
                                  fontSize: 12, color: AppTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (deskripsi != null && deskripsi.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      deskripsi,
                      style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                          fontStyle: FontStyle.italic),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'Izin Modul yang Diberikan:',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: isSuper
                        ? [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppTheme.warningBg,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'AKSES PENUH SEMUA MODUL (CRUD)',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.accent,
                                ),
                              ),
                            )
                          ]
                        : _buildPermissionBadges(perms),
                  ),
                  const Divider(height: 22, color: AppTheme.cardBorder),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                        ),
                        onPressed: () =>
                            _showRoleForm(role: r as Map<String, dynamic>),
                        icon: const Icon(Icons.tune_rounded, size: 16),
                        label:
                            Text(isSuper ? 'Lihat Izin' : 'Atur Izin & Ubah'),
                      ),
                      if (!isSys) ...[
                        const SizedBox(width: 6),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.danger,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                          ),
                          onPressed: () async {
                            if (userCount > 0) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'Peran "$roleName" masih digunakan oleh $userCount pengguna. Pindahkan pengguna terlebih dahulu.'),
                                  backgroundColor: AppTheme.danger,
                                ),
                              );
                              return;
                            }
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (c) => AlertDialog(
                                title: const Text('Hapus Peran?'),
                                content: Text('Hapus peran "$roleName"?'),
                                actions: [
                                  TextButton(
                                      onPressed: () => Navigator.pop(c, false),
                                      child: const Text('Batal')),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.danger),
                                    onPressed: () => Navigator.pop(c, true),
                                    child: const Text('Hapus'),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              try {
                                await ApiService.deleteRole(roleId);
                                _loadAllData();
                              } catch (e) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                        content:
                                            Text('Gagal menghapus peran: $e')),
                                  );
                                }
                              }
                            }
                          },
                          icon: const Icon(Icons.delete_outline, size: 16),
                          label: const Text('Hapus'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeTabIndex = _tabController.index;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: const Text('Pengguna & Hak Akses'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Segarkan',
            onPressed: _loadAllData,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: AppTheme.accent,
          indicatorWeight: 3,
          tabs: [
            Tab(
              icon: const Icon(Icons.people_alt_rounded, size: 20),
              text: 'Akun Pengguna (${_displayedUsers.length})',
            ),
            Tab(
              icon: const Icon(Icons.admin_panel_settings_rounded, size: 20),
              text: 'Peran & Hak Akses (${_displayedRoles.length})',
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (activeTabIndex == 0) {
            _showUserForm();
          } else {
            _showRoleForm();
          }
        },
        icon: Icon(
          activeTabIndex == 0
              ? Icons.person_add_alt_1_rounded
              : Icons.add_moderator_rounded,
        ),
        label: Text(
          activeTabIndex == 0 ? 'Tambah Pengguna' : 'Tambah Peran',
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildUsersTab(),
                _buildRolesTab(),
              ],
            ),
    );
  }
}
