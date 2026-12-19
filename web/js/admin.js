/**
 * Admin Shell, Auth, RBAC Navigation, Modal & Toast Helpers
 */
(function (global) {
  const api = global.AlfalahApi;
  const MODULES = [
    { key: 'dashboard', label: 'Dashboard', icon: '&#128202;', perm: null },
    { key: 'keuangan', label: 'Keuangan & QRIS', icon: '&#128176;', perm: 'keuangan' },
    { key: 'waktu_sholat', label: 'Waktu Sholat', icon: '&#128336;', perm: 'waktu_sholat' },
    { key: 'kajian', label: 'Jadwal Kajian', icon: '&#128214;', perm: 'kajian' },
    { key: 'acara', label: 'Agenda Acara', icon: '&#128197;', perm: 'acara' },
    { key: 'proyek', label: 'Proyek Masjid', icon: '&#127959;', perm: 'proyek' },
    { key: 'donasi', label: 'Galang Dana', icon: '&#129330;', perm: 'donasi' },
    { key: 'jamaah', label: 'Data Jamaah', icon: '&#128101;', perm: 'jamaah' },
    { key: 'banner', label: 'Banner TV', icon: '&#128444;', perm: 'banner' },
    { key: 'laporan', label: 'Laporan', icon: '&#128200;', perm: 'laporan' },
    { key: 'tv_remote', label: 'Remote Smart TV', icon: '&#128250;', perm: 'tv_remote' },
    { key: 'users', label: 'Pengguna & Hak Akses', icon: '&#128737;', perm: 'users' },
  ];

  let activeModule = 'dashboard';

  function showToast(msg) {
    const el = document.getElementById('admin-toast');
    if (!el) return;
    el.textContent = msg;
    el.classList.add('show');
    clearTimeout(el._timer);
    el._timer = setTimeout(() => el.classList.remove('show'), 3200);
  }

  function openModal(title, htmlContent) {
    document.getElementById('admin-modal-title').textContent = title;
    document.getElementById('admin-modal-body').innerHTML = htmlContent;
    document.getElementById('admin-modal').classList.add('open');
  }

  function closeModal() {
    document.getElementById('admin-modal').classList.remove('open');
  }

  document.getElementById('admin-modal-close')?.addEventListener('click', closeModal);
  document.getElementById('admin-modal')?.addEventListener('click', (e) => {
    if (e.target.id === 'admin-modal') closeModal();
  });

  // Interactive Canvas Cropper + Kompresi (wajib crop penuh sesuai rasio, geser & zoom)
  function initImageCropper(mountEl, file, opts = {}) {
    const outW = opts.width || 1280;
    const outH = opts.height || 720;
    const quality = opts.quality || 0.85;
    let zoom = 1;
    let offsetX = 0;
    let offsetY = 0;
    let dragging = false;
    let startX = 0;
    let startY = 0;

    return new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onerror = () => reject(new Error('Gagal membaca file gambar'));
      reader.onload = () => {
        const img = new Image();
        img.onerror = () => reject(new Error('File bukan gambar valid'));
        img.onload = () => {
          mountEl.innerHTML = `
            <div style="display:flex;gap:8px;align-items:center;justify-content:space-between;flex-wrap:wrap;margin-bottom:8px;">
              <span style="font-size:12px;font-weight:700;color:var(--maroon-dark);">Crop Area (${outW} &times; ${outH} px)</span>
              <div style="display:flex;align-items:center;gap:6px;font-size:12px;">
                <span>Zoom</span>
                <input type="range" class="crop-zoom" min="1" max="3" step="0.05" value="1" style="width:110px;" />
              </div>
            </div>
            <div style="border:1px solid var(--border);border-radius:10px;overflow:hidden;background:#111111;cursor:grab;">
              <canvas class="crop-canvas" width="${outW}" height="${outH}" style="width:100%;height:auto;display:block;"></canvas>
            </div>
            <small style="color:var(--text-muted);display:block;margin-top:4px;">Geser gambar pada area preview untuk mengatur posisi crop.</small>
          `;

          const canvas = mountEl.querySelector('.crop-canvas');
          const ctx = canvas.getContext('2d');
          const zoomEl = mountEl.querySelector('.crop-zoom');

          const draw = () => {
            ctx.fillStyle = '#111111';
            ctx.fillRect(0, 0, outW, outH);
            const scale = Math.max(outW / img.width, outH / img.height) * zoom;
            const dw = img.width * scale;
            const dh = img.height * scale;
            const maxOx = Math.max(0, (dw - outW) / 2);
            const maxOy = Math.max(0, (dh - outH) / 2);
            offsetX = Math.max(-maxOx, Math.min(maxOx, offsetX));
            offsetY = Math.max(-maxOy, Math.min(maxOy, offsetY));
            const dx = (outW - dw) / 2 + offsetX;
            const dy = (outH - dh) / 2 + offsetY;
            ctx.drawImage(img, dx, dy, dw, dh);
          };

          zoomEl.addEventListener('input', () => {
            zoom = Number(zoomEl.value || 1);
            draw();
          });

          canvas.addEventListener('pointerdown', (e) => {
            dragging = true;
            startX = e.clientX;
            startY = e.clientY;
            canvas.setPointerCapture(e.pointerId);
          });
          canvas.addEventListener('pointermove', (e) => {
            if (!dragging) return;
            const rect = canvas.getBoundingClientRect();
            const ratio = outW / (rect.width || outW);
            offsetX += (e.clientX - startX) * ratio;
            offsetY += (e.clientY - startY) * ratio;
            startX = e.clientX;
            startY = e.clientY;
            draw();
          });
          canvas.addEventListener('pointerup', () => { dragging = false; });

          draw();
          resolve({
            exportImage: () => {
              const dataUrl = canvas.toDataURL('image/jpeg', quality);
              return { base64: dataUrl.split(',')[1], mime: 'image/jpeg', dataUrl, width: outW, height: outH };
            },
          });
        };
        img.src = reader.result;
      };
      reader.readAsDataURL(file);
    });
  }

  function renderSidebar() {
    const nav = document.getElementById('sidebar-nav');
    const visible = MODULES.filter((m) => {
      if (!m.perm) return true;
      if (m.key === 'users') return api.isSuperAdmin() || api.can('users');
      return api.hasPermission(m.perm);
    });

    nav.innerHTML = visible.map((m) => `
      <button type="button" class="nav-item ${activeModule === m.key ? 'active' : ''}" data-mod="${m.key}">
        <span>${m.icon}</span>
        <span>${m.label}</span>
      </button>
    `).join('');

    nav.querySelectorAll('.nav-item').forEach((btn) => {
      btn.addEventListener('click', () => {
        const mod = btn.getAttribute('data-mod');
        document.getElementById('sidebar').classList.remove('open');
        loadModule(mod);
      });
    });
  }

  async function loadModule(modKey) {
    activeModule = modKey;
    const modMeta = MODULES.find((m) => m.key === modKey) || MODULES[0];
    document.getElementById('page-title').textContent = modMeta.label;
    renderSidebar();

    const container = document.getElementById('admin-content');
    container.innerHTML = '<div class="card">Memuat data...</div>';

    try {
      const handler = global.AdminModules && global.AdminModules[modKey];
      if (handler) {
        await handler(container);
      } else {
        container.innerHTML = '<div class="card">Modul belum tersedia.</div>';
      }
    } catch (e) {
      container.innerHTML = `
        <div class="card" style="border-color:var(--danger);color:var(--danger);">
          <strong>Gagal memuat modul:</strong> ${api.escapeHtml(e.message)}
        </div>
      `;
    }
  }

  async function showApp() {
    const user = api.getUser();
    if (!user || !api.getToken()) {
      document.getElementById('login-view').style.display = 'flex';
      document.getElementById('admin-view').style.display = 'none';
      return;
    }

    document.getElementById('login-view').style.display = 'none';
    document.getElementById('admin-view').style.display = 'flex';
    document.getElementById('user-chip').textContent = user.nama || user.username || 'Pengurus';
    document.getElementById('sidebar-role-name').textContent = user.nama_role || user.role || 'Pengurus';
    document.getElementById('api-endpoint-badge').textContent = 'API: ' + api.getBaseUrl();

    // Refresh profil user & permissions terbaru dari /auth/me
    try {
      const meRes = await api.request('/auth/me');
      if (meRes.data) {
        api.setSession(api.getToken(), meRes.data);
        document.getElementById('user-chip').textContent = meRes.data.nama || meRes.data.username;
        document.getElementById('sidebar-role-name').textContent = meRes.data.nama_role || meRes.data.role || 'Pengurus';
      }
    } catch (e) {
      if (String(e.message).toLowerCase().includes('token') || String(e.message).includes('401')) {
        api.clearSession();
        showApp();
        return;
      }
    }

    loadModule(activeModule);
  }

  // Login Form
  document.getElementById('login-form')?.addEventListener('submit', async (e) => {
    e.preventDefault();
    const errEl = document.getElementById('login-error');
    const btn = document.getElementById('btn-login-submit');
    errEl.style.display = 'none';
    btn.disabled = true;
    btn.textContent = 'Memeriksa...';

    try {
      const username = document.getElementById('login-username').value.trim();
      const password = document.getElementById('login-password').value;
      const res = await api.request('/auth/login', {
        method: 'POST',
        skipAuth: true,
        body: { username, password },
      });
      api.setSession(res.data.token, res.data.user);
      activeModule = 'dashboard';
      showApp();
    } catch (err) {
      errEl.textContent = err.message;
      errEl.style.display = 'block';
    } finally {
      btn.disabled = false;
      btn.textContent = 'Masuk ke Admin Panel';
    }
  });

  // Logout
  document.getElementById('btn-logout')?.addEventListener('click', () => {
    api.clearSession();
    showApp();
  });

  // Toggle sidebar mobile
  document.getElementById('btn-toggle-sidebar')?.addEventListener('click', () => {
    document.getElementById('sidebar').classList.toggle('open');
  });

  // Change Password
  document.getElementById('btn-change-pass')?.addEventListener('click', () => {
    openModal('Ganti Password Akun', `
      <form id="form-change-pass">
        <div class="form-group">
          <label>Password Lama</label>
          <input type="password" name="old_password" class="form-control" required />
        </div>
        <div class="form-group">
          <label>Password Baru (min. 6 karakter)</label>
          <input type="password" name="new_password" class="form-control" minlength="6" required />
        </div>
        <div style="display:flex;justify-content:flex-end;gap:8px;">
          <button type="button" class="btn btn-secondary" onclick="window.AdminUI.closeModal()">Batal</button>
          <button type="submit" class="btn btn-primary">Simpan Password</button>
        </div>
      </form>
    `);
    document.getElementById('form-change-pass').addEventListener('submit', async (e) => {
      e.preventDefault();
      const fd = new FormData(e.target);
      try {
        await api.request('/auth/change-password', {
          method: 'POST',
          body: {
            old_password: fd.get('old_password'),
            new_password: fd.get('new_password'),
          },
        });
        closeModal();
        showToast('Password berhasil diperbarui.');
      } catch (err) {
        alert(err.message);
      }
    });
  });

  global.AdminUI = {
    showToast,
    openModal,
    closeModal,
    initImageCropper,
    reloadCurrent: () => loadModule(activeModule),
    loadModule,
  };

  showApp();
})(window);
