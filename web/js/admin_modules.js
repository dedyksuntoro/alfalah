/**
 * Seluruh Modul Admin Web (Mirror Lengkap Fitur Aplikasi Mobile + RBAC)
 */
(function (global) {
  const api = global.AlfalahApi;

  function ui() {
    return global.AdminUI;
  }

  const REQ_MARK = '<span class="req-mark" style="color:var(--danger);margin-left:3px;" title="Wajib diisi">*</span>';

  function setFieldRequired(formEl, name, isReq) {
    const wrap = formEl.querySelector(`[data-field="${name}"]`);
    if (!wrap) return;
    const input = wrap.querySelector('input, select, textarea');
    const label = wrap.querySelector('label');
    if (input) input.required = Boolean(isReq);
    if (label) {
      const existing = label.querySelector('.req-mark');
      if (isReq && !existing) label.insertAdjacentHTML('beforeend', REQ_MARK);
      else if (!isReq && existing) existing.remove();
    }
  }

  // Helper generic form modal builder
  function openEntityModal(title, fields, initial, onSubmit, hooks = {}) {
    const html = `
      <form id="entity-form">
        ${fields.map((f) => {
          const val = initial[f.name] ?? f.default ?? '';
          const reqStar = f.required ? REQ_MARK : '';
          if (f.type === 'select') {
            return `
              <div class="form-group" data-field="${f.name}">
                <label>${api.escapeHtml(f.label)}${reqStar}</label>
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
              <div class="form-group" data-field="${f.name}">
                <label>${api.escapeHtml(f.label)}${reqStar}</label>
                <textarea name="${f.name}" class="form-control" rows="3" ${f.required ? 'required' : ''}>${api.escapeHtml(val)}</textarea>
              </div>
            `;
          }
          if (f.type === 'checkbox') {
            const checked = String(val) === '1' || val === true;
            return `
              <div class="form-group" data-field="${f.name}" style="display:flex;align-items:center;gap:8px;">
                <input type="checkbox" id="chk-${f.name}" name="${f.name}" value="1" ${checked ? 'checked' : ''} />
                <label for="chk-${f.name}" style="margin:0;">${api.escapeHtml(f.label)}${reqStar}</label>
              </div>
            `;
          }
          const inputVal = f.type === 'date' && val ? String(val).slice(0, 10) : val;
          return `
            <div class="form-group" data-field="${f.name}">
              <label>${api.escapeHtml(f.label)}${reqStar}</label>
              <input type="${f.type || 'text'}" name="${f.name}" class="form-control" value="${api.escapeHtml(inputVal)}" ${f.required ? 'required' : ''} ${f.step ? `step="${f.step}"` : ''} ${f.min !== undefined ? `min="${f.min}"` : ''} />
            </div>
          `;
        }).join('')}
        ${hooks.extraHtml ? hooks.extraHtml(initial) : ''}
        <div style="display:flex;justify-content:flex-end;gap:8px;margin-top:16px;">
          <button type="button" class="btn btn-secondary" onclick="window.AdminUI.closeModal()">Batal</button>
          <button type="submit" class="btn btn-primary">Simpan</button>
        </div>
      </form>
    `;
    ui().openModal(title, html);
    const formEl = document.getElementById('entity-form');
    if (hooks.onOpen) hooks.onOpen(formEl, initial);
    formEl.addEventListener('submit', async (e) => {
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
      if (hooks.onBeforeSubmit) hooks.onBeforeSubmit(payload, formEl);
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

  function formatLabel(str) {
    if (!str) return '-';
    return String(str).replace(/_/g, ' ').replace(/\b\w/g, (c) => c.toUpperCase());
  }

  function drawBarChart(canvas, labels, datasets) {
    if (!canvas || !labels.length) return;
    const dpr = window.devicePixelRatio || 1;
    const rectW = canvas.parentElement?.clientWidth || 520;
    const rectH = 220;
    canvas.width = rectW * dpr;
    canvas.height = rectH * dpr;
    canvas.style.width = rectW + 'px';
    canvas.style.height = rectH + 'px';
    const ctx = canvas.getContext('2d');
    ctx.scale(dpr, dpr);

    const pad = { top: 28, right: 14, bottom: 34, left: 52 };
    const cw = rectW - pad.left - pad.right;
    const ch = rectH - pad.top - pad.bottom;
    const allVals = datasets.flatMap((d) => d.values);
    const maxVal = Math.max(1, ...allVals);

    const fmtShort = (v) => {
      if (v >= 1e9) return (v / 1e9).toFixed(1) + 'M';
      if (v >= 1e6) return (v / 1e6).toFixed(1) + 'Jt';
      if (v >= 1e3) return Math.round(v / 1e3) + 'rb';
      return String(Math.round(v));
    };

    ctx.clearRect(0, 0, rectW, rectH);
    ctx.font = '11px Plus Jakarta Sans, sans-serif';
    for (let i = 0; i <= 4; i++) {
      const y = pad.top + ch - (ch * i) / 4;
      ctx.strokeStyle = '#EAE4DE';
      ctx.beginPath();
      ctx.moveTo(pad.left, y);
      ctx.lineTo(pad.left + cw, y);
      ctx.stroke();
      ctx.fillStyle = '#6E6561';
      ctx.textAlign = 'right';
      ctx.fillText(fmtShort((maxVal * i) / 4), pad.left - 6, y + 4);
    }

    // Legend
    let lx = pad.left;
    datasets.forEach((ds) => {
      ctx.fillStyle = ds.color;
      ctx.fillRect(lx, 6, 10, 10);
      ctx.fillStyle = '#2B2523';
      ctx.textAlign = 'left';
      ctx.fillText(ds.label, lx + 14, 15);
      lx += ctx.measureText(ds.label).width + 28;
    });

    const groupW = cw / labels.length;
    const barW = Math.min(22, Math.max(6, (groupW * 0.7) / datasets.length));
    labels.forEach((lbl, idx) => {
      const gx = pad.left + idx * groupW + (groupW - barW * datasets.length) / 2;
      datasets.forEach((ds, di) => {
        const val = Math.max(0, Number(ds.values[idx] || 0));
        const bh = (val / maxVal) * ch;
        const bx = gx + di * barW;
        const by = pad.top + ch - bh;
        ctx.fillStyle = ds.color;
        ctx.fillRect(bx, by, barW - 2, bh);
      });
      ctx.fillStyle = '#6E6561';
      ctx.textAlign = 'center';
      const shortLbl = String(lbl).length > 10 ? String(lbl).slice(0, 9) + '..' : String(lbl);
      ctx.fillText(shortLbl, pad.left + idx * groupW + groupW / 2, rectH - 12);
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
    const kas = lap.keuangan || {};
    const tv = resTv.status === 'fulfilled' ? (resTv.value.data || {}) : {};
    const masjid = resMasjid.status === 'fulfilled' ? (resMasjid.value.data || {}) : {};
    const tvCfg = tv.tv_config || {};

    container.innerHTML = `
      <div class="stats-grid">
        <div class="stat-card">
          <div class="stat-label">Saldo Kas Masjid</div>
          <div class="stat-value">${api.formatRupiah(kas.saldo_kas_total ?? 0)}</div>
        </div>
        <div class="stat-card">
          <div class="stat-label">Pemasukan Bulan Ini</div>
          <div class="stat-value" style="color:var(--emerald);">${api.formatRupiah(kas.pemasukan_bulan ?? 0)}</div>
        </div>
        <div class="stat-card">
          <div class="stat-label">Pengeluaran Bulan Ini</div>
          <div class="stat-value" style="color:var(--danger);">${api.formatRupiah(kas.pengeluaran_bulan ?? 0)}</div>
        </div>
        <div class="stat-card">
          <div class="stat-label">Status Smart TV</div>
          <div class="stat-value" style="font-size:16px;">
            ${tvCfg.is_tv_online ? '<span class="badge badge-green">ONLINE</span>' : '<span class="badge badge-amber">STANDBY</span>'}
            <div style="font-size:12px;color:var(--text-muted);margin-top:6px;">Mode: ${api.escapeHtml(formatLabel(tvCfg.mode_tampilan || 'auto_slide'))}</div>
          </div>
        </div>
      </div>

      <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(320px,1fr));gap:18px;margin-bottom:20px;">
        <div class="card" style="margin-bottom:0;">
          <div class="card-header"><h3 class="card-title">Tren Pemasukan &amp; Pengeluaran</h3></div>
          <div style="width:100%;"><canvas id="dash-trend-chart"></canvas></div>
        </div>
        <div class="card" style="margin-bottom:0;">
          <div class="card-header"><h3 class="card-title">Saldo per Pos Kas</h3></div>
          <div style="width:100%;"><canvas id="dash-pos-chart"></canvas></div>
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
          <div><strong>Rekening Infaq:</strong><br/>${api.escapeHtml((masjid.bank_nama || '-') + ' • ' + (masjid.bank_nomor || '-'))}</div>
          <div><strong>QRIS:</strong><br/>${String(masjid.has_qris) === '1' ? '<span class="badge badge-green">Aktif</span>' : '<span class="badge badge-amber">Belum Diunggah</span>'}</div>
        </div>
      </div>
    `;

    const tren = Array.isArray(kas.tren_bulanan) ? kas.tren_bulanan : [];
    const perPos = Array.isArray(kas.saldo_per_pos) ? kas.saldo_per_pos : [];
    drawBarChart(
      document.getElementById('dash-trend-chart'),
      tren.map((t) => t.label_bulan),
      [
        { label: 'Pemasukan', color: '#059669', values: tren.map((t) => t.pemasukan || 0) },
        { label: 'Pengeluaran', color: '#6A1B21', values: tren.map((t) => t.pengeluaran || 0) },
      ]
    );
    drawBarChart(
      document.getElementById('dash-pos-chart'),
      perPos.map((p) => p.nama_pos),
      [{ label: 'Saldo Pos', color: '#D97706', values: perPos.map((p) => Math.max(0, Number(p.saldo_pos || 0))) }]
    );

    document.getElementById('dash-edit-masjid')?.addEventListener('click', () => {
      ui().loadModule('keuangan');
    });
  }

  // =========================================================================
  // 2. KEUANGAN & PENGATURAN REKENING + QRIS
  // =========================================================================
  async function keuangan(container) {
    let tab = container._keuTab || 'transaksi';
    let filters = container._keuFilters || { tipe: '', pos_id: '', kategori_id: '', metode: '', bulan: '' };

    async function render() {
      container._keuTab = tab;
      container._keuFilters = filters;
      const canCreate = api.can('keuangan', 'create');
      const canUpdate = api.can('keuangan', 'update');
      const canDelete = api.can('keuangan', 'delete');

      let bodyHtml = '';
      if (tab === 'transaksi') {
        const qs = new URLSearchParams();
        Object.entries(filters).forEach(([k, v]) => {
          if (v) qs.set(k, v);
        });
        const txEndpoint = '/keuangan' + (qs.toString() ? '?' + qs.toString() : '');

        const [resTx, resPos, resKat] = await Promise.all([
          api.request(txEndpoint),
          api.request('/keuangan/pos'),
          api.request('/keuangan/kategori'),
        ]);
        const data = resTx.data || {};
        const ring = data.ringkasan || {};
        const txs = Array.isArray(data.transaksi) ? data.transaksi : (Array.isArray(data) ? data : []);
        const posList = Array.isArray(resPos.data) ? resPos.data : [];
        const katList = Array.isArray(resKat.data) ? resKat.data : [];

        bodyHtml = `
          <div class="stats-grid">
            <div class="stat-card"><div class="stat-label">Saldo Kas</div><div class="stat-value">${api.formatRupiah(ring.saldo_akhir ?? 0)}</div></div>
            <div class="stat-card"><div class="stat-label">Pemasukan Bulan Ini</div><div class="stat-value" style="color:var(--emerald);">${api.formatRupiah(ring.pemasukan_bulan_ini ?? 0)}</div></div>
            <div class="stat-card"><div class="stat-label">Pengeluaran Bulan Ini</div><div class="stat-value" style="color:var(--danger);">${api.formatRupiah(ring.pengeluaran_bulan_ini ?? 0)}</div></div>
          </div>
          <div class="card">
            <div class="card-header">
              <h3 class="card-title">Daftar Transaksi Kas (${txs.length})</h3>
              ${canCreate ? '<button class="btn btn-primary btn-sm" id="btn-add-tx">+ Catat Transaksi</button>' : ''}
            </div>
            <div class="form-grid" style="margin-bottom:14px;background:var(--cream);padding:12px;border-radius:10px;">
              <div>
                <label style="font-size:11.5px;font-weight:700;">Tipe Mutasi</label>
                <select id="flt-tipe" class="form-control">
                  <option value="">Semua Tipe</option>
                  <option value="pemasukan" ${filters.tipe === 'pemasukan' ? 'selected' : ''}>Pemasukan</option>
                  <option value="pengeluaran" ${filters.tipe === 'pengeluaran' ? 'selected' : ''}>Pengeluaran</option>
                </select>
              </div>
              <div>
                <label style="font-size:11.5px;font-weight:700;">Pos Kas</label>
                <select id="flt-pos" class="form-control">
                  <option value="">Semua Pos</option>
                  ${posList.map((p) => `<option value="${p.id}" ${String(filters.pos_id) === String(p.id) ? 'selected' : ''}>${api.escapeHtml(p.nama_pos)}</option>`).join('')}
                </select>
              </div>
              <div>
                <label style="font-size:11.5px;font-weight:700;">Kategori</label>
                <select id="flt-kat" class="form-control">
                  <option value="">Semua Kategori</option>
                  ${katList.map((k) => `<option value="${k.id}" ${String(filters.kategori_id) === String(k.id) ? 'selected' : ''}>${api.escapeHtml(k.nama_kategori)}</option>`).join('')}
                </select>
              </div>
              <div>
                <label style="font-size:11.5px;font-weight:700;">Metode</label>
                <select id="flt-metode" class="form-control">
                  <option value="">Semua Metode</option>
                  <option value="tunai" ${filters.metode === 'tunai' ? 'selected' : ''}>Tunai</option>
                  <option value="transfer" ${filters.metode === 'transfer' ? 'selected' : ''}>Transfer</option>
                  <option value="qris" ${filters.metode === 'qris' ? 'selected' : ''}>QRIS</option>
                </select>
              </div>
              <div>
                <label style="font-size:11.5px;font-weight:700;">Bulan</label>
                <input type="month" id="flt-bulan" class="form-control" value="${api.escapeHtml(filters.bulan)}" />
              </div>
              <div style="display:flex;align-items:flex-end;gap:6px;">
                <button type="button" class="btn btn-primary btn-sm" id="btn-apply-filter">Terapkan</button>
                <button type="button" class="btn btn-secondary btn-sm" id="btn-reset-filter">Reset</button>
              </div>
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

        document.getElementById('btn-apply-filter')?.addEventListener('click', () => {
          filters = {
            tipe: document.getElementById('flt-tipe').value,
            pos_id: document.getElementById('flt-pos').value,
            kategori_id: document.getElementById('flt-kat').value,
            metode: document.getElementById('flt-metode').value,
            bulan: document.getElementById('flt-bulan').value,
          };
          render();
        });
        document.getElementById('btn-reset-filter')?.addEventListener('click', () => {
          filters = { tipe: '', pos_id: '', kategori_id: '', metode: '', bulan: '' };
          render();
        });

        const txFields = [
          { name: 'tipe', label: 'Tipe Transaksi', type: 'select', required: true, options: [{ value: 'pemasukan', label: 'Pemasukan' }, { value: 'pengeluaran', label: 'Pengeluaran' }] },
          { name: 'pos_id', label: 'Pos Kas', type: 'select', required: true, options: posList.map((p) => ({ value: p.id, label: p.nama_pos })) },
          { name: 'kategori_id', label: 'Kategori', type: 'select', required: true, options: katList.map((k) => ({ value: k.id, label: `${k.nama_kategori} (${k.tipe})` })) },
          { name: 'judul', label: 'Judul / Keterangan Singkat', required: true },
          { name: 'nominal', label: 'Nominal (Rp)', type: 'number', min: 1, required: true },
          { name: 'tanggal', label: 'Tanggal', type: 'date', required: true, default: new Date().toISOString().slice(0, 10) },
          { name: 'metode_pembayaran', label: 'Metode', type: 'select', options: [{ value: 'tunai', label: 'Tunai' }, { value: 'transfer', label: 'Transfer' }, { value: 'qris', label: 'QRIS' }] },
          { name: 'donatur_atau_penerima', label: 'Donatur / Penerima' },
          { name: 'keterangan', label: 'Catatan Tambahan', type: 'textarea' },
        ];

        const txHooks = {
          onOpen: (formEl, initial) => {
            const tipeSel = formEl.querySelector('[name="tipe"]');
            const katSel = formEl.querySelector('[name="kategori_id"]');
            const syncKat = () => {
              const t = tipeSel.value;
              const matched = katList.filter((k) => k.tipe === t);
              const cur = String(katSel.value || initial.kategori_id || '');
              katSel.innerHTML = matched.map((k) =>
                `<option value="${k.id}" ${String(k.id) === cur ? 'selected' : ''}>${api.escapeHtml(k.nama_kategori)}</option>`
              ).join('');
            };
            tipeSel.addEventListener('change', syncKat);
            syncKat();
          },
        };

        document.getElementById('btn-add-tx')?.addEventListener('click', () => {
          openEntityModal('Catat Transaksi Kas', txFields, {}, (p) => api.request('/keuangan', { method: 'POST', body: p }), txHooks);
        });
        container.querySelectorAll('.btn-edit-tx').forEach((btn) => {
          btn.addEventListener('click', () => {
            const row = txs.find((x) => String(x.id) === btn.getAttribute('data-id'));
            if (row) openEntityModal('Edit Transaksi Kas', txFields, row, (p) => api.request(`/keuangan/${row.id}`, { method: 'PUT', body: p }), txHooks);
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
            { name: 'tipe', label: 'Tipe', type: 'select', required: true, options: [{ value: 'pemasukan', label: 'Pemasukan' }, { value: 'pengeluaran', label: 'Pengeluaran' }] },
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
                <div class="form-group"><label>Nama Masjid${REQ_MARK}</label><input name="nama_masjid" class="form-control" value="${api.escapeHtml(m.nama_masjid || '')}" required /></div>
                <div class="form-group"><label>Kota / Kabupaten</label><input name="kota" class="form-control" value="${api.escapeHtml(m.kota || '')}" /></div>
                <div class="form-group"><label>Nomor Telepon / WhatsApp</label><input name="kontak_wa" class="form-control" value="${api.escapeHtml(m.kontak_wa || '')}" /></div>
                <div class="form-group"><label>Alamat Lengkap</label><input name="alamat" class="form-control" value="${api.escapeHtml(m.alamat || '')}" /></div>
                <div class="form-group"><label>Nama Bank</label><input name="bank_nama" class="form-control" value="${api.escapeHtml(m.bank_nama || '')}" /></div>
                <div class="form-group"><label>Nomor Rekening</label><input name="bank_nomor" class="form-control" value="${api.escapeHtml(m.bank_nomor || '')}" /></div>
                <div class="form-group"><label>Atas Nama Rekening</label><input name="bank_atas_nama" class="form-control" value="${api.escapeHtml(m.bank_atas_nama || '')}" /></div>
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
              <div id="qris-crop-wrap" style="max-width:420px;margin-bottom:14px;display:none;"></div>
              ${canUpdate ? '<button type="submit" class="btn btn-primary">Simpan Pengaturan &amp; QRIS</button>' : ''}
            </form>
          </div>
        `;
        container.innerHTML = renderTabs() + bodyHtml;
        attachTabListeners();

        let qrisCropper = null;
        document.getElementById('qris-file-input')?.addEventListener('change', async (e) => {
          const file = e.target.files?.[0];
          if (!file) return;
          try {
            const cropWrap = document.getElementById('qris-crop-wrap');
            cropWrap.style.display = 'block';
            qrisCropper = await ui().initImageCropper(cropWrap, file, { width: 600, height: 700, quality: 0.88 });
            removeQris = false;
            pendingQris = qrisCropper.exportImage();
            const img = document.getElementById('qris-preview-img');
            img.src = pendingQris.dataUrl;
            img.style.display = 'block';
            document.getElementById('qris-preview-empty').style.display = 'none';
          } catch (err) { alert(err.message); }
        });

        document.getElementById('btn-remove-qris')?.addEventListener('click', () => {
          removeQris = true;
          pendingQris = null;
          qrisCropper = null;
          document.getElementById('qris-crop-wrap').style.display = 'none';
          document.getElementById('qris-preview-img').style.display = 'none';
          document.getElementById('qris-preview-empty').style.display = 'block';
        });

        document.getElementById('form-masjid-qris')?.addEventListener('submit', async (e) => {
          e.preventDefault();
          if (qrisCropper) pendingQris = qrisCropper.exportImage();
          const fd = new FormData(e.target);
          const payload = {
            nama_masjid: fd.get('nama_masjid'),
            kota: fd.get('kota'),
            kontak_wa: fd.get('kontak_wa'),
            alamat: fd.get('alamat'),
            bank_nama: fd.get('bank_nama'),
            bank_nomor: fd.get('bank_nomor'),
            bank_atas_nama: fd.get('bank_atas_nama'),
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
    const [res, resMasjid] = await Promise.all([api.request('/waktu-sholat'), api.request('/masjid')]);
    const data = res.data || {};
    const cfg = data.config_detail || {};
    const masjid = resMasjid.data || {};
    const times = data.jadwal || {};
    const mode = data.mode || cfg.mode || 'otomatis';
    const canEdit = api.can('waktu_sholat', 'update');
    const lokasiLabel = [masjid.kota, masjid.alamat].filter(Boolean).join(' — ') || 'Malang';

    container.innerHTML = `
      <div class="card">
        <div class="card-header">
          <div>
            <h3 class="card-title">Jadwal Sholat Hari Ini</h3>
            <div style="font-size:12px;color:var(--text-muted);">${api.escapeHtml(data.hari || '')} ${api.escapeHtml(data.tanggal || '')} ${data.hijriah ? `• ${api.escapeHtml(data.hijriah)}` : ''}</div>
          </div>
          <span style="font-size:12.5px;color:var(--text-muted);">${api.escapeHtml(lokasiLabel)}</span>
        </div>
        <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));gap:10px;">
          ${[
            ['imsak', 'Imsak'],
            ['subuh', 'Subuh'],
            ['syuruq', 'Syuruq / Terbit'],
            ['dzuhur', 'Dzuhur'],
            ['ashar', 'Ashar'],
            ['maghrib', 'Maghrib'],
            ['isya', 'Isya'],
          ].map(([k, lbl]) => `
            <div style="background:var(--cream);padding:12px;border-radius:10px;text-align:center;">
              <div style="font-size:11px;font-weight:700;text-transform:uppercase;color:var(--text-muted);">${lbl}</div>
              <div style="font-size:18px;font-weight:800;color:var(--maroon-dark);">${api.escapeHtml(times[k] || '--:--')}</div>
            </div>
          `).join('')}
        </div>
      </div>

      <div class="card">
        <div class="card-header"><h3 class="card-title">Pengaturan Hisab &amp; Durasi Iqomah</h3></div>
        <form id="form-waktu-sholat">
          <div class="form-grid">
            <div class="form-group">
              <label>Mode Perhitungan</label>
              <select name="mode" id="ws-mode-select" class="form-control">
                <option value="otomatis" ${mode === 'otomatis' ? 'selected' : ''}>Otomatis (Hisab Kemenag)</option>
                <option value="manual" ${mode === 'manual' ? 'selected' : ''}>Manual</option>
              </select>
            </div>
            <div class="form-group"><label>Iqomah Subuh (menit)</label><input type="number" name="iqomah_subuh" class="form-control" value="${api.escapeHtml(cfg.iqomah_subuh ?? 12)}" /></div>
            <div class="form-group"><label>Iqomah Dzuhur (menit)</label><input type="number" name="iqomah_dzuhur" class="form-control" value="${api.escapeHtml(cfg.iqomah_dzuhur ?? 10)}" /></div>
            <div class="form-group"><label>Iqomah Ashar (menit)</label><input type="number" name="iqomah_ashar" class="form-control" value="${api.escapeHtml(cfg.iqomah_ashar ?? 10)}" /></div>
            <div class="form-group"><label>Iqomah Maghrib (menit)</label><input type="number" name="iqomah_maghrib" class="form-control" value="${api.escapeHtml(cfg.iqomah_maghrib ?? 7)}" /></div>
            <div class="form-group"><label>Iqomah Isya (menit)</label><input type="number" name="iqomah_isya" class="form-control" value="${api.escapeHtml(cfg.iqomah_isya ?? 10)}" /></div>
          </div>
          <div id="ws-auto-wrap" style="display:${mode === 'manual' ? 'none' : 'block'};margin-top:8px;padding-top:12px;border-top:1px solid var(--border);">
            <div style="font-weight:700;font-size:13px;color:var(--maroon-dark);margin-bottom:10px;">Koreksi Waktu Hisab Kemenag (menit)</div>
            <div class="form-grid">
              <div class="form-group"><label>Koreksi Subuh (mnt)</label><input type="number" name="koreksi_subuh" class="form-control" value="${api.escapeHtml(cfg.koreksi_subuh ?? 0)}" /></div>
              <div class="form-group"><label>Koreksi Syuruq (mnt)</label><input type="number" name="koreksi_syuruq" class="form-control" value="${api.escapeHtml(cfg.koreksi_syuruq ?? 0)}" /></div>
              <div class="form-group"><label>Koreksi Dzuhur (mnt)</label><input type="number" name="koreksi_dzuhur" class="form-control" value="${api.escapeHtml(cfg.koreksi_dzuhur ?? 0)}" /></div>
              <div class="form-group"><label>Koreksi Ashar (mnt)</label><input type="number" name="koreksi_ashar" class="form-control" value="${api.escapeHtml(cfg.koreksi_ashar ?? 0)}" /></div>
              <div class="form-group"><label>Koreksi Maghrib (mnt)</label><input type="number" name="koreksi_maghrib" class="form-control" value="${api.escapeHtml(cfg.koreksi_maghrib ?? 0)}" /></div>
              <div class="form-group"><label>Koreksi Isya (mnt)</label><input type="number" name="koreksi_isya" class="form-control" value="${api.escapeHtml(cfg.koreksi_isya ?? 0)}" /></div>
            </div>
          </div>
          <div id="ws-manual-wrap" style="display:${mode === 'manual' ? 'block' : 'none'};margin-top:8px;padding-top:12px;border-top:1px solid var(--border);">
            <div style="font-weight:700;font-size:13px;color:var(--maroon-dark);margin-bottom:10px;">Jam Sholat Manual (Format HH:MM)</div>
            <div class="form-grid">
              <div class="form-group"><label>Imsak</label><input type="time" name="manual_imsak" class="form-control" value="${api.escapeHtml(String(cfg.manual_imsak || times.imsak || '04:15').slice(0, 5))}" /></div>
              <div class="form-group"><label>Subuh</label><input type="time" name="manual_subuh" class="form-control" value="${api.escapeHtml(String(cfg.manual_subuh || times.subuh || '04:25').slice(0, 5))}" /></div>
              <div class="form-group"><label>Syuruq / Terbit</label><input type="time" name="manual_syuruq" class="form-control" value="${api.escapeHtml(String(cfg.manual_syuruq || times.syuruq || '05:40').slice(0, 5))}" /></div>
              <div class="form-group"><label>Dzuhur</label><input type="time" name="manual_dzuhur" class="form-control" value="${api.escapeHtml(String(cfg.manual_dzuhur || times.dzuhur || '11:45').slice(0, 5))}" /></div>
              <div class="form-group"><label>Ashar</label><input type="time" name="manual_ashar" class="form-control" value="${api.escapeHtml(String(cfg.manual_ashar || times.ashar || '15:05').slice(0, 5))}" /></div>
              <div class="form-group"><label>Maghrib</label><input type="time" name="manual_maghrib" class="form-control" value="${api.escapeHtml(String(cfg.manual_maghrib || times.maghrib || '17:50').slice(0, 5))}" /></div>
              <div class="form-group"><label>Isya</label><input type="time" name="manual_isya" class="form-control" value="${api.escapeHtml(String(cfg.manual_isya || times.isya || '19:02').slice(0, 5))}" /></div>
            </div>
          </div>
          ${canEdit ? '<button type="submit" class="btn btn-primary">Simpan Pengaturan Waktu Sholat</button>' : ''}
        </form>
      </div>
    `;

    document.getElementById('ws-mode-select')?.addEventListener('change', (e) => {
      const isManual = e.target.value === 'manual';
      document.getElementById('ws-manual-wrap').style.display = isManual ? 'block' : 'none';
      document.getElementById('ws-auto-wrap').style.display = isManual ? 'none' : 'block';
    });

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
  async function openMutasiModal(kind, row) {
    const title = kind === 'proyek' ? row.nama_proyek : row.judul;
    const base = kind === 'proyek' ? `/proyek/${row.id}` : `/donasi/${row.id}`;
    const canRecord = api.can(kind, 'update');

    async function loadAndShow() {
      const res = await api.request(`${base}/mutasi`);
      const mutasi = Array.isArray(res.data) ? res.data : [];
      const terkumpul = Number(row.dana_terkumpul || 0);
      const keluar = kind === 'proyek' ? Number(row.realisasi_biaya_proyek || 0) : Number(row.dana_tersalurkan || 0);
      const sisa = Math.max(0, terkumpul - keluar);

      ui().openModal(`Mutasi Dana: ${title}`, `
        <div class="stats-grid" style="margin-bottom:14px;">
          <div class="stat-card"><div class="stat-label">Terkumpul</div><div class="stat-value" style="font-size:16px;color:var(--emerald);">${api.formatRupiah(terkumpul)}</div></div>
          <div class="stat-card"><div class="stat-label">${kind === 'proyek' ? 'Realisasi Biaya' : 'Tersalurkan'}</div><div class="stat-value" style="font-size:16px;color:var(--danger);">${api.formatRupiah(keluar)}</div></div>
          <div class="stat-card"><div class="stat-label">Sisa Dana</div><div class="stat-value" style="font-size:16px;">${api.formatRupiah(sisa)}</div></div>
        </div>

        ${canRecord ? `
          <form id="form-catatan-mutasi" style="background:var(--cream);padding:12px;border-radius:10px;margin-bottom:16px;">
            <div style="font-weight:700;font-size:13px;margin-bottom:8px;color:var(--maroon-dark);">Catat Pemasukan / Penyaluran Baru</div>
            <div class="form-grid">
              <div class="form-group"><label>Tipe${REQ_MARK}</label>
                <select name="tipe" class="form-control" required>
                  <option value="pemasukan">Pemasukan (Dana Masuk)</option>
                  <option value="pengeluaran">Pengeluaran (Penyaluran / Biaya)</option>
                </select>
              </div>
              <div class="form-group"><label>Nominal (Rp)${REQ_MARK}</label><input type="number" name="nominal" class="form-control" min="1" required /></div>
              <div class="form-group"><label>Tanggal${REQ_MARK}</label><input type="date" name="tanggal" class="form-control" value="${new Date().toISOString().slice(0, 10)}" required /></div>
              <div class="form-group"><label>Metode</label>
                <select name="metode_pembayaran" class="form-control">
                  <option value="tunai">Tunai</option>
                  <option value="transfer">Transfer</option>
                  <option value="qris">QRIS</option>
                </select>
              </div>
              <div class="form-group"><label>Donatur / Penerima</label><input name="donatur_atau_penerima" class="form-control" /></div>
              <div class="form-group"><label>Keterangan</label><input name="keterangan" class="form-control" /></div>
            </div>
            <button type="submit" class="btn btn-primary btn-sm">Simpan Catatan</button>
          </form>
        ` : ''}

        <div class="table-wrap">
          <table class="data-table">
            <thead><tr><th>Tanggal</th><th>Tipe</th><th>Pihak / Ket</th><th>Nominal</th></tr></thead>
            <tbody>
              ${mutasi.length === 0 ? '<tr><td colspan="4">Belum ada mutasi tercatat.</td></tr>' : mutasi.map((m) => `
                <tr>
                  <td>${api.escapeHtml(api.formatDateId(m.tanggal))}</td>
                  <td><span class="badge ${m.tipe === 'pemasukan' ? 'badge-green' : 'badge-red'}">${api.escapeHtml(m.tipe)}</span></td>
                  <td><strong>${api.escapeHtml(m.donatur_atau_penerima || '-')}</strong><div style="font-size:11px;color:var(--text-muted);">${api.escapeHtml(m.keterangan || m.judul || '')}</div></td>
                  <td style="font-weight:700;">${api.formatRupiah(m.nominal)}</td>
                </tr>
              `).join('')}
            </tbody>
          </table>
        </div>
      `);

      document.getElementById('form-catatan-mutasi')?.addEventListener('submit', async (e) => {
        e.preventDefault();
        const fd = new FormData(e.target);
        try {
          await api.request(`${base}/catatan`, {
            method: 'POST',
            body: {
              tipe: fd.get('tipe'),
              nominal: Number(fd.get('nominal')),
              tanggal: fd.get('tanggal'),
              metode_pembayaran: fd.get('metode_pembayaran'),
              donatur_atau_penerima: fd.get('donatur_atau_penerima'),
              keterangan: fd.get('keterangan'),
            },
          });
          ui().showToast('Mutasi dana dicatat.');
          ui().closeModal();
          ui().reloadCurrent();
        } catch (err) { alert(err.message); }
      });
    }

    await loadAndShow();
  }

  async function kajian(container) {
    const [res, resJenis] = await Promise.all([api.request('/kajian'), api.request('/kajian/jenis')]);
    const list = Array.isArray(res.data) ? res.data : [];
    const jenisList = Array.isArray(resJenis.data) ? resJenis.data : [];
    const today = new Date().toISOString().slice(0, 10);
    const fields = [
      { name: 'judul', label: 'Judul Kajian', required: true },
      { name: 'pemateri', label: 'Pemateri / Ustadz', required: true },
      { name: 'kitab_atau_tema', label: 'Kitab / Tema', required: true },
      { name: 'tipe', label: 'Tipe', type: 'select', required: true, options: [{ value: 'rutin', label: 'Rutin' }, { value: 'tematik', label: 'Tematik / Sekali' }, ...jenisList.map((j) => ({ value: j.nama_jenis, label: j.nama_jenis }))] },
      { name: 'hari_rutin', label: 'Hari Rutin', type: 'select', options: [{ value: '', label: '-- Pilih Hari --' }, ...['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Ahad'].map((h) => ({ value: h, label: h }))] },
      { name: 'tanggal', label: 'Tanggal', type: 'date', required: true, default: today },
      { name: 'waktu_mulai', label: 'Waktu Mulai (HH:MM:SS)', required: true, default: '05:00:00' },
      { name: 'waktu_selesai', label: 'Waktu Selesai (HH:MM:SS)', required: true, default: '06:00:00' },
      { name: 'lokasi', label: 'Lokasi', required: true, default: 'Ruang Utama Masjid' },
      { name: 'status', label: 'Status', type: 'select', default: 'aktif', options: [{ value: 'aktif', label: 'Aktif' }, { value: 'nonaktif', label: 'Nonaktif' }, { value: 'selesai', label: 'Selesai' }] },
      { name: 'deskripsi', label: 'Deskripsi', type: 'textarea' },
      { name: 'tampil_di_tv', label: 'Tampilkan di Layar TV', type: 'checkbox', default: 1 },
    ];
    renderCrudTable(container, 'Jadwal Kajian', list, '/kajian', 'kajian', fields, [
      { label: 'Judul', render: (r) => `<strong>${api.escapeHtml(r.judul)}</strong><div style="font-size:11.5px;color:var(--text-muted);">${api.escapeHtml(r.pemateri)}</div>` },
      { label: 'Jadwal', render: (r) => api.escapeHtml(r.tipe === 'rutin' ? `Rutin: ${r.hari_rutin || '-'}` : api.formatDateId(r.tanggal)) },
      { label: 'Waktu', render: (r) => api.escapeHtml(String(r.waktu_mulai || '').slice(0, 5)) },
      { label: 'TV', render: (r) => String(r.tampil_di_tv) === '1' ? '<span class="badge badge-green">Ya</span>' : '<span class="badge badge-amber">Tidak</span>' },
    ], {
      enableImageUpload: true,
      headerActions: api.can('kajian', 'create') ? '<button class="btn btn-secondary btn-sm" id="btn-add-jenis-kajian">+ Jenis Kajian</button>' : '',
      formHooks: {
        onOpen: (formEl) => {
          const tipeSel = formEl.querySelector('[name="tipe"]');
          const hariWrap = formEl.querySelector('[data-field="hari_rutin"]');
          const sync = () => { hariWrap.style.display = tipeSel.value === 'rutin' ? 'block' : 'none'; };
          tipeSel.addEventListener('change', sync);
          sync();
        },
      },
      onRendered: () => {
        document.getElementById('btn-add-jenis-kajian')?.addEventListener('click', () => {
          openEntityModal('Tambah Jenis Kajian', [
            { name: 'nama_jenis', label: 'Nama Jenis Kajian', required: true },
            { name: 'deskripsi', label: 'Deskripsi', type: 'textarea' },
          ], {}, (p) => api.request('/kajian/jenis', { method: 'POST', body: p }));
        });
      },
    });
  }

  async function acara(container) {
    const [res, resPos] = await Promise.all([api.request('/acara'), api.request('/keuangan/pos')]);
    const list = Array.isArray(res.data) ? res.data : [];
    const posList = Array.isArray(resPos.data) ? resPos.data : [];
    const today = new Date().toISOString().slice(0, 10);
    const fields = [
      { name: 'nama_acara', label: 'Nama Acara', required: true },
      { name: 'kategori', label: 'Kategori', type: 'select', required: true, options: [{ value: 'phbi', label: 'PHBI' }, { value: 'sosial', label: 'Sosial' }, { value: 'ramadhan', label: 'Ramadhan' }, { value: 'qurban', label: 'Qurban' }, { value: 'pemuda', label: 'Pemuda / Remas' }, { value: 'lainnya', label: 'Lainnya' }] },
      { name: 'tanggal_mulai', label: 'Tanggal Mulai', type: 'date', required: true, default: today },
      { name: 'tanggal_selesai', label: 'Tanggal Selesai', type: 'date', default: today },
      { name: 'waktu', label: 'Waktu (mis. 08:00 - 11:00 WIB)', required: true, default: '08:00 - 11:00 WIB' },
      { name: 'lokasi', label: 'Lokasi', required: true, default: 'Masjid Al-Falah' },
      { name: 'penanggung_jawab', label: 'Penanggung Jawab' },
      { name: 'anggaran', label: 'Anggaran (Rp)', type: 'number', default: 0 },
      { name: 'pos_id', label: 'Pos Kas Penampung', type: 'select', options: [{ value: '', label: '-- Tanpa Pos Kas --' }, ...posList.map((p) => ({ value: p.id, label: p.nama_pos }))] },
      { name: 'status', label: 'Status', type: 'select', default: 'akan_datang', options: [{ value: 'akan_datang', label: 'Akan Datang' }, { value: 'berjalan', label: 'Berjalan' }, { value: 'selesai', label: 'Selesai' }, { value: 'dibatalkan', label: 'Dibatalkan' }] },
      { name: 'deskripsi', label: 'Deskripsi', type: 'textarea' },
      { name: 'tampil_di_tv', label: 'Tampilkan di Layar TV', type: 'checkbox', default: 1 },
    ];
    renderCrudTable(container, 'Agenda Acara', list, '/acara', 'acara', fields, [
      { label: 'Nama Acara', render: (r) => `<strong>${api.escapeHtml(r.nama_acara)}</strong>` },
      { label: 'Tanggal', render: (r) => api.escapeHtml(api.formatDateId(r.tanggal_mulai)) },
      { label: 'Waktu & Lokasi', render: (r) => api.escapeHtml(`${r.waktu || '-'} • ${r.lokasi || '-'}`) },
      { label: 'TV', render: (r) => String(r.tampil_di_tv) === '1' ? '<span class="badge badge-green">Ya</span>' : '<span class="badge badge-amber">Tidak</span>' },
    ], {
      enableImageUpload: true,
      formHooks: {
        onOpen: (formEl) => {
          const angInput = formEl.querySelector('[name="anggaran"]');
          const syncPosReq = () => setFieldRequired(formEl, 'pos_id', Number(angInput.value || 0) > 0);
          angInput.addEventListener('input', syncPosReq);
          syncPosReq();
        },
      },
    });
  }

  async function proyek(container) {
    const [res, resPos] = await Promise.all([api.request('/proyek'), api.request('/keuangan/pos')]);
    const list = Array.isArray(res.data) ? res.data : [];
    const posList = Array.isArray(resPos.data) ? resPos.data : [];
    const today = new Date().toISOString().slice(0, 10);
    const fields = [
      { name: 'nama_proyek', label: 'Nama Proyek', required: true },
      { name: 'pos_id', label: 'Pos Kas Penampung', type: 'select', required: true, options: posList.map((p) => ({ value: p.id, label: p.nama_pos })) },
      { name: 'target_dana', label: 'Target Dana (Rp)', type: 'number', min: 1, required: true },
      { name: 'persentase_fisik', label: 'Progres Fisik (%)', type: 'number', default: 0 },
      { name: 'tanggal_mulai', label: 'Tanggal Mulai', type: 'date', required: true, default: today },
      { name: 'target_selesai', label: 'Target Selesai', type: 'date' },
      { name: 'penanggung_jawab', label: 'Penanggung Jawab' },
      { name: 'status', label: 'Status', type: 'select', required: true, default: 'berjalan', options: [{ value: 'berjalan', label: 'Berjalan' }, { value: 'selesai', label: 'Selesai' }, { value: 'ditunda', label: 'Ditunda' }] },
      { name: 'deskripsi', label: 'Deskripsi', type: 'textarea' },
      { name: 'tampil_di_tv', label: 'Tampilkan di Layar TV', type: 'checkbox', default: 1 },
    ];
    renderCrudTable(container, 'Proyek Pembangunan', list, '/proyek', 'proyek', fields, [
      { label: 'Proyek', render: (r) => `<strong>${api.escapeHtml(r.nama_proyek)}</strong>` },
      { label: 'Terkumpul / Target', render: (r) => `${api.formatRupiah(r.dana_terkumpul)} / ${api.formatRupiah(r.target_dana)}` },
      { label: 'Fisik', render: (r) => `${Number(r.persentase_fisik || 0)}%` },
      { label: 'Status', render: (r) => `<span class="badge badge-maroon">${api.escapeHtml(r.status || 'berjalan')}</span>` },
    ], {
      enableImageUpload: true,
      extraRowActions: (r) => `<button class="btn btn-primary btn-sm btn-proyek-mutasi" data-id="${r.id}">Mutasi</button>`,
      onRendered: () => {
        container.querySelectorAll('.btn-proyek-mutasi').forEach((btn) => {
          btn.addEventListener('click', () => {
            const row = list.find((x) => String(x.id) === btn.getAttribute('data-id'));
            if (row) openMutasiModal('proyek', row);
          });
        });
      },
    });
  }

  async function donasi(container) {
    const [res, resPos] = await Promise.all([api.request('/donasi'), api.request('/keuangan/pos')]);
    const list = Array.isArray(res.data) ? res.data : [];
    const posList = Array.isArray(resPos.data) ? resPos.data : [];
    const today = new Date().toISOString().slice(0, 10);
    const fields = [
      { name: 'judul', label: 'Judul Program Donasi', required: true },
      { name: 'kategori', label: 'Kategori', type: 'select', required: true, options: [{ value: 'kemanusiaan', label: 'Kemanusiaan' }, { value: 'pendidikan', label: 'Pendidikan' }, { value: 'kesehatan', label: 'Kesehatan' }, { value: 'yatim', label: 'Yatim & Dhuafa' }] },
      { name: 'penerima_manfaat', label: 'Penerima Manfaat', required: true },
      { name: 'pos_id', label: 'Pos Kas Penampung', type: 'select', required: true, options: posList.map((p) => ({ value: p.id, label: p.nama_pos })) },
      { name: 'target_dana', label: 'Target Dana (Rp)', type: 'number', min: 1, required: true },
      { name: 'tanggal_mulai', label: 'Tanggal Mulai', type: 'date', required: true, default: today },
      { name: 'batas_waktu', label: 'Batas Waktu', type: 'date' },
      { name: 'penanggung_jawab', label: 'Penanggung Jawab' },
      { name: 'status', label: 'Status', type: 'select', default: 'aktif', options: [{ value: 'aktif', label: 'Aktif' }, { value: 'selesai', label: 'Selesai' }] },
      { name: 'cerita', label: 'Deskripsi Program', type: 'textarea' },
      { name: 'tampil_di_tv', label: 'Tampilkan di Layar TV', type: 'checkbox', default: 1 },
    ];
    renderCrudTable(container, 'Galang Dana & Donasi Sosial', list, '/donasi', 'donasi', fields, [
      { label: 'Program', render: (r) => `<strong>${api.escapeHtml(r.judul)}</strong>` },
      { label: 'Terkumpul / Target', render: (r) => `${api.formatRupiah(r.dana_terkumpul)} / ${api.formatRupiah(r.target_dana)}` },
      { label: 'Status', render: (r) => `<span class="badge badge-green">${api.escapeHtml(r.status || 'aktif')}</span>` },
    ], {
      enableImageUpload: true,
      extraRowActions: (r) => `<button class="btn btn-primary btn-sm btn-donasi-mutasi" data-id="${r.id}">Mutasi</button>`,
      onRendered: () => {
        container.querySelectorAll('.btn-donasi-mutasi').forEach((btn) => {
          btn.addEventListener('click', () => {
            const row = list.find((x) => String(x.id) === btn.getAttribute('data-id'));
            if (row) openMutasiModal('donasi', row);
          });
        });
      },
    });
  }

  async function jamaah(container) {
    const [res, resAsnaf] = await Promise.all([api.request('/jamaah'), api.request('/jamaah/asnaf')]);
    const list = Array.isArray(res.data) ? res.data : [];
    const asnafList = Array.isArray(resAsnaf.data) ? resAsnaf.data : [];
    const fields = [
      { name: 'nama', label: 'Nama Lengkap', required: true },
      { name: 'no_hp', label: 'No. HP / WhatsApp', required: true },
      { name: 'tanggal_lahir', label: 'Tanggal Lahir', type: 'date' },
      { name: 'alamat', label: 'Alamat', type: 'textarea', required: true },
      { name: 'status', label: 'Status', type: 'select', required: true, options: [{ value: 'jamaah', label: 'Jamaah Umum' }, { value: 'mustahik', label: 'Mustahik' }, { value: 'yatim_dhuafa', label: 'Yatim / Dhuafa' }] },
      { name: 'kategori_asnaf', label: 'Kategori Asnaf (jika mustahik)', type: 'select', options: [{ value: '', label: '-- Tidak Ada --' }, ...asnafList.map((a) => ({ value: a.nama_asnaf, label: a.nama_asnaf }))] },
      { name: 'pekerjaan', label: 'Pekerjaan' },
      { name: 'pendidikan', label: 'Pendidikan' },
      { name: 'penghasilan_min', label: 'Penghasilan Min (Rp)', type: 'number', default: 0 },
      { name: 'penghasilan_max', label: 'Penghasilan Max (Rp)', type: 'number', default: 0 },
      { name: 'jumlah_tanggungan', label: 'Jumlah Tanggungan', type: 'number', default: 0 },
      { name: 'bantuan_pemerintah', label: 'Bantuan Pemerintah (mis. PKH/KIP)' },
      { name: 'kondisi_khusus', label: 'Kondisi Khusus', type: 'textarea' },
      { name: 'status_orang_tua', label: 'Status Orang Tua (jika yatim)' },
      { name: 'kebutuhan_utama', label: 'Kebutuhan Utama' },
      { name: 'catatan', label: 'Catatan', type: 'textarea' },
    ];
    renderCrudTable(container, 'Data Jamaah & Mustahik', list, '/jamaah', 'jamaah', fields, [
      { label: 'Nama', render: (r) => `<strong>${api.escapeHtml(r.nama)}</strong>` },
      { label: 'No. HP', render: (r) => api.escapeHtml(r.no_hp || '-') },
      { label: 'Status', render: (r) => `<span class="badge badge-maroon">${api.escapeHtml(formatLabel(r.status || 'jamaah'))}</span>` },
      { label: 'Alamat', render: (r) => api.escapeHtml(r.alamat || '-') },
    ], {
      headerActions: api.can('jamaah', 'create') ? '<button class="btn btn-secondary btn-sm" id="btn-add-asnaf">+ Asnaf</button>' : '',
      extraRowActions: (r) => `<button class="btn btn-secondary btn-sm btn-jamaah-detail" data-id="${r.id}">Detail/Anak</button>`,
      formHooks: {
        extraHtml: () => `
          <div style="margin-top:12px;padding-top:12px;border-top:1px solid var(--border);">
            <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;">
              <strong style="font-size:13px;color:var(--maroon-dark);">Data Anak / Tanggungan</strong>
              <button type="button" class="btn btn-secondary btn-sm" id="btn-add-anak-row">+ Tambah Anak</button>
            </div>
            <div id="anak-rows-wrap" style="display:flex;flex-direction:column;gap:8px;"></div>
          </div>
        `,
        onOpen: (formEl, initial) => {
          const statusSel = formEl.querySelector('[name="status"]');
          const mustahikOnly = ['penghasilan_min', 'penghasilan_max', 'jumlah_tanggungan'];
          const bantuanFields = ['kategori_asnaf', 'bantuan_pemerintah', 'kondisi_khusus', 'pendidikan', 'kebutuhan_utama'];
          const syncStatus = () => {
            const st = statusSel.value;
            const isYatim = st === 'yatim_dhuafa' || st === 'yatim';
            mustahikOnly.forEach((n) => { formEl.querySelector(`[data-field="${n}"]`).style.display = st === 'mustahik' ? 'block' : 'none'; });
            bantuanFields.forEach((n) => { formEl.querySelector(`[data-field="${n}"]`).style.display = (st === 'mustahik' || isYatim) ? 'block' : 'none'; });
            formEl.querySelector('[data-field="status_orang_tua"]').style.display = isYatim ? 'block' : 'none';
            setFieldRequired(formEl, 'kategori_asnaf', st === 'mustahik');
            setFieldRequired(formEl, 'status_orang_tua', isYatim);
            setFieldRequired(formEl, 'pendidikan', isYatim);
          };
          statusSel.addEventListener('change', syncStatus);
          syncStatus();

          const wrap = formEl.querySelector('#anak-rows-wrap');
          const addAnakRow = (a = {}) => {
            const row = document.createElement('div');
            row.className = 'anak-row';
            row.style.cssText = 'display:grid;grid-template-columns:1.3fr 1fr 1.1fr auto;gap:6px;align-items:center;';
            row.innerHTML = `
              <input type="text" class="form-control anak-nama" placeholder="Nama Anak" value="${api.escapeHtml(a.nama_anak || '')}" />
              <input type="date" class="form-control anak-tgl" value="${api.escapeHtml(a.tanggal_lahir ? String(a.tanggal_lahir).slice(0, 10) : '')}" />
              <input type="text" class="form-control anak-sekolah" placeholder="Sekolah" value="${api.escapeHtml(a.nama_sekolah || '')}" />
              <button type="button" class="btn btn-danger btn-sm btn-rm-anak">&times;</button>
            `;
            row.querySelector('.btn-rm-anak').addEventListener('click', () => row.remove());
            wrap.appendChild(row);
          };
          (Array.isArray(initial.anak) ? initial.anak : []).forEach(addAnakRow);
          formEl.querySelector('#btn-add-anak-row').addEventListener('click', () => addAnakRow());
        },
        onBeforeSubmit: (payload, formEl) => {
          payload.anak = Array.from(formEl.querySelectorAll('.anak-row')).map((r) => ({
            nama_anak: r.querySelector('.anak-nama').value.trim(),
            tanggal_lahir: r.querySelector('.anak-tgl').value || null,
            nama_sekolah: r.querySelector('.anak-sekolah').value.trim() || null,
          })).filter((a) => a.nama_anak !== '');
        },
      },
      onRendered: () => {
        document.getElementById('btn-add-asnaf')?.addEventListener('click', () => {
          openEntityModal('Tambah Kategori Asnaf', [
            { name: 'nama_asnaf', label: 'Nama Asnaf', required: true },
            { name: 'keterangan', label: 'Keterangan', type: 'textarea' },
          ], {}, (p) => api.request('/jamaah/asnaf', { method: 'POST', body: p }));
        });
        container.querySelectorAll('.btn-jamaah-detail').forEach((btn) => {
          btn.addEventListener('click', async () => {
            const resDetail = await api.request(`/jamaah/${btn.getAttribute('data-id')}`);
            const d = resDetail.data || {};
            const anak = Array.isArray(d.anak) ? d.anak : [];
            ui().openModal(`Detail Jamaah: ${d.nama || '-'}`, `
              <div style="font-size:13.5px;margin-bottom:14px;">
                <div><strong>Status:</strong> ${api.escapeHtml(d.status || '-')} ${d.kategori_asnaf ? `(${api.escapeHtml(d.kategori_asnaf)})` : ''}</div>
                <div><strong>No. HP:</strong> ${api.escapeHtml(d.no_hp || '-')}</div>
                <div><strong>Alamat:</strong> ${api.escapeHtml(d.alamat || '-')}</div>
                <div><strong>Pekerjaan:</strong> ${api.escapeHtml(d.pekerjaan || '-')}</div>
                <div><strong>Catatan:</strong> ${api.escapeHtml(d.catatan || '-')}</div>
              </div>
              <h4 style="margin:0 0 8px;color:var(--maroon-dark);">Data Anak / Tanggungan (${anak.length})</h4>
              ${anak.length === 0 ? '<p style="color:var(--text-muted);font-size:13px;">Tidak ada data anak tercatat.</p>' : `
                <div class="table-wrap">
                  <table class="data-table">
                    <thead><tr><th>Nama Anak</th><th>Umur</th><th>Sekolah</th></tr></thead>
                    <tbody>
                      ${anak.map((a) => `<tr><td>${api.escapeHtml(a.nama_anak)}</td><td>${api.escapeHtml(a.umur ?? '-')} th</td><td>${api.escapeHtml(a.nama_sekolah || '-')}</td></tr>`).join('')}
                    </tbody>
                  </table>
                </div>
              `}
            `);
          });
        });
      },
    });
  }

  function renderCrudTable(container, title, list, endpoint, permKey, fields, columns, opts = {}) {
    const canCreate = api.can(permKey, 'create');
    const canUpdate = api.can(permKey, 'update');
    const canDelete = api.can(permKey, 'delete');

    const baseHooks = opts.formHooks || {};
    const mergedHooks = !opts.enableImageUpload ? baseHooks : {
      extraHtml: (initial) => {
        const hasImg = String(initial.has_image || '') === '1';
        return `
          ${baseHooks.extraHtml ? baseHooks.extraHtml(initial) : ''}
          <div style="margin-top:12px;padding-top:12px;border-top:1px solid var(--border);">
            <label style="display:block;font-size:12.5px;font-weight:700;margin-bottom:4px;">Gambar Tampilan Website (Opsional)</label>
            <small style="color:var(--text-muted);display:block;margin-bottom:8px;">Ukuran ideal: <strong>800 &times; 500 px (rasio 16:10)</strong>. Hanya tampil di website publik; otomatis crop &amp; kompres.</small>
            ${hasImg ? `
              <div id="item-existing-img-wrap" style="margin-bottom:8px;display:flex;align-items:center;gap:10px;">
                <img src="${api.escapeHtml(api.getItemImageUrl(permKey, initial.id, initial.updated_at || ''))}" style="width:110px;height:68px;object-fit:cover;border-radius:8px;border:1px solid var(--border);" alt="Gambar" />
                <button type="button" class="btn btn-danger btn-sm" id="btn-rm-item-img">Hapus Gambar</button>
              </div>
            ` : ''}
            <input type="file" id="item-img-file" accept="image/*" class="form-control" />
            <div id="item-img-crop-wrap" style="margin-top:10px;display:none;"></div>
          </div>
        `;
      },
      onOpen: (formEl, initial) => {
        if (baseHooks.onOpen) baseHooks.onOpen(formEl, initial);
        formEl._itemCropper = null;
        formEl._removeItemImg = false;
        formEl.querySelector('#item-img-file')?.addEventListener('change', async (e) => {
          const f = e.target.files?.[0];
          if (!f) return;
          const wrap = formEl.querySelector('#item-img-crop-wrap');
          wrap.style.display = 'block';
          formEl._removeItemImg = false;
          formEl._itemCropper = await ui().initImageCropper(wrap, f, { width: 800, height: 500, quality: 0.85, defaultMode: 'cover' });
        });
        formEl.querySelector('#btn-rm-item-img')?.addEventListener('click', () => {
          formEl._removeItemImg = true;
          formEl._itemCropper = null;
          formEl.querySelector('#item-existing-img-wrap').style.display = 'none';
          formEl.querySelector('#item-img-crop-wrap').style.display = 'none';
        });
      },
      onBeforeSubmit: (payload, formEl) => {
        if (baseHooks.onBeforeSubmit) baseHooks.onBeforeSubmit(payload, formEl);
        if (formEl._itemCropper) {
          const exp = formEl._itemCropper.exportImage();
          payload.image_base64 = exp.base64;
          payload.image_mime = exp.mime;
        } else if (formEl._removeItemImg) {
          payload.remove_image = true;
        }
      },
    };

    container.innerHTML = `
      <div class="card">
        <div class="card-header">
          <h3 class="card-title">${api.escapeHtml(title)} (${list.length})</h3>
          <div style="display:flex;gap:8px;flex-wrap:wrap;">
            ${opts.headerActions || ''}
            ${canCreate ? '<button class="btn btn-primary btn-sm" id="btn-crud-add">+ Tambah Baru</button>' : ''}
          </div>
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
                    ${opts.extraRowActions ? opts.extraRowActions(row) : ''}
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
      openEntityModal(`Tambah ${title}`, fields, {}, (p) => api.request(endpoint, { method: 'POST', body: p }), mergedHooks);
    });
    container.querySelectorAll('.btn-crud-edit').forEach((btn) => {
      btn.addEventListener('click', () => {
        const row = list.find((x) => String(x.id) === btn.getAttribute('data-id'));
        if (row) openEntityModal(`Edit ${title}`, fields, row, (p) => api.request(`${endpoint}/${row.id}`, { method: 'PUT', body: p }), mergedHooks);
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
    if (opts.onRendered) opts.onRendered();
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
              <div style="padding:12px;display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap;">
                <span class="badge ${b.status === 'aktif' ? 'badge-green' : 'badge-amber'}">
                  ${b.status === 'aktif' ? 'Aktif di TV' : 'Nonaktif'} • Urutan #${api.escapeHtml(b.urutan ?? 1)}
                </span>
                <div style="display:flex;gap:6px;">
                  ${canUpdate ? `<button class="btn btn-secondary btn-sm btn-order-banner" data-id="${b.id}" data-order="${api.escapeHtml(b.urutan ?? 1)}">Urutan</button>` : ''}
                  ${canUpdate ? `<button class="btn btn-secondary btn-sm btn-toggle-banner" data-id="${b.id}" data-status="${api.escapeHtml(b.status || 'aktif')}">${b.status === 'aktif' ? 'Nonaktifkan' : 'Aktifkan'}</button>` : ''}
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
            <label>Pilih Gambar Banner${REQ_MARK}</label>
            <input type="file" id="banner-file" accept="image/*" class="form-control" required />
            <small style="color:var(--text-muted);">Gambar akan otomatis dikompres ke HD (1280x720) agar ringan di server namun tajam di TV.</small>
          </div>
          <div id="banner-preview-wrap" style="margin-bottom:14px;display:none;"></div>
          <div style="display:flex;justify-content:flex-end;gap:8px;">
            <button type="button" class="btn btn-secondary" onclick="window.AdminUI.closeModal()">Batal</button>
            <button type="submit" class="btn btn-primary" id="btn-submit-banner">Upload Sekarang</button>
          </div>
        </form>
      `);

      let bannerCropper = null;
      document.getElementById('banner-file').addEventListener('change', async (e) => {
        const f = e.target.files?.[0];
        if (!f) return;
        const wrap = document.getElementById('banner-preview-wrap');
        wrap.style.display = 'block';
        bannerCropper = await ui().initImageCropper(wrap, f, { width: 1280, height: 720, quality: 0.85, defaultMode: 'cover' });
      });

      document.getElementById('form-upload-banner').addEventListener('submit', async (e) => {
        e.preventDefault();
        if (!bannerCropper) return alert('Pilih gambar terlebih dahulu.');
        const compressed = bannerCropper.exportImage();
        try {
          await api.request('/banners', {
            method: 'POST',
            body: {
              image_base64: compressed.base64,
              mime_type: compressed.mime,
              status: 'aktif',
              tampil_di_tv: 1,
            },
          });
          ui().closeModal();
          ui().showToast('Banner berhasil diunggah!');
          banner(container);
        } catch (err) { alert(err.message); }
      });
    });

    container.querySelectorAll('.btn-order-banner').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const id = btn.getAttribute('data-id');
        const current = btn.getAttribute('data-order') || '1';
        const val = prompt('Masukkan nomor urutan tampil di TV (angka kecil tampil lebih awal):', current);
        if (val === null) return;
        await api.request(`/banners/${id}`, { method: 'PUT', body: { urutan: Number(val) || 1 } });
        ui().showToast('Urutan banner diperbarui.');
        banner(container);
      });
    });

    container.querySelectorAll('.btn-toggle-banner').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const id = btn.getAttribute('data-id');
        const nextStatus = btn.getAttribute('data-status') === 'aktif' ? 'nonaktif' : 'aktif';
        await api.request(`/banners/${id}`, { method: 'PUT', body: { status: nextStatus } });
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
    let lapTab = container._lapTab || 'kas';

    async function render() {
      container._lapBulan = selectedBulan;
      container._lapTab = lapTab;
      const res = await api.request(`/laporan?bulan=${encodeURIComponent(selectedBulan)}`);
      const d = res.data || {};
      const kas = d.keuangan || {};
      const perPos = Array.isArray(kas.saldo_per_pos) ? kas.saldo_per_pos : [];
      const proyekList = Array.isArray(d.proyek) ? d.proyek : [];
      const donasiItems = Array.isArray(d.donasi?.items) ? d.donasi.items : [];
      const jamaahStat = d.jamaah?.statistik || {};
      const jamaahItems = Array.isArray(d.jamaah?.items) ? d.jamaah.items : [];
      const exportUrl = `${api.getBaseUrl()}/laporan/export-excel?bulan=${encodeURIComponent(selectedBulan)}&token=${encodeURIComponent(api.getToken())}`;

      let tabBody = '';
      if (lapTab === 'kas') {
        tabBody = `
          <div class="stats-grid">
            <div class="stat-card"><div class="stat-label">Saldo Awal Bulan</div><div class="stat-value">${api.formatRupiah(kas.saldo_awal_bulan ?? 0)}</div></div>
            <div class="stat-card"><div class="stat-label">Pemasukan Bulan Ini</div><div class="stat-value" style="color:var(--emerald);">${api.formatRupiah(kas.pemasukan_bulan ?? 0)}</div></div>
            <div class="stat-card"><div class="stat-label">Pengeluaran Bulan Ini</div><div class="stat-value" style="color:var(--danger);">${api.formatRupiah(kas.pengeluaran_bulan ?? 0)}</div></div>
            <div class="stat-card"><div class="stat-label">Saldo Akhir Bulan</div><div class="stat-value">${api.formatRupiah(kas.saldo_akhir_bulan ?? 0)}</div></div>
          </div>
          <div style="margin-bottom:18px;"><canvas id="lap-kas-chart"></canvas></div>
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
        `;
      } else if (lapTab === 'proyek') {
        tabBody = `
          <div style="margin-bottom:18px;"><canvas id="lap-proyek-chart"></canvas></div>
          <div class="table-wrap">
            <table class="data-table">
              <thead><tr><th>Nama Proyek</th><th>Target</th><th>Terkumpul</th><th>Realisasi</th><th>Fisik</th><th>Status</th></tr></thead>
              <tbody>
                ${proyekList.length === 0 ? '<tr><td colspan="6">Belum ada data proyek.</td></tr>' : proyekList.map((p) => `
                  <tr>
                    <td><strong>${api.escapeHtml(p.nama_proyek)}</strong></td>
                    <td>${api.formatRupiah(p.target_dana || 0)}</td>
                    <td style="color:var(--emerald);">${api.formatRupiah(p.dana_terkumpul || 0)}</td>
                    <td style="color:var(--danger);">${api.formatRupiah(p.realisasi_biaya_proyek || 0)}</td>
                    <td>${Number(p.persentase_fisik || 0)}%</td>
                    <td><span class="badge badge-maroon">${api.escapeHtml(formatLabel(p.status || '-'))}</span></td>
                  </tr>
                `).join('')}
              </tbody>
            </table>
          </div>
        `;
      } else if (lapTab === 'donasi') {
        tabBody = `
          <div class="table-wrap">
            <table class="data-table">
              <thead><tr><th>Program Donasi</th><th>Target</th><th>Terkumpul</th><th>Tersalurkan</th><th>Status</th></tr></thead>
              <tbody>
                ${donasiItems.length === 0 ? '<tr><td colspan="5">Belum ada data donasi.</td></tr>' : donasiItems.map((dn) => `
                  <tr>
                    <td><strong>${api.escapeHtml(dn.judul)}</strong></td>
                    <td>${api.formatRupiah(dn.target_dana || 0)}</td>
                    <td style="color:var(--emerald);">${api.formatRupiah(dn.dana_terkumpul || 0)}</td>
                    <td style="color:var(--danger);">${api.formatRupiah(dn.dana_tersalurkan || 0)}</td>
                    <td><span class="badge badge-green">${api.escapeHtml(dn.status || '-')}</span></td>
                  </tr>
                `).join('')}
              </tbody>
            </table>
          </div>
        `;
      } else {
        tabBody = `
          <div class="stats-grid">
            <div class="stat-card"><div class="stat-label">Total Terdata</div><div class="stat-value">${Number(jamaahStat.total || jamaahItems.length || 0)}</div></div>
            <div class="stat-card"><div class="stat-label">Jamaah</div><div class="stat-value">${Number(jamaahStat.jamaah || 0)}</div></div>
            <div class="stat-card"><div class="stat-label">Mustahik</div><div class="stat-value">${Number(jamaahStat.mustahik || 0)}</div></div>
            <div class="stat-card"><div class="stat-label">Anak Yatim</div><div class="stat-value">${Number(jamaahStat.yatim || 0)}</div></div>
          </div>
          <div class="table-wrap">
            <table class="data-table">
              <thead><tr><th>Nama</th><th>Status</th><th>Asnaf</th><th>Alamat</th></tr></thead>
              <tbody>
                ${jamaahItems.length === 0 ? '<tr><td colspan="4">Belum ada data jamaah.</td></tr>' : jamaahItems.slice(0, 50).map((j) => `
                  <tr>
                    <td><strong>${api.escapeHtml(j.nama)}</strong></td>
                    <td><span class="badge badge-maroon">${api.escapeHtml(formatLabel(j.status || '-'))}</span></td>
                    <td>${api.escapeHtml(j.kategori_asnaf || '-')}</td>
                    <td>${api.escapeHtml(j.alamat || '-')}</td>
                  </tr>
                `).join('')}
              </tbody>
            </table>
          </div>
        `;
      }

      container.innerHTML = `
        <div class="tabs">
          <button class="tab-btn ${lapTab === 'kas' ? 'active' : ''}" data-ltab="kas">Arus Kas</button>
          <button class="tab-btn ${lapTab === 'proyek' ? 'active' : ''}" data-ltab="proyek">Proyek</button>
          <button class="tab-btn ${lapTab === 'donasi' ? 'active' : ''}" data-ltab="donasi">Donasi</button>
          <button class="tab-btn ${lapTab === 'jamaah' ? 'active' : ''}" data-ltab="jamaah">Jamaah</button>
        </div>
        <div class="card">
          <div class="card-header">
            <h3 class="card-title">Laporan Periode ${api.escapeHtml(selectedBulan)}</h3>
            <div style="display:flex;gap:8px;align-items:center;">
              <input type="month" id="lap-month" class="form-control" style="width:auto;" value="${api.escapeHtml(selectedBulan)}" />
              <a href="${api.escapeHtml(exportUrl)}" target="_blank" rel="noopener" class="btn btn-success btn-sm">Export Excel</a>
            </div>
          </div>
          ${tabBody}
        </div>
      `;

      container.querySelectorAll('[data-ltab]').forEach((b) => {
        b.addEventListener('click', () => {
          lapTab = b.getAttribute('data-ltab');
          render();
        });
      });

      if (lapTab === 'kas') {
        const tren = Array.isArray(kas.tren_bulanan) ? kas.tren_bulanan : [];
        drawBarChart(
          document.getElementById('lap-kas-chart'),
          tren.map((t) => t.label_bulan),
          [
            { label: 'Pemasukan', color: '#059669', values: tren.map((t) => t.pemasukan || 0) },
            { label: 'Pengeluaran', color: '#6A1B21', values: tren.map((t) => t.pengeluaran || 0) },
          ]
        );
      } else if (lapTab === 'proyek') {
        drawBarChart(
          document.getElementById('lap-proyek-chart'),
          proyekList.map((p) => p.nama_proyek),
          [
            { label: 'Target Dana', color: '#D97706', values: proyekList.map((p) => p.target_dana || 0) },
            { label: 'Terkumpul', color: '#059669', values: proyekList.map((p) => p.dana_terkumpul || 0) },
          ]
        );
      }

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
          <div style="display:flex;gap:8px;flex-wrap:wrap;">
            <button class="btn btn-secondary btn-sm" id="btn-tv-prev">&larr; Slide Sebelumnya</button>
            <button class="btn btn-primary btn-sm" id="btn-tv-next">Slide Berikutnya &rarr;</button>
            <button class="btn btn-success btn-sm" id="btn-tv-iqomah">&#9201; Mulai Iqomah Manual</button>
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

    document.getElementById('btn-tv-iqomah')?.addEventListener('click', async () => {
      const menit = prompt('Masukkan durasi hitung mundur Iqomah (menit):', '10');
      if (menit === null) return;
      const m = Math.max(1, Math.min(30, Number(menit) || 10));
      await api.request('/tv/command', { method: 'POST', body: { command: 'trigger_iqomah', payload: String(m) } });
      ui().showToast(`Hitung mundur Iqomah (${m} menit) dikirim ke TV!`);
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
      { name: 'email', label: 'Email', type: 'email' },
      { name: 'no_hp', label: 'No. HP / WhatsApp' },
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
          <div class="form-group"><label>Nama Peran${REQ_MARK}</label><input name="nama_role" class="form-control" value="${api.escapeHtml(existing?.nama_role || '')}" required /></div>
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
