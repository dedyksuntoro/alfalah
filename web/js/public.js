/**
 * Logic Halaman Publik Masjid Al-Falah Gadang
 * Mengambil data langsung dari 1 Base URL API yang sama dengan aplikasi mobile.
 */
(function () {
  const api = window.AlfalahApi;

  let masjidProfile = {};
  let prayerData = null;
  let laporanData = null;
  let kajianList = [];
  let acaraList = [];
  let donasiList = [];
  let proyekList = [];

  function openModal(id) {
    const el = document.getElementById(id);
    if (el) el.classList.add('open');
  }

  function closeModal(id) {
    const el = document.getElementById(id);
    if (el) el.classList.remove('open');
  }

  document.querySelectorAll('[data-close]').forEach((btn) => {
    btn.addEventListener('click', () => closeModal(btn.getAttribute('data-close')));
  });

  document.querySelectorAll('.modal-backdrop').forEach((backdrop) => {
    backdrop.addEventListener('click', (e) => {
      if (e.target === backdrop) backdrop.classList.remove('open');
    });
  });

  // Mobile nav toggle
  const mobileBtn = document.getElementById('btn-mobile-menu');
  const navLinks = document.getElementById('nav-links');
  if (mobileBtn && navLinks) {
    mobileBtn.addEventListener('click', () => navLinks.classList.toggle('open'));
    navLinks.querySelectorAll('a, button').forEach((item) => {
      item.addEventListener('click', () => navLinks.classList.remove('open'));
    });
  }

  function getWaUrl(message = '') {
    const raw = String(masjidProfile.telepon || '').replace(/[^0-9]/g, '');
    if (!raw) return '#kontak';
    const normalized = raw.startsWith('0') ? '62' + raw.slice(1) : raw;
    const text = message ? `?text=${encodeURIComponent(message)}` : '';
    return `https://wa.me/${normalized}${text}`;
  }

  function openDonasiModal(programTitle = '') {
    const titleEl = document.getElementById('modal-donasi-title');
    const progEl = document.getElementById('modal-donasi-program');
    const qrisBox = document.getElementById('modal-qris-box');
    const qrisImg = document.getElementById('modal-qris-img');
    const bankRekEl = document.getElementById('modal-bank-rek');
    const bankAnEl = document.getElementById('modal-bank-an');
    const waLink = document.getElementById('modal-donasi-wa');

    if (programTitle) {
      titleEl.textContent = 'Ikut Beramal';
      progEl.textContent = 'Program: ' + programTitle;
      progEl.style.display = 'block';
    } else {
      titleEl.textContent = 'Salurkan Infaq & Donasi';
      progEl.style.display = 'none';
    }

    if (String(masjidProfile.has_qris || '') === '1') {
      qrisImg.src = api.getQrisImageUrl(masjidProfile.updated_at || Date.now());
      qrisBox.style.display = 'block';
    } else {
      qrisBox.style.display = 'none';
    }

    const bank = masjidProfile.nama_bank || 'BSI';
    const norek = masjidProfile.no_rekening || '-';
    const an = masjidProfile.atas_nama_rekening || masjidProfile.nama_masjid || 'DKM Masjid Al-Falah';

    bankRekEl.textContent = `${bank} — ${norek}`;
    bankAnEl.textContent = `a.n. ${an}`;
    waLink.href = getWaUrl(
      programTitle
        ? `Assalamu'alaikum Admin, saya ingin konfirmasi donasi untuk program "${programTitle}".`
        : `Assalamu'alaikum Admin, saya ingin konfirmasi infaq/donasi untuk Masjid Al-Falah.`
    );

    openModal('modal-donasi');
  }

  document.getElementById('btn-top-donasi')?.addEventListener('click', () => openDonasiModal());
  document.getElementById('btn-footer-donasi')?.addEventListener('click', () => openDonasiModal());

  document.getElementById('btn-copy-rek')?.addEventListener('click', async () => {
    const norek = String(masjidProfile.no_rekening || '').trim();
    if (!norek) return;
    try {
      await navigator.clipboard.writeText(norek);
      const btn = document.getElementById('btn-copy-rek');
      const old = btn.textContent;
      btn.textContent = 'Tersalin!';
      setTimeout(() => { btn.textContent = old; }, 1800);
    } catch (_) {
      alert('No. Rekening: ' + norek);
    }
  });

  // Load Masjid Profile
  async function loadMasjid() {
    try {
      const res = await api.request('/masjid', { skipAuth: true });
      masjidProfile = res.data || {};
      const nama = masjidProfile.nama_masjid || 'Masjid Al-Falah Gadang';
      const alamat = masjidProfile.alamat || 'Jl. Raya Gadang, Malang';
      const telp = masjidProfile.telepon || '-';

      document.getElementById('nav-masjid-name').textContent = nama;
      document.getElementById('nav-masjid-sub').textContent = masjidProfile.kota || 'Gadang';
      document.getElementById('footer-masjid-name').textContent = nama;
      document.getElementById('footer-alamat').textContent = alamat;
      document.getElementById('footer-wa').textContent = `WhatsApp: ${telp}`;

      const floatWa = document.getElementById('btn-float-wa');
      if (floatWa) {
        const waUrl = getWaUrl("Assalamu'alaikum Admin Masjid Al-Falah, saya ingin bertanya.");
        floatWa.href = waUrl;
      }
    } catch (e) {
      console.warn('Gagal memuat profil masjid:', e.message);
    }
  }

  // Load Hero Banner from API /banners
  async function loadHeroBanner() {
    try {
      const res = await api.request('/banners', { skipAuth: true });
      const list = Array.isArray(res.data) ? res.data.filter((b) => String(b.is_active) !== '0') : [];
      if (list.length > 0) {
        const first = list[0];
        const heroVisual = document.getElementById('hero-visual');
        const imgUrl = api.getBannerImageUrl(first.id, first.updated_at || '');
        heroVisual.innerHTML = `<img src="${api.escapeHtml(imgUrl)}" alt="Banner Program Masjid Al-Falah" />`;
      }
    } catch (e) {
      console.warn('Banner hero menggunakan fallback:', e.message);
    }
  }

  // Render Program Grid (Donasi + Proyek, dengan fallback elegan jika kosong)
  function renderPrograms() {
    const grid = document.getElementById('program-grid');
    const items = [];

    donasiList.forEach((d) => {
      if (String(d.status || 'aktif') !== 'aktif' && String(d.status) !== 'berjalan') return;
      items.push({
        tag: d.kategori ? String(d.kategori).toUpperCase() : 'DONASI',
        icon: '&#129330;',
        title: d.judul || 'Program Donasi',
        desc: d.cerita || d.penerima_manfaat || 'Bantuan sosial dan kemanusiaan jamaah.',
        help: d.penerima_manfaat ? `Penerima: ${d.penerima_manfaat}` : 'Bisa bantu: Dana, sembako, perlengkapan',
        collected: Number(d.dana_terkumpul || 0),
        target: Number(d.target_dana || 0),
      });
    });

    proyekList.forEach((p) => {
      if (String(p.status || 'berjalan') === 'dibatalkan') return;
      items.push({
        tag: 'PEMBANGUNAN',
        icon: '&#128332;',
        title: p.nama_proyek || 'Proyek Masjid',
        desc: p.deskripsi || 'Pembangunan dan pemeliharaan fasilitas masjid.',
        help: p.penanggung_jawab ? `PJ: ${p.penanggung_jawab}` : 'Bisa bantu: Wakaf tunai & material',
        collected: Number(p.dana_terkumpul || 0),
        target: Number(p.target_dana || 0),
      });
    });

    // Jika data berjalan baru di-reset (kosong), tampilkan program baseline masjid agar website tetap informatif
    const displayItems = items.length > 0 ? items.slice(0, 6) : [
      {
        tag: 'SOSIAL',
        icon: '&#127858;',
        title: 'Makan Siang Gratis Setiap Hari',
        desc: 'Berbagi makanan bergizi untuk jamaah, dhuafa, musafir, dan pekerja harian.',
        help: 'Bisa bantu: Dana, bahan makanan, tenaga',
        collected: 0,
        target: 0,
      },
      {
        tag: 'PENDIDIKAN',
        icon: '&#128214;',
        title: 'Santunan Anak Yatim & TPQ',
        desc: 'Dukungan biaya pendidikan, mushaf Al-Qur\'an, dan perlengkapan sekolah.',
        help: 'Bisa bantu: Dana, perlengkapan sekolah',
        collected: 0,
        target: 0,
      },
      {
        tag: 'INFAQ UMUM',
        icon: '&#128331;',
        title: 'Operasional & Kemakmuran Masjid',
        desc: 'Pemeliharaan sarana ibadah, kebersihan, dan layanan sosial 24 jam.',
        help: 'Bisa bantu: Infaq rutin & wakaf fasilitas',
        collected: 0,
        target: 0,
      },
    ];

    grid.innerHTML = displayItems.map((item) => {
      const hasTarget = item.target > 0;
      const pct = hasTarget ? Math.min(100, Math.round((item.collected / item.target) * 100)) : 0;
      return `
        <article class="program-card">
          <div class="program-thumb">
            <span class="program-tag">${api.escapeHtml(item.tag)}</span>
            <div class="program-icon">${item.icon}</div>
            <div style="font-size:12px;font-weight:700;opacity:0.8;">${api.escapeHtml(item.title)}</div>
          </div>
          <div class="program-body">
            <h3 class="program-title">${api.escapeHtml(item.title)}</h3>
            <p class="program-desc">${api.escapeHtml(item.desc)}</p>
            <div class="program-help">${api.escapeHtml(item.help)}</div>
            ${hasTarget ? `
              <div class="progress-wrap">
                <div class="progress-bar"><div class="progress-fill" style="width:${pct}%"></div></div>
                <div class="progress-meta">
                  <span>Terkumpul ${api.formatRupiah(item.collected)}</span>
                  <span>${pct}%</span>
                </div>
              </div>
            ` : ''}
            <div class="program-footer">
              <button type="button" class="btn btn-maroon btn-ikut-beramal" data-program="${api.escapeHtml(item.title)}">
                Ikut beramal
              </button>
            </div>
          </div>
        </article>
      `;
    }).join('');

    grid.querySelectorAll('.btn-ikut-beramal').forEach((btn) => {
      btn.addEventListener('click', () => openDonasiModal(btn.getAttribute('data-program') || ''));
    });
  }

  async function loadPrograms() {
    try {
      const [resDonasi, resProyek] = await Promise.allSettled([
        api.request('/donasi', { skipAuth: true }),
        api.request('/proyek', { skipAuth: true }),
      ]);
      donasiList = resDonasi.status === 'fulfilled' && Array.isArray(resDonasi.value.data) ? resDonasi.value.data : [];
      proyekList = resProyek.status === 'fulfilled' && Array.isArray(resProyek.value.data) ? resProyek.value.data : [];
    } catch (_) {}
    renderPrograms();
  }

  // Load Laporan Terbuka
  async function loadLaporan() {
    try {
      const now = new Date();
      const ym = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`;
      const res = await api.request(`/laporan?bulan=${ym}`, { skipAuth: true });
      laporanData = res.data || {};
      const kas = laporanData.kas || laporanData.ringkasan_kas || {};
      const pemasukan = kas.pemasukan_periode ?? kas.pemasukan_bulan_ini ?? 0;
      const pengeluaran = kas.pengeluaran_periode ?? kas.pengeluaran_bulan_ini ?? 0;
      const saldo = kas.saldo_akhir ?? 0;

      document.getElementById('lap-pemasukan').textContent = api.formatRupiah(pemasukan);
      document.getElementById('lap-pengeluaran').textContent = api.formatRupiah(pengeluaran);
      document.getElementById('lap-saldo').textContent = api.formatRupiah(saldo);
    } catch (e) {
      document.getElementById('lap-pemasukan').textContent = 'Rp 0';
      document.getElementById('lap-pengeluaran').textContent = 'Rp 0';
      document.getElementById('lap-saldo').textContent = 'Rp 0';
    }
  }

  // Load Kabar & Kajian
  async function loadAgenda() {
    try {
      const [resKajian, resAcara] = await Promise.allSettled([
        api.request('/kajian', { skipAuth: true }),
        api.request('/acara', { skipAuth: true }),
      ]);
      kajianList = resKajian.status === 'fulfilled' && Array.isArray(resKajian.value.data) ? resKajian.value.data : [];
      acaraList = resAcara.status === 'fulfilled' && Array.isArray(resAcara.value.data) ? resAcara.value.data : [];
    } catch (_) {}

    const combined = [];
    kajianList.slice(0, 3).forEach((k) => {
      const tgl = k.tipe === 'rutin' && k.hari_rutin ? `Setiap ${k.hari_rutin}` : api.formatDateId(k.tanggal);
      combined.push({ date: tgl, title: `Kajian: ${k.judul}`, sub: k.pemateri || '' });
    });
    acaraList.slice(0, 2).forEach((a) => {
      combined.push({ date: api.formatDateId(a.tanggal_mulai), title: a.nama_acara, sub: a.waktu || '' });
    });

    const listEl = document.getElementById('kabar-list');
    if (combined.length === 0) {
      listEl.innerHTML = `<div class="agenda-item">Belum ada agenda kajian atau kegiatan terjadwal saat ini.</div>`;
    } else {
      listEl.innerHTML = combined.slice(0, 4).map((item) => `
        <div class="agenda-item">
          <span class="agenda-date">[${api.escapeHtml(item.date)}]</span>
          ${api.escapeHtml(item.title)}
          ${item.sub ? `<span style="color:var(--text-muted);">— ${api.escapeHtml(item.sub)}</span>` : ''}
        </div>
      `).join('');
    }
  }

  // Modal Laporan Lengkap
  document.getElementById('btn-open-laporan')?.addEventListener('click', async () => {
    openModal('modal-laporan');
    const body = document.getElementById('modal-laporan-body');
    body.innerHTML = 'Memuat rincian laporan...';
    try {
      const [resLap, resKeu] = await Promise.allSettled([
        laporanData ? Promise.resolve({ data: laporanData }) : api.request('/laporan', { skipAuth: true }),
        api.request('/keuangan?limit=12', { skipAuth: true }),
      ]);
      const lap = resLap.status === 'fulfilled' ? (resLap.value.data || {}) : {};
      const kas = lap.kas || lap.ringkasan_kas || {};
      const keuObj = resKeu.status === 'fulfilled' ? (resKeu.value.data || {}) : {};
      const txs = Array.isArray(keuObj.transaksi) ? keuObj.transaksi : (Array.isArray(keuObj) ? keuObj : []);

      body.innerHTML = `
        <div class="highlights-strip" style="padding-top:0;margin-bottom:18px;grid-template-columns:repeat(3,1fr);">
          <div class="highlight-item" style="flex-direction:column;gap:4px;">
            <span style="font-size:12px;color:var(--text-muted);">Pemasukan Bulan Ini</span>
            <span style="font-size:16px;color:var(--emerald);">${api.formatRupiah(kas.pemasukan_periode ?? 0)}</span>
          </div>
          <div class="highlight-item" style="flex-direction:column;gap:4px;">
            <span style="font-size:12px;color:var(--text-muted);">Pengeluaran Bulan Ini</span>
            <span style="font-size:16px;color:var(--maroon);">${api.formatRupiah(kas.pengeluaran_periode ?? 0)}</span>
          </div>
          <div class="highlight-item" style="flex-direction:column;gap:4px;">
            <span style="font-size:12px;color:var(--text-muted);">Saldo Kas Akhir</span>
            <span style="font-size:16px;color:var(--maroon-dark);">${api.formatRupiah(kas.saldo_akhir ?? 0)}</span>
          </div>
        </div>
        <h4 style="margin:0 0 10px;">Mutasi Transaksi Terbaru</h4>
        <div class="table-wrap">
          <table class="data-table">
            <thead>
              <tr><th>Tanggal</th><th>Keterangan</th><th>Pos</th><th>Nominal</th></tr>
            </thead>
            <tbody>
              ${txs.length === 0 ? '<tr><td colspan="4">Belum ada transaksi tercatat.</td></tr>' : txs.slice(0, 12).map((t) => `
                <tr>
                  <td>${api.escapeHtml(api.formatDateId(t.tanggal))}</td>
                  <td>${api.escapeHtml(t.judul || '-')}</td>
                  <td>${api.escapeHtml(t.nama_pos || '-')}</td>
                  <td style="font-weight:700;color:${t.tipe === 'pemasukan' ? 'var(--emerald)' : 'var(--maroon)'};">
                    ${t.tipe === 'pemasukan' ? '+' : '-'} ${api.formatRupiah(t.nominal)}
                  </td>
                </tr>
              `).join('')}
            </tbody>
          </table>
        </div>
      `;
    } catch (e) {
      body.innerHTML = `<p style="color:var(--maroon);">Gagal memuat laporan: ${api.escapeHtml(e.message)}</p>`;
    }
  });

  // Modal Semua Agenda
  document.getElementById('btn-open-agenda')?.addEventListener('click', () => {
    openModal('modal-agenda');
    const body = document.getElementById('modal-agenda-body');
    const kajianHtml = kajianList.length === 0
      ? '<p style="color:var(--text-muted);">Belum ada jadwal kajian.</p>'
      : kajianList.map((k) => `
          <div class="info-row" style="align-items:flex-start;">
            <div>
              <strong>${api.escapeHtml(k.judul)}</strong>
              <div style="font-size:12.5px;color:var(--text-muted);">Pemateri: ${api.escapeHtml(k.pemateri || '-')} • Lokasi: ${api.escapeHtml(k.lokasi || 'Masjid')}</div>
            </div>
            <span style="font-size:12.5px;font-weight:700;color:var(--maroon);white-space:nowrap;">
              ${api.escapeHtml(k.tipe === 'rutin' ? `Setiap ${k.hari_rutin || ''}` : api.formatDateId(k.tanggal))} (${api.escapeHtml(String(k.waktu_mulai || '').slice(0, 5))})
            </span>
          </div>
        `).join('');

    const acaraHtml = acaraList.length === 0
      ? '<p style="color:var(--text-muted);">Belum ada agenda kegiatan.</p>'
      : acaraList.map((a) => `
          <div class="info-row" style="align-items:flex-start;">
            <div>
              <strong>${api.escapeHtml(a.nama_acara)}</strong>
              <div style="font-size:12.5px;color:var(--text-muted);">Lokasi: ${api.escapeHtml(a.lokasi || '-')}</div>
            </div>
            <span style="font-size:12.5px;font-weight:700;color:var(--maroon);white-space:nowrap;">
              ${api.escapeHtml(api.formatDateId(a.tanggal_mulai))}
            </span>
          </div>
        `).join('');

    body.innerHTML = `
      <h4 style="margin:0 0 10px;color:var(--maroon-dark);">Jadwal Kajian Masjid</h4>
      <div class="info-box" style="margin-bottom:20px;">${kajianHtml}</div>
      <h4 style="margin:0 0 10px;color:var(--maroon-dark);">Agenda Acara &amp; PHBI</h4>
      <div class="info-box">${acaraHtml}</div>
    `;
  });

  // Modal Jadwal Shalat
  document.getElementById('btn-open-sholat')?.addEventListener('click', async () => {
    openModal('modal-sholat');
    const metaEl = document.getElementById('sholat-meta');
    const gridEl = document.getElementById('sholat-grid');
    metaEl.textContent = 'Memuat jadwal shalat...';
    try {
      const res = await api.request('/waktu-sholat', { skipAuth: true });
      prayerData = res.data || {};
      const times = prayerData.times || prayerData.jadwal_hari_ini || {};
      const kota = prayerData.config?.kota || masjidProfile.kota || 'Malang';
      const today = new Date().toLocaleDateString('id-ID', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
      metaEl.textContent = `${kota} • ${today}`;

      const order = [
        ['imsak', 'Imsak'],
        ['subuh', 'Subuh'],
        ['terbit', 'Terbit'],
        ['dhuha', 'Dhuha'],
        ['dzuhur', 'Dzuhur'],
        ['ashar', 'Ashar'],
        ['maghrib', 'Maghrib'],
        ['isya', 'Isya'],
      ];
      const nextName = String(prayerData.next_prayer?.nama || '').toLowerCase();
      gridEl.innerHTML = order.map(([key, label]) => `
        <div class="prayer-item ${nextName === key ? 'next' : ''}">
          <span>${label}</span>
          <strong>${api.escapeHtml(times[key] || '--:--')} WIB</strong>
        </div>
      `).join('');
    } catch (e) {
      metaEl.textContent = 'Gagal memuat jadwal shalat: ' + e.message;
    }
  });

  // Modal Kalkulator Zakat
  const zakatTypeEl = document.getElementById('zakat-type');
  zakatTypeEl?.addEventListener('change', () => {
    const isFitrah = zakatTypeEl.value === 'fitrah';
    document.getElementById('zakat-fields-income').style.display = isFitrah ? 'none' : 'block';
    document.getElementById('zakat-fields-fitrah').style.display = isFitrah ? 'block' : 'none';
    document.getElementById('zakat-result').style.display = 'none';
  });

  document.getElementById('btn-open-zakat')?.addEventListener('click', () => openModal('modal-zakat'));

  document.getElementById('btn-calc-zakat')?.addEventListener('click', () => {
    const type = zakatTypeEl.value;
    let nominal = 0;
    let note = '';
    if (type === 'fitrah') {
      const jiwa = Math.max(1, Number(document.getElementById('zakat-jiwa').value || 1));
      const harga = Math.max(0, Number(document.getElementById('zakat-harga-beras').value || 0));
      nominal = jiwa * harga;
      note = `Perhitungan ${jiwa} jiwa × ${api.formatRupiah(harga)} per jiwa.`;
    } else {
      const amount = Math.max(0, Number(document.getElementById('zakat-amount').value || 0));
      nominal = Math.round(amount * 0.025);
      note = type === 'penghasilan'
        ? '2.5% dari penghasilan bulanan/tahunan (jika telah mencapai nisab).'
        : '2.5% dari total harta simpanan yang telah mencapai nisab & haul 1 tahun.';
    }
    document.getElementById('zakat-nominal').textContent = api.formatRupiah(nominal);
    document.getElementById('zakat-note').textContent = note;
    document.getElementById('zakat-result').style.display = 'block';
  });

  document.getElementById('btn-zakat-bayar')?.addEventListener('click', () => {
    closeModal('modal-zakat');
    const nominalText = document.getElementById('zakat-nominal').textContent;
    openDonasiModal(`Penyaluran Zakat (${nominalText})`);
  });

  // Init semua data saat halaman dibuka
  loadMasjid();
  loadHeroBanner();
  loadPrograms();
  loadLaporan();
  loadAgenda();
})();
