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

  // Kompresi gambar di browser menggunakan Canvas (agar ringan di server & cepat di TV)
  function compressImageFile(file, maxW = 1280, maxH = 720, quality = 0.85) {
    return new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onerror = () => reject(new Error('Gagal membaca file gambar'));
      reader.onload = () => {
        const img = new Image();
        img.onerror = () => reject(new Error('File bukan gambar valid'));
        img.onload = () => {
          let w = img.width;
          let h = img.height;
          if (w > maxW || h > maxH) {
            const ratio = Math.min(maxW / w, maxH / h);
            w = Math.round(w * ratio);
            h = Math.round(h * ratio);
          }
          const canvas = document.createElement('canvas');
          canvas.width = w;
          canvas.height = h;
          const ctx = canvas.getContext('2d');
          ctx.fillStyle = '#FFFFFF';
          ctx.fillRect(0, 0, w, h);
          ctx.drawImage(img, 0, 0, w, h);
          const dataUrl = canvas.toDataURL('image/jpeg', quality);
          const base64 = dataUrl.split(',')[1];
          resolve({ base64, mime: 'image/jpeg', dataUrl, width: w, height: h });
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
    compressImageFile,
    reloadCurrent: () => loadModule(activeModule),
    loadModule,
  };

  showApp();
})(window);
