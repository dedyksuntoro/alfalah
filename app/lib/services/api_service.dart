import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class TvUnauthorizedException implements Exception {
  final String message;
  const TvUnauthorizedException([this.message = 'Perangkat TV belum terhubung atau akses dicabut.']);
  @override
  String toString() => message;
}

class ApiService {
  static const String _compileTimeApiUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');
  static const String _compileTimeEnv = String.fromEnvironment('ENV', defaultValue: '');

  static String? _envBaseUrl;
  static String? _envBaseUrlAndroid;

  static String get baseUrl {
    if (_compileTimeApiUrl.isNotEmpty) {
      return _compileTimeApiUrl;
    }
    if (_compileTimeEnv == 'production' || _compileTimeEnv == 'prod') {
      return 'https://alfalahmlggdg.nipstudio.id/api';
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return _envBaseUrlAndroid ?? _envBaseUrl ?? 'http://10.0.2.2:8000/api';
    }
    return _envBaseUrl ?? 'http://localhost:8000/api';
  }

  static String get _baseUrl => baseUrl;

  static String? _jwtToken;
  static Map<String, dynamic>? _currentUser;
  static String? _tvDeviceToken;

  static String? get token => _jwtToken;
  static Map<String, dynamic>? get currentUser => _currentUser;
  static String? get tvDeviceToken => _tvDeviceToken;
  static bool get isTvPaired => _tvDeviceToken != null && _tvDeviceToken!.isNotEmpty;
  static bool get isLoggedIn => _jwtToken != null && _jwtToken!.isNotEmpty;

  static Future<void> setTvDeviceToken(String? token) async {
    _tvDeviceToken = token;
    final prefs = await SharedPreferences.getInstance();
    if (token != null && token.isNotEmpty) {
      await prefs.setString('tv_device_token', token);
    } else {
      await prefs.remove('tv_device_token');
    }
  }
  static bool get isDeveloper {
    if (_currentUser == null) return false;
    final role = (_currentUser?['role']?.toString() ?? '').toLowerCase().trim();
    final username = (_currentUser?['username']?.toString() ?? '').toLowerCase().trim();
    final roleId = _currentUser?['role_id'];
    return role == 'super_admin' || role == 'super admin' || role == 'superadmin' || username == 'superadmin' || roleId == 1;
  }

  static bool get isStrictSuperAdmin => isDeveloper;

  static bool get isSuperAdmin {
    if (_currentUser == null) return false;
    if (isDeveloper) return true;
    final perms = _currentUser?['permissions'];
    if (perms is List) {
      final list = perms.map((e) => e.toString()).toList();
      return list.contains('users') || list.any((p) => p.startsWith('users:'));
    }
    return false;
  }

  static bool can(String moduleKey, {String action = 'read'}) {
    if (isSuperAdmin) return true;
    final perms = _currentUser?['permissions'];
    if (perms is List) {
      final list = perms.map((e) => e.toString()).toList();
      // 1. Izin modul penuh (backward-compatible)
      if (list.contains(moduleKey)) return true;

      // 2. Jika aksi 'read' dan akun punya hak aksi apapun di modul tersebut
      if (action == 'read') {
        if (list.any((p) => p.startsWith('$moduleKey:'))) {
          return true;
        }
      }

      // 3. Izin spesifik "module:action" (misal: "keuangan:create", "proyek:delete")
      return list.contains('$moduleKey:$action');
    }
    return false;
  }

  static bool hasPermission(String moduleKey) => can(moduleKey, action: 'read');

  /// Inisialisasi konfigurasi environment .env dan sesi login dari penyimpanan lokal perangkat
  static Future<void> init() async {
    // 1. Muat konfigurasi endpoint dari asset .env jika ada
    try {
      final envString = await rootBundle.loadString('.env');
      final lines = envString.split('\n');
      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
        final idx = trimmed.indexOf('=');
        if (idx != -1) {
          final key = trimmed.substring(0, idx).trim();
          var val = trimmed.substring(idx + 1).trim();
          if ((val.startsWith('"') && val.endsWith('"')) ||
              (val.startsWith("'") && val.endsWith("'"))) {
            val = val.substring(1, val.length - 1);
          }
          if (key == 'API_BASE_URL' && val.isNotEmpty) {
            _envBaseUrl = val;
          } else if (key == 'API_BASE_URL_ANDROID' && val.isNotEmpty) {
            _envBaseUrlAndroid = val;
          }
        }
      }
    } catch (_) {
      // Fallback ke default URL jika asset .env tidak terbaca
    }

