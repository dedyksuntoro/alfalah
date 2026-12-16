<?php
declare(strict_types=1);

class KeuanganController
{
    // ==================== POS ANGGARAN / KAS (PEMBUAT KODE OTOMATIS) ====================
    private static function generateKodePos(string $nama, PDO $pdo, ?int $excludeId = null): string
    {
        // Bersihkan karakter non-alphanumeric selain spasi
        $clean = (string) preg_replace('/[^a-zA-Z0-9\s]/', ' ', $nama);
        $words = array_values(array_filter(explode(' ', $clean)));

        // Buang stop words bahasa Indonesia/umum
        $stopWords = ['kas', 'pos', 'masjid', 'al', 'falah', 'dan', 'atau', 'untuk', 'keperluan', 'bagian', 'dana'];
        $meaningfulWords = [];
        foreach ($words as $w) {
            $wLower = strtolower($w);
            if (!in_array($wLower, $stopWords, true) && strlen($w) > 1) {
                $meaningfulWords[] = strtoupper($w);
            }
        }

        $baseCode = '';
        if (!empty($meaningfulWords)) {
            if (count($meaningfulWords) >= 2 && strlen($meaningfulWords[0]) <= 5 && strlen($meaningfulWords[1]) <= 6) {
                $baseCode = substr($meaningfulWords[0], 0, 5) . '-' . substr($meaningfulWords[1], 0, 5);
            } else {
                $baseCode = substr($meaningfulWords[0], 0, 10);
            }
        }

        if ($baseCode === '') {
            $baseCode = 'KAS';
        }

        // Cek keunikan di database, jika sudah ada, tambahkan angka suffix (-02, -03, dst)
        $code = $baseCode;
        $counter = 1;
        while (true) {
            $sql = 'SELECT COUNT(*) FROM keuangan_pos WHERE UPPER(kode_pos) = :c';
            $params = ['c' => $code];
            if ($excludeId !== null) {
                $sql .= ' AND id != :id';
                $params['id'] = $excludeId;
            }
            $stmt = $pdo->prepare($sql);
            $stmt->execute($params);
            if ((int) $stmt->fetchColumn() === 0) {
                break;
            }
            $counter++;
            $code = $baseCode . '-' . sprintf('%02d', $counter);
        }

        return $code;
    }

