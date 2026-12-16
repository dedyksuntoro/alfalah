<?php
declare(strict_types=1);

class JamaahController
{
    public static function index(): void
    {
        JwtHelper::requirePermission('jamaah', 'read');
        $pdo = Database::getConnection();

        $status = $_GET['status'] ?? null;
        $search = trim((string) ($_GET['search'] ?? ''));

        $where = ['1=1'];
        $params = [];

        if ($status !== null && $status !== '' && $status !== 'semua') {
            $where[] = 'j.status = :status';
            $params['status'] = $status;
        }

        if ($search !== '') {
            $where[] = '(j.nama LIKE :q OR j.no_hp LIKE :q OR j.alamat LIKE :q OR j.pekerjaan LIKE :q OR j.keahlian LIKE :q)';
            $params['q'] = '%' . $search . '%';
        }

        $sql = '
            SELECT j.*,
                   (SELECT COUNT(*) FROM jamaah_anak WHERE jamaah_id = j.id) AS jumlah_anak
            FROM jamaah j
            WHERE ' . implode(' AND ', $where) . '
            ORDER BY j.id DESC
        ';

        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $rows = $stmt->fetchAll();

        // Ambil data anak untuk tiap baris jamaah
        if (!empty($rows)) {
            $ids = array_column($rows, 'id');
            $inClause = implode(',', array_map('intval', $ids));
            $anakRows = $pdo->query("SELECT * FROM jamaah_anak WHERE jamaah_id IN ($inClause) ORDER BY id ASC")->fetchAll();

            $anakMap = [];
            foreach ($anakRows as $a) {
                $anakMap[$a['jamaah_id']][] = $a;
            }

            foreach ($rows as &$r) {
                $r['penghasilan_min'] = (float) ($r['penghasilan_min'] ?? 0);
                $r['penghasilan_max'] = (float) ($r['penghasilan_max'] ?? 0);
                $r['jumlah_tanggungan'] = (int) ($r['jumlah_tanggungan'] ?? 0);
                $r['jumlah_anak'] = (int) ($r['jumlah_anak'] ?? 0);
                $r['anak'] = $anakMap[$r['id']] ?? [];
            }
        }

        Response::json($rows);
    }

    public static function show(int $id): void
    {
        JwtHelper::requirePermission('jamaah', 'read');
        $pdo = Database::getConnection();

        $stmt = $pdo->prepare('SELECT * FROM jamaah WHERE id = :id LIMIT 1');
        $stmt->execute(['id' => $id]);
        $row = $stmt->fetch();
        if (!$row) {
            Response::error('Data jamaah tidak ditemukan.', 404);
        }

        $stmtAnak = $pdo->prepare('SELECT * FROM jamaah_anak WHERE jamaah_id = :id ORDER BY id ASC');
        $stmtAnak->execute(['id' => $id]);
        $row['anak'] = $stmtAnak->fetchAll();
        $row['penghasilan_min'] = (float) ($row['penghasilan_min'] ?? 0);
        $row['penghasilan_max'] = (float) ($row['penghasilan_max'] ?? 0);
        $row['jumlah_tanggungan'] = (int) ($row['jumlah_tanggungan'] ?? 0);

        Response::json($row);
    }