    final prefs = await SharedPreferences.getInstance();
    _jwtToken = prefs.getString('jwt_token');
    _tvDeviceToken = prefs.getString('tv_device_token');
    final userRaw = prefs.getString('current_user');
    if (userRaw != null && userRaw.isNotEmpty) {
      try {
        _currentUser = jsonDecode(userRaw) as Map<String, dynamic>;
      } catch (_) {}
    }
  }

  static Map<String, String> _headers({bool auth = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (auth && _jwtToken != null && _jwtToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_jwtToken';
    }
    if (_tvDeviceToken != null && _tvDeviceToken!.isNotEmpty) {
      headers['X-TV-Token'] = _tvDeviceToken!;
    }
    return headers;
  }

  static Map<String, dynamic> _parseResponse(http.Response res) {
    Map<String, dynamic> body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('Respons server bukan JSON yang valid (HTTP ${res.statusCode}).');
    }

    if (res.statusCode == 401 &&
        body['errors'] is Map &&
        (body['errors'] as Map)['unauthorized_device'] == true) {
      throw TvUnauthorizedException(
        body['message']?.toString() ?? 'Perangkat TV belum terhubung.',
      );
    }

    if (res.statusCode >= 200 && res.statusCode < 300 && (body['success'] == true)) {
      return body;
    }
    throw Exception(body['message'] ?? 'Terjadi kesalahan (HTTP ${res.statusCode})');
  }

  // ==================== AUTH ====================
  static Future<Map<String, dynamic>> login(String username, String password) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/login'),
      headers: _headers(),
      body: jsonEncode({'username': username, 'password': password}),
    );
    final parsed = _parseResponse(res);
    final data = parsed['data'] as Map<String, dynamic>;

    _jwtToken = data['token']?.toString();
    _currentUser = data['user'] as Map<String, dynamic>?;

    final prefs = await SharedPreferences.getInstance();
    if (_jwtToken != null) {
      await prefs.setString('jwt_token', _jwtToken!);
    }
    if (_currentUser != null) {
      await prefs.setString('current_user', jsonEncode(_currentUser));
    }
    return data;
  }

  static Future<void> logout() async {
    _jwtToken = null;
    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('jwt_token');
    await prefs.remove('current_user');
  }

  static Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/change-password'),
      headers: _headers(auth: true),
      body: jsonEncode({
        'old_password': oldPassword,
        'new_password': newPassword,
        'confirm_password': confirmPassword,
      }),
    );
    _parseResponse(res);
  }

  static Future<Map<String, dynamic>> resetDataBerjalan() async {
    final res = await http.post(
      Uri.parse('$_baseUrl/system/reset-data'),
      headers: _headers(auth: true),
    );
    return _parseResponse(res);
  }

  static Future<Map<String, dynamic>?> refreshCurrentUser() async {
    if (!isLoggedIn) return null;
    final res = await http.get(Uri.parse('$_baseUrl/auth/me'), headers: _headers(auth: true));
    final parsed = _parseResponse(res);
    _currentUser = parsed['data'] as Map<String, dynamic>?;
    if (_currentUser != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('current_user', jsonEncode(_currentUser));
    }
    return _currentUser;
  }

  // ==================== MANAJEMEN AKUN & HAK AKSES (SUPER ADMIN) ====================
  static Future<List<dynamic>> getUsers() async {
    final res = await http.get(Uri.parse('$_baseUrl/users'), headers: _headers(auth: true));
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> createUser(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/users'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updateUser(int id, Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$_baseUrl/users/$id'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<void> deleteUser(int id) async {
    final res = await http.delete(
      Uri.parse('$_baseUrl/users/$id'),
      headers: _headers(auth: true),
    );
    _parseResponse(res);
  }

  // ==================== KELOLA PERAN & HAK AKSES (SUPER ADMIN) ====================
  static Future<List<dynamic>> getRoles() async {
    final res = await http.get(Uri.parse('$_baseUrl/roles'), headers: _headers(auth: true));
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> createRole(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/roles'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updateRole(int id, Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$_baseUrl/roles/$id'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<void> deleteRole(int id) async {
    final res = await http.delete(
      Uri.parse('$_baseUrl/roles/$id'),
      headers: _headers(auth: true),
    );
    _parseResponse(res);
  }

  // ==================== MASJID PROFILE ====================
  static Future<Map<String, dynamic>> getMasjidProfile() async {
    final res = await http.get(Uri.parse('$_baseUrl/masjid'), headers: _headers());
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updateMasjidProfile(Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$_baseUrl/masjid'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  // ==================== WAKTU SHOLAT ====================
  static Future<Map<String, dynamic>> getWaktuSholat({String? tanggal}) async {
    final q = tanggal != null ? '?tanggal=$tanggal' : '';
    final res = await http.get(Uri.parse('$_baseUrl/waktu-sholat$q'), headers: _headers());
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updateWaktuSholat(Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$_baseUrl/waktu-sholat'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  // ==================== KEUANGAN (POS ANGGARAN & TRANSAKSI) ====================
  static Future<List<dynamic>> getPosKeuangan() async {
    final res = await http.get(Uri.parse('$_baseUrl/keuangan/pos'), headers: _headers(auth: true));
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> createPosKeuangan(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/keuangan/pos'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updatePosKeuangan(int id, Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$_baseUrl/keuangan/pos/$id'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<void> deletePosKeuangan(int id) async {
    final res = await http.delete(
      Uri.parse('$_baseUrl/keuangan/pos/$id'),
      headers: _headers(auth: true),
    );
    _parseResponse(res);
  }

  static Future<Map<String, dynamic>> getKeuangan({
    String? tipe,
    int? posId,
    int? kategoriId,
    int? proyekId,
    String? metode,
    String? tanggal,
    String? bulan,
  }) async {
    final params = <String, String>{};
    if (tipe != null && tipe.isNotEmpty) params['tipe'] = tipe;
    if (posId != null && posId > 0) params['pos_id'] = posId.toString();
    if (kategoriId != null && kategoriId > 0) params['kategori_id'] = kategoriId.toString();
    if (proyekId != null && proyekId > 0) params['proyek_id'] = proyekId.toString();
    if (metode != null && metode.isNotEmpty) params['metode'] = metode;
    if (tanggal != null && tanggal.isNotEmpty) params['tanggal'] = tanggal;
    if (bulan != null && bulan.isNotEmpty) params['bulan'] = bulan;
    final uri = Uri.parse('$_baseUrl/keuangan').replace(queryParameters: params.isEmpty ? null : params);

    final res = await http.get(uri, headers: _headers(auth: true));
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<List<dynamic>> getKategoriKeuangan({String? tipe}) async {
    final q = tipe != null && tipe.isNotEmpty ? '?tipe=$tipe' : '';
    final res = await http.get(Uri.parse('$_baseUrl/keuangan/kategori$q'), headers: _headers(auth: true));
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> createKategoriKeuangan(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/keuangan/kategori'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<void> deleteKategoriKeuangan(int id) async {
    final res = await http.delete(
      Uri.parse('$_baseUrl/keuangan/kategori/$id'),
      headers: _headers(auth: true),
    );
    _parseResponse(res);
  }

  static Future<Map<String, dynamic>> createTransaksi(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/keuangan'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updateTransaksi(int id, Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$_baseUrl/keuangan/$id'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<void> deleteTransaksi(int id) async {
    final res = await http.delete(
      Uri.parse('$_baseUrl/keuangan/$id'),
      headers: _headers(auth: true),
    );
    _parseResponse(res);
  }

  // ==================== KAJIAN ====================
  static Future<List<dynamic>> getJenisKajian() async {
    final res = await http.get(Uri.parse('$_baseUrl/kajian/jenis'), headers: _headers(auth: true));
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> createJenisKajian({required String namaJenis, String? deskripsi}) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/kajian/jenis'),
      headers: _headers(auth: true),
      body: jsonEncode({
        'nama_jenis': namaJenis,
        'deskripsi': deskripsi,
      }),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<List<dynamic>> getKajian() async {
    final res = await http.get(Uri.parse('$_baseUrl/kajian'), headers: _headers());
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> createKajian(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/kajian'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updateKajian(int id, Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$_baseUrl/kajian/$id'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<void> deleteKajian(int id) async {
    final res = await http.delete(
      Uri.parse('$_baseUrl/kajian/$id'),
      headers: _headers(auth: true),
    );
    _parseResponse(res);
  }

  // ==================== ACARA ====================
  static Future<List<dynamic>> getAcara() async {
    final res = await http.get(Uri.parse('$_baseUrl/acara'), headers: _headers());
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> createAcara(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/acara'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updateAcara(int id, Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$_baseUrl/acara/$id'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<void> deleteAcara(int id) async {
    final res = await http.delete(
      Uri.parse('$_baseUrl/acara/$id'),
      headers: _headers(auth: true),
    );
    _parseResponse(res);
  }

  // ==================== PROYEK ====================
  static Future<List<dynamic>> getProyek() async {
    final res = await http.get(Uri.parse('$_baseUrl/proyek'), headers: _headers());
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> createProyek(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/proyek'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updateProyek(int id, Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$_baseUrl/proyek/$id'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<void> deleteProyek(int id) async {
    final res = await http.delete(
      Uri.parse('$_baseUrl/proyek/$id'),
      headers: _headers(auth: true),
    );
    _parseResponse(res);
  }

  static Future<List<dynamic>> getMutasiProyek(int id) async {
    final res = await http.get(
      Uri.parse('$_baseUrl/proyek/$id/mutasi'),
      headers: _headers(auth: true),
    );
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> catatTransaksiProyek(int id, Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/proyek/$id/catatan'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  // ==================== GALANG DANA & DONASI SOSIAL ====================
  static Future<List<dynamic>> getDonasi() async {
    final res = await http.get(Uri.parse('$_baseUrl/donasi'), headers: _headers(auth: true));
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> createDonasi(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/donasi'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updateDonasi(int id, Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$_baseUrl/donasi/$id'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<void> deleteDonasi(int id) async {
    final res = await http.delete(
      Uri.parse('$_baseUrl/donasi/$id'),
      headers: _headers(auth: true),
    );
    _parseResponse(res);
  }

  static Future<List<dynamic>> getMutasiDonasi(int id) async {
    final res = await http.get(
      Uri.parse('$_baseUrl/donasi/$id/mutasi'),
      headers: _headers(auth: true),
    );
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> catatTransaksiDonasi(int id, Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/donasi/$id/catatan'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  // ==================== LAPORAN ====================
  static Future<Map<String, dynamic>> getLaporan({String? bulan}) async {
    final q = bulan != null ? '?bulan=$bulan' : '';
    final res = await http.get(Uri.parse('$_baseUrl/laporan$q'), headers: _headers(auth: true));
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> exportLaporanExcel({String? bulan}) async {
    final q = bulan != null ? '?bulan=$bulan' : '';
    final res = await http.get(Uri.parse('$_baseUrl/laporan/export-excel$q'), headers: _headers(auth: true));
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  // ==================== JAMAAH ====================
  static Future<List<dynamic>> getJamaah({String? status, String? search}) async {
    final params = <String>[];
    if (status != null && status.isNotEmpty && status != 'Semua') {
      params.add('status=${Uri.encodeComponent(status)}');
    }
    if (search != null && search.trim().isNotEmpty) {
      params.add('search=${Uri.encodeComponent(search.trim())}');
    }
    final q = params.isNotEmpty ? '?${params.join('&')}' : '';
    final res = await http.get(Uri.parse('$_baseUrl/jamaah$q'), headers: _headers(auth: true));
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> getJamaahDetail(int id) async {
    final res = await http.get(Uri.parse('$_baseUrl/jamaah/$id'), headers: _headers(auth: true));
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> createJamaah(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/jamaah'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updateJamaah(int id, Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$_baseUrl/jamaah/$id'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<void> deleteJamaah(int id) async {
    final res = await http.delete(
      Uri.parse('$_baseUrl/jamaah/$id'),
      headers: _headers(auth: true),
    );
    _parseResponse(res);
  }

  static Future<List<dynamic>> getAsnaf() async {
    final res = await http.get(Uri.parse('$_baseUrl/jamaah/asnaf'), headers: _headers(auth: true));
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> createAsnaf(String nama, {String? deskripsi}) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/jamaah/asnaf'),
      headers: _headers(auth: true),
      body: jsonEncode({
        'nama_asnaf': nama,
        if (deskripsi != null && deskripsi.isNotEmpty) 'keterangan': deskripsi,
      }),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  // ==================== TV DISPLAY & REMOTE ====================
  static Future<Map<String, dynamic>> requestTvPairing({String? deviceName}) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/tv/pairing/request'),
      headers: _headers(auth: false),
      body: jsonEncode({
        if (deviceName != null && deviceName.trim().isNotEmpty) 'device_name': deviceName.trim(),
      }),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> checkTvPairing(String code) async {
    final res = await http.get(
      Uri.parse('$_baseUrl/tv/pairing/check?code=${Uri.encodeComponent(code)}'),
      headers: _headers(auth: false),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> approveTvPairing(String code, {String? deviceName}) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/tv/pairing/approve'),
      headers: _headers(auth: true),
      body: jsonEncode({
        'pairing_code': code,
        if (deviceName != null && deviceName.trim().isNotEmpty) 'device_name': deviceName.trim(),
      }),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<List<dynamic>> getTvDevices() async {
    final res = await http.get(
      Uri.parse('$_baseUrl/tv/devices'),
      headers: _headers(auth: true),
    );
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<void> revokeTvDevice(int id) async {
    final res = await http.delete(
      Uri.parse('$_baseUrl/tv/devices/$id'),
      headers: _headers(auth: true),
    );
    _parseResponse(res);
  }

  static Future<Map<String, dynamic>> getTvState({bool isTvClient = false}) async {
    final q = isTvClient ? '?client=tv' : '';
    final res = await http.get(Uri.parse('$_baseUrl/tv/state$q'), headers: _headers());
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updateTvConfig(Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$_baseUrl/tv/config'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> sendTvCommand(String command, {String? payload}) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/tv/command'),
      headers: _headers(auth: true),
      body: jsonEncode({
        'command': command,
        if (payload != null) 'payload': payload,
      }),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  // ==================== BANNERS / GAMBAR TV ====================
  static String getQrisImageUrl({String? cacheKey}) {
    final v = (cacheKey != null && cacheKey.isNotEmpty)
        ? '?v=${Uri.encodeComponent(cacheKey)}'
        : '';
    return '$_baseUrl/masjid/qris$v';
  }

  static String getBannerImageUrl(int id, {String? cacheKey}) {
    final v = (cacheKey != null && cacheKey.isNotEmpty)
        ? '?v=${Uri.encodeComponent(cacheKey)}'
        : '';
    return '$_baseUrl/banners/$id/image$v';
  }

  static Future<List<dynamic>> getBanners() async {
    final res = await http.get(
      Uri.parse('$_baseUrl/banners'),
      headers: _headers(auth: true),
    );
    return _parseResponse(res)['data'] as List<dynamic>;
  }

  static Future<Map<String, dynamic>> createBanner(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/banners'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> updateBanner(int id, Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse('$_baseUrl/banners/$id'),
      headers: _headers(auth: true),
      body: jsonEncode(payload),
    );
    return _parseResponse(res)['data'] as Map<String, dynamic>;
  }

  static Future<void> deleteBanner(int id) async {
    final res = await http.delete(
      Uri.parse('$_baseUrl/banners/$id'),
      headers: _headers(auth: true),
    );
    _parseResponse(res);
  }
}