    public static function posList(): void
    {
        JwtHelper::requireAuth();
        $pdo = Database::getConnection();

        $rows = $pdo->query('
            SELECT p.*,
                COALESCE(SUM(CASE WHEN t.tipe = "pemasukan" THEN t.nominal ELSE 0 END), 0) AS total_pemasukan,
                COALESCE(SUM(CASE WHEN t.tipe = "pengeluaran" THEN t.nominal ELSE 0 END), 0) AS total_pengeluaran,
                (COALESCE(SUM(CASE WHEN t.tipe = "pemasukan" THEN t.nominal ELSE 0 END), 0) -
                 COALESCE(SUM(CASE WHEN t.tipe = "pengeluaran" THEN t.nominal ELSE 0 END), 0)) AS saldo_pos,
                COUNT(t.id) AS jumlah_transaksi
            FROM keuangan_pos p
            LEFT JOIN keuangan_transaksi t ON t.pos_id = p.id
            GROUP BY p.id
            ORDER BY p.id ASC
        ')->fetchAll();

        foreach ($rows as &$r) {
            $r['total_pemasukan']   = (float) $r['total_pemasukan'];
            $r['total_pengeluaran'] = (float) $r['total_pengeluaran'];
            $r['saldo_pos']         = (float) $r['saldo_pos'];
            $r['jumlah_transaksi']  = (int) $r['jumlah_transaksi'];
        }

        Response::json($rows);
    }

    public static function posStore(): void
    {
        JwtHelper::requirePermission('keuangan', 'create');
        $body = Response::getJsonBody();
        $nama = trim((string) ($body['nama_pos'] ?? ''));

        if ($nama === '') {
            Response::error('Nama Kas wajib diisi.', 422);
        }

        $pdo = Database::getConnection();
        $kode = !empty($body['kode_pos']) ? trim((string) $body['kode_pos']) : self::generateKodePos($nama, $pdo);

        $stmt = $pdo->prepare('
            INSERT INTO keuangan_pos (nama_pos, kode_pos, keterangan, target_anggaran)
            VALUES (:nama, :kode, :ket, :target)
        ');
        $stmt->execute([
            'nama'   => $nama,
            'kode'   => $kode,
            'ket'    => $body['keterangan'] ?? null,
            'target' => (float) ($body['target_anggaran'] ?? 0),
        ]);

        $id = (int) $pdo->lastInsertId();
        $row = $pdo->query("SELECT * FROM keuangan_pos WHERE id = $id")->fetch();
        $row['saldo_pos'] = 0.0;
        $row['total_pemasukan'] = 0.0;
        $row['total_pengeluaran'] = 0.0;
        $row['jumlah_transaksi'] = 0;

        Response::json($row, 'Kas berhasil ditambahkan.', 201);
    }

    public static function posUpdate(int $id): void
    {
        JwtHelper::requirePermission('keuangan', 'update');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $namaBaru = !empty($body['nama_pos']) ? trim((string) $body['nama_pos']) : null;
        $kodeBaru = !empty($body['kode_pos']) ? trim((string) $body['kode_pos']) : null;
        if ($kodeBaru === null && $namaBaru !== null) {
            $kodeBaru = self::generateKodePos($namaBaru, $pdo, $id);
        }

        $stmt = $pdo->prepare('
            UPDATE keuangan_pos SET
                nama_pos        = COALESCE(:nama, nama_pos),
                kode_pos        = COALESCE(:kode, kode_pos),
                keterangan      = COALESCE(:ket, keterangan),
                target_anggaran = COALESCE(:target, target_anggaran),
                is_active       = COALESCE(:active, is_active)
            WHERE id = :id
        ');
        $stmt->execute([
            'id'     => $id,
            'nama'   => $namaBaru,
            'kode'   => $kodeBaru,
            'ket'    => $body['keterangan'] ?? null,
            'target' => isset($body['target_anggaran']) ? (float) $body['target_anggaran'] : null,
            'active' => isset($body['is_active']) ? (int) $body['is_active'] : null,
        ]);

        $row = $pdo->query("SELECT * FROM keuangan_pos WHERE id = $id")->fetch();
        Response::json($row, 'Kas berhasil diperbarui.');
    }

    public static function posDestroy(int $id): void
    {
        JwtHelper::requirePermission('keuangan', 'delete');
        $pdo = Database::getConnection();

        // Cek apakah ada transaksi di pos ini
        $stmtCheck = $pdo->prepare('SELECT COUNT(*) FROM keuangan_transaksi WHERE pos_id = :id');
        $stmtCheck->execute(['id' => $id]);
        $cnt = (int) $stmtCheck->fetchColumn();

        if ($cnt > 0) {
            // Ubah transaksi pos ini ke null atau pos 1
            $pdo->prepare('UPDATE keuangan_transaksi SET pos_id = 1 WHERE pos_id = :id')->execute(['id' => $id]);
        }

        $stmt = $pdo->prepare('DELETE FROM keuangan_pos WHERE id = :id');
        $stmt->execute(['id' => $id]);
        Response::json(['id' => $id], 'Pos Kas berhasil dihapus.');
    }

    // ==================== DAFTAR TRANSAKSI (DENGAN FILTER LENGKAP) ====================
    public static function index(): void
    {
        JwtHelper::requirePermission('keuangan', 'read');
        $pdo = Database::getConnection();

        $tipe       = $_GET['tipe'] ?? null;
        $posId      = isset($_GET['pos_id']) && $_GET['pos_id'] !== '' ? (int) $_GET['pos_id'] : null;
        $kategoriId = isset($_GET['kategori_id']) && $_GET['kategori_id'] !== '' ? (int) $_GET['kategori_id'] : null;
        $proyekId   = isset($_GET['proyek_id']) && $_GET['proyek_id'] !== '' ? (int) $_GET['proyek_id'] : null;
        $metode     = $_GET['metode'] ?? null;
        $tanggal    = $_GET['tanggal'] ?? null; // format YYYY-MM-DD
        $bulan      = $_GET['bulan'] ?? null;   // format YYYY-MM
        $tglMulai   = $_GET['tanggal_mulai'] ?? null;
        $tglSelesai = $_GET['tanggal_selesai'] ?? null;
        $limit      = isset($_GET['limit']) ? max(1, min(500, (int) $_GET['limit'])) : 200;

        $where = ['1=1'];
        $params = [];

        if ($tipe && in_array($tipe, ['pemasukan', 'pengeluaran'], true)) {
            $where[] = 't.tipe = :tipe';
            $params['tipe'] = $tipe;
        }

        if ($posId !== null && $posId > 0) {
            $where[] = 't.pos_id = :pos_id';
            $params['pos_id'] = $posId;
        }

        if ($kategoriId !== null && $kategoriId > 0) {
            $where[] = 't.kategori_id = :kategori_id';
            $params['kategori_id'] = $kategoriId;
        }

        if ($proyekId !== null && $proyekId > 0) {
            $where[] = 't.proyek_id = :proyek_id';
            $params['proyek_id'] = $proyekId;
        }

        if ($metode && in_array($metode, ['tunai', 'transfer', 'qris'], true)) {
            $where[] = 't.metode_pembayaran = :metode';
            $params['metode'] = $metode;
        }

        if ($tanggal && preg_match('/^\d{4}-\d{2}-\d{2}$/', $tanggal)) {
            $where[] = 't.tanggal = :tanggal';
            $params['tanggal'] = $tanggal;
        } elseif ($tglMulai && $tglSelesai) {
            $where[] = 't.tanggal BETWEEN :tgl_mulai AND :tgl_selesai';
            $params['tgl_mulai'] = $tglMulai;
            $params['tgl_selesai'] = $tglSelesai;
        } elseif ($bulan && preg_match('/^\d{4}-\d{2}$/', $bulan)) {
            $where[] = 'DATE_FORMAT(t.tanggal, "%Y-%m") = :bulan';
            $params['bulan'] = $bulan;
        }

        $sql = '
            SELECT t.*, k.nama_kategori, p.nama_pos, p.kode_pos, pr.nama_proyek
            FROM keuangan_transaksi t
            LEFT JOIN keuangan_kategori k ON t.kategori_id = k.id
            LEFT JOIN keuangan_pos p ON t.pos_id = p.id
            LEFT JOIN proyek pr ON t.proyek_id = pr.id
            WHERE ' . implode(' AND ', $where) . '
            ORDER BY t.tanggal DESC, t.id DESC
            LIMIT ' . $limit;

        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $transaksi = $stmt->fetchAll();

        // Hitung ringkasan saldo keseluruhan (atau per pos jika difilter)
        $whereSum = ['1=1'];
        $paramsSum = [];
        if ($posId !== null && $posId > 0) {
            $whereSum[] = 'pos_id = :pos_id';
            $paramsSum['pos_id'] = $posId;
        }

        $stmtAll = $pdo->prepare('
            SELECT
                COALESCE(SUM(CASE WHEN tipe = "pemasukan" THEN nominal ELSE 0 END), 0) AS total_pemasukan,
                COALESCE(SUM(CASE WHEN tipe = "pengeluaran" THEN nominal ELSE 0 END), 0) AS total_pengeluaran
            FROM keuangan_transaksi
            WHERE ' . implode(' AND ', $whereSum)
        );
        $stmtAll->execute($paramsSum);
        $summaryAll = $stmtAll->fetch();

        $bulanIni = date('Y-m');
        $stmtMonth = $pdo->prepare('
            SELECT
                COALESCE(SUM(CASE WHEN tipe = "pemasukan" THEN nominal ELSE 0 END), 0) AS pemasukan_bulan_ini,
                COALESCE(SUM(CASE WHEN tipe = "pengeluaran" THEN nominal ELSE 0 END), 0) AS pengeluaran_bulan_ini
            FROM keuangan_transaksi
            WHERE DATE_FORMAT(tanggal, "%Y-%m") = :bulan AND ' . implode(' AND ', $whereSum)
        );
        $paramsMonth = array_merge(['bulan' => $bulanIni], $paramsSum);
        $stmtMonth->execute($paramsMonth);
        $summaryMonth = $stmtMonth->fetch();

        $totalMasuk  = (float) $summaryAll['total_pemasukan'];
        $totalKeluar = (float) $summaryAll['total_pengeluaran'];

        Response::json([
            'ringkasan' => [
                'saldo_akhir'           => $totalMasuk - $totalKeluar,
                'total_pemasukan'       => $totalMasuk,
                'total_pengeluaran'     => $totalKeluar,
                'pemasukan_bulan_ini'   => (float) $summaryMonth['pemasukan_bulan_ini'],
                'pengeluaran_bulan_ini' => (float) $summaryMonth['pengeluaran_bulan_ini'],
            ],
            'transaksi' => $transaksi,
        ]);
    }

    public static function store(): void
    {
        $user = JwtHelper::requirePermission('keuangan', 'create');
        $body = Response::getJsonBody();

        $tipe    = (string) ($body['tipe'] ?? 'pemasukan');
        $nominal = (float) ($body['nominal'] ?? 0);
        $tanggal = (string) ($body['tanggal'] ?? date('Y-m-d'));
        $posId   = !empty($body['pos_id']) ? (int) $body['pos_id'] : 1;
        $judul   = trim((string) ($body['judul'] ?? ''));

        if ($nominal <= 0 || !in_array($tipe, ['pemasukan', 'pengeluaran'], true)) {
            Response::error('Tipe (pemasukan/pengeluaran) dan nominal (> 0) wajib diisi.', 422);
        }

        $pdo = Database::getConnection();

        // Fitur: Menambahkan kategori baru on-the-fly jika user mengetik kategori baru
        $kategoriId = !empty($body['kategori_id']) ? (int) $body['kategori_id'] : null;
        if (!empty($body['new_kategori_nama'])) {
            $newKatNama = trim((string) $body['new_kategori_nama']);
            if ($newKatNama !== '') {
                // Cek apakah sudah ada kategori dengan nama & tipe yang sama
                $checkKat = $pdo->prepare('SELECT id FROM keuangan_kategori WHERE LOWER(nama_kategori) = LOWER(:n) AND tipe = :t LIMIT 1');
                $checkKat->execute(['n' => $newKatNama, 't' => $tipe]);
                $existingKat = $checkKat->fetch();
                if ($existingKat) {
                    $kategoriId = (int) $existingKat['id'];
                } else {
                    $insKat = $pdo->prepare('INSERT INTO keuangan_kategori (nama_kategori, tipe) VALUES (:n, :t)');
                    $insKat->execute(['n' => $newKatNama, 't' => $tipe]);
                    $kategoriId = (int) $pdo->lastInsertId();
                }
            }
        }

        // Jika judul tidak diisi dari UI (karena kolom uraian dihapus), gunakan nama kategori atau default
        if ($judul === '') {
            if ($kategoriId) {
                $stmtK = $pdo->prepare('SELECT nama_kategori FROM keuangan_kategori WHERE id = :id');
                $stmtK->execute(['id' => $kategoriId]);
                $judul = (string) ($stmtK->fetchColumn() ?: '');
            } elseif (!empty($body['new_kategori_nama'])) {
                $judul = trim((string) $body['new_kategori_nama']);
            }
            if ($judul === '' && !empty($body['keterangan'])) {
                $judul = trim((string) $body['keterangan']);
            }
            if ($judul === '') {
                $judul = ($tipe === 'pemasukan' ? 'Pemasukan Kas' : 'Pengeluaran Kas');
            }
        }

        $proyekId = !empty($body['proyek_id']) ? (int) $body['proyek_id'] : null;

        $stmt = $pdo->prepare('
            INSERT INTO keuangan_transaksi
                (pos_id, kategori_id, proyek_id, tipe, judul, nominal, tanggal, metode_pembayaran, donatur_atau_penerima, keterangan, created_by)
            VALUES
                (:pos_id, :kategori_id, :proyek_id, :tipe, :judul, :nominal, :tanggal, :metode_pembayaran, :donatur_atau_penerima, :keterangan, :created_by)
        ');
        $stmt->execute([
            'pos_id'                => $posId,
            'kategori_id'           => $kategoriId,
            'proyek_id'             => $proyekId,
            'tipe'                  => $tipe,
            'judul'                 => $judul,
            'nominal'               => $nominal,
            'tanggal'               => $tanggal,
            'metode_pembayaran'     => $body['metode_pembayaran'] ?? 'tunai',
            'donatur_atau_penerima' => $body['donatur_atau_penerima'] ?? null,
            'keterangan'            => $body['keterangan'] ?? null,
            'created_by'            => $user['id'],
        ]);

        $id = (int) $pdo->lastInsertId();

        // Jika transaksi adalah pemasukan dan terikat ke proyek, otomatis tambahkan dana_terkumpul proyek
        if ($proyekId && $tipe === 'pemasukan') {
            $pdo->prepare('UPDATE proyek SET dana_terkumpul = dana_terkumpul + :nom WHERE id = :pid')
                ->execute(['nom' => $nominal, 'pid' => $proyekId]);
        }

        $created = $pdo->query("
            SELECT t.*, k.nama_kategori, p.nama_pos, p.kode_pos, pr.nama_proyek
            FROM keuangan_transaksi t
            LEFT JOIN keuangan_kategori k ON t.kategori_id = k.id
            LEFT JOIN keuangan_pos p ON t.pos_id = p.id
            LEFT JOIN proyek pr ON t.proyek_id = pr.id
            WHERE t.id = $id
        ")->fetch();

        Response::json($created, 'Transaksi keuangan berhasil dicatat.', 201);
    }

    public static function update(int $id): void
    {
        JwtHelper::requirePermission('keuangan', 'update');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $oldStmt = $pdo->prepare('SELECT * FROM keuangan_transaksi WHERE id = :id');
        $oldStmt->execute(['id' => $id]);
        $old = $oldStmt->fetch();
        if (!$old) {
            Response::error('Transaksi tidak ditemukan.', 404);
        }

        // Fitur tambah kategori on-the-fly saat update
        $kategoriId = array_key_exists('kategori_id', $body)
            ? (!empty($body['kategori_id']) ? (int) $body['kategori_id'] : null)
            : $old['kategori_id'];

        if (!empty($body['new_kategori_nama'])) {
            $newKatNama = trim((string) $body['new_kategori_nama']);
            $tipe = $body['tipe'] ?? $old['tipe'];
            if ($newKatNama !== '') {
                $checkKat = $pdo->prepare('SELECT id FROM keuangan_kategori WHERE LOWER(nama_kategori) = LOWER(:n) AND tipe = :t LIMIT 1');
                $checkKat->execute(['n' => $newKatNama, 't' => $tipe]);
                $existingKat = $checkKat->fetch();
                if ($existingKat) {
                    $kategoriId = (int) $existingKat['id'];
                } else {
                    $insKat = $pdo->prepare('INSERT INTO keuangan_kategori (nama_kategori, tipe) VALUES (:n, :t)');
                    $insKat->execute(['n' => $newKatNama, 't' => $tipe]);
                    $kategoriId = (int) $pdo->lastInsertId();
                }
            }
        }

        $judul = array_key_exists('judul', $body) && trim((string)$body['judul']) !== ''
            ? trim((string)$body['judul'])
            : null;
        if ($judul === null && $kategoriId) {
            $stmtK = $pdo->prepare('SELECT nama_kategori FROM keuangan_kategori WHERE id = :id');
            $stmtK->execute(['id' => $kategoriId]);
            $namaK = $stmtK->fetchColumn();
            if ($namaK) $judul = (string) $namaK;
        }

        $hasProyekKey = array_key_exists('proyek_id', $body);
        $newProyekId  = $hasProyekKey ? (!empty($body['proyek_id']) ? (int) $body['proyek_id'] : null) : (!empty($old['proyek_id']) ? (int) $old['proyek_id'] : null);
        $newNominal   = isset($body['nominal']) ? (float) $body['nominal'] : (float) $old['nominal'];

        $stmt = $pdo->prepare('
            UPDATE keuangan_transaksi SET
                pos_id                = COALESCE(:pos_id, pos_id),
                kategori_id           = :kategori_id,
                proyek_id             = :proyek_id,
                tipe                  = COALESCE(:tipe, tipe),
                judul                 = COALESCE(:judul, judul),
                nominal               = COALESCE(:nominal, nominal),
                tanggal               = COALESCE(:tanggal, tanggal),
                metode_pembayaran     = COALESCE(:metode_pembayaran, metode_pembayaran),
                donatur_atau_penerima = COALESCE(:donatur_atau_penerima, donatur_atau_penerima),
                keterangan            = COALESCE(:keterangan, keterangan)
            WHERE id = :id
        ');
        $stmt->execute([
            'id'                    => $id,
            'pos_id'                => isset($body['pos_id']) ? (int) $body['pos_id'] : null,
            'kategori_id'           => $kategoriId,
            'proyek_id'             => $newProyekId,
            'tipe'                  => $body['tipe'] ?? null,
            'judul'                 => $judul,
            'nominal'               => isset($body['nominal']) ? (float) $body['nominal'] : null,
            'tanggal'               => $body['tanggal'] ?? null,
            'metode_pembayaran'     => $body['metode_pembayaran'] ?? null,
            'donatur_atau_penerima' => $body['donatur_atau_penerima'] ?? null,
            'keterangan'            => $body['keterangan'] ?? null,
        ]);

        // Sinkronisasi dua arah: jika transaksi ini terikat ke proyek_id, perbarui dana_terkumpul proyek
        if (!empty($old['proyek_id']) && class_exists('ProyekController')) {
            ProyekController::syncSaldoProyek($pdo, (int) $old['proyek_id']);
        }
        if ($newProyekId && $newProyekId !== (int) ($old['proyek_id'] ?? 0) && class_exists('ProyekController')) {
            ProyekController::syncSaldoProyek($pdo, $newProyekId);
        }

        // Sinkronisasi dua arah: jika transaksi ini terikat ke acara_id, perbarui anggaran & pos_id di tabel acara
        if (!empty($old['acara_id'])) {
            $updPosId = isset($body['pos_id']) ? (int) $body['pos_id'] : (int) $old['pos_id'];
            $pdo->prepare('UPDATE acara SET anggaran = :nom, pos_id = :pid WHERE id = :aid')
                ->execute(['nom' => $newNominal, 'pid' => $updPosId, 'aid' => (int) $old['acara_id']]);
        }

        // Sinkronisasi dua arah: jika transaksi ini terikat ke donasi_id, perbarui dana_terkumpul & dana_tersalurkan
        if (!empty($old['donasi_id']) && class_exists('DonasiController')) {
            DonasiController::syncSaldoDonasi($pdo, (int) $old['donasi_id']);
        }

        $updated = $pdo->query("
            SELECT t.*, k.nama_kategori, p.nama_pos, p.kode_pos, pr.nama_proyek
            FROM keuangan_transaksi t
            LEFT JOIN keuangan_kategori k ON t.kategori_id = k.id
            LEFT JOIN keuangan_pos p ON t.pos_id = p.id
            LEFT JOIN proyek pr ON t.proyek_id = pr.id
            WHERE t.id = $id
        ")->fetch();

        Response::json($updated, 'Transaksi keuangan berhasil diperbarui.');
    }

    public static function destroy(int $id): void
    {
        JwtHelper::requirePermission('keuangan', 'delete');
        $pdo = Database::getConnection();

        $oldStmt = $pdo->prepare('SELECT * FROM keuangan_transaksi WHERE id = :id');
        $oldStmt->execute(['id' => $id]);
        $old = $oldStmt->fetch();

        if ($old && !empty($old['acara_id'])) {
            $pdo->prepare('UPDATE acara SET anggaran = 0 WHERE id = :aid')
                ->execute(['aid' => (int) $old['acara_id']]);
        }

        $stmt = $pdo->prepare('DELETE FROM keuangan_transaksi WHERE id = :id');
        $stmt->execute(['id' => $id]);

        if ($old && !empty($old['proyek_id']) && class_exists('ProyekController')) {
            ProyekController::syncSaldoProyek($pdo, (int) $old['proyek_id']);
        }

        if ($old && !empty($old['donasi_id']) && class_exists('DonasiController')) {
            DonasiController::syncSaldoDonasi($pdo, (int) $old['donasi_id']);
        }

        Response::json(['id' => $id], 'Transaksi berhasil dihapus.');
    }

    // ==================== MASTER KATEGORI ====================
    public static function kategoriList(): void
    {
        JwtHelper::requirePermission('keuangan', 'read');
        $pdo = Database::getConnection();
        $tipe = $_GET['tipe'] ?? null;

        if ($tipe && in_array($tipe, ['pemasukan', 'pengeluaran'], true)) {
            $stmt = $pdo->prepare('SELECT * FROM keuangan_kategori WHERE tipe = :tipe ORDER BY nama_kategori ASC');
            $stmt->execute(['tipe' => $tipe]);
            $rows = $stmt->fetchAll();
        } else {
            $rows = $pdo->query('SELECT * FROM keuangan_kategori ORDER BY tipe ASC, nama_kategori ASC')->fetchAll();
        }

        Response::json($rows);
    }

    public static function kategoriStore(): void
    {
        JwtHelper::requirePermission('keuangan', 'create');
        $body = Response::getJsonBody();
        $nama = trim((string) ($body['nama_kategori'] ?? ''));
        $tipe = (string) ($body['tipe'] ?? 'pemasukan');

        if ($nama === '') {
            Response::error('Nama kategori wajib diisi.', 422);
        }

        $pdo = Database::getConnection();
        $stmt = $pdo->prepare('INSERT INTO keuangan_kategori (nama_kategori, tipe, keterangan) VALUES (:nama, :tipe, :ket)');
        $stmt->execute([
            'nama' => $nama,
            'tipe' => $tipe,
            'ket'  => $body['keterangan'] ?? null,
        ]);
        $id = (int) $pdo->lastInsertId();
        $row = $pdo->query("SELECT * FROM keuangan_kategori WHERE id = $id")->fetch();
        Response::json($row, 'Kategori berhasil ditambahkan.', 201);
    }

    public static function kategoriDestroy(int $id): void
    {
        JwtHelper::requirePermission('keuangan', 'delete');
        $pdo = Database::getConnection();
        $stmt = $pdo->prepare('DELETE FROM keuangan_kategori WHERE id = :id');
        $stmt->execute(['id' => $id]);
        Response::json(['id' => $id], 'Kategori berhasil dihapus.');
    }
}