    public static function store(): void
    {
        JwtHelper::requirePermission('jamaah', 'create');
        $body = Response::getJsonBody();

        $nama   = trim((string) ($body['nama'] ?? ''));
        $status = trim((string) ($body['status'] ?? 'jamaah'));
        $noHp   = trim((string) ($body['no_hp'] ?? ''));
        $alamat = trim((string) ($body['alamat'] ?? ''));

        if ($nama === '' || $status === '' || $noHp === '' || $alamat === '') {
            Response::error('Nama lengkap, status jamaah, nomor HP, dan alamat wajib diisi.', 422);
        }

        // Validasi kondisional Mustahik
        $asnaf = trim((string) ($body['kategori_asnaf'] ?? ''));
        $pMin  = isset($body['penghasilan_min']) ? (float) $body['penghasilan_min'] : 0.0;
        $pMax  = isset($body['penghasilan_max']) ? (float) $body['penghasilan_max'] : 0.0;
        $tanggungan = isset($body['jumlah_tanggungan']) ? (int) $body['jumlah_tanggungan'] : 0;

        if ($status === 'mustahik') {
            if ($asnaf === '') {
                Response::error('Kategori asnaf wajib dipilih untuk status Mustahik.', 422);
            }
            if ($pMin < 0 || $pMax < 0 || ($pMax > 0 && $pMax < $pMin)) {
                Response::error('Rentang penghasilan tidak valid.', 422);
            }
        }

        // Validasi kondisional Yatim / Dhuafa
        $statusOrtu  = trim((string) ($body['status_orang_tua'] ?? ''));
        $pendidikan  = trim((string) ($body['pendidikan'] ?? ''));
        if ($status === 'yatim_dhuafa' || $status === 'yatim / dhuafa') {
            if ($statusOrtu === '') {
                Response::error('Status orang tua wajib dipilih untuk status Yatim / Dhuafa.', 422);
            }
            if ($pendidikan === '') {
                Response::error('Jenjang pendidikan wajib dipilih untuk status Yatim / Dhuafa.', 422);
            }
        }

        $pdo = Database::getConnection();
        $pdo->beginTransaction();

        try {
            $stmt = $pdo->prepare('
                INSERT INTO jamaah (
                    nama, no_hp, alamat, tanggal_lahir, pekerjaan, keahlian, status,
                    kategori_asnaf, penghasilan_min, penghasilan_max, jumlah_tanggungan,
                    bantuan_pemerintah, kondisi_khusus,
                    status_orang_tua, pendidikan, kebutuhan_utama, catatan
                ) VALUES (
                    :nama, :no_hp, :alamat, :tgl_lahir, :pekerjaan, :keahlian, :status,
                    :asnaf, :p_min, :p_max, :tanggungan,
                    :bantuan_pemerintah, :kondisi_khusus,
                    :status_ortu, :pendidikan, :kebutuhan_utama, :catatan
                )
            ');

            $stmt->execute([
                'nama'               => $nama,
                'no_hp'              => $noHp,
                'alamat'             => $alamat,
                'tgl_lahir'          => !empty($body['tanggal_lahir']) ? $body['tanggal_lahir'] : null,
                'pekerjaan'          => !empty($body['pekerjaan']) ? trim((string) $body['pekerjaan']) : null,
                'keahlian'           => !empty($body['keahlian']) ? trim((string) $body['keahlian']) : null,
                'status'             => $status,
                'asnaf'              => $status === 'mustahik' ? $asnaf : null,
                'p_min'              => $status === 'mustahik' ? $pMin : 0.0,
                'p_max'              => $status === 'mustahik' ? $pMax : 0.0,
                'tanggungan'         => $status === 'mustahik' ? $tanggungan : 0,
                'bantuan_pemerintah' => $status === 'mustahik' && !empty($body['bantuan_pemerintah']) ? trim((string) $body['bantuan_pemerintah']) : null,
                'kondisi_khusus'     => $status === 'mustahik' && !empty($body['kondisi_khusus']) ? trim((string) $body['kondisi_khusus']) : null,
                'status_ortu'        => ($status === 'yatim_dhuafa' || $status === 'yatim / dhuafa') ? $statusOrtu : null,
                'pendidikan'         => ($status === 'yatim_dhuafa' || $status === 'yatim / dhuafa') ? $pendidikan : null,
                'kebutuhan_utama'    => ($status === 'yatim_dhuafa' || $status === 'yatim / dhuafa') && !empty($body['kebutuhan_utama']) ? trim((string) $body['kebutuhan_utama']) : null,
                'catatan'            => !empty($body['catatan']) ? trim((string) $body['catatan']) : null,
            ]);

            $jamaahId = (int) $pdo->lastInsertId();

            // Simpan data anak dinamis jika ada
            if (!empty($body['anak']) && is_array($body['anak'])) {
                $insAnak = $pdo->prepare('
                    INSERT INTO jamaah_anak (jamaah_id, nama_anak, tanggal_lahir, umur, nama_sekolah)
                    VALUES (:jid, :nama, :tgl, :umur, :sekolah)
                ');

                foreach ($body['anak'] as $a) {
                    $namaAnak = trim((string) ($a['nama_anak'] ?? ''));
                    if ($namaAnak === '') continue;

                    $tglAnak = !empty($a['tanggal_lahir']) ? trim((string) $a['tanggal_lahir']) : null;
                    $umurAnak = isset($a['umur']) && $a['umur'] !== '' ? (int) $a['umur'] : null;

                    if ($umurAnak === null && $tglAnak !== null) {
                        try {
                            $now = new DateTime();
                            $birth = new DateTime($tglAnak);
                            $umurAnak = $birth->diff($now)->y;
                        } catch (Throwable $_) {}
                    }

                    $insAnak->execute([
                        'jid'     => $jamaahId,
                        'nama'    => $namaAnak,
                        'tgl'     => $tglAnak,
                        'umur'    => $umurAnak,
                        'sekolah' => !empty($a['nama_sekolah']) ? trim((string) $a['nama_sekolah']) : null,
                    ]);
                }
            }

            $pdo->commit();

            $created = $pdo->query("SELECT * FROM jamaah WHERE id = $jamaahId")->fetch();
            $created['anak'] = $pdo->query("SELECT * FROM jamaah_anak WHERE jamaah_id = $jamaahId")->fetchAll();

            Response::json($created, 'Data jamaah berhasil ditambahkan.', 201);
        } catch (Throwable $e) {
            $pdo->rollBack();
            Response::error('Gagal menambahkan data jamaah: ' . $e->getMessage(), 500);
        }
    }

    public static function update(int $id): void
    {
        JwtHelper::requirePermission('jamaah', 'update');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $stmtOld = $pdo->prepare('SELECT * FROM jamaah WHERE id = :id LIMIT 1');
        $stmtOld->execute(['id' => $id]);
        $old = $stmtOld->fetch();
        if (!$old) {
            Response::error('Data jamaah tidak ditemukan.', 404);
        }

        $nama   = isset($body['nama']) ? trim((string) $body['nama']) : $old['nama'];
        $status = isset($body['status']) ? trim((string) $body['status']) : $old['status'];
        $noHp   = isset($body['no_hp']) ? trim((string) $body['no_hp']) : $old['no_hp'];
        $alamat = isset($body['alamat']) ? trim((string) $body['alamat']) : $old['alamat'];

        if ($nama === '' || $status === '' || $noHp === '' || $alamat === '') {
            Response::error('Nama lengkap, status jamaah, nomor HP, dan alamat wajib diisi.', 422);
        }

        $asnaf = isset($body['kategori_asnaf']) ? trim((string) $body['kategori_asnaf']) : (string) ($old['kategori_asnaf'] ?? '');
        $pMin  = isset($body['penghasilan_min']) ? (float) $body['penghasilan_min'] : (float) ($old['penghasilan_min'] ?? 0);
        $pMax  = isset($body['penghasilan_max']) ? (float) $body['penghasilan_max'] : (float) ($old['penghasilan_max'] ?? 0);
        $tanggungan = isset($body['jumlah_tanggungan']) ? (int) $body['jumlah_tanggungan'] : (int) ($old['jumlah_tanggungan'] ?? 0);

        if ($status === 'mustahik') {
            if ($asnaf === '') {
                Response::error('Kategori asnaf wajib dipilih untuk status Mustahik.', 422);
            }
        }

        $statusOrtu = isset($body['status_orang_tua']) ? trim((string) $body['status_orang_tua']) : (string) ($old['status_orang_tua'] ?? '');
        $pendidikan = isset($body['pendidikan']) ? trim((string) $body['pendidikan']) : (string) ($old['pendidikan'] ?? '');
        if ($status === 'yatim_dhuafa' || $status === 'yatim / dhuafa') {
            if ($statusOrtu === '') {
                Response::error('Status orang tua wajib dipilih untuk status Yatim / Dhuafa.', 422);
            }
            if ($pendidikan === '') {
                Response::error('Jenjang pendidikan wajib dipilih untuk status Yatim / Dhuafa.', 422);
            }
        }

        $pdo->beginTransaction();
        try {
            $stmt = $pdo->prepare('
                UPDATE jamaah SET
                    nama = :nama,
                    no_hp = :no_hp,
                    alamat = :alamat,
                    tanggal_lahir = :tgl_lahir,
                    pekerjaan = :pekerjaan,
                    keahlian = :keahlian,
                    status = :status,
                    kategori_asnaf = :asnaf,
                    penghasilan_min = :p_min,
                    penghasilan_max = :p_max,
                    jumlah_tanggungan = :tanggungan,
                    bantuan_pemerintah = :bantuan_pemerintah,
                    kondisi_khusus = :kondisi_khusus,
                    status_orang_tua = :status_ortu,
                    pendidikan = :pendidikan,
                    kebutuhan_utama = :kebutuhan_utama,
                    catatan = :catatan
                WHERE id = :id
            ');

            $stmt->execute([
                'id'                 => $id,
                'nama'               => $nama,
                'no_hp'              => $noHp,
                'alamat'             => $alamat,
                'tgl_lahir'          => array_key_exists('tanggal_lahir', $body) ? (!empty($body['tanggal_lahir']) ? $body['tanggal_lahir'] : null) : $old['tanggal_lahir'],
                'pekerjaan'          => array_key_exists('pekerjaan', $body) ? (!empty($body['pekerjaan']) ? trim((string) $body['pekerjaan']) : null) : $old['pekerjaan'],
                'keahlian'           => array_key_exists('keahlian', $body) ? (!empty($body['keahlian']) ? trim((string) $body['keahlian']) : null) : $old['keahlian'],
                'status'             => $status,
                'asnaf'              => $status === 'mustahik' ? $asnaf : null,
                'p_min'              => $status === 'mustahik' ? $pMin : 0.0,
                'p_max'              => $status === 'mustahik' ? $pMax : 0.0,
                'tanggungan'         => $status === 'mustahik' ? $tanggungan : 0,
                'bantuan_pemerintah' => $status === 'mustahik' ? (array_key_exists('bantuan_pemerintah', $body) ? (!empty($body['bantuan_pemerintah']) ? trim((string) $body['bantuan_pemerintah']) : null) : $old['bantuan_pemerintah']) : null,
                'kondisi_khusus'     => $status === 'mustahik' ? (array_key_exists('kondisi_khusus', $body) ? (!empty($body['kondisi_khusus']) ? trim((string) $body['kondisi_khusus']) : null) : $old['kondisi_khusus']) : null,
                'status_ortu'        => ($status === 'yatim_dhuafa' || $status === 'yatim / dhuafa') ? $statusOrtu : null,
                'pendidikan'         => ($status === 'yatim_dhuafa' || $status === 'yatim / dhuafa') ? $pendidikan : null,
                'kebutuhan_utama'    => ($status === 'yatim_dhuafa' || $status === 'yatim / dhuafa') ? (array_key_exists('kebutuhan_utama', $body) ? (!empty($body['kebutuhan_utama']) ? trim((string) $body['kebutuhan_utama']) : null) : $old['kebutuhan_utama']) : null,
                'catatan'            => array_key_exists('catatan', $body) ? (!empty($body['catatan']) ? trim((string) $body['catatan']) : null) : $old['catatan'],
            ]);

            // Sinkronisasi data anak jika disertakan di payload
            if (array_key_exists('anak', $body) && is_array($body['anak'])) {
                $pdo->prepare('DELETE FROM jamaah_anak WHERE jamaah_id = :id')->execute(['id' => $id]);

                $insAnak = $pdo->prepare('
                    INSERT INTO jamaah_anak (jamaah_id, nama_anak, tanggal_lahir, umur, nama_sekolah)
                    VALUES (:jid, :nama, :tgl, :umur, :sekolah)
                ');

                foreach ($body['anak'] as $a) {
                    $namaAnak = trim((string) ($a['nama_anak'] ?? ''));
                    if ($namaAnak === '') continue;

                    $tglAnak = !empty($a['tanggal_lahir']) ? trim((string) $a['tanggal_lahir']) : null;
                    $umurAnak = isset($a['umur']) && $a['umur'] !== '' ? (int) $a['umur'] : null;

                    if ($umurAnak === null && $tglAnak !== null) {
                        try {
                            $now = new DateTime();
                            $birth = new DateTime($tglAnak);
                            $umurAnak = $birth->diff($now)->y;
                        } catch (Throwable $_) {}
                    }

                    $insAnak->execute([
                        'jid'     => $id,
                        'nama'    => $namaAnak,
                        'tgl'     => $tglAnak,
                        'umur'    => $umurAnak,
                        'sekolah' => !empty($a['nama_sekolah']) ? trim((string) $a['nama_sekolah']) : null,
                    ]);
                }
            }

            $pdo->commit();

            $updated = $pdo->query("SELECT * FROM jamaah WHERE id = $id")->fetch();
            $updated['anak'] = $pdo->query("SELECT * FROM jamaah_anak WHERE jamaah_id = $id")->fetchAll();

            Response::json($updated, 'Data jamaah berhasil diperbarui.');
        } catch (Throwable $e) {
            $pdo->rollBack();
            Response::error('Gagal memperbarui data jamaah: ' . $e->getMessage(), 500);
        }
    }

    public static function destroy(int $id): void
    {
        JwtHelper::requirePermission('jamaah', 'delete');
        $pdo = Database::getConnection();

        $stmt = $pdo->prepare('DELETE FROM jamaah WHERE id = :id');
        $stmt->execute(['id' => $id]);
        Response::json(['id' => $id], 'Data jamaah berhasil dihapus.');
    }

    // ==================== MASTER ASNAF (KATEGORI ASNAF) ====================
    public static function asnafList(): void
    {
        JwtHelper::requirePermission('jamaah', 'read');
        $pdo = Database::getConnection();
        $rows = $pdo->query('SELECT * FROM jamaah_asnaf ORDER BY id ASC')->fetchAll();
        Response::json($rows);
    }

    public static function asnafStore(): void
    {
        JwtHelper::requirePermission('jamaah', 'create');
        $body = Response::getJsonBody();
        $nama = trim((string) ($body['nama_asnaf'] ?? ''));
        $ket  = trim((string) ($body['keterangan'] ?? ''));

        if ($nama === '') {
            Response::error('Nama kategori asnaf wajib diisi.', 422);
        }

        $pdo = Database::getConnection();

        // Cek duplikasi nama asnaf
        $chk = $pdo->prepare('SELECT * FROM jamaah_asnaf WHERE LOWER(nama_asnaf) = LOWER(:n) LIMIT 1');
        $chk->execute(['n' => $nama]);
        $exist = $chk->fetch();
        if ($exist) {
            Response::json($exist, 'Kategori asnaf sudah terdaftar.');
            return;
        }

        $ins = $pdo->prepare('INSERT INTO jamaah_asnaf (nama_asnaf, keterangan) VALUES (:n, :k)');
        $ins->execute(['n' => $nama, 'k' => $ket !== '' ? $ket : null]);

        $id = (int) $pdo->lastInsertId();
        $row = $pdo->query("SELECT * FROM jamaah_asnaf WHERE id = $id")->fetch();
        Response::json($row, 'Kategori asnaf berhasil ditambahkan.', 201);
    }
}

