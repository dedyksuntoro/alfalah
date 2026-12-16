class AppFormatters {
  /// Parsing input nominal uang yang fleksibel terhadap format Indonesia (titik sebagai ribuan, koma desimal)
  /// maupun format standar/internasional, mengabaikan prefix "Rp" atau simbol mata uang, serta menangani titik/koma.
  static double parseUang(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    String s = value.toString().trim();
    if (s.isEmpty) return 0.0;

    // Bersihkan prefix seperti Rp, IDR, dll
    s = s.replaceAll(RegExp(r'^(rp\.?|idr\.?)\s*', caseSensitive: false), '');
    // Bersihkan karakter selain digit, titik, koma, minus
    s = s.replaceAll(RegExp(r'[^0-9.,\-]'), '');
    // Bersihkan leading/trailing titik atau koma
    s = s.replaceAll(RegExp(r'^[.,]+|[.,]+$'), '');
    if (s.isEmpty || s == '-') return 0.0;

    final bool isNegative = s.startsWith('-');
    if (isNegative) s = s.substring(1);

    final int countDot = '.'.allMatches(s).length;
    final int countComma = ','.allMatches(s).length;

    double result = 0.0;

    if (countDot > 0 && countComma > 0) {
      final int lastDot = s.lastIndexOf('.');
      final int lastComma = s.lastIndexOf(',');
      if (lastDot > lastComma) {
        // Contoh: 1,000,000.50 -> koma ribuan, titik desimal
        s = s.replaceAll(',', '');
        result = double.tryParse(s) ?? 0.0;
      } else {
        // Contoh: 1.000.000,50 -> titik ribuan, koma desimal
        s = s.replaceAll('.', '').replaceAll(',', '.');
        result = double.tryParse(s) ?? 0.0;
      }
    } else if (countDot > 1) {
      // Titik lebih dari 1 (misal 1.000.000 atau 10.500.000) -> pasti pemisah ribuan
      s = s.replaceAll('.', '');
      result = double.tryParse(s) ?? 0.0;
    } else if (countComma > 1) {
      // Koma lebih dari 1 (misal 1,000,000) -> pasti pemisah ribuan
      s = s.replaceAll(',', '');
      result = double.tryParse(s) ?? 0.0;
    } else if (countDot == 1) {
      final parts = s.split('.');
      if (parts[1].length == 3) {
        // Tepat 3 digit di belakang titik (misal 100.000 atau 5.000) -> pemisah ribuan
        s = s.replaceAll('.', '');
        result = double.tryParse(s) ?? 0.0;
      } else {
        // 1 atau 2 digit di belakang titik (misal 100.5 atau 100.25) -> desimal
        result = double.tryParse(s) ?? 0.0;
      }
    } else if (countComma == 1) {
      final parts = s.split(',');
      if (parts[1].length == 3) {
        // Tepat 3 digit di belakang koma (misal 100,000 atau 5,000) -> pemisah ribuan
        s = s.replaceAll(',', '');
        result = double.tryParse(s) ?? 0.0;
      } else {
        // 1 atau 2 digit di belakang koma (misal 100,5 atau 100,25) -> desimal
        s = s.replaceAll(',', '.');
        result = double.tryParse(s) ?? 0.0;
      }
    } else {
      result = double.tryParse(s) ?? 0.0;
    }

    return isNegative ? -result : result;
  }

  /// Format nominal untuk nilai awal TextField edit/input
  static String formatNominalInput(dynamic value) {
    if (value == null) return '';
    final double numVal = parseUang(value);
    if (numVal == 0) return '';
    if (numVal % 1 == 0) {
      return numVal.round().toString();
    }
    return numVal.toString();
  }

  /// Format angka ke mata uang Rupiah (contoh: Rp 15.250.000)
  static String rupiah(dynamic value) {
    final double numVal = parseUang(value);
    final bool isNegative = numVal < 0;
    final int rounded = numVal.abs().round();
    final String str = rounded.toString();
    final StringBuffer buffer = StringBuffer();

    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(str[i]);
    }
    return '${isNegative ? "- " : ""}Rp ${buffer.toString()}';
  }

  /// Format tanggal YYYY-MM-DD ke Bahasa Indonesia (contoh: 14 Nov 2026)
  static String tanggalIndo(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '-';
    final parts = dateStr.split('-');
    if (parts.length < 3) return dateStr;

    const bulan = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des'
    ];
    final int m = int.tryParse(parts[1]) ?? 1;
    final String namaBulan = (m >= 1 && m <= 12) ? bulan[m] : parts[1];
    return '${parts[2]} $namaBulan ${parts[0]}';
  }

  /// Menghitung waktu sholat berikutnya dan sisa waktu dari jam sekarang
  static Map<String, dynamic> getNextPrayer(Map<String, dynamic>? jadwal) {
    if (jadwal == null || jadwal.isEmpty) {
      return {
        'key': 'dzuhur',
        'nama': 'Dzuhur',
        'waktu': '12:00',
        'countdown': '--:--:--',
      };
    }

    final now = DateTime.now();
    final prayers = [
      {'key': 'imsak', 'nama': 'Imsak', 'waktu': jadwal['imsak'] ?? '04:20'},
      {'key': 'subuh', 'nama': 'Subuh', 'waktu': jadwal['subuh'] ?? '04:30'},
      {'key': 'syuruq', 'nama': 'Syuruq', 'waktu': jadwal['syuruq'] ?? '05:45'},
      {'key': 'dzuhur', 'nama': 'Dzuhur', 'waktu': jadwal['dzuhur'] ?? '11:55'},
      {'key': 'ashar', 'nama': 'Ashar', 'waktu': jadwal['ashar'] ?? '15:15'},
      {'key': 'maghrib', 'nama': 'Maghrib', 'waktu': jadwal['maghrib'] ?? '17:55'},
      {'key': 'isya', 'nama': 'Isya', 'waktu': jadwal['isya'] ?? '19:05'},
    ];

    for (final p in prayers) {
      final timeStr = p['waktu'].toString();
      final parts = timeStr.split(':');
      if (parts.length >= 2) {
        final h = int.tryParse(parts[0]) ?? 0;
        final m = int.tryParse(parts[1]) ?? 0;
        final target = DateTime(now.year, now.month, now.day, h, m);
        if (target.isAfter(now)) {
          final diff = target.difference(now);
          return {
            'key': p['key'],
            'nama': p['nama'],
            'waktu': timeStr,
            'countdown': _formatDuration(diff),
            'diff_seconds': diff.inSeconds,
          };
        }
      }
    }

    // Jika sudah lewat Isya, maka waktu berikutnya adalah Subuh besok
    final subuhStr = (jadwal['subuh'] ?? '04:30').toString();
    final parts = subuhStr.split(':');
    final h = int.tryParse(parts[0]) ?? 4;
    final m = int.tryParse(parts.length > 1 ? parts[1] : '30') ?? 30;
    final target = DateTime(now.year, now.month, now.day + 1, h, m);
    final diff = target.difference(now);

    return {
      'key': 'subuh',
      'nama': 'Subuh',
      'waktu': subuhStr,
      'countdown': _formatDuration(diff),
      'diff_seconds': diff.inSeconds,
    };
  }

  static String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}

