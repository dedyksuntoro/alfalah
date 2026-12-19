/**
 * Portal Publik Masjid Al-Falah Gadang (Multi-View SPA + 1 Base URL API)
 */
(function () {
  const api = window.AlfalahApi;
  const ROUTES = ['beranda', 'program', 'laporan', 'kabar', 'sholat', 'kontak'];

  let masjidProfile = {};
  let prayerData = null;
  let laporanData = null;
  let transaksiList = [];
  let kajianList = [];
  let acaraList = [];
  let donasiList = [];
  let proyekList = [];
  let bannerList = [];

  let programFilter = 'all';
  let programQuery = '';
  let laporanTxFilter = '';
  let laporanBulan = (() => {
    const n = new Date();
    return `${n.getFullYear()}-${String(n.getMonth() + 1).padStart(2, '0')}`;
  })();
  let kabarTab = 'kajian';

  function showToast(msg) {
    const el = document.getElementById('public-toast');
    if (!el) return;
    el.textContent = msg;
    el.classList.add('show');
    clearTimeout(el._timer);
    el._timer = setTimeout(() => el.classList.remove('show'), 2600);
  }

  // ---------- Router ----------
  function navigateTo(route) {
    const target = ROUTES.includes(route) ? route : 'beranda';
    document.querySelectorAll('.view-section').forEach((sec) => {
      sec.classList.toggle('active', sec.id === `view-${target}`);
    });
    document.querySelectorAll('.nav-link[data-route]').forEach((link) => {
      link.classList.toggle('active', link.getAttribute('data-route') === target);
    });
    window.scrollTo({ top: 0, behavior: 'smooth' });
  }

  function handleHash() {
    const hash = (window.location.hash || '#beranda').replace('#', '');
    navigateTo(hash);
  }

  window.addEventListener('hashchange', handleHash);

  // Mobile nav toggle
  const mobileBtn = document.getElementById('btn-mobile-menu');
  const navLinks = document.getElementById('nav-links');
  mobileBtn?.addEventListener('click', () => navLinks.classList.toggle('open'));
  navLinks?.querySelectorAll('a, button').forEach((el) => {
    el.addEventListener('click', () => navLinks.classList.remove('open'));
  });

  // Modals
  function openModal(id) {
    document.getElementById(id)?.classList.add('open');
  }
  function closeModal(id) {
    document.getElementById(id)?.classList.remove('open');
  }
  document.querySelectorAll('[data-close]').forEach((b) => {
    b.addEventListener('click', () => closeModal(b.getAttribute('data-close')));
  });
  document.querySelectorAll('.modal-backdrop').forEach((bd) => {
    bd.addEventListener('click', (e) => { if (e.target === bd) bd.classList.remove('open'); });
  });

  function getWaUrl(message = '') {
    const raw = String(masjidProfile.kontak_wa || '').replace(/[^0-9]/g, '');
    if (!raw) return '#kontak';
    const normalized = raw.startsWith('0') ? '62' + raw.slice(1) : raw;
    return `https://wa.me/${normalized}${message ? `?text=${encodeURIComponent(message)}` : ''}`;
  }

  function copyRekening() {
    const norek = String(masjidProfile.bank_nomor || '').trim();
    if (!norek) return showToast('Nomor rekening belum tersedia.');
    if (navigator.clipboard) {
      navigator.clipboard.writeText(norek).then(() => showToast('Nomor rekening disalin: ' + norek));
    } else {
      showToast('No. Rekening: ' + norek);
    }
  }

  function openDonasiModal(programTitle = '') {
    const titleEl = document.getElementById('modal-donasi-title');
    const progEl = document.getElementById('modal-donasi-program');
    const qrisBox = document.getElementById('modal-qris-box');
    const qrisImg = document.getElementById('modal-qris-img');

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

    const bank = masjidProfile.bank_nama || 'BSI';
    const norek = masjidProfile.bank_nomor || '-';
    const an = masjidProfile.bank_atas_nama || masjidProfile.nama_masjid || 'DKM Masjid Al-Falah';

    document.getElementById('modal-bank-rek').textContent = `${bank} — ${norek}`;
    document.getElementById('modal-bank-an').textContent = `a.n. ${an}`;
    document.getElementById('modal-donasi-wa').href = getWaUrl(
      programTitle
        ? `Assalamu'alaikum Admin, saya ingin konfirmasi donasi untuk program "${programTitle}".`
        : `Assalamu'alaikum Admin, saya ingin konfirmasi infaq/donasi untuk Masjid Al-Falah.`
    );
    openModal('modal-donasi');
  }

  document.getElementById('btn-top-donasi')?.addEventListener('click', () => openDonasiModal());
  document.getElementById('btn-footer-donasi')?.addEventListener('click', () => openDonasiModal());
  document.getElementById('btn-copy-rek')?.addEventListener('click', copyRekening);
  document.getElementById('btn-kontak-copy')?.addEventListener('click', copyRekening);

  // ---------- 1. Muat Semua Data Publik dari 1 Endpoint Aman (/public/overview) ----------
  function applyMasjidProfile(data) {
    masjidProfile = data || {};
    const nama = masjidProfile.nama_masjid || 'Masjid Al-Falah Gadang';
    const kota = masjidProfile.kota || 'Gadang';
    const alamat = masjidProfile.alamat || 'Jl. Raya Gadang, Malang';
    const telp = masjidProfile.kontak_wa || '-';

    document.getElementById('nav-masjid-name').textContent = nama;
    document.getElementById('nav-masjid-sub').textContent = kota;
    document.getElementById('footer-masjid-name').textContent = nama;
    document.getElementById('footer-alamat').textContent = alamat;
    document.getElementById('footer-wa').textContent = `WhatsApp: ${telp}`;

    document.getElementById('kontak-nama').textContent = nama;
    document.getElementById('kontak-kota').textContent = kota;
    document.getElementById('kontak-alamat').textContent = alamat;
    document.getElementById('kontak-telp').textContent = telp;
    document.getElementById('kontak-wa-btn').href = getWaUrl("Assalamu'alaikum Admin Masjid Al-Falah.");

    const bank = masjidProfile.bank_nama || 'BSI';
    const norek = masjidProfile.bank_nomor || '-';
    const an = masjidProfile.bank_atas_nama || nama;
    document.getElementById('kontak-bank-rek').textContent = `${bank} — ${norek}`;
    document.getElementById('kontak-bank-an').textContent = `a.n. ${an}`;

    const kQrisBox = document.getElementById('kontak-qris-box');
    if (String(masjidProfile.has_qris || '') === '1') {
      document.getElementById('kontak-qris-img').src = api.getQrisImageUrl(masjidProfile.updated_at || '');
      kQrisBox.style.display = 'block';
    } else {
      kQrisBox.style.display = 'none';
    }
  }

  let heroBannerIdx = 0;
  function renderHeroBannerSlide(idx) {
    if (bannerList.length === 0) return;
    heroBannerIdx = idx % bannerList.length;
    const heroVisual = document.getElementById('hero-visual');
    const b = bannerList[heroBannerIdx];
    const url = api.getBannerImageUrl(b.id, b.updated_at || '');
    const dots = bannerList.length > 1
      ? `<div class="hero-dots">${bannerList.map((_, i) => `<button type="button" class="hero-dot ${i === heroBannerIdx ? 'active' : ''}" data-bidx="${i}"></button>`).join('')}</div>`
      : '';
    heroVisual.innerHTML = `<img class="hero-img-anim" src="${api.escapeHtml(url)}" alt="Banner Masjid Al-Falah" />${dots}`;
    heroVisual.querySelectorAll('.hero-dot').forEach((d) => {
      d.addEventListener('click', () => renderHeroBannerSlide(Number(d.getAttribute('data-bidx'))));
    });
  }

  function applyBanners(list) {
    bannerList = Array.isArray(list) ? list : [];
    renderHeroBannerSlide(0);
  }

  // ---------- 3. Program (Beranda Ringkas + Halaman Detail) ----------
  function buildProgramItems() {
    const items = [];
    donasiList.forEach((d) => {
      if (String(d.status || 'aktif') !== 'aktif' && String(d.status) !== 'berjalan') return;
      items.push({
        kind: 'donasi',
        tag: d.kategori ? String(d.kategori).toUpperCase() : 'DONASI',
        img: String(d.has_image) === '1' ? api.getItemImageUrl('donasi', d.id, d.updated_at || '') : 'assets/cat-donasi.jpg',
        fallbackImg: 'assets/cat-donasi.jpg',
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
        kind: 'proyek',
        tag: p.status ? String(p.status).toUpperCase() : 'BERJALAN',
        img: String(p.has_image) === '1' ? api.getItemImageUrl('proyek', p.id, p.updated_at || '') : 'assets/cat-proyek.jpg',
        fallbackImg: 'assets/cat-proyek.jpg',
        title: p.nama_proyek || 'Proyek Masjid',
        desc: p.deskripsi || 'Pembangunan dan pemeliharaan fasilitas masjid.',
        help: p.penanggung_jawab ? `PJ: ${p.penanggung_jawab}` : 'Bisa bantu: Wakaf tunai & material',
        collected: Number(p.dana_terkumpul || 0),
        target: Number(p.target_dana || 0),
        fisik: Number(p.persentase_fisik || 0),
      });
    });
    return items;
  }

  function openInfoDetailModal(item) {
    document.getElementById('modal-info-title').textContent = item.tag || 'Detail Informasi';
    document.getElementById('modal-info-body').innerHTML = `
      <div style="border-radius:12px;overflow:hidden;margin-bottom:16px;height:190px;background:var(--cream);">
        <img src="${api.escapeHtml(item.img || 'assets/cat-kajian.jpg')}" alt="${api.escapeHtml(item.title)}" style="width:100%;height:100%;object-fit:cover;" />
      </div>
      <h3 style="margin:0 0 10px;font-size:20px;color:var(--maroon-dark);">${api.escapeHtml(item.title)}</h3>
      <div class="info-box" style="padding:14px 16px;gap:8px;margin-bottom:14px;">
        ${(item.metaRows || []).map(([k, v]) => `
          <div class="info-row" style="padding:4px 0;font-size:13.5px;">
            <span>${api.escapeHtml(k)}</span>
            <strong style="text-align:right;">${api.escapeHtml(v)}</strong>
          </div>
        `).join('')}
      </div>
      <p style="margin:0 0 18px;font-size:14px;color:var(--text);line-height:1.6;">${api.escapeHtml(item.fullDesc || item.desc || '-')}</p>
      <div style="display:flex;justify-content:flex-end;gap:10px;">
        <a href="#kabar" class="btn btn-outline" id="btn-modal-all-kabar">Lihat Semua Agenda</a>
        <button type="button" class="btn btn-maroon" data-close-info="1">Tutup</button>
      </div>
    `;
    document.getElementById('btn-modal-all-kabar')?.addEventListener('click', () => closeModal('modal-info-detail'));
    document.querySelector('[data-close-info]')?.addEventListener('click', () => closeModal('modal-info-detail'));
    openModal('modal-info-detail');
  }

  function renderProgramCards(targetEl, items, emptyFallback = false) {
    let list = items;
    if (emptyFallback && list.length === 0) {
      list = [
        { tag: 'LAYANAN UMAT', img: 'assets/cat-donasi.jpg', title: 'Makan Siang Gratis Setiap Hari', desc: 'Layanan sosial berbagi makanan bergizi untuk jamaah, dhuafa, musafir, dan pekerja harian.', help: 'Salurkan: Dana, bahan makanan, tenaga', collected: 0, target: 0 },
        { tag: 'LAYANAN UMAT', img: 'assets/cat-kajian.jpg', title: 'Santunan Anak Yatim & TPQ', desc: 'Layanan pendidikan dan dukungan biaya sekolah, mushaf Al-Qur\'an, serta santunan yatim.', help: 'Salurkan: Dana, perlengkapan sekolah', collected: 0, target: 0 },
        { tag: 'LAYANAN UMAT', img: 'assets/cat-proyek.jpg', title: 'Operasional & Kemakmuran Masjid', desc: 'Layanan ibadah 24 jam, pemeliharaan sarana masjid, dan kebersihan lingkungan.', help: 'Salurkan: Infaq rutin & wakaf fasilitas', collected: 0, target: 0 },
      ];
    }

    if (list.length === 0) {
      targetEl.innerHTML = '<div class="info-box" style="grid-column:1/-1;text-align:center;">Belum ada program sesuai filter saat ini.</div>';
      return;
    }

    targetEl.innerHTML = list.map((item, idx) => {
      const hasTarget = item.target > 0;
      const pct = hasTarget ? Math.min(100, Math.round((item.collected / item.target) * 100)) : 0;
      const imgSrc = item.img || 'assets/cat-donasi.jpg';
      const fallback = item.fallbackImg || 'assets/cat-donasi.jpg';
      return `
        <article class="program-card">
          <div class="program-thumb">
            <span class="program-tag">${api.escapeHtml(item.tag)}</span>
            <img src="${api.escapeHtml(imgSrc)}" alt="${api.escapeHtml(item.title)}" loading="lazy" onerror="this.onerror=null;this.src='${api.escapeHtml(fallback)}';" />
          </div>
          <div class="program-body">
            <h3 class="program-title">${api.escapeHtml(item.title)}</h3>
            <p class="program-desc">${api.escapeHtml(item.desc)}</p>
            <div class="program-help">${api.escapeHtml(item.help)}${item.fisik ? ` • Progres fisik ${item.fisik}%` : ''}</div>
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
              ${item.metaRows ? `
                <button type="button" class="btn btn-outline btn-info-detail" data-idx="${idx}">Lihat detail</button>
              ` : `
                <button type="button" class="btn btn-maroon btn-ikut-beramal" data-program="${api.escapeHtml(item.title)}">
                  Ikut beramal
                </button>
              `}
            </div>
          </div>
        </article>
      `;
    }).join('');

    targetEl.querySelectorAll('.btn-ikut-beramal').forEach((btn) => {
      btn.addEventListener('click', () => openDonasiModal(btn.getAttribute('data-program') || ''));
    });
    targetEl.querySelectorAll('.btn-info-detail').forEach((btn) => {
      btn.addEventListener('click', () => {
        const item = list[Number(btn.getAttribute('data-idx'))];
        if (item) openInfoDetailModal(item);
      });
    });
  }

  function renderProgramViews() {
    const allPrograms = buildProgramItems();

    const kajCards = kajianList.slice(0, 3).map((k) => {
      const tgl = k.tipe === 'rutin' && k.hari_rutin ? `Rutin setiap ${k.hari_rutin}` : api.formatDateId(k.tanggal);
      const jam = `${String(k.waktu_mulai || '').slice(0, 5)}${k.waktu_selesai ? ' - ' + String(k.waktu_selesai).slice(0, 5) : ''} WIB`;
      return {
        tag: k.tipe ? String(k.tipe).toUpperCase() : 'KAJIAN',
        img: String(k.has_image) === '1' ? api.getItemImageUrl('kajian', k.id, k.updated_at || '') : 'assets/cat-kajian.jpg',
        fallbackImg: 'assets/cat-kajian.jpg',
        title: k.judul || 'Kajian Masjid',
        desc: k.kitab_atau_tema || k.deskripsi || 'Kajian keislaman bersama jamaah Masjid Al-Falah.',
        fullDesc: k.deskripsi || k.kitab_atau_tema || 'Kajian keislaman bersama jamaah Masjid Al-Falah.',
        help: `${tgl} • ${String(k.waktu_mulai || '').slice(0, 5)} WIB • ${k.pemateri || '-'}`,
        metaRows: [
          ['Jadwal', tgl],
          ['Waktu', jam],
          ['Pemateri', k.pemateri || '-'],
          ['Kitab / Tema', k.kitab_atau_tema || '-'],
          ['Lokasi', k.lokasi || 'Masjid Al-Falah'],
        ],
        collected: 0,
        target: 0,
      };
    });

    const acaraCards = acaraList.slice(0, 3).map((a) => ({
      tag: a.kategori ? String(a.kategori).toUpperCase() : 'ACARA',
      img: String(a.has_image) === '1' ? api.getItemImageUrl('acara', a.id, a.updated_at || '') : 'assets/cat-acara.jpg',
      fallbackImg: 'assets/cat-acara.jpg',
      title: a.nama_acara || 'Agenda Masjid',
      desc: a.deskripsi || 'Kegiatan dan syiar Masjid Al-Falah bersama masyarakat.',
      fullDesc: a.deskripsi || 'Kegiatan dan syiar Masjid Al-Falah bersama masyarakat.',
      help: `${api.formatDateId(a.tanggal_mulai)} • ${a.waktu || '-'} • ${a.lokasi || 'Masjid'}`,
      metaRows: [
        ['Tanggal', api.formatDateId(a.tanggal_mulai)],
        ['Waktu', a.waktu || '-'],
        ['Lokasi', a.lokasi || 'Masjid Al-Falah'],
        ['Kategori', String(a.kategori || 'acara').toUpperCase()],
      ],
      collected: 0,
      target: 0,
    }));

    const proyekCards = allPrograms.filter((x) => x.kind === 'proyek').slice(0, 3);
    const donasiCards = allPrograms.filter((x) => x.kind === 'donasi').slice(0, 3);

    renderProgramCards(document.getElementById('home-kajian-grid'), kajCards, false);
    renderProgramCards(document.getElementById('home-acara-grid'), acaraCards, false);
    renderProgramCards(document.getElementById('home-proyek-grid'), proyekCards, false);
    renderProgramCards(document.getElementById('home-donasi-grid'), donasiCards, false);

    const filtered = allPrograms.filter((item) => {
      const okType = programFilter === 'all' || item.kind === programFilter;
      const q = programQuery.toLowerCase();
      const okQuery = !q || item.title.toLowerCase().includes(q) || item.desc.toLowerCase().includes(q);
      return okType && okQuery;
    });
    renderProgramCards(document.getElementById('detail-program-grid'), filtered, false);
  }

  document.querySelectorAll('[data-pfilter]').forEach((btn) => {
    btn.addEventListener('click', () => {
      document.querySelectorAll('[data-pfilter]').forEach((b) => b.classList.remove('active'));
      btn.classList.add('active');
      programFilter = btn.getAttribute('data-pfilter') || 'all';
      renderProgramViews();
    });
  });

  document.getElementById('program-search')?.addEventListener('input', (e) => {
    programQuery = e.target.value.trim();
    renderProgramViews();
  });

  async function loadPrograms() {
    try {
      const [resDonasi, resProyek] = await Promise.allSettled([
        api.request('/donasi', { skipAuth: true }),
        api.request('/proyek', { skipAuth: true }),
      ]);
      donasiList = resDonasi.status === 'fulfilled' && Array.isArray(resDonasi.value.data) ? resDonasi.value.data : [];
      proyekList = resProyek.status === 'fulfilled' && Array.isArray(resProyek.value.data) ? resProyek.value.data : [];
    } catch (_) {}
    renderProgramViews();
  }

  // ---------- 4. Laporan (Beranda Ringkas + Halaman Detail) ----------
  function renderDetailLaporan() {
    const body = document.getElementById('detail-laporan-body');
    const kas = (laporanData && laporanData.keuangan) || {};
    const perPos = Array.isArray(kas.saldo_per_pos) ? kas.saldo_per_pos : [];
    const filteredTx = transaksiList.filter((t) => !laporanTxFilter || t.tipe === laporanTxFilter);

    body.innerHTML = `
      <div class="stats-grid">
        <div class="stat-card"><div class="stat-label">Saldo Awal Bulan</div><div class="stat-value">${api.formatRupiah(kas.saldo_awal_bulan ?? 0)}</div></div>
        <div class="stat-card"><div class="stat-label">Pemasukan Bulan Ini</div><div class="stat-value" style="color:var(--emerald);">${api.formatRupiah(kas.pemasukan_bulan ?? 0)}</div></div>
        <div class="stat-card"><div class="stat-label">Pengeluaran Bulan Ini</div><div class="stat-value" style="color:var(--maroon);">${api.formatRupiah(kas.pengeluaran_bulan ?? 0)}</div></div>
        <div class="stat-card"><div class="stat-label">Saldo Kas Total</div><div class="stat-value">${api.formatRupiah(kas.saldo_kas_total ?? kas.saldo_akhir_bulan ?? 0)}</div></div>
      </div>

      <h3 class="section-title" style="font-size:19px;margin-bottom:12px;">Saldo per Pos Kas</h3>
      <div class="table-wrap" style="margin-bottom:28px;">
        <table class="data-table">
          <thead><tr><th>Pos Kas</th><th>Pemasukan</th><th>Pengeluaran</th><th>Saldo Pos</th></tr></thead>
          <tbody>
            ${perPos.length === 0 ? '<tr><td colspan="4">Belum ada data pos kas.</td></tr>' : perPos.map((p) => `
              <tr>
                <td><strong>${api.escapeHtml(p.nama_pos)}</strong></td>
                <td style="color:var(--emerald);">${api.formatRupiah(p.total_pemasukan || 0)}</td>
                <td style="color:var(--maroon);">${api.formatRupiah(p.total_pengeluaran || 0)}</td>
                <td style="font-weight:700;">${api.formatRupiah(p.saldo_pos || 0)}</td>
              </tr>
            `).join('')}
          </tbody>
        </table>
      </div>

      <h3 class="section-title" style="font-size:19px;margin-bottom:12px;">Mutasi Transaksi Terbaru (${filteredTx.length})</h3>
      <div class="table-wrap">
        <table class="data-table">
          <thead><tr><th>Tanggal</th><th>Uraian</th><th>Pos Kas</th><th>Metode</th><th>Nominal</th></tr></thead>
          <tbody>
            ${filteredTx.length === 0 ? '<tr><td colspan="5">Belum ada transaksi tercatat.</td></tr>' : filteredTx.slice(0, 40).map((t) => `
              <tr>
                <td>${api.escapeHtml(api.formatDateId(t.tanggal))}</td>
                <td><strong>${api.escapeHtml(t.judul || '-')}</strong></td>
                <td>${api.escapeHtml(t.nama_pos || '-')}</td>
                <td>${api.escapeHtml(String(t.metode_pembayaran || '-').toUpperCase())}</td>
                <td style="font-weight:700;color:${t.tipe === 'pemasukan' ? 'var(--emerald)' : 'var(--maroon)'};">
                  ${t.tipe === 'pemasukan' ? '+' : '-'} ${api.formatRupiah(t.nominal)}
                </td>
              </tr>
            `).join('')}
          </tbody>
        </table>
      </div>
    `;
  }

  async function loadLaporan() {
    const monthInput = document.getElementById('detail-lap-month');
    if (monthInput && !monthInput.value) monthInput.value = laporanBulan;
    try {
      const [resLap, resKeu] = await Promise.allSettled([
        api.request(`/laporan?bulan=${encodeURIComponent(laporanBulan)}`, { skipAuth: true }),
        api.request(`/keuangan?bulan=${encodeURIComponent(laporanBulan)}&limit=60`, { skipAuth: true }),
      ]);
      laporanData = resLap.status === 'fulfilled' ? (resLap.value.data || {}) : {};
      const keuObj = resKeu.status === 'fulfilled' ? (resKeu.value.data || {}) : {};
      transaksiList = Array.isArray(keuObj.transaksi) ? keuObj.transaksi : (Array.isArray(keuObj) ? keuObj : []);

      const kas = laporanData.keuangan || {};
      document.getElementById('lap-pemasukan').textContent = api.formatRupiah(kas.pemasukan_bulan ?? 0);
      document.getElementById('lap-pengeluaran').textContent = api.formatRupiah(kas.pengeluaran_bulan ?? 0);
      document.getElementById('lap-saldo').textContent = api.formatRupiah(kas.saldo_kas_total ?? kas.saldo_akhir_bulan ?? 0);
    } catch (_) {
      document.getElementById('lap-pemasukan').textContent = 'Rp 0';
      document.getElementById('lap-pengeluaran').textContent = 'Rp 0';
      document.getElementById('lap-saldo').textContent = 'Rp 0';
    }
    renderDetailLaporan();
  }

  async function loadPublicOverview(bulan = laporanBulan) {
    const monthInput = document.getElementById('detail-lap-month');
    if (monthInput && !monthInput.value) monthInput.value = bulan;
    try {
      const res = await api.request(`/public/overview?bulan=${encodeURIComponent(bulan)}`, { skipAuth: true });
      const d = res.data || {};

      applyMasjidProfile(d.masjid || {});
      applyBanners(d.banners || []);

      donasiList = Array.isArray(d.donasi) ? d.donasi : [];
      proyekList = Array.isArray(d.proyek) ? d.proyek : [];
      kajianList = Array.isArray(d.kajian) ? d.kajian : [];
      acaraList = Array.isArray(d.acara) ? d.acara : [];
      renderProgramViews();

      laporanData = { keuangan: d.keuangan || {} };
      const kas = d.keuangan || {};
      transaksiList = Array.isArray(kas.transaksi) ? kas.transaksi : [];
      document.getElementById('lap-pemasukan').textContent = api.formatRupiah(kas.pemasukan_bulan ?? 0);
      document.getElementById('lap-pengeluaran').textContent = api.formatRupiah(kas.pengeluaran_bulan ?? 0);
      document.getElementById('lap-saldo').textContent = api.formatRupiah(kas.saldo_kas_total ?? kas.saldo_akhir_bulan ?? 0);

      const perPos = Array.isArray(kas.saldo_per_pos) ? kas.saldo_per_pos : [];
      const homePosEl = document.getElementById('home-pos-list');
      if (homePosEl) {
        homePosEl.innerHTML = perPos.length === 0
          ? '<div class="info-row"><span>Belum ada pos kas.</span></div>'
          : perPos.slice(0, 5).map((p) => `
              <div class="info-row">
                <span>${api.escapeHtml(p.nama_pos)}</span>
                <strong>${api.formatRupiah(p.saldo_pos || 0)}</strong>
              </div>
            `).join('');
      }

      const homeTxEl = document.getElementById('home-tx-list');
      if (homeTxEl) {
        homeTxEl.innerHTML = transaksiList.length === 0
          ? '<div class="info-row"><span>Belum ada mutasi bulan ini.</span></div>'
          : transaksiList.slice(0, 4).map((t) => `
              <div class="info-row">
                <div>
                  <div style="font-weight:700;font-size:13.5px;">${api.escapeHtml(t.judul || '-')}</div>
                  <div style="font-size:11.5px;color:var(--text-muted);">${api.escapeHtml(api.formatDateId(t.tanggal))} • ${api.escapeHtml(t.nama_pos || '-')}</div>
                </div>
                <strong style="white-space:nowrap;color:${t.tipe === 'pemasukan' ? 'var(--emerald)' : 'var(--maroon)'};">
                  ${t.tipe === 'pemasukan' ? '+' : '-'} ${api.formatRupiah(t.nominal)}
                </strong>
              </div>
            `).join('');
      }
      renderDetailLaporan();
      renderDetailKabar();

      applyPrayerTimes(d.waktu_sholat || {});
    } catch (e) {
      console.warn('Gagal memuat overview publik:', e.message);
      renderProgramViews();
      renderDetailLaporan();
    }
  }

  document.getElementById('detail-lap-month')?.addEventListener('change', (e) => {
    if (e.target.value) {
      laporanBulan = e.target.value;
      loadPublicOverview(laporanBulan);
    }
  });

  document.querySelectorAll('[data-tfilter]').forEach((btn) => {
    btn.addEventListener('click', () => {
      document.querySelectorAll('[data-tfilter]').forEach((b) => b.classList.remove('active'));
      btn.classList.add('active');
      laporanTxFilter = btn.getAttribute('data-tfilter') || '';
      renderDetailLaporan();
    });
  });

  // ---------- 5. Kabar, Kajian & Galeri Banner ----------
  function renderDetailKabar() {
    const body = document.getElementById('detail-kabar-body');
    if (kabarTab === 'kajian') {
      if (kajianList.length === 0) {
        body.innerHTML = '<div class="info-box">Belum ada jadwal kajian tercatat.</div>';
        return;
      }
      body.innerHTML = `<div class="two-col-grid">${kajianList.map((k) => `
        <div class="info-box">
          <div style="display:flex;justify-content:space-between;gap:8px;align-items:center;">
            <span class="agenda-date">${api.escapeHtml(k.tipe === 'rutin' ? `Rutin ${k.hari_rutin || ''}` : api.formatDateId(k.tanggal))}</span>
            <span style="font-size:12px;font-weight:700;color:var(--text-muted);">${api.escapeHtml(String(k.waktu_mulai || '').slice(0, 5))} WIB</span>
          </div>
          <h3 style="margin:0;font-size:17px;color:var(--maroon-dark);">${api.escapeHtml(k.judul)}</h3>
          <div style="font-size:13.5px;color:var(--text);"><strong>Pemateri:</strong> ${api.escapeHtml(k.pemateri || '-')}</div>
          ${k.kitab_atau_tema ? `<div style="font-size:13px;color:var(--text-muted);">Tema: ${api.escapeHtml(k.kitab_atau_tema)}</div>` : ''}
          <div style="font-size:12.5px;color:var(--text-muted);">Lokasi: ${api.escapeHtml(k.lokasi || 'Masjid')}</div>
        </div>
      `).join('')}</div>`;
    } else if (kabarTab === 'acara') {
      if (acaraList.length === 0) {
        body.innerHTML = '<div class="info-box">Belum ada agenda acara tercatat.</div>';
        return;
      }
      body.innerHTML = `<div class="two-col-grid">${acaraList.map((a) => `
        <div class="info-box">
          <div style="display:flex;justify-content:space-between;gap:8px;align-items:center;">
            <span class="agenda-date">${api.escapeHtml(api.formatDateId(a.tanggal_mulai))}</span>
            <span style="font-size:12px;font-weight:700;color:var(--text-muted);">${api.escapeHtml(a.waktu || '-')}</span>
          </div>
          <h3 style="margin:0;font-size:17px;color:var(--maroon-dark);">${api.escapeHtml(a.nama_acara)}</h3>
          <div style="font-size:13px;color:var(--text-muted);">${api.escapeHtml(a.deskripsi || 'Kegiatan jamaah Masjid Al-Falah.')}</div>
          <div style="font-size:12.5px;color:var(--text-muted);">Lokasi: ${api.escapeHtml(a.lokasi || '-')}</div>
        </div>
      `).join('')}</div>`;
    } else {
      if (bannerList.length === 0) {
        body.innerHTML = '<div class="info-box">Belum ada poster/banner informasi yang diunggah.</div>';
        return;
      }
      body.innerHTML = `<div class="banner-gallery">${bannerList.map((b) => `
        <img src="${api.escapeHtml(api.getBannerImageUrl(b.id, b.updated_at || ''))}" alt="Banner Masjid Al-Falah" />
      `).join('')}</div>`;
    }
  }

  document.querySelectorAll('[data-ktab]').forEach((btn) => {
    btn.addEventListener('click', () => {
      document.querySelectorAll('[data-ktab]').forEach((b) => b.classList.remove('active'));
      btn.classList.add('active');
      kabarTab = btn.getAttribute('data-ktab') || 'kajian';
      renderDetailKabar();
    });
  });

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

    const listEl = document.getElementById('home-kabar-list');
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
    renderDetailKabar();
  }

  // ---------- 6. Jadwal Shalat & Kalkulator Zakat ----------
  function applyPrayerTimes(data) {
    prayerData = data || {};
    const times = prayerData.jadwal || {};
    const kota = masjidProfile.kota || 'Malang';
    document.getElementById('page-sholat-meta').textContent =
      `${kota} • ${prayerData.hari || ''} ${prayerData.tanggal || ''} ${prayerData.hijriah ? `(${prayerData.hijriah})` : ''}`;

    const order = [
      ['imsak', 'Imsak'],
      ['subuh', 'Subuh'],
      ['syuruq', 'Syuruq'],
      ['dzuhur', 'Dzuhur'],
      ['ashar', 'Ashar'],
      ['maghrib', 'Maghrib'],
      ['isya', 'Isya'],
    ];

    const now = new Date();
    const nowMin = now.getHours() * 60 + now.getMinutes();
    let nextKey = '';
    for (const [key] of order) {
      if (key === 'imsak' || key === 'syuruq') continue;
      const [hh, mm] = String(times[key] || '00:00').split(':').map(Number);
      if (hh * 60 + mm > nowMin) {
        nextKey = key;
        break;
      }
    }
    if (!nextKey) nextKey = 'subuh';

    const heroBtn = document.getElementById('hero-next-prayer');
    if (heroBtn && times[nextKey]) {
      heroBtn.textContent = `${nextKey.toUpperCase()} ${times[nextKey]} WIB`;
    }

    document.getElementById('page-sholat-grid').innerHTML = order.map(([key, label]) => `
      <div class="prayer-item ${nextKey === key ? 'next' : ''}">
        <span>${label}</span>
        <strong>${api.escapeHtml(times[key] || '--:--')}</strong>
      </div>
    `).join('');
  }

  const zakatTypeEl = document.getElementById('zakat-type');
  zakatTypeEl?.addEventListener('change', () => {
    const isFitrah = zakatTypeEl.value === 'fitrah';
    document.getElementById('zakat-fields-income').style.display = isFitrah ? 'none' : 'block';
    document.getElementById('zakat-fields-fitrah').style.display = isFitrah ? 'block' : 'none';
    document.getElementById('zakat-result').style.display = 'none';
  });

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
        ? '2.5% dari penghasilan (apabila telah mencapai nisab).'
        : '2.5% dari total harta simpanan yang telah mencapai nisab & haul 1 tahun.';
    }
    document.getElementById('zakat-nominal').textContent = api.formatRupiah(nominal);
    document.getElementById('zakat-note').textContent = note;
    document.getElementById('zakat-result').style.display = 'block';
  });

  document.getElementById('btn-zakat-bayar')?.addEventListener('click', () => {
    const nominalText = document.getElementById('zakat-nominal').textContent;
    openDonasiModal(`Penyaluran Zakat (${nominalText})`);
  });

  // ---------- Hero Greeting Slider (Sinkron dengan 4 Seksi Beranda) ----------
  const HERO_SLIDES = [
    {
      badge: 'Kajian & Keilmuan',
      title: 'Jadwal Kajian Masjid',
      desc: 'Ikuti kajian rutin Subuh, ba\'da Maghrib, dan kajian tematik bersama asatidz di Masjid Al-Falah.',
      target: 'sec-kajian',
    },
    {
      badge: 'Syiar & Kebersamaan',
      title: 'Agenda Acara Masjid',
      desc: 'Berbagai kegiatan PHBI, bakti sosial, cek kesehatan gratis, dan syiar umat bersama jamaah.',
      target: 'sec-acara',
    },
    {
      badge: 'Pembangunan Fasilitas',
      title: 'Proyek Pembangunan Masjid',
      desc: 'Mari berkontribusi dalam pembangunan dan peningkatan sarana prasarana ibadah Masjid Al-Falah.',
      target: 'sec-proyek',
    },
    {
      badge: 'Layanan Umat',
      title: 'Galang Dana & Layanan Umat',
      desc: 'Program Makan Siang Gratis setiap hari, santunan anak yatim & TPQ, serta pemberdayaan dhuafa.',
      target: 'sec-donasi',
    },
  ];
  let heroSlideIdx = 0;
  function renderHeroTextSlide(i) {
    heroSlideIdx = i % HERO_SLIDES.length;
    const s = HERO_SLIDES[heroSlideIdx];
    const badgeEl = document.getElementById('hero-slide-badge');
    const titleEl = document.getElementById('hero-slide-title');
    const descEl = document.getElementById('hero-slide-desc');
    const ctaEl = document.getElementById('hero-slide-cta');
    if (badgeEl) badgeEl.textContent = s.badge;
    if (titleEl) titleEl.textContent = s.title;
    if (descEl) descEl.textContent = s.desc;
    if (ctaEl) ctaEl.setAttribute('href', `#${s.target}`);
    const heroContent = document.querySelector('.hero-content');
    if (heroContent) {
      heroContent.classList.remove('hero-text-anim');
      void heroContent.offsetWidth;
      heroContent.classList.add('hero-text-anim');
    }
    document.querySelectorAll('.hero-text-dot').forEach((d, idx) => {
      d.classList.toggle('active', idx === heroSlideIdx);
    });
  }
  document.getElementById('hero-slide-cta')?.addEventListener('click', (e) => {
    e.preventDefault();
    const targetId = HERO_SLIDES[heroSlideIdx]?.target;
    document.getElementById(targetId)?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  });
  document.querySelectorAll('.hero-text-dot').forEach((d) => {
    d.addEventListener('click', () => {
      renderHeroTextSlide(Number(d.getAttribute('data-htidx') || 0));
    });
  });
  setInterval(() => renderHeroTextSlide(heroSlideIdx + 1), 5000);
  setInterval(() => renderHeroBannerSlide(heroBannerIdx + 1), 7000);

  // Back to Top button
  const backTopBtn = document.getElementById('btn-back-to-top');
  window.addEventListener('scroll', () => {
    if (backTopBtn) backTopBtn.classList.toggle('show', window.scrollY > 300);
  });
  backTopBtn?.addEventListener('click', () => {
    window.scrollTo({ top: 0, behavior: 'smooth' });
  });

  // Init
  handleHash();
  loadPublicOverview();
})();
