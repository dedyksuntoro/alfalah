/**
 * Shared API Client & RBAC Helper (Satu Pintu dengan Mobile App)
 * Mendukung Cross-Origin (website & API di server berbeda)
 */
(function (global) {
  const STORAGE_TOKEN = 'alfalah_web_token';
  const STORAGE_USER = 'alfalah_web_user';

  function getBaseUrl() {
    const raw = (global.ALFALAH_CONFIG && global.ALFALAH_CONFIG.API_BASE_URL) || 'http://127.0.0.1:8000/api';
    return raw.replace(/\/+$/, '');
  }

  function getToken() {
    return localStorage.getItem(STORAGE_TOKEN) || '';
  }

  function getUser() {
    try {
      const raw = localStorage.getItem(STORAGE_USER);
      return raw ? JSON.parse(raw) : null;
    } catch (_) {
      return null;
    }
  }

  function setSession(token, user) {
    if (token) localStorage.setItem(STORAGE_TOKEN, token);
    else localStorage.removeItem(STORAGE_TOKEN);

    if (user) localStorage.setItem(STORAGE_USER, JSON.stringify(user));
    else localStorage.removeItem(STORAGE_USER);
  }

  function clearSession() {
    localStorage.removeItem(STORAGE_TOKEN);
    localStorage.removeItem(STORAGE_USER);
  }

  function isStrictSuperAdmin(user = getUser()) {
    if (!user) return false;
    const role = String(user.role || '').toLowerCase().trim();
    const username = String(user.username || '').toLowerCase().trim();
    const roleId = Number(user.role_id || 0);
    return role === 'super_admin' || role === 'super admin' || role === 'superadmin' || username === 'superadmin' || roleId === 1;
  }

  function isSuperAdmin(user = getUser()) {
    if (!user) return false;
    if (isStrictSuperAdmin(user)) return true;
    const perms = Array.isArray(user.permissions) ? user.permissions.map(String) : [];
    return perms.includes('users') || perms.some((p) => p.startsWith('users:'));
  }

  function can(moduleKey, action = 'read', user = getUser()) {
    if (!user) return false;
    if (isSuperAdmin(user)) return true;
    const perms = Array.isArray(user.permissions) ? user.permissions.map(String) : [];
    if (perms.includes(moduleKey)) return true;
    if (action === 'read' && perms.some((p) => p.startsWith(moduleKey + ':'))) return true;
    return perms.includes(`${moduleKey}:${action}`);
  }

  function hasPermission(moduleKey, user = getUser()) {
    return can(moduleKey, 'read', user);
  }

  async function request(path, options = {}) {
    const url = getBaseUrl() + (path.startsWith('/') ? path : '/' + path);
    const headers = Object.assign(
      { 'Accept': 'application/json' },
      options.headers || {}
    );

    const token = getToken();
    if (token && !options.skipAuth) {
      headers['Authorization'] = 'Bearer ' + token;
    }

    let body = options.body;
    if (body && typeof body === 'object' && !(body instanceof FormData)) {
      headers['Content-Type'] = 'application/json';
      body = JSON.stringify(body);
    }

    const res = await fetch(url, {
      method: options.method || 'GET',
      headers,
      body,
    });

    const text = await res.text();
    let json = null;
    try {
      json = text ? JSON.parse(text) : {};
    } catch (_) {
      throw new Error(`Respons server tidak valid (${res.status})`);
    }

    if (!res.ok || json.success === false) {
      if (res.status === 401 && !options.skipAuth) {
        // Sesi kadaluarsa
        if (options.onUnauthorized) options.onUnauthorized();
      }
      throw new Error(json.message || `Request gagal (${res.status})`);
    }

    return json;
  }

  function getQrisImageUrl(cacheKey = '') {
    const qs = cacheKey ? `?v=${encodeURIComponent(cacheKey)}` : '';
    return `${getBaseUrl()}/masjid/qris${qs}`;
  }

  function getBannerImageUrl(id, cacheKey = '') {
    const qs = cacheKey ? `?v=${encodeURIComponent(cacheKey)}` : '';
    return `${getBaseUrl()}/banners/${id}/image${qs}`;
  }

  function getItemImageUrl(moduleKey, id, cacheKey = '') {
    const qs = cacheKey ? `?v=${encodeURIComponent(cacheKey)}` : '';
    return `${getBaseUrl()}/${moduleKey}/${id}/image${qs}`;
  }

  function formatRupiah(val) {
    const num = Number(val || 0);
    return 'Rp ' + Math.round(num).toLocaleString('id-ID');
  }

  function formatDateId(dateStr) {
    if (!dateStr) return '-';
    const d = new Date(dateStr);
    if (Number.isNaN(d.getTime())) return String(dateStr);
    return d.toLocaleDateString('id-ID', {
      day: '2-digit',
      month: 'short',
      year: 'numeric',
    });
  }

  function escapeHtml(str) {
    return String(str ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  global.AlfalahApi = {
    getBaseUrl,
    getToken,
    getUser,
    setSession,
    clearSession,
    isStrictSuperAdmin,
    isSuperAdmin,
    can,
    hasPermission,
    request,
    getQrisImageUrl,
    getBannerImageUrl,
    getItemImageUrl,
    formatRupiah,
    formatDateId,
    escapeHtml,
  };
})(window);
