/**
 * Seluruh Modul Admin Web (Mirror Lengkap Fitur Aplikasi Mobile + RBAC)
 */
(function (global) {
  const api = global.AlfalahApi;

  function ui() {
    return global.AdminUI;
  }

  // Helper generic form modal builder
  function openEntityModal(title, fields, initial, onSubmit) {
    const html = `
      <form id="entity-form">
        ${fields.map((f) => {
          const val = initial[f.name] ?? f.default ?? '';
          if (f.type === 'select') {
            return `
              <div class="form-group">
                <label>${api.escapeHtml(f.label)}</label>
                <select name="${f.name}" class="form-control" ${f.required ? 'required' : ''}>
                  ${(f.options || []).map((o) => `
                    <option value="${api.escapeHtml(o.value)}" ${String(val) === String(o.value) ? 'selected' : ''}>
                      ${api.escapeHtml(o.label)}
                    </option>
                  `).join('')}
                </select>
              </div>
            `;
          }
          if (f.type === 'textarea') {
            return `
              <div class="form-group">
                <label>${api.escapeHtml(f.label)}</label>
                <textarea name="${f.name}" class="form-control" rows="3" ${f.required ? 'required' : ''}>${api.escapeHtml(val)}</textarea>
              </div>
            `;
          }
          if (f.type === 'checkbox') {
            const checked = String(val) === '1' || val === true;
            return `
              <div class="form-group" style="display:flex;align-items:center;gap:8px;">
                <input type="checkbox" id="chk-${f.name}" name="${f.name}" value="1" ${checked ? 'checked' : ''} />
                <label for="chk-${f.name}" style="margin:0;">${api.escapeHtml(f.label)}</label>
              </div>
            `;
          }
          return `
            <div class="form-group">
              <label>${api.escapeHtml(f.label)}</label>
              <input type="${f.type || 'text'}" name="${f.name}" class="form-control" value="${api.escapeHtml(val)}" ${f.required ? 'required' : ''} ${f.step ? `step="${f.step}"` : ''} />
            </div>
          `;
        }).join('')}
        <div style="display:flex;justify-content:flex-end;gap:8px;margin-top:16px;">
          <button type="button" class="btn btn-secondary" onclick="window.AdminUI.closeModal()">Batal</button>
          <button type="submit" class="btn btn-primary">Simpan</button>
        </div>
      </form>
    `;
    ui().openModal(title, html);
    document.getElementById('entity-form').addEventListener('submit', async (e) => {
      e.preventDefault();
      const fd = new FormData(e.target);
      const payload = {};
      fields.forEach((f) => {
        if (f.type === 'checkbox') {
          payload[f.name] = fd.get(f.name) ? 1 : 0;
        } else if (f.type === 'number') {
          const raw = fd.get(f.name);
          payload[f.name] = raw === '' ? null : Number(raw);
        } else {
          payload[f.name] = fd.get(f.name);
        }
      });
      try {
        await onSubmit(payload);
        ui().closeModal();
        ui().showToast('Data berhasil disimpan.');
        ui().reloadCurrent();
      } catch (err) {
        alert(err.message);
      }
    });
  }

  // =========================================================================
  // 1. DASHBOARD
  // =========================================================================
  async function dashboard(container) {
    const [resLap, resTv, resMasjid] = await Promise.allSettled([
      api.request('/laporan'),
      api.request('/tv/state'),
      api.request('/masjid'),
    ]);
    const lap = resLap.status === 'fulfilled' ? (resLap.value.data || {}) : {};
    const kas = lap.kas || lap.ringkasan_kas || {};
    const tv = resTv.status === 'fulfilled' ? (resTv.value.data || {}) : {};
    const masjid = resMasjid.status === 'fulfilled' ? (resMasjid.value.data || {}) : {};
    const tvCfg = tv.tv_config || {};

    container.innerHTML = `
      <div class="stats-grid">
        <div class="stat-card">
          <div class="stat-label">Saldo Kas Masjid</div>
          <div class="stat-value">${api.formatRupiah(kas.saldo_akhir ?? 0)}</div>
        </div>
        <div class="stat-card">
          <div class="stat-label">Pemasukan Bulan Ini</div>
          <div class="stat-value" style="color:var(--emerald);">${api.formatRupiah(kas.pemasukan_periode ?? 0)}</div>
        </div>
        <div class="stat-card">
          <div class="stat-label">Pengeluaran Bulan Ini</div>
          <div class="stat-value" style="color:var(--danger);">${api.formatRupiah(kas.pengeluaran_periode ?? 0)}</div>
        </div>
        <div class="stat-card">
          <div class="stat-label">Status Smart TV</div>
          <div class="stat-value" style="font-size:16px;">
            ${tvCfg.is_tv_online ? '<span class="badge badge-green">ONLINE</span>' : '<span class="badge badge-amber">STANDBY</span>'}
            <div style="font-size:12px;color:var(--text-muted);margin-top:6px;">Mode: ${api.escapeHtml(tvCfg.mode_tampilan || 'auto_slide')}</div>
          </div>
        </div>
      </div>

      <div class="card">
        <div class="card-header">
          <h3 class="card-title">Profil Masjid Aktif</h3>
          ${api.can('keuangan', 'update') ? '<button class="btn btn-secondary btn-sm" id="dash-edit-masjid">Pengaturan Rekening &amp; QRIS</button>' : ''}
        </div>
        <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:12px;font-size:13.5px;">
          <div><strong>Nama Masjid:</strong><br/>${api.escapeHtml(masjid.nama_masjid || '-')}</div>
          <div><strong>Alamat:</strong><br/>${api.escapeHtml(masjid.alamat || '-')}</div>
          <div><strong>Rekening Infaq:</strong><br/>${api.escapeHtml((masjid.nama_bank || '-') + ' • ' + (masjid.no_rekening || '-'))}</div>
          <div><strong>QRIS:</strong><br/>${String(masjid.has_qris) === '1' ? '<span class="badge badge-green">Aktif</span>' : '<span class="badge badge-amber">Belum Diunggah</span>'}</div>
        </div>
      </div>
    `;

    document.getElementById('dash-edit-masjid')?.addEventListener('click', () => {
      ui().loadModule('keuangan');
    });
  }

  // =========================================================================
  // 2. KEUANGAN & PENGATURAN REKENING + QRIS
  // =========================================================================
  async function keuangan(container) {
    let tab = container._keuTab || 'transaksi';

    async function render() {
      container._keuTab = tab;
      const canCreate = api.can('keuangan', 'create');
      const canUpdate = api.can('keuangan', 'update');
      const canDelete = api.can('keuangan', 'delete');

      let bodyHtml = '';
      if (tab === 'transaksi') {
        const [resTx, resPos, resKat] = await Promise.all([
          api.request('/keuangan'),
          api.request('/keuangan/pos'),
          api.request('/keuangan/kategori'),
        ]);
        const data = resTx.data || {};
        const txs = Array.isArray(data.transaksi) ? data.transaksi : (Array.isArray(data) ? data : []);
        const posList = Array.isArray(resPos.data) ? resPos.data : [];
        const katList = Array.isArray(resKat.data) ? resKat.data : [];

        bodyHtml = `
          <div class="card">
            <div class="card-header">
              <h3 class="card-title">Daftar Transaksi Kas</h3>
              ${canCreate ? '<button class="btn btn-primary btn-sm" id="btn-add-tx">+ Catat Transaksi</button>' : ''}
            </div>
            <div class="table-wrap">
              <table class="data-table">
                <thead>
                  <tr><th>Tanggal</th><th>Judul / Uraian</th><th>Pos &amp; Kategori</th><th>Tipe</th><th>Nominal</th><th>Aksi</th></tr>
                </thead>
                <tbody>
                  ${txs.length === 0 ? '<tr><td colspan="6">Belum ada transaksi kas.</td></tr>' : txs.map((t) => `
                    <tr>
                      <td>${api.escapeHtml(api.formatDateId(t.tanggal))}</td>
                      <td><strong>${api.escapeHtml(t.judul)}</strong><div style="font-size:11.5px;color:var(--text-muted);">${api.escapeHtml(t.donatur_atau_penerima || '')}</div></td>
                      <td>${api.escapeHtml(t.nama_pos || '-')} / ${api.escapeHtml(t.nama_kategori || '-')}</td>
                      <td><span class="badge ${t.tipe === 'pemasukan' ? 'badge-green' : 'badge-red'}">${api.escapeHtml(t.tipe)}</span></td>
                      <td style="font-weight:700;">${api.formatRupiah(t.nominal)}</td>
                      <td>
                        ${canUpdate ? `<button class="btn btn-secondary btn-sm btn-edit-tx" data-id="${t.id}">Edit</button>` : ''}
                        ${canDelete ? `<button class="btn btn-danger btn-sm btn-del-tx" data-id="${t.id}">Hapus</button>` : ''}
                      </td>
                    </tr>
                  `).join('')}
                </tbody>
              </table>
            </div>
          </div>
        `;

        container.innerHTML = renderTabs() + bodyHtml;
        attachTabListeners();

        const txFields = [
          { name: 'tipe', label: 'Tipe Transaksi', type: 'select', required: true, options: [{ value: 'pemasukan', label: 'Pemasukan' }, { value: 'pengeluaran', label: 'Pengeluaran' }] },
          { name: 'pos_id', label: 'Pos Kas', type: 'select', required: true, options: posList.map((p) => ({ value: p.id, label: p.nama_pos })) },
          { name: 'kategori_id', label: 'Kategori', type: 'select', required: true, options: katList.map((k) => ({ value: k.id, label: `${k.nama_kategori} (${k.tipe})` })) },
          { name: 'judul', label: 'Judul / Keterangan Singkat', required: true },
          { name: 'nominal', label: 'Nominal (Rp)', type: 'number', required: true },
          { name: 'tanggal', label: 'Tanggal', type: 'date', required: true, default: new Date().toISOString().slice(0, 10) },
          { name: 'metode_pembayaran', label: 'Metode', type: 'select', options: [{ value: 'tunai', label: 'Tunai' }, { value: 'transfer', label: 'Transfer / QRIS' }] },
          { name: 'donatur_atau_penerima', label: 'Donatur / Penerima' },
          { name: 'keterangan', label: 'Catatan Tambahan', type: 'textarea' },
        ];

        document.getElementById('btn-add-tx')?.addEventListener('click', () => {
          openEntityModal('Catat Transaksi Kas', txFields, {}, (p) => api.request('/keuangan', { method: 'POST', body: p }));
        });
        container.querySelectorAll('.btn-edit-tx').forEach((btn) => {
          btn.addEventListener('click', () => {
            const row = txs.find((x) => String(x.id) === btn.getAttribute('data-id'));
            if (row) openEntityModal('Edit Transaksi Kas', txFields, row, (p) => api.request(`/keuangan/${row.id}`, { method: 'PUT', body: p }));
          });
        });
        container.querySelectorAll('.btn-del-tx').forEach((btn) => {
          btn.addEventListener('click', async () => {
            if (!confirm('Hapus transaksi ini?')) return;
            await api.request(`/keuangan/${btn.getAttribute('data-id')}`, { method: 'DELETE' });
            ui().showToast('Transaksi dihapus.');
            render();
          });
        });
      } else if (tab === 'pos') {
        const resPos = await api.request('/keuangan/pos');
        const posList = Array.isArray(resPos.data) ? resPos.data : [];
        bodyHtml = `
          <div class="card">
            <div class="card-header">
              <h3 class="card-title">Daftar Pos Kas</h3>
              ${canCreate ? '<button class="btn btn-primary btn-sm" id="btn-add-pos">+ Tambah Pos Kas</button>' : ''}
            </div>
            <div class="table-wrap">
              <table class="data-table">
                <thead><tr><th>Kode</th><th>Nama Pos</th><th>Saldo</th><th>Keterangan</th><th>Aksi</th></tr></thead>
                <tbody>
                  ${posList.map((p) => `
                    <tr>
                      <td><strong>${api.escapeHtml(p.kode_pos || '-')}</strong></td>
                      <td>${api.escapeHtml(p.nama_pos)}</td>
                      <td style="font-weight:700;">${api.formatRupiah(p.saldo_pos || 0)}</td>
                      <td>${api.escapeHtml(p.keterangan || '-')}</td>
                      <td>
                        ${canUpdate ? `<button class="btn btn-secondary btn-sm btn-edit-pos" data-id="${p.id}">Edit</button>` : ''}
                        ${canDelete ? `<button class="btn btn-danger btn-sm btn-del-pos" data-id="${p.id}">Hapus</button>` : ''}
                      </td>
                    </tr>
                  `).join('')}
                </tbody>
              </table>
            </div>
          </div>
        `;
        container.innerHTML = renderTabs() + bodyHtml;
        attachTabListeners();

        const posFields = [
          { name: 'nama_pos', label: 'Nama Pos Kas', required: true },
          { name: 'kode_pos', label: 'Kode Pos (opsional)' },
          { name: 'keterangan', label: 'Keterangan', type: 'textarea' },
        ];
        document.getElementById('btn-add-pos')?.addEventListener('click', () => {
          openEntityModal('Tambah Pos Kas', posFields, {}, (p) => api.request('/keuangan/pos', { method: 'POST', body: p }));
        });
        container.querySelectorAll('.btn-edit-pos').forEach((btn) => {
          btn.addEventListener('click', () => {
            const row = posList.find((x) => String(x.id) === btn.getAttribute('data-id'));
            if (row) openEntityModal('Edit Pos Kas', posFields, row, (p) => api.request(`/keuangan/pos/${row.id}`, { method: 'PUT', body: p }));
          });
        });
        container.querySelectorAll('.btn-del-pos').forEach((btn) => {
          btn.addEventListener('click', async () => {
            if (!confirm('Hapus pos kas ini?')) return;
            try {
              await api.request(`/keuangan/pos/${btn.getAttribute('data-id')}`, { method: 'DELETE' });
              ui().showToast('Pos kas dihapus.');
              render();
            } catch (e) { alert(e.message); }
          });
        });
      } else if (tab === 'kategori') {
        const resKat = await api.request('/keuangan/kategori');
        const katList = Array.isArray(resKat.data) ? resKat.data : [];
        bodyHtml = `
          <div class="card">
            <div class="card-header">
              <h3 class="card-title">Kategori Keuangan</h3>
              ${canCreate ? '<button class="btn btn-primary btn-sm" id="btn-add-kat">+ Tambah Kategori</button>' : ''}
            </div>
            <div class="table-wrap">
              <table class="data-table">
                <thead><tr><th>Nama Kategori</th><th>Tipe</th><th>Aksi</th></tr></thead>
                <tbody>
                  ${katList.map((k) => `
                    <tr>
                      <td><strong>${api.escapeHtml(k.nama_kategori)}</strong></td>
                      <td><span class="badge ${k.tipe === 'pemasukan' ? 'badge-green' : 'badge-red'}">${api.escapeHtml(k.tipe)}</span></td>
                      <td>${canDelete ? `<button class="btn btn-danger btn-sm btn-del-kat" data-id="${k.id}">Hapus</button>` : '-'}</td>
                    </tr>
                  `).join('')}
                </tbody>
              </table>
            </div>
          </div>
        `;
        container.innerHTML = renderTabs() + bodyHtml;
        attachTabListeners();
        document.getElementById('btn-add-kat')?.addEventListener('click', () => {
          openEntityModal('Tambah Kategori', [
            { name: 'nama_kategori', label: 'Nama Kategori', required: true },
            { name: 'tipe', label: 'Tipe', type: 'select', options: [{ value: 'pemasukan', label: 'Pemasukan' }, { value: 'pengeluaran', label: 'Pengeluaran' }] },
          ], {}, (p) => api.request('/keuangan/kategori', { method: 'POST', body: p }));
        });
        container.querySelectorAll('.btn-del-kat').forEach((btn) => {
          btn.addEventListener('click', async () => {
            if (!confirm('Hapus kategori ini?')) return;
            try {
              await api.request(`/keuangan/kategori/${btn.getAttribute('data-id')}`, { method: 'DELETE' });
              ui().showToast('Kategori dihapus.');
              render();
            } catch (e) { alert(e.message); }
          });
        });
      } else {
        // Tab Rekening & QRIS + Profil Masjid
        const resM = await api.request('/masjid');
        const m = resM.data || {};
        const hasQris = String(m.has_qris) === '1';
        let pendingQris = null;
        let removeQris = false;

        bodyHtml = `
          <div class="card">
            <div class="card-header"><h3 class="card-title">Pengaturan Rekening Infaq, Profil Masjid &amp; QRIS</h3></div>
            <form id="form-masjid-qris">
              <div class="form-grid">
                <div class="form-group"><label>Nama Masjid</label><input name="nama_masjid" class="form-control" value="${api.escapeHtml(m.nama_masjid || '')}" required /></div>
                <div class="form-group"><label>Kota / Kabupaten</label><input name="kota" class="form-control" value="${api.escapeHtml(m.kota || '')}" /></div>
                <div class="form-group"><label>Nomor Telepon / WhatsApp</label><input name="telepon" class="form-control" value="${api.escapeHtml(m.telepon || '')}" /></div>
                <div class="form-group"><label>Alamat Lengkap</label><input name="alamat" class="form-control" value="${api.escapeHtml(m.alamat || '')}" /></div>
                <div class="form-group"><label>Nama Bank</label><input name="nama_bank" class="form-control" value="${api.escapeHtml(m.nama_bank || '')}" /></div>
                <div class="form-group"><label>Nomor Rekening</label><input name="no_rekening" class="form-control" value="${api.escapeHtml(m.no_rekening || '')}" /></div>
                <div class="form-group"><label>Atas Nama Rekening</label><input name="atas_nama_rekening" class="form-control" value="${api.escapeHtml(m.atas_nama_rekening || '')}" /></div>
              </div>
              <hr style="border:none;border-top:1px solid var(--border);margin:16px 0;" />
              <div style="display:flex;align-items:center;gap:20px;flex-wrap:wrap;margin-bottom:16px;">
                <div style="width:120px;height:140px;border:1px solid var(--border);border-radius:10px;display:flex;align-items:center;justify-content:center;overflow:hidden;background:var(--cream);">
                  <img id="qris-preview-img" src="${hasQris ? api.escapeHtml(api.getQrisImageUrl(m.updated_at || '')) : ''}" style="max-width:100%;max-height:100%;${hasQris ? '' : 'display:none;'}" alt="QRIS" />
                  <span id="qris-preview-empty" style="font-size:12px;color:var(--text-muted);${hasQris ? 'display:none;' : ''}">Belum ada QRIS</span>
                </div>
                <div>
                  <div style="font-weight:700;margin-bottom:6px;">Gambar QRIS Masjid (Tampil di Website &amp; Smart TV)</div>
                  <input type="file" id="qris-file-input" accept="image/*" style="margin-bottom:8px;display:block;" />
                  ${hasQris ? '<button type="button" class="btn btn-danger btn-sm" id="btn-remove-qris">Hapus QRIS Saat Ini</button>' : ''}
                </div>
              </div>
              ${canUpdate ? '<button type="submit" class="btn btn-primary">Simpan Pengaturan &amp; QRIS</button>' : ''}
            </form>
          </div>
        `;
        container.innerHTML = renderTabs() + bodyHtml;
        attachTabListeners();

        document.getElementById('qris-file-input')?.addEventListener('change', async (e) => {
          const file = e.target.files?.[0];
          if (!file) return;
          try {
            pendingQris = await ui().compressImageFile(file, 700, 700, 0.88);
            removeQris = false;
            const img = document.getElementById('qris-preview-img');
            img.src = pendingQris.dataUrl;
            img.style.display = 'block';
            document.getElementById('qris-preview-empty').style.display = 'none';
          } catch (err) { alert(err.message); }
        });

        document.getElementById('btn-remove-qris')?.addEventListener('click', () => {
          removeQris = true;
          pendingQris = null;
          document.getElementById('qris-preview-img').style.display = 'none';
          document.getElementById('qris-preview-empty').style.display = 'block';
        });

        document.getElementById('form-masjid-qris')?.addEventListener('submit', async (e) => {
          e.preventDefault();
          const fd = new FormData(e.target);
          const payload = {
            nama_masjid: fd.get('nama_masjid'),
            kota: fd.get('kota'),
            telepon: fd.get('telepon'),
            alamat: fd.get('alamat'),
            nama_bank: fd.get('nama_bank'),
            no_rekening: fd.get('no_rekening'),
            atas_nama_rekening: fd.get('atas_nama_rekening'),
          };
          if (pendingQris) {
            payload.qris_base64 = pendingQris.base64;
            payload.qris_mime = pendingQris.mime;
          } else if (removeQris) {
            payload.remove_qris = true;
          }
          try {
            await api.request('/masjid', { method: 'PUT', body: payload });
            ui().showToast('Profil & QRIS berhasil disimpan!');
            render();
          } catch (err) { alert(err.message); }
        });
      }
    }

    function renderTabs() {
      return `
        <div class="tabs">
          <button class="tab-btn ${tab === 'transaksi' ? 'active' : ''}" data-ktab="transaksi">Transaksi Kas</button>
          <button class="tab-btn ${tab === 'pos' ? 'active' : ''}" data-ktab="pos">Pos Kas</button>
          <button class="tab-btn ${tab === 'kategori' ? 'active' : ''}" data-ktab="kategori">Kategori</button>
          <button class="tab-btn ${tab === 'rekening' ? 'active' : ''}" data-ktab="rekening">Rekening &amp; QRIS</button>
        </div>
      `;
    }

    function attachTabListeners() {
      container.querySelectorAll('[data-ktab]').forEach((b) => {
        b.addEventListener('click', () => {
          tab = b.getAttribute('data-ktab');
          render();
        });
      });
    }

    await render();
  }

  // =========================================================================
  // 3. WAKTU SHOLAT
  // =========================================================================
  async function waktu_sholat(container) {
    const res = await api.request('/waktu-sholat');
    const data = res.data || {};
    const cfg = data.config || {};
    const times = data.times || data.jadwal_hari_ini || {};
    const canEdit = api.can('waktu_sholat', 'update');

    container.innerHTML = `
      <div class="card">
        <div class="card-header"><h3 class="card-title">Jadwal Sholat Hari Ini (${api.escapeHtml(cfg.kota || 'Malang')})</h3></div>
        <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));gap:10px;">
          ${['imsak', 'subuh', 'terbit', 'dhuha', 'dzuhur', 'ashar', 'maghrib', 'isya'].map((k) => `
            <div style="background:var(--cream);padding:12px;border-radius:10px;text-align:center;">
              <div style="font-size:11px;font-weight:700;text-transform:uppercase;color:var(--text-muted);">${k}</div>
              <div style="font-size:18px;font-weight:800;color:var(--maroon-dark);">${api.escapeHtml(times[k] || '--:--')}</div>
            </div>
          `).join('')}
        </div>
      </div>

      <div class="card">
        <div class="card-header"><h3 class="card-title">Pengaturan Hisab &amp; Durasi Iqomah</h3></div>
        <form id="form-waktu-sholat">
          <div class="form-grid">
            <div class="form-group"><label>Kota / Lokasi</label><input name="kota" class="form-control" value="${api.escapeHtml(cfg.kota || '')}" /></div>
            <div class="form-group">
              <label>Mode Perhitungan</label>
              <select name="mode" class="form-control">
                <option value="otomatis" ${cfg.mode === 'otomatis' ? 'selected' : ''}>Otomatis (Hisab Kemenag)</option>
                <option value="manual" ${cfg.mode === 'manual' ? 'selected' : ''}>Manual</option>
              </select>
            </div>
            <div class="form-group"><label>Latitude</label><input type="number" step="any" name="latitude" class="form-control" value="${api.escapeHtml(cfg.latitude ?? '')}" /></div>
            <div class="form-group"><label>Longitude</label><input type="number" step="any" name="longitude" class="form-control" value="${api.escapeHtml(cfg.longitude ?? '')}" /></div>
            <div class="form-group"><label>Iqomah Subuh (menit)</label><input type="number" name="iqomah_subuh" class="form-control" value="${api.escapeHtml(cfg.iqomah_subuh ?? 12)}" /></div>
            <div class="form-group"><label>Iqomah Dzuhur (menit)</label><input type="number" name="iqomah_dzuhur" class="form-control" value="${api.escapeHtml(cfg.iqomah_dzuhur ?? 10)}" /></div>
            <div class="form-group"><label>Iqomah Ashar (menit)</label><input type="number" name="iqomah_ashar" class="form-control" value="${api.escapeHtml(cfg.iqomah_ashar ?? 10)}" /></div>
            <div class="form-group"><label>Iqomah Maghrib (menit)</label><input type="number" name="iqomah_maghrib" class="form-control" value="${api.escapeHtml(cfg.iqomah_maghrib ?? 7)}" /></div>
            <div class="form-group"><label>Iqomah Isya (menit)</label><input type="number" name="iqomah_isya" class="form-control" value="${api.escapeHtml(cfg.iqomah_isya ?? 10)}" /></div>
          </div>
          ${canEdit ? '<button type="submit" class="btn btn-primary">Simpan Pengaturan Waktu Sholat</button>' : ''}
        </form>
      </div>
    `;

    document.getElementById('form-waktu-sholat')?.addEventListener('submit', async (e) => {
      e.preventDefault();
      const fd = new FormData(e.target);
      const payload = {};
      fd.forEach((v, k) => { payload[k] = v; });
      try {
        await api.request('/waktu-sholat', { method: 'PUT', body: payload });
        ui().showToast('Konfigurasi waktu sholat disimpan.');
        waktu_sholat(container);
      } catch (err) { alert(err.message); }
    });
  }

  // =========================================================================
  // 4. KAJIAN, ACARA, PROYEK, DONASI, JAMAAH (CRUD Tables)
  // =========================================================================
  async function kajian(container) {
    const res = await api.request('/kajian');
    const list = Array.isArray(res.data) ? res.data : [];
    const fields = [
      { name: 'judul', label: 'Judul Kajian', required: true },
      { name: 'pemateri', label: 'Pemateri / Ustadz', required: true },
      { name: 'kitab_atau_tema', label: 'Kitab / Tema' },
      { name: 'tipe', label: 'Tipe', type: 'select', options: [{ value: 'rutin', label: 'Rutin' }, { value: 'tematik', label: 'Tematik / Sekali' }] },
      { name: 'hari_rutin', label: 'Hari Rutin (mis. Ahad)' },
      { name: 'tanggal', label: 'Tanggal', type: 'date' },
      { name: 'waktu_mulai', label: 'Waktu Mulai (HH:MM:SS)', default: '05:00:00' },
      { name: 'waktu_selesai', label: 'Waktu Selesai (HH:MM:SS)', default: '06:00:00' },
      { name: 'lokasi', label: 'Lokasi', default: 'Ruang Utama Masjid' },
      { name: 'deskripsi', label: 'Deskripsi', type: 'textarea' },
      { name: 'tampil_di_tv', label: 'Tampilkan di Layar TV', type: 'checkbox', default: 1 },
    ];
    renderCrudTable(container, 'Jadwal Kajian', list, '/kajian', 'kajian', fields, [
      { label: 'Judul', render: (r) => `<strong>${api.escapeHtml(r.judul)}</strong><div style="font-size:11.5px;color:var(--text-muted);">${api.escapeHtml(r.pemateri)}</div>` },
      { label: 'Jadwal', render: (r) => api.escapeHtml(r.tipe === 'rutin' ? `Rutin: ${r.hari_rutin || '-'}` : api.formatDateId(r.tanggal)) },
      { label: 'Waktu', render: (r) => api.escapeHtml(String(r.waktu_mulai || '').slice(0, 5)) },
      { label: 'TV', render: (r) => String(r.tampil_di_tv) === '1' ? '<span class="badge badge-green">Ya</span>' : '<span class="badge badge-amber">Tidak</span>' },
    ]);
  }

  async function acara(container) {
    const res = await api.request('/acara');
    const list = Array.isArray(res.data) ? res.data : [];
    const fields = [
      { name: 'nama_acara', label: 'Nama Acara', required: true },
      { name: 'kategori', label: 'Kategori', type: 'select', options: [{ value: 'phbi', label: 'PHBI' }, { value: 'sosial', label: 'Sosial' }, { value: 'pendidikan', label: 'Pendidikan' }, { value: 'lainnya', label: 'Lainnya' }] },
      { name: 'tanggal_mulai', label: 'Tanggal Mulai', type: 'date', required: true },
      { name: 'tanggal_selesai', label: 'Tanggal Selesai', type: 'date' },
      { name: 'waktu', label: 'Waktu (mis. 08:00 - 11:00 WIB)' },
      { name: 'lokasi', label: 'Lokasi' },
      { name: 'penanggung_jawab', label: 'Penanggung Jawab' },
      { name: 'deskripsi', label: 'Deskripsi', type: 'textarea' },
      { name: 'tampil_di_tv', label: 'Tampilkan di Layar TV', type: 'checkbox', default: 1 },
    ];
    renderCrudTable(container, 'Agenda Acara', list, '/acara', 'acara', fields, [
      { label: 'Nama Acara', render: (r) => `<strong>${api.escapeHtml(r.nama_acara)}</strong>` },
      { label: 'Tanggal', render: (r) => api.escapeHtml(api.formatDateId(r.tanggal_mulai)) },
      { label: 'Waktu & Lokasi', render: (r) => api.escapeHtml(`${r.waktu || '-'} • ${r.lokasi || '-'}`) },
      { label: 'TV', render: (r) => String(r.tampil_di_tv) === '1' ? '<span class="badge badge-green">Ya</span>' : '<span class="badge badge-amber">Tidak</span>' },
    ]);
  }

  async function proyek(container) {
    const res = await api.request('/proyek');
    const list = Array.isArray(res.data) ? res.data : [];
    const fields = [
      { name: 'nama_proyek', label: 'Nama Proyek', required: true },
      { name: 'target_dana', label: 'Target Dana (Rp)', type: 'number', required: true },
      { name: 'dana_terkumpul', label: 'Dana Terkumpul (Rp)', type: 'number', default: 0 },
      { name: 'persentase_fisik', label: 'Progres Fisik (%)', type: 'number', default: 0 },
      { name: 'penanggung_jawab', label: 'Penanggung Jawab' },
      { name: 'status', label: 'Status', type: 'select', options: [{ value: 'berjalan', label: 'Berjalan' }, { value: 'selesai', label: 'Selesai' }, { value: 'ditunda', label: 'Ditunda' }] },
      { name: 'deskripsi', label: 'Deskripsi', type: 'textarea' },
      { name: 'tampil_di_tv', label: 'Tampilkan di Layar TV', type: 'checkbox', default: 1 },
    ];
    renderCrudTable(container, 'Proyek Pembangunan', list, '/proyek', 'proyek', fields, [
      { label: 'Proyek', render: (r) => `<strong>${api.escapeHtml(r.nama_proyek)}</strong>` },
      { label: 'Terkumpul / Target', render: (r) => `${api.formatRupiah(r.dana_terkumpul)} / ${api.formatRupiah(r.target_dana)}` },
      { label: 'Fisik', render: (r) => `${Number(r.persentase_fisik || 0)}%` },
      { label: 'Status', render: (r) => `<span class="badge badge-maroon">${api.escapeHtml(r.status || 'berjalan')}</span>` },
    ]);
  }

  async function donasi(container) {
    const res = await api.request('/donasi');
    const list = Array.isArray(res.data) ? res.data : [];
    const fields = [
      { name: 'judul', label: 'Judul Program Donasi', required: true },
      { name: 'kategori', label: 'Kategori', type: 'select', options: [{ value: 'kemanusiaan', label: 'Kemanusiaan' }, { value: 'pendidikan', label: 'Pendidikan' }, { value: 'kesehatan', label: 'Kesehatan' }, { value: 'yatim', label: 'Yatim & Dhuafa' }] },
      { name: 'penerima_manfaat', label: 'Penerima Manfaat' },
      { name: 'target_dana', label: 'Target Dana (Rp)', type: 'number', required: true },
      { name: 'dana_terkumpul', label: 'Dana Terkumpul (Rp)', type: 'number', default: 0 },
      { name: 'status', label: 'Status', type: 'select', options: [{ value: 'aktif', label: 'Aktif' }, { value: 'selesai', label: 'Selesai' }] },
      { name: 'cerita', label: 'Deskripsi Program', type: 'textarea' },
      { name: 'tampil_di_tv', label: 'Tampilkan di Layar TV', type: 'checkbox', default: 1 },
    ];
    renderCrudTable(container, 'Galang Dana & Donasi Sosial', list, '/donasi', 'donasi', fields, [
      { label: 'Program', render: (r) => `<strong>${api.escapeHtml(r.judul)}</strong>` },
      { label: 'Terkumpul / Target', render: (r) => `${api.formatRupiah(r.dana_terkumpul)} / ${api.formatRupiah(r.target_dana)}` },
      { label: 'Status', render: (r) => `<span class="badge badge-green">${api.escapeHtml(r.status || 'aktif')}</span>` },
    ]);
  }

  async function jamaah(container) {
    const res = await api.request('/jamaah');
    const list = Array.isArray(res.data) ? res.data : [];
    const fields = [
      { name: 'nama', label: 'Nama Lengkap', required: true },
      { name: 'no_hp', label: 'No. HP / WhatsApp' },
      { name: 'alamat', label: 'Alamat', type: 'textarea' },
      { name: 'status', label: 'Status', type: 'select', options: [{ value: 'jamaah', label: 'Jamaah Umum' }, { value: 'mustahik', label: 'Mustahik' }, { value: 'yatim', label: 'Anak Yatim' }] },
      { name: 'kategori_asnaf', label: 'Kategori Asnaf (jika mustahik)' },
      { name: 'pekerjaan', label: 'Pekerjaan' },
      { name: 'catatan', label: 'Catatan', type: 'textarea' },
    ];
    renderCrudTable(container, 'Data Jamaah & Mustahik', list, '/jamaah', 'jamaah', fields, [
      { label: 'Nama', render: (r) => `<strong>${api.escapeHtml(r.nama)}</strong>` },
      { label: 'No. HP', render: (r) => api.escapeHtml(r.no_hp || '-') },
      { label: 'Status', render: (r) => `<span class="badge badge-maroon">${api.escapeHtml(r.status || 'jamaah')}</span>` },
      { label: 'Alamat', render: (r) => api.escapeHtml(r.alamat || '-') },
    ]);
  }

  function renderCrudTable(container, title, list, endpoint, permKey, fields, columns) {
    const canCreate = api.can(permKey, 'create');
    const canUpdate = api.can(permKey, 'update');
    const canDelete = api.can(permKey, 'delete');

    container.innerHTML = `
      <div class="card">
        <div class="card-header">
          <h3 class="card-title">${api.escapeHtml(title)} (${list.length})</h3>
          ${canCreate ? '<button class="btn btn-primary btn-sm" id="btn-crud-add">+ Tambah Baru</button>' : ''}
        </div>
        <div class="table-wrap">
          <table class="data-table">
            <thead>
              <tr>${columns.map((c) => `<th>${api.escapeHtml(c.label)}</th>`).join('')}<th>Aksi</th></tr>
            </thead>
            <tbody>
              ${list.length === 0 ? `<tr><td colspan="${columns.length + 1}">Belum ada data.</td></tr>` : list.map((row) => `
                <tr>
                  ${columns.map((c) => `<td>${c.render(row)}</td>`).join('')}
                  <td style="white-space:nowrap;">
                    ${canUpdate ? `<button class="btn btn-secondary btn-sm btn-crud-edit" data-id="${row.id}">Edit</button>` : ''}
                    ${canDelete ? `<button class="btn btn-danger btn-sm btn-crud-del" data-id="${row.id}">Hapus</button>` : ''}
                  </td>
                </tr>
              `).join('')}
            </tbody>
          </table>
        </div>
      </div>
    `;

    document.getElementById('btn-crud-add')?.addEventListener('click', () => {
      openEntityModal(`Tambah ${title}`, fields, {}, (p) => api.request(endpoint, { method: 'POST', body: p }));
    });
    container.querySelectorAll('.btn-crud-edit').forEach((btn) => {
      btn.addEventListener('click', () => {
        const row = list.find((x) => String(x.id) === btn.getAttribute('data-id'));
        if (row) openEntityModal(`Edit ${title}`, fields, row, (p) => api.request(`${endpoint}/${row.id}`, { method: 'PUT', body: p }));
      });
    });
    container.querySelectorAll('.btn-crud-del').forEach((btn) => {
      btn.addEventListener('click', async () => {
        if (!confirm('Yakin hapus data ini?')) return;
        try {
          await api.request(`${endpoint}/${btn.getAttribute('data-id')}`, { method: 'DELETE' });
          ui().showToast('Data dihapus.');
          ui().reloadCurrent();
        } catch (err) { alert(err.message); }
      });
    });
  }

  // =========================================================================
  // 5. BANNER & GAMBAR TV
  // =========================================================================
  async function banner(container) {
    const res = await api.request('/banners');
    const list = Array.isArray(res.data) ? res.data : [];
    const canCreate = api.can('banner', 'create');
    const canUpdate = api.can('banner', 'update');
    const canDelete = api.can('banner', 'delete');

    container.innerHTML = `
      <div class="card">
        <div class="card-header">
          <h3 class="card-title">Banner &amp; Gambar Informasi TV (${list.length})</h3>
          ${canCreate ? '<button class="btn btn-primary btn-sm" id="btn-add-banner">+ Upload Banner</button>' : ''}
        </div>
        <div class="banner-grid">
          ${list.length === 0 ? '<p style="color:var(--text-muted);">Belum ada banner diunggah.</p>' : list.map((b) => `
            <div class="banner-card">
              <img src="${api.escapeHtml(api.getBannerImageUrl(b.id, b.updated_at || ''))}" alt="Banner ${b.id}" />
              <div style="padding:12px;display:flex;justify-content:space-between;align-items:center;gap:8px;">
                <span class="badge ${String(b.is_active) === '1' ? 'badge-green' : 'badge-amber'}">
                  ${String(b.is_active) === '1' ? 'Aktif di TV' : 'Nonaktif'}
                </span>
                <div style="display:flex;gap:6px;">
                  ${canUpdate ? `<button class="btn btn-secondary btn-sm btn-toggle-banner" data-id="${b.id}" data-active="${b.is_active}">${String(b.is_active) === '1' ? 'Nonaktifkan' : 'Aktifkan'}</button>` : ''}
                  ${canDelete ? `<button class="btn btn-danger btn-sm btn-del-banner" data-id="${b.id}">Hapus</button>` : ''}
                </div>
              </div>
            </div>
          `).join('')}
        </div>
      </div>
    `;

    document.getElementById('btn-add-banner')?.addEventListener('click', () => {
      ui().openModal('Upload Banner Baru (Otomatis Kompres HD)', `
        <form id="form-upload-banner">
          <div class="form-group">
            <label>Pilih Gambar Banner</label>
            <input type="file" id="banner-file" accept="image/*" class="form-control" required />
            <small style="color:var(--text-muted);">Gambar akan otomatis dikompres ke HD (1280x720) agar ringan di server namun tajam di TV.</small>
          </div>
          <div id="banner-preview-wrap" style="margin-bottom:14px;display:none;">
            <img id="banner-preview-img" style="width:100%;border-radius:10px;" alt="Preview" />
          </div>
          <div style="display:flex;justify-content:flex-end;gap:8px;">
            <button type="button" class="btn btn-secondary" onclick="window.AdminUI.closeModal()">Batal</button>
            <button type="submit" class="btn btn-primary" id="btn-submit-banner">Upload Sekarang</button>
          </div>
        </form>
      `);

      let compressed = null;
      document.getElementById('banner-file').addEventListener('change', async (e) => {
        const f = e.target.files?.[0];
        if (!f) return;
        compressed = await ui().compressImageFile(f, 1280, 720, 0.85);
        document.getElementById('banner-preview-img').src = compressed.dataUrl;
        document.getElementById('banner-preview-wrap').style.display = 'block';
      });

      document.getElementById('form-upload-banner').addEventListener('submit', async (e) => {
        e.preventDefault();
        if (!compressed) return alert('Pilih gambar terlebih dahulu.');
        try {
          await api.request('/banners', {
            method: 'POST',
            body: {
              image_base64: compressed.base64,
              mime_type: compressed.mime,
              is_active: 1,
            },
          });
          ui().closeModal();
          ui().showToast('Banner berhasil diunggah!');
          banner(container);
        } catch (err) { alert(err.message); }
      });
    });

    container.querySelectorAll('.btn-toggle-banner').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const id = btn.getAttribute('data-id');
        const nextVal = String(btn.getAttribute('data-active')) === '1' ? 0 : 1;
        await api.request(`/banners/${id}`, { method: 'PUT', body: { is_active: nextVal } });
        ui().showToast('Status banner diperbarui.');
        banner(container);
      });
    });

    container.querySelectorAll('.btn-del-banner').forEach((btn) => {
      btn.addEventListener('click', async () => {
        if (!confirm('Hapus banner ini?')) return;
        await api.request(`/banners/${btn.getAttribute('data-id')}`, { method: 'DELETE' });
        ui().showToast('Banner dihapus.');
        banner(container);
      });
    });
  }

  // =========================================================================
  // 6. LAPORAN & EXPORT EXCEL
  // =========================================================================
  async function laporan(container) {
    const now = new Date();
    const defaultBulan = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`;
    let selectedBulan = container._lapBulan || defaultBulan;

    async function render() {
      container._lapBulan = selectedBulan;
      const res = await api.request(`/laporan?bulan=${encodeURIComponent(selectedBulan)}`);
      const d = res.data || {};
      const kas = d.kas || d.ringkasan_kas || {};
      const perPos = Array.isArray(d.per_pos) ? d.per_pos : [];
      const exportUrl = `${api.getBaseUrl()}/laporan/export-excel?bulan=${encodeURIComponent(selectedBulan)}&token=${encodeURIComponent(api.getToken())}`;

      container.innerHTML = `
        <div class="card">
          <div class="card-header">
            <h3 class="card-title">Laporan Keuangan Periode ${api.escapeHtml(selectedBulan)}</h3>
            <div style="display:flex;gap:8px;align-items:center;">
              <input type="month" id="lap-month" class="form-control" style="width:auto;" value="${api.escapeHtml(selectedBulan)}" />
              <a href="${api.escapeHtml(exportUrl)}" target="_blank" rel="noopener" class="btn btn-success btn-sm">Export Excel</a>
            </div>
          </div>
          <div class="stats-grid">
            <div class="stat-card"><div class="stat-label">Saldo Awal</div><div class="stat-value">${api.formatRupiah(kas.saldo_awal ?? 0)}</div></div>
            <div class="stat-card"><div class="stat-label">Pemasukan</div><div class="stat-value" style="color:var(--emerald);">${api.formatRupiah(kas.pemasukan_periode ?? 0)}</div></div>
            <div class="stat-card"><div class="stat-label">Pengeluaran</div><div class="stat-value" style="color:var(--danger);">${api.formatRupiah(kas.pengeluaran_periode ?? 0)}</div></div>
            <div class="stat-card"><div class="stat-label">Saldo Akhir</div><div class="stat-value">${api.formatRupiah(kas.saldo_akhir ?? 0)}</div></div>
          </div>
          <div class="table-wrap">
            <table class="data-table">
              <thead><tr><th>Pos Kas</th><th>Pemasukan</th><th>Pengeluaran</th><th>Saldo Pos</th></tr></thead>
              <tbody>
                ${perPos.length === 0 ? '<tr><td colspan="4">Belum ada data pos kas.</td></tr>' : perPos.map((p) => `
                  <tr>
                    <td><strong>${api.escapeHtml(p.nama_pos)}</strong></td>
                    <td style="color:var(--emerald);">${api.formatRupiah(p.total_pemasukan || 0)}</td>
                    <td style="color:var(--danger);">${api.formatRupiah(p.total_pengeluaran || 0)}</td>
                    <td style="font-weight:700;">${api.formatRupiah(p.saldo_pos || 0)}</td>
                  </tr>
                `).join('')}
              </tbody>
            </table>
          </div>
        </div>
      `;

      document.getElementById('lap-month')?.addEventListener('change', (e) => {
        selectedBulan = e.target.value || defaultBulan;
        render();
      });
    }

    await render();
  }

  // =========================================================================
  // 7. REMOTE SMART TV
  // =========================================================================
  async function tv_remote(container) {
    const [resState, resDevices] = await Promise.all([
      api.request('/tv/state'),
      api.request('/tv/devices'),
    ]);
    const state = resState.data || {};
    const cfg = state.tv_config || {};
    const devices = Array.isArray(resDevices.data) ? resDevices.data : [];

    const modes = [
      { id: 'auto_slide', label: 'Auto-Slide Semua' },
      { id: 'fokus_sholat', label: 'Fokus Jam Sholat' },
      { id: 'fokus_keuangan', label: 'Fokus Keuangan' },
      { id: 'fokus_kajian', label: 'Fokus Kajian' },
      { id: 'fokus_proyek', label: 'Fokus Proyek' },
      { id: 'fokus_acara', label: 'Fokus Acara' },
      { id: 'fokus_donasi', label: 'Fokus Donasi' },
      { id: 'fokus_qris', label: 'Fokus QRIS & Infaq' },
      { id: 'fokus_banner', label: 'Fokus Banner' },
      { id: 'pengumuman_penuh', label: 'Layar Pengumuman' },
    ];

    container.innerHTML = `
      <div class="card">
        <div class="card-header">
          <h3 class="card-title">Kontrol Mode &amp; Navigasi Smart TV</h3>
          <div style="display:flex;gap:8px;">
            <button class="btn btn-secondary btn-sm" id="btn-tv-prev">&larr; Slide Sebelumnya</button>
            <button class="btn btn-primary btn-sm" id="btn-tv-next">Slide Berikutnya &rarr;</button>
          </div>
        </div>
        <div class="mode-grid">
          ${modes.map((m) => `
            <button class="mode-btn ${cfg.mode_tampilan === m.id ? 'active' : ''}" data-mode="${m.id}">${m.label}</button>
          `).join('')}
        </div>
      </div>

      <div class="card">
        <div class="card-header"><h3 class="card-title">Running Text &amp; Pengaturan Tampilan TV</h3></div>
        <form id="form-tv-cfg">
          <div class="form-group"><label>Running Text (Teks Berjalan Bawah TV)</label><textarea name="running_text" class="form-control" rows="2">${api.escapeHtml(cfg.running_text || '')}</textarea></div>
          <div class="form-grid">
            <div class="form-group"><label>Judul Pengumuman Penuh</label><input name="pengumuman_judul" class="form-control" value="${api.escapeHtml(cfg.pengumuman_judul || '')}" /></div>
            <div class="form-group"><label>Durasi Pergantian Slide (detik)</label><input type="number" name="durasi_slide_detik" class="form-control" value="${api.escapeHtml(cfg.durasi_slide_detik ?? 12)}" min="4" max="120" /></div>
          </div>
          <div class="form-group"><label>Isi Pengumuman Penuh</label><textarea name="pengumuman_isi" class="form-control" rows="2">${api.escapeHtml(cfg.pengumuman_isi || '')}</textarea></div>
          <div style="display:flex;gap:14px;flex-wrap:wrap;margin-bottom:14px;">
            ${[
              ['show_keuangan', 'Keuangan'],
              ['show_kajian', 'Kajian'],
              ['show_proyek', 'Proyek'],
              ['show_acara', 'Acara'],
              ['show_donasi', 'Donasi'],
              ['show_banner', 'Banner'],
            ].map(([k, lbl]) => `
              <label style="display:flex;align-items:center;gap:6px;font-size:13px;font-weight:600;">
                <input type="checkbox" name="${k}" value="1" ${String(cfg[k] ?? 1) !== '0' ? 'checked' : ''} /> ${lbl}
              </label>
            `).join('')}
          </div>
          <button type="submit" class="btn btn-primary">Simpan Pengaturan TV</button>
        </form>
      </div>

      <div class="card">
        <div class="card-header">
          <h3 class="card-title">Perangkat Smart TV Terhubung (${devices.length})</h3>
          <div style="display:flex;gap:8px;align-items:center;">
            <input type="text" id="pairing-code-input" class="form-control" style="width:160px;" placeholder="Kode 6 Digit TV" maxlength="6" />
            <button class="btn btn-success btn-sm" id="btn-approve-pairing">Hubungkan TV</button>
          </div>
        </div>
        <div class="table-wrap">
          <table class="data-table">
            <thead><tr><th>Nama Perangkat</th><th>Terakhir Online</th><th>Aksi</th></tr></thead>
            <tbody>
              ${devices.length === 0 ? '<tr><td colspan="3">Belum ada Smart TV terhubung.</td></tr>' : devices.map((d) => `
                <tr>
                  <td><strong>${api.escapeHtml(d.device_name || 'Smart TV')}</strong></td>
                  <td>${api.escapeHtml(d.last_seen_at || '-')}</td>
                  <td><button class="btn btn-danger btn-sm btn-revoke-tv" data-id="${d.id}">Putuskan</button></td>
                </tr>
              `).join('')}
            </tbody>
          </table>
        </div>
      </div>
    `;

    container.querySelectorAll('[data-mode]').forEach((b) => {
      b.addEventListener('click', async () => {
        await api.request('/tv/command', { method: 'POST', body: { command: 'set_mode', payload: b.getAttribute('data-mode') } });
        ui().showToast('Mode TV diubah.');
        tv_remote(container);
      });
    });

    document.getElementById('btn-tv-next')?.addEventListener('click', async () => {
      await api.request('/tv/command', { method: 'POST', body: { command: 'next_slide' } });
      ui().showToast('Pindah ke slide berikutnya.');
    });

    document.getElementById('btn-tv-prev')?.addEventListener('click', async () => {
      await api.request('/tv/command', { method: 'POST', body: { command: 'prev_slide' } });
      ui().showToast('Pindah ke slide sebelumnya.');
    });

    document.getElementById('form-tv-cfg')?.addEventListener('submit', async (e) => {
      e.preventDefault();
      const fd = new FormData(e.target);
      const payload = {
        running_text: fd.get('running_text'),
        pengumuman_judul: fd.get('pengumuman_judul'),
        pengumuman_isi: fd.get('pengumuman_isi'),
        durasi_slide_detik: Number(fd.get('durasi_slide_detik') || 12),
        show_keuangan: fd.get('show_keuangan') ? 1 : 0,
        show_kajian: fd.get('show_kajian') ? 1 : 0,
        show_proyek: fd.get('show_proyek') ? 1 : 0,
        show_acara: fd.get('show_acara') ? 1 : 0,
        show_donasi: fd.get('show_donasi') ? 1 : 0,
        show_banner: fd.get('show_banner') ? 1 : 0,
      };
      await api.request('/tv/config', { method: 'PUT', body: payload });
      ui().showToast('Pengaturan Smart TV disimpan.');
    });

    document.getElementById('btn-approve-pairing')?.addEventListener('click', async () => {
      const code = document.getElementById('pairing-code-input').value.trim();
      if (!code) return alert('Masukkan kode pairing 6 digit dari layar TV.');
      try {
        await api.request('/tv/pairing/approve', { method: 'POST', body: { code } });
        ui().showToast('Smart TV berhasil dihubungkan!');
        tv_remote(container);
      } catch (err) { alert(err.message); }
    });

    container.querySelectorAll('.btn-revoke-tv').forEach((btn) => {
      btn.addEventListener('click', async () => {
        if (!confirm('Putuskan koneksi perangkat TV ini?')) return;
        await api.request(`/tv/devices/${btn.getAttribute('data-id')}`, { method: 'DELETE' });
        ui().showToast('Perangkat TV diputuskan.');
        tv_remote(container);
      });
    });
  }

  // =========================================================================
  // 8. PENGGUNA, HAK AKSES (RBAC) & RESET DATA BERJALAN
  // =========================================================================
  async function users(container) {
    const [resU, resR] = await Promise.all([api.request('/users'), api.request('/roles')]);
    const userList = Array.isArray(resU.data) ? resU.data : [];
    const roleList = Array.isArray(resR.data) ? resR.data : [];
    const isStrictSuper = api.isStrictSuperAdmin();

    const MOD_PERMS = [
      ['keuangan', 'Keuangan'], ['waktu_sholat', 'Waktu Sholat'], ['kajian', 'Kajian'],
      ['acara', 'Agenda Acara'], ['proyek', 'Proyek'], ['donasi', 'Galang Dana'],
      ['jamaah', 'Data Jamaah'], ['banner', 'Banner TV'], ['laporan', 'Laporan'],
      ['tv_remote', 'Remote TV'], ['users', 'Pengguna & Role'],
    ];

    container.innerHTML = `
      <div class="card">
        <div class="card-header">
          <h3 class="card-title">Daftar Akun Pengurus (${userList.length})</h3>
          <button class="btn btn-primary btn-sm" id="btn-add-user">+ Tambah Akun</button>
        </div>
        <div class="table-wrap">
          <table class="data-table">
            <thead><tr><th>Username</th><th>Nama Lengkap</th><th>Peran / Role</th><th>Status</th><th>Aksi</th></tr></thead>
            <tbody>
              ${userList.map((u) => `
                <tr>
                  <td><strong>${api.escapeHtml(u.username)}</strong></td>
                  <td>${api.escapeHtml(u.nama || '-')}</td>
                  <td><span class="badge badge-maroon">${api.escapeHtml(u.nama_role || u.role || '-')}</span></td>
                  <td><span class="badge ${String(u.is_active) === '1' ? 'badge-green' : 'badge-red'}">${String(u.is_active) === '1' ? 'Aktif' : 'Nonaktif'}</span></td>
                  <td>
                    <button class="btn btn-secondary btn-sm btn-edit-user" data-id="${u.id}">Edit</button>
                    ${u.username !== 'superadmin' ? `<button class="btn btn-danger btn-sm btn-del-user" data-id="${u.id}">Hapus</button>` : ''}
                  </td>
                </tr>
              `).join('')}
            </tbody>
          </table>
        </div>
      </div>

      <div class="card">
        <div class="card-header">
          <h3 class="card-title">Daftar Peran &amp; Hak Akses (${roleList.length})</h3>
          <button class="btn btn-primary btn-sm" id="btn-add-role">+ Tambah Peran</button>
        </div>
        <div class="table-wrap">
          <table class="data-table">
            <thead><tr><th>Nama Peran</th><th>Deskripsi</th><th>Hak Akses</th><th>Aksi</th></tr></thead>
            <tbody>
              ${roleList.map((r) => `
                <tr>
                  <td><strong>${api.escapeHtml(r.nama_role)}</strong></td>
                  <td>${api.escapeHtml(r.deskripsi || '-')}</td>
                  <td>${Array.isArray(r.permissions) ? r.permissions.length + ' izin' : '-'}</td>
                  <td>
                    <button class="btn btn-secondary btn-sm btn-edit-role" data-id="${r.id}">Atur Hak Akses</button>
                    ${!r.is_system ? `<button class="btn btn-danger btn-sm btn-del-role" data-id="${r.id}">Hapus</button>` : ''}
                  </td>
                </tr>
              `).join('')}
            </tbody>
          </table>
        </div>
      </div>

      ${isStrictSuper ? `
        <div class="card" style="border-color:var(--danger);background:var(--danger-bg);">
          <div class="card-header">
            <h3 class="card-title" style="color:var(--danger);">Zona Berbahaya — Reset Data Berjalan (Super Admin)</h3>
          </div>
          <p style="font-size:13px;color:var(--danger);margin-top:0;">
            Mengosongkan seluruh data berjalan (transaksi keuangan, proyek, donasi, kajian, acara, banner TV, dan jamaah) hingga bersih tanpa menghapus akun &amp; master kategori.
          </p>
          <button class="btn btn-danger btn-sm" id="btn-reset-data">Reset Data Berjalan</button>
        </div>
      ` : ''}
    `;

    // User CRUD
    const userFields = (isEdit) => [
      { name: 'username', label: 'Username', required: !isEdit },
      { name: 'nama', label: 'Nama Lengkap', required: true },
      { name: 'password', label: isEdit ? 'Password Baru (kosongkan jika tetap)' : 'Password', type: 'password', required: !isEdit },
      { name: 'role_id', label: 'Peran / Role', type: 'select', required: true, options: roleList.map((r) => ({ value: r.id, label: r.nama_role })) },
      { name: 'is_active', label: 'Akun Aktif', type: 'checkbox', default: 1 },
    ];
    document.getElementById('btn-add-user')?.addEventListener('click', () => {
      openEntityModal('Tambah Akun Pengurus', userFields(false), {}, (p) => api.request('/users', { method: 'POST', body: p }));
    });
    container.querySelectorAll('.btn-edit-user').forEach((btn) => {
      btn.addEventListener('click', () => {
        const row = userList.find((x) => String(x.id) === btn.getAttribute('data-id'));
        if (row) openEntityModal('Edit Akun Pengurus', userFields(true), row, (p) => api.request(`/users/${row.id}`, { method: 'PUT', body: p }));
      });
    });
    container.querySelectorAll('.btn-del-user').forEach((btn) => {
      btn.addEventListener('click', async () => {
        if (!confirm('Hapus akun ini?')) return;
        await api.request(`/users/${btn.getAttribute('data-id')}`, { method: 'DELETE' });
        ui().showToast('Akun dihapus.');
        users(container);
      });
    });

    // Role CRUD with granular permissions
    function openRoleModal(existing = null) {
      const currentPerms = new Set(Array.isArray(existing?.permissions) ? existing.permissions.map(String) : []);
      ui().openModal(existing ? `Edit Peran: ${existing.nama_role}` : 'Tambah Peran Baru', `
        <form id="form-role">
          <div class="form-group"><label>Nama Peran</label><input name="nama_role" class="form-control" value="${api.escapeHtml(existing?.nama_role || '')}" required /></div>
          <div class="form-group"><label>Deskripsi</label><input name="deskripsi" class="form-control" value="${api.escapeHtml(existing?.deskripsi || '')}" /></div>
          <div class="form-group">
            <label>Hak Akses Modul (CRUD)</label>
            <div class="perm-grid">
              ${MOD_PERMS.map(([key, label]) => `
                <div class="perm-box">
                  <div style="font-weight:700;font-size:12.5px;margin-bottom:6px;">${label}</div>
                  <div style="display:flex;gap:8px;flex-wrap:wrap;font-size:11.5px;">
                    ${['read', 'create', 'update', 'delete'].map((act) => {
                      const permVal = `${key}:${act}`;
                      const checked = currentPerms.has(key) || currentPerms.has(permVal);
                      return `<label><input type="checkbox" name="perm" value="${permVal}" ${checked ? 'checked' : ''} /> ${act}</label>`;
                    }).join('')}
                  </div>
                </div>
              `).join('')}
            </div>
          </div>
          <div style="display:flex;justify-content:flex-end;gap:8px;">
            <button type="button" class="btn btn-secondary" onclick="window.AdminUI.closeModal()">Batal</button>
            <button type="submit" class="btn btn-primary">Simpan Peran</button>
          </div>
        </form>
      `);
      document.getElementById('form-role').addEventListener('submit', async (e) => {
        e.preventDefault();
        const fd = new FormData(e.target);
        const payload = {
          nama_role: fd.get('nama_role'),
          deskripsi: fd.get('deskripsi'),
          permissions: fd.getAll('perm'),
        };
        try {
          if (existing) await api.request(`/roles/${existing.id}`, { method: 'PUT', body: payload });
          else await api.request('/roles', { method: 'POST', body: payload });
          ui().closeModal();
          ui().showToast('Peran disimpan.');
          users(container);
        } catch (err) { alert(err.message); }
      });
    }

    document.getElementById('btn-add-role')?.addEventListener('click', () => openRoleModal(null));
    container.querySelectorAll('.btn-edit-role').forEach((btn) => {
      btn.addEventListener('click', () => {
        const row = roleList.find((x) => String(x.id) === btn.getAttribute('data-id'));
        if (row) openRoleModal(row);
      });
    });
    container.querySelectorAll('.btn-del-role').forEach((btn) => {
      btn.addEventListener('click', async () => {
        if (!confirm('Hapus peran ini?')) return;
        await api.request(`/roles/${btn.getAttribute('data-id')}`, { method: 'DELETE' });
        ui().showToast('Peran dihapus.');
        users(container);
      });
    });

    document.getElementById('btn-reset-data')?.addEventListener('click', async () => {
      const typed = prompt('PERHATIAN: Ketik "RESET" untuk mengosongkan seluruh data berjalan:');
      if (!typed || typed.trim().toUpperCase() !== 'RESET') return;
      try {
        await api.request('/system/reset-data', { method: 'POST' });
        ui().showToast('Data berjalan berhasil dibersihkan!');
        users(container);
      } catch (err) { alert(err.message); }
    });
  }

  global.AdminModules = {
    dashboard,
    keuangan,
    waktu_sholat,
    kajian,
    acara,
    proyek,
    donasi,
    jamaah,
    banner,
    laporan,
    tv_remote,
    users,
  };
})(window);
