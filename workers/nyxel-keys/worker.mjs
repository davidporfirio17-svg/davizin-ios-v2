// Nyxel · servidor de licencias (key + UDID aprobado), panel, vendedores y API.
const KP = 'dz_key:', UP = 'udid:', VP = 'vendor:', TP = 'trash:', AP = 'apitok:';
const CFG = 'cfg:app', APW = 'cfg:adminpw', LOGP = 'log:', REPP = 'rep:', RLP = 'rl:', BKP = 'backup:';
const ALPH = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const enc = new TextEncoder();
const MAXTS = 9999999999999, HOUR = 3600e3, DAY = 86400e3;
const RE_KEY = /^[A-Z0-9-]{4,40}$/, RE_UDID = /^[0-9A-F-]{24,40}$/, RE_USER = /^[a-z0-9_]{3,20}$/;

const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const clip = (s, n) => String(s ?? '').slice(0, n);
const now = () => Date.now();
const json = (o, s = 200, h = {}) => new Response(JSON.stringify(o), { status: s, headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store', ...h } });
const fail = (code, message, s = 403, extra = {}) => json({ success: false, error_code: code, message, ...extra }, s);
const redirect = (loc, headers = {}) => new Response(null, { status: 303, headers: { location: loc, ...headers } });
const rev = () => String(MAXTS - now()).padStart(13, '0') + ':' + rand(4);
const normKey = s => String(s ?? '').trim().toUpperCase();
const normUdid = s => String(s ?? '').trim().toUpperCase().replace(/\s/g, '');

function rand(n) {
  const b = crypto.getRandomValues(new Uint8Array(n));
  let s = '';
  for (const x of b) s += ALPH[x % ALPH.length];
  return s;
}
const newKey = () => `NX-${rand(4)}-${rand(4)}`;
const b64url = u8 => btoa(String.fromCharCode(...u8)).replace(/[+/=]/g, c => ({ '+': '-', '/': '_', '=': '' }[c]));
async function hmac(secret, msg) {
  const k = await crypto.subtle.importKey('raw', enc.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return b64url(new Uint8Array(await crypto.subtle.sign('HMAC', k, enc.encode(msg))));
}
async function sha256hex(s) {
  const d = new Uint8Array(await crypto.subtle.digest('SHA-256', enc.encode(s)));
  return [...d].map(x => x.toString(16).padStart(2, '0')).join('');
}

// ---------- Tiempo: duración, periodos congelados y vencimiento ----------
const durSec = r => r.durationSeconds || (r.days || 0) * 86400;
const isOpen = p => p[1] == null;
function keyPeriods(r, t) {
  const p = Array.isArray(r.pauses) ? r.pauses.map(x => [x[0], x[1] ?? null]) : [];
  if (r.paused && !p.some(isOpen)) p.push([r.pausedAt || t, null]);
  return p;
}
function allPeriods(r, ctx) {
  const p = keyPeriods(r, ctx.t);
  for (const f of ctx.cfg.freezes || []) p.push([f.from, f.to ?? null]);
  const v = r.vendor && ctx.vendors[r.vendor];
  if (v) for (const f of v.freezes || []) p.push([f.from, f.to ?? null]);
  return p;
}
function expiryWith(r, periods, t) {
  const d = durSec(r);
  if (!d || !r.activated) return null;
  let end = r.activated + d * 1000;
  const ps = periods.map(([a, b]) => [a, Math.min(b ?? t, t)]).filter(([a, b]) => b > a).sort((x, y) => x[0] - y[0]);
  const m = [];
  for (const p of ps) {
    const last = m[m.length - 1];
    if (last && p[0] <= last[1]) last[1] = Math.max(last[1], p[1]); else m.push([p[0], p[1]]);
  }
  for (const [a, b] of m) {
    const s = Math.max(a, r.activated);
    if (s >= end) break;
    if (b <= s) continue;
    end += b - s;
  }
  return end;
}
const expiresAt = (r, ctx) => expiryWith(r, allPeriods(r, ctx), ctx.t);
function remainingSec(r, ctx) {
  const d = durSec(r);
  if (!d) return null;
  if (!r.activated) return d;
  return Math.max(0, Math.floor((expiresAt(r, ctx) - ctx.t) / 1000));
}
const vendorPaused = (r, ctx) => !!(r.vendor && ctx.vendors[r.vendor]?.paused);
function keyState(r, ctx) {
  const e = expiresAt(r, ctx);
  if (e && e <= ctx.t) return 'expired';
  if (r.paused || vendorPaused(r, ctx)) return 'paused';
  return r.activated ? 'active' : 'unused';
}
function pushPause(list, t) { const l = Array.isArray(list) ? list : []; if (!l.some(isOpen)) l.push([t, null]); return l.slice(-60); }
function closePause(list, t) { const l = Array.isArray(list) ? list : []; for (const p of l) if (isOpen(p)) p[1] = t; return l; }
function startFreeze(holder, why, t) {
  holder.freezes = (holder.freezes || []).filter(f => f.to == null || f.to > t - 400 * DAY).slice(-200);
  if (!holder.freezes.some(f => f.why === why && f.to == null)) holder.freezes.push({ from: t, to: null, why });
}
function endFreeze(holder, why, t) { for (const f of holder.freezes || []) if (f.why === why && f.to == null) f.to = t; }

function fmtDur(sec) {
  if (sec == null) return '∞';
  if (sec <= 0) return '0m';
  const d = Math.floor(sec / 86400), h = Math.floor(sec % 86400 / 3600), m = Math.floor(sec % 3600 / 60);
  return d ? `${d}d ${h}h` : h ? `${h}h ${m}m` : `${m}m`;
}
function planLabel(sec) {
  if (!sec) return 'Permanente';
  const d = sec / 86400;
  if (d < 1) return `${Math.max(1, Math.round(sec / 3600))} horas`;
  if (d <= 1) return 'Día';
  if (d <= 7) return 'Semana';
  if (d <= 15) return 'Quincena';
  if (d <= 31) return 'Mes';
  return `${Math.round(d)} días`;
}
const fmtDate = ms => ms ? new Date(ms).toLocaleString('es-MX', { timeZone: 'America/Mexico_City', dateStyle: 'short', timeStyle: 'short' }) : '—';
const mask = k => k.length > 6 ? k.slice(0, 3) + '•'.repeat(Math.max(3, k.length - 7)) + k.slice(-4) : k;
const money = n => '$' + (Math.round((n || 0) * 100) / 100).toLocaleString('es-MX');

// ---------- KV ----------
async function getJSON(env, k) { const v = await env.KEYS.get(k); if (!v) return null; try { return JSON.parse(v); } catch { return null; } }
const putJSON = (env, k, v, o) => env.KEYS.put(k, JSON.stringify(v), o);
const CFG_DEFAULT = () => ({ whatsapp: '', notice: { on: false }, maintenance: { on: false, msg: '' }, pauseAll: { on: false }, freezes: [] });
async function getCfg(env) {
  const c = (await getJSON(env, CFG)) || {};
  const d = CFG_DEFAULT();
  return { ...d, ...c, maintenance: { ...d.maintenance, ...(c.maintenance || {}) }, pauseAll: { ...d.pauseAll, ...(c.pauseAll || {}) } };
}
const putCfg = (env, c) => putJSON(env, CFG, c);
async function putUdid(env, udid, u) {
  await putJSON(env, UP + udid, u, { metadata: { s: u.status, k: u.key || '', m: clip(u.model, 30), c: u.created || 0, l: u.lastSeen || 0 } });
}
async function ev(env, type, detail) {
  await putJSON(env, LOGP + rev(), { type, detail: clip(detail, 300), ts: now() }, { expirationTtl: 15 * 86400 });
}
async function hit(env, id, limit, win) {
  const k = RLP + id, c = parseInt(await env.KEYS.get(k) || '0', 10) + 1;
  if (c > limit) return false;
  await env.KEYS.put(k, String(c), { expirationTtl: win });
  return true;
}
async function listAll(env, prefix, max = 10000) {
  const out = []; let cursor;
  do {
    const r = await env.KEYS.list({ prefix, cursor, limit: 1000 });
    out.push(...r.keys); cursor = r.list_complete ? null : r.cursor;
  } while (cursor && out.length < max);
  return out;
}
async function getMany(env, names) {
  const res = [];
  for (let i = 0; i < names.length; i += 40) res.push(...await Promise.all(names.slice(i, i + 40).map(n => getJSON(env, n))));
  return res;
}
async function loadVendors(env) {
  const names = (await listAll(env, VP)).map(k => k.name);
  const vals = await getMany(env, names);
  const m = {};
  names.forEach((n, i) => { if (vals[i]) m[n.slice(VP.length)] = vals[i]; });
  return m;
}
async function loadCtx(env) { return { cfg: await getCfg(env), vendors: await loadVendors(env), t: now() }; }
async function loadKeys(env) {
  const names = (await listAll(env, KP)).map(k => k.name);
  const vals = await getMany(env, names);
  return names.map((n, i) => ({ key: n.slice(KP.length), r: vals[i] })).filter(x => x.r);
}
function noticeOf(cfg) {
  const n = cfg.notice || {};
  return n.on ? { id: n.id, title: n.title || '', body: n.body || '', level: n.level || 'info' } : null;
}
function makeKeyRecord(k, secs, o = {}) {
  return {
    key: k, days: Math.floor(secs / 86400), durationSeconds: secs, created: now(), activated: 0, hwid: '', udid: '', paused: false,
    note: clip(o.note, 80), vendor: clip(o.vendor, 40), device: {}, uses: 0, trial: !!o.trial, price: Math.max(0, +o.price || 0),
    soldBy: o.soldBy || o.vendor || 'admin', keyType: 'v2', ...(o.extra || {})
  };
}
async function createKeys(env, count, secs, o) {
  const out = [];
  for (let i = 0; i < count; i++) {
    let k; do { k = newKey(); } while (await env.KEYS.get(KP + k));
    await putJSON(env, KP + k, makeKeyRecord(k, secs, o));
    out.push(k);
  }
  return out;
}

// ---------- API de la app ----------
async function apiLogin(req, env, ctxw) {
  const ip = req.headers.get('cf-connecting-ip') || '0';
  let b; try { b = await req.json(); } catch { return fail('BAD_REQUEST', 'Solicitud inválida', 400); }
  const key = normKey(b.key), udid = normUdid(b.udid);
  if (!RE_KEY.test(key)) return fail('KEY_INVALID', 'Key no válida', 400);
  if (!RE_UDID.test(udid)) return fail('UDID_INVALID', 'UDID no válido', 400);
  const cfg = await getCfg(env);
  if (cfg.maintenance.on) return fail('MAINTENANCE', cfg.maintenance.msg || 'Servidor en mantenimiento. Tu tiempo no corre mientras tanto.', 503);

  const rec = await getJSON(env, KP + key);
  if (!rec) {
    if (!await hit(env, 'k:' + ip, 30, 600)) return fail('RATE_LIMIT', 'Demasiados intentos. Espera unos minutos.', 429);
    return fail('KEY_NOT_FOUND', 'Key no válida', 404);
  }
  const vend = rec.vendor ? await getJSON(env, VP + rec.vendor) : null;
  const ctx = { cfg, vendors: vend ? { [rec.vendor]: vend } : {}, t: now() };
  const st = keyState(rec, ctx);
  if (st === 'expired') return fail('KEY_EXPIRED', 'Tu key ya venció');
  if (cfg.pauseAll.on) return fail('KEY_PAUSED', 'Las keys están pausadas por un momento. Tu tiempo no corre.');
  if (st === 'paused') return fail('KEY_PAUSED', 'Key pausada. Tu tiempo no corre. Contacta a soporte.');
  if (rec.udid && rec.udid !== udid && !rec.unlimitedDevices) return fail('KEY_OTHER_DEVICE', 'Esta key ya está vinculada a otro dispositivo');

  const t = ctx.t;
  const info = { model: clip(b.model, 40), ios: clip(b.ios, 20), build: clip(b.build, 20) };
  let u = await getJSON(env, UP + udid);
  if (!u) {
    u = { status: 'pending', created: t, lastSeen: t, key, ...info };
    await putUdid(env, udid, u);
    await ev(env, 'udid_nuevo', `${udid} · ${key} · ${info.model}`);
    return fail('UDID_PENDING', 'Tu dispositivo está pendiente de aprobación', 403, { udid_status: 'pending' });
  }
  if (u.status !== 'approved') {
    if (t - (u.lastSeen || 0) > HOUR || u.key !== key) { u.lastSeen = t; u.key = key; Object.assign(u, info); await putUdid(env, udid, u); }
    return u.status === 'rejected'
      ? fail('UDID_REJECTED', 'Tu dispositivo no fue aprobado', 403, { udid_status: 'rejected' })
      : fail('UDID_PENDING', 'Tu dispositivo está pendiente de aprobación', 403, { udid_status: 'pending' });
  }

  const first = !rec.activated, bind = !rec.udid;
  if (first || bind || t - (rec.lastSeen || 0) > 10 * 60e3) {
    if (first) rec.activated = t;
    if (bind) rec.udid = udid;
    rec.uses = (rec.uses || 0) + 1;
    rec.lastSeen = t;
    rec.device = { ...(rec.device || {}), ...info };
    await putJSON(env, KP + key, rec);
    if (first) await ev(env, 'key_activada', `${key} · ${udid}`);
  }
  if (t - (u.lastSeen || 0) > HOUR || u.key !== key) { u.lastSeen = t; u.key = key; Object.assign(u, info); await putUdid(env, udid, u); }

  const d = durSec(rec), exp = expiresAt(rec, ctx);
  return json({
    success: true, message: 'ok',
    data: {
      key_masked: mask(key), plan: planLabel(d), trial: !!rec.trial,
      activated_at: rec.activated, duration_seconds: d || null, expires_at: exp,
      remaining_seconds: remainingSec(rec, ctx), udid_status: 'approved', server_time: t,
      notice: noticeOf(cfg), whatsapp: cfg.whatsapp || ''
    }
  });
}

async function apiLogs(req, env) {
  let b; try { b = await req.json(); } catch { return fail('BAD_REQUEST', 'Solicitud inválida', 400); }
  const key = normKey(b.key), udid = normUdid(b.udid), text = clip(b.text, 20000);
  if (!text) return fail('EMPTY', 'Sin logs', 400);
  if (!RE_KEY.test(key) || !RE_UDID.test(udid)) return fail('UNAUTHORIZED', 'No autorizado', 401);
  const rec = await getJSON(env, KP + key), u = await getJSON(env, UP + udid);
  if (!rec || !u || u.status !== 'approved') return fail('UNAUTHORIZED', 'No autorizado', 401);
  const ip = req.headers.get('cf-connecting-ip') || '0';
  if (!await hit(env, 'l:' + ip, 10, 3600)) return fail('RATE_LIMIT', 'Ya enviaste varios reportes. Intenta más tarde.', 429);
  await putJSON(env, REPP + rev(), { key, udid, text, ts: now(), model: u.model || '' }, { expirationTtl: 30 * 86400, metadata: { k: key, u: udid, n: text.length, t: now() } });
  await ev(env, 'reporte', `${key} · ${text.length} caracteres`);
  return json({ success: true, message: 'Reporte enviado' });
}

async function apiConfig(env) {
  const cfg = await getCfg(env);
  return json({ success: true, data: { notice: noticeOf(cfg), whatsapp: cfg.whatsapp || '', maintenance: cfg.maintenance.on ? (cfg.maintenance.msg || 'Mantenimiento') : null, keys_paused: !!cfg.pauseAll.on } });
}

// ---------- API con token (bots, dispensador) ----------
async function apiTokenAuth(req, env) {
  const m = (req.headers.get('authorization') || '').match(/^Bearer\s+(nxk_[A-Za-z0-9_-]{20,80})$/);
  if (!m) return null;
  const id = await sha256hex(m[1]);
  const tok = await getJSON(env, AP + id);
  if (!tok || tok.revoked) return null;
  if (now() - (tok.last || 0) > 10 * 60e3) { tok.last = now(); await putJSON(env, AP + id, tok); }
  return { id, ...tok };
}
function keyInfo(key, r, ctx) {
  return { key, state: keyState(r, ctx), plan: planLabel(durSec(r)), duration_seconds: durSec(r) || null, remaining_seconds: remainingSec(r, ctx), activated_at: r.activated || null, expires_at: expiresAt(r, ctx), device_bound: !!r.udid, paused: !!r.paused, trial: !!r.trial, vendor: r.vendor || '', note: r.note || '', created: r.created || null };
}
async function apiKeys(req, env, p) {
  const tok = await apiTokenAuth(req, env);
  if (!tok) return fail('UNAUTHORIZED', 'Token inválido', 401);
  if (!await hit(env, 'tok:' + tok.id.slice(0, 16), 300, 600)) return fail('RATE_LIMIT', 'Demasiadas solicitudes', 429);
  const perm = tok.perms || {};
  const ctx = await loadCtx(env);
  if (p === '/api/v1/keys' && req.method === 'POST') {
    if (!perm.create) return fail('FORBIDDEN', 'Este token no puede crear keys');
    let b; try { b = await req.json(); } catch { return fail('BAD_REQUEST', 'JSON inválido', 400); }
    let count = Math.min(50, Math.max(1, parseInt(b.count, 10) || 1));
    const secs = b.permanent ? 0 : Math.round((+b.days || 0) * 86400 + (+b.hours || 0) * 3600);
    if (!b.permanent && (secs < 3600 || secs > 3650 * 86400)) return fail('BAD_DURATION', 'Pon days u hours (mínimo 1 hora) o permanent: true', 400);
    let vend = null;
    if (tok.vendor) {
      vend = ctx.vendors[tok.vendor];
      if (!vend) return fail('FORBIDDEN', 'El vendedor de este token ya no existe');
      if (vend.credits != null && vend.credits < count) return fail('NO_CREDITS', `Créditos insuficientes (quedan ${vend.credits})`, 402);
    }
    const keys = await createKeys(env, count, secs, { note: b.note, vendor: tok.vendor || clip(b.vendor, 40), trial: !!b.trial, price: b.price, soldBy: tok.vendor || 'api:' + tok.name });
    if (vend && vend.credits != null) { vend.credits -= count; await putJSON(env, VP + tok.vendor, vend); }
    await ev(env, 'api', `${tok.name} creó ${count} key(s) · ${secs ? fmtDur(secs) : 'permanente'}`);
    return json({ success: true, keys });
  }
  const m = p.match(/^\/api\/v1\/keys\/([A-Za-z0-9-]{4,40})(?:\/(pause|resume))?$/);
  if (!m) return fail('NOT_FOUND', 'Ruta no encontrada', 404);
  const key = normKey(m[1]), r = await getJSON(env, KP + key);
  if (!r || (tok.vendor && r.vendor !== tok.vendor)) return fail('KEY_NOT_FOUND', 'Key no encontrada', 404);
  if (!m[2] && req.method === 'GET') {
    if (!perm.check) return fail('FORBIDDEN', 'Este token no puede consultar keys');
    return json({ success: true, data: keyInfo(key, r, ctx) });
  }
  if (m[2] && req.method === 'POST') {
    if (!perm.pause) return fail('FORBIDDEN', 'Este token no puede pausar keys');
    setKeyPaused(r, m[2] === 'pause', ctx.t);
    await putJSON(env, KP + key, r);
    await ev(env, 'api', `${tok.name} ${m[2] === 'pause' ? 'pausó' : 'reanudó'} ${key}`);
    return json({ success: true, data: keyInfo(key, r, ctx) });
  }
  return fail('NOT_FOUND', 'Ruta no encontrada', 404);
}
function setKeyPaused(r, pause, t) {
  r.pauses = keyPeriods(r, t);
  if (pause) { r.paused = true; r.pausedAt = r.pausedAt || t; r.pauses = pushPause(r.pauses, t); }
  else { r.paused = false; delete r.pausedAt; r.pauses = closePause(r.pauses, t); }
}

// ---------- Obtener UDID (perfil de iOS) ----------
function udidProfile(origin) {
  const body = `<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>PayloadContent</key><dict>
<key>URL</key><string>${origin}/udid/cb</string>
<key>DeviceAttributes</key><array><string>UDID</string><string>PRODUCT</string><string>VERSION</string></array>
</dict>
<key>PayloadOrganization</key><string>Nyxel</string>
<key>PayloadDisplayName</key><string>Nyxel · Obtener UDID</string>
<key>PayloadDescription</key><string>Solo lee el UDID de este iPhone para que puedas copiarlo. No instala nada.</string>
<key>PayloadIdentifier</key><string>com.nyxel.udid</string>
<key>PayloadUUID</key><string>${crypto.randomUUID().toUpperCase()}</string>
<key>PayloadVersion</key><integer>1</integer>
<key>PayloadType</key><string>Profile Service</string>
</dict></plist>`;
  return new Response(body, { headers: { 'content-type': 'application/x-apple-aspen-config', 'content-disposition': 'attachment; filename="nyxel-udid.mobileconfig"' } });
}
async function udidCallback(req, origin) {
  const buf = new Uint8Array(await req.arrayBuffer());
  let s = ''; for (let i = 0; i < buf.length; i++) s += String.fromCharCode(buf[i]);
  const pick = k => (s.match(new RegExp(`<key>${k}</key>\\s*<string>([^<]{1,64})</string>`)) || [])[1] || '';
  const q = new URLSearchParams({ u: normUdid(pick('UDID')).replace(/[^0-9A-F-]/g, ''), p: pick('PRODUCT'), v: pick('VERSION') });
  return new Response(null, { status: 301, headers: { location: `${origin}/udid/ok?${q}` } });
}
function udidOk(url) {
  const u = normUdid(url.searchParams.get('u')).replace(/[^0-9A-F-]/g, '');
  const p = url.searchParams.get('p') || '', v = url.searchParams.get('v') || '';
  const inner = u ? `<p class="mut">Tu UDID</p><div class="udid mono">${esc(u)}</div><p class="mut small">${esc(p)} ${v ? '· iOS ' + esc(v) : ''}</p>
    <button class="btn wide" data-copy="${esc(u)}">Copiar UDID</button><a class="btn ghost wide" href="nyxelext://udid?value=${encodeURIComponent(u)}">Abrir Nyxel</a>
    <p class="mut small">Pégalo en Nyxel en el paso <b>UDID</b>. Ya puedes borrar el perfil en Ajustes → General → VPN y gestión de dispositivos.</p>`
    : `<p>No se pudo leer el UDID. Vuelve a intentarlo desde Safari.</p><a class="btn wide" href="/udid">Reintentar</a>`;
  return html(shell('Tu UDID', `<div class="center"><div class="card glass narrow">${brand()}${inner}</div></div>${SCRIPT}`));
}
const udidLanding = () => html(shell('Obtener UDID', `<div class="center"><div class="card glass narrow">${brand()}<h2>Obtener UDID</h2>
  <p class="mut">Abre esta página en <b>Safari</b> desde el iPhone donde usarás Nyxel.</p>
  <ol class="steps"><li>Toca <b>Descargar perfil</b> y acepta.</li><li>Ve a <b>Ajustes → Perfil descargado → Instalar</b>.</li><li>Te regresa aquí con tu UDID listo para copiar.</li></ol>
  <a class="btn wide" href="/udid/profile">Descargar perfil</a></div></div>`));

// ---------- Sesión ----------
const pwHash = (env, salt, pw) => hmac(env.SESSION_SECRET, `pw:${salt}:${pw}`);
async function makeSession(env, user) {
  const exp = now() + 12 * HOUR, u = b64url(enc.encode(user));
  return `${exp}.${u}.${await hmac(env.SESSION_SECRET, `nx.${exp}.${u}`)}`;
}
async function getUser(req, env) {
  const m = (req.headers.get('cookie') || '').match(/(?:^|;\s*)nx_s=([^;]+)/);
  if (!m) return null;
  const [exp, u, sig] = m[1].split('.');
  if (!exp || !u || !sig || +exp < now()) return null;
  if (sig !== await hmac(env.SESSION_SECRET, `nx.${exp}.${u}`)) return null;
  let user; try { user = new TextDecoder().decode(Uint8Array.from(atob(u.replace(/-/g, '+').replace(/_/g, '/')), c => c.charCodeAt(0))); } catch { return null; }
  if (user === 'admin') return { user, admin: true };
  const v = await getJSON(env, VP + user);
  if (!v || !v.active || !v.hash) return null;
  return { user, admin: false, vendor: v };
}
const cookie = (v, age) => `nx_s=${v}; Path=/; HttpOnly; Secure; SameSite=Strict; Max-Age=${age}`;
async function checkAdminPw(env, pw) {
  const o = await getJSON(env, APW);
  if (o?.hash) return (await pwHash(env, o.salt, pw)) === o.hash;
  return !!env.ADMIN_PASSWORD && (await hmac(env.SESSION_SECRET, 'pw' + pw)) === (await hmac(env.SESSION_SECRET, 'pw' + env.ADMIN_PASSWORD));
}

// ---------- Vistas ----------
const html = (b, s = 200, h = {}) => new Response(b, { status: s, headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store', 'x-frame-options': 'DENY', 'referrer-policy': 'same-origin', ...h } });
const brand = () => `<div class="brand"><span class="logo">N</span><span>NYXEL</span><span class="tag">STUDIO</span></div>`;
const CSS = `
:root{--bg:#050507;--line:rgba(255,255,255,.09);--txt:#f4f4f6;--mut:#8d8d98;--ok:#34d399;--warn:#fbbf24;--bad:#f87171;--off:#9ca3af;--info:#93c5fd}
*{box-sizing:border-box}html,body{margin:0}body{background:radial-gradient(1200px 600px at 80% -10%,#1b1b22 0,transparent 60%),radial-gradient(900px 500px at -10% 110%,#15151b 0,transparent 55%),var(--bg);color:var(--txt);font:15px/1.45 -apple-system,BlinkMacSystemFont,"SF Pro Text",Inter,system-ui,sans-serif;min-height:100vh;-webkit-font-smoothing:antialiased}
a{color:inherit}.mono{font-family:ui-monospace,"SF Mono",Menlo,monospace}.mut{color:var(--mut)}.small{font-size:12.5px}
.glass{background:linear-gradient(180deg,rgba(255,255,255,.07),rgba(255,255,255,.025));border:1px solid var(--line);box-shadow:inset 0 1px 0 rgba(255,255,255,.08),0 20px 50px rgba(0,0,0,.45);backdrop-filter:blur(22px);-webkit-backdrop-filter:blur(22px)}
.card{border-radius:20px;padding:18px;margin:0 0 14px}.narrow{max-width:420px;width:100%}.center{min-height:100vh;display:grid;place-items:center;padding:20px}
.brand{display:flex;align-items:center;gap:9px;font-weight:800;letter-spacing:.14em;margin-bottom:14px}.logo{width:30px;height:30px;border-radius:10px;display:grid;place-items:center;background:linear-gradient(145deg,#fff,#8a8a94);color:#000;font-weight:900;letter-spacing:0}.tag{font-size:10px;padding:2px 7px;border:1px solid var(--line);border-radius:99px;color:var(--mut)}
header{position:sticky;top:0;z-index:5;padding:12px 16px 0;background:linear-gradient(180deg,rgba(5,5,7,.96),rgba(5,5,7,.78));backdrop-filter:blur(14px);-webkit-backdrop-filter:blur(14px);border-bottom:1px solid var(--line)}
.hrow{display:flex;justify-content:space-between;align-items:center;gap:10px}.hrow .brand{margin:0}.who{font-size:12.5px;color:var(--mut)}
nav{display:flex;gap:6px;overflow-x:auto;padding:12px 0;scrollbar-width:none}nav::-webkit-scrollbar{display:none}
nav a{white-space:nowrap;text-decoration:none;padding:7px 13px;border-radius:99px;color:var(--mut);border:1px solid transparent;font-size:14px}nav a.on{color:#000;background:#fff;font-weight:600}nav a:not(.on):hover{border-color:var(--line);color:var(--txt)}
.badge{display:inline-block;min-width:18px;padding:0 6px;margin-left:4px;border-radius:99px;background:var(--warn);color:#000;font-size:11px;font-weight:700;text-align:center}
main{max-width:980px;margin:0 auto;padding:18px 16px 60px}h1{font-size:24px;margin:4px 0 16px;letter-spacing:-.02em}h2{font-size:17px;margin:0 0 12px}h3{font-size:15px;margin:14px 0 8px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;margin-bottom:14px}.stat{border-radius:18px;padding:16px}.stat b{display:block;font-size:28px;letter-spacing:-.02em}.stat span{color:var(--mut);font-size:13px}
.btn{display:inline-flex;align-items:center;justify-content:center;gap:6px;padding:10px 16px;border-radius:12px;border:0;background:#fff;color:#000;font:600 14px/1 inherit;text-decoration:none;cursor:pointer}.btn.ghost{background:transparent;color:var(--txt);border:1px solid var(--line)}.btn.sm{padding:7px 11px;font-size:13px;border-radius:10px}.btn.bad{background:transparent;color:var(--bad);border:1px solid rgba(248,113,113,.35)}.btn.ok{background:var(--ok);color:#000}.btn.warn{background:var(--warn);color:#000}.wide{width:100%;margin-top:10px}
input,select,textarea{width:100%;background:rgba(255,255,255,.04);border:1px solid var(--line);color:var(--txt);border-radius:12px;padding:11px 12px;font:inherit;outline:none}input:focus,textarea:focus,select:focus{border-color:rgba(255,255,255,.35)}select option{background:#111}label{display:block;font-size:12.5px;color:var(--mut);margin:0 0 6px}
.row{display:grid;gap:10px;grid-template-columns:repeat(auto-fit,minmax(140px,1fr));margin-bottom:12px}.chk{display:flex;align-items:center;gap:8px;color:var(--txt);margin-bottom:10px}.chk input{width:auto}
.chip{display:inline-block;padding:3px 9px;border-radius:99px;font-size:11.5px;font-weight:700;letter-spacing:.04em;white-space:nowrap}.c-active,.c-approved,.c-on{background:rgba(52,211,153,.14);color:var(--ok)}.c-unused,.c-pending,.c-soon{background:rgba(251,191,36,.14);color:var(--warn)}.c-expired,.c-rejected{background:rgba(248,113,113,.14);color:var(--bad)}.c-paused,.c-off{background:rgba(156,163,175,.16);color:var(--off)}
.tabs{display:flex;gap:6px;flex-wrap:wrap;margin:0 0 12px}.tabs a{text-decoration:none;font-size:13px;padding:6px 11px;border-radius:99px;border:1px solid var(--line);color:var(--mut)}.tabs a.on{color:var(--txt);border-color:rgba(255,255,255,.4)}
.item{border-radius:16px;padding:14px;margin-bottom:10px}.ihead{display:flex;justify-content:space-between;align-items:center;gap:10px}.ihead .mono{font-size:15.5px;font-weight:600;word-break:break-all}.meta{display:flex;flex-wrap:wrap;gap:4px 14px;margin-top:8px;color:var(--mut);font-size:13px}.meta b{color:var(--txt);font-weight:600}
.acts{display:flex;flex-wrap:wrap;gap:6px;margin-top:10px;align-items:center}.acts form{margin:0}.inline{display:flex;gap:6px}.inline input{width:80px;padding:7px 9px}
.search{margin-bottom:12px}.flash{border-radius:14px;padding:12px 14px;margin-bottom:14px;border:1px solid rgba(52,211,153,.35);background:rgba(52,211,153,.08)}.flash.err{border-color:rgba(248,113,113,.4);background:rgba(248,113,113,.08)}
.banner{border-radius:14px;padding:12px 14px;margin-bottom:14px;border:1px solid rgba(251,191,36,.4);background:rgba(251,191,36,.08);font-weight:600}
.udid{font-size:17px;padding:14px;border-radius:14px;border:1px solid var(--line);background:rgba(255,255,255,.04);word-break:break-all;text-align:center;margin:6px 0}
.steps{color:var(--mut);padding-left:20px}.steps li{margin:4px 0}.empty{color:var(--mut);text-align:center;padding:28px 10px}pre{white-space:pre-wrap;word-break:break-word;font-size:12.5px;background:rgba(0,0,0,.35);border:1px solid var(--line);border-radius:14px;padding:14px;max-height:70vh;overflow:auto}
.newkeys{display:grid;gap:6px;margin:10px 0}.newkeys div{padding:10px 12px;border-radius:12px;background:rgba(255,255,255,.05);border:1px solid var(--line)}
table{width:100%;border-collapse:collapse;font-size:14px}td,th{padding:8px 6px;border-bottom:1px solid var(--line);text-align:left}th{color:var(--mut);font-weight:600;font-size:12.5px}.tw{overflow-x:auto}
summary{cursor:pointer}
`;
const SCRIPT = `<script>document.querySelectorAll('[data-copy]').forEach(b=>b.addEventListener('click',e=>{e.preventDefault();navigator.clipboard.writeText(b.dataset.copy).then(()=>{const t=b.textContent;b.textContent='Copiado ✓';setTimeout(()=>b.textContent=t,1200)})}));
const s=document.querySelector('#q');if(s)s.oninput=()=>{const v=s.value.trim().toUpperCase();document.querySelectorAll('[data-q]').forEach(e=>e.style.display=e.dataset.q.includes(v)?'':'none')};
document.querySelectorAll('form[data-confirm]').forEach(f=>f.addEventListener('submit',e=>{if(!confirm(f.dataset.confirm))e.preventDefault()}));</script>`;
const shell = (title, body) => `<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover"><meta name="theme-color" content="#050507"><title>${esc(title)} · Nyxel</title><style>${CSS}</style></head><body>${body}</body></html>`;
const NAV_ADMIN = [['/', 'Resumen'], ['/keys', 'Keys'], ['/udids', 'UDIDs'], ['/vendedores', 'Vendedores'], ['/ventas', 'Ventas'], ['/sistema', 'Sistema'], ['/api-tokens', 'API'], ['/papelera', 'Papelera'], ['/reportes', 'Reportes'], ['/actividad', 'Actividad'], ['/cuenta', 'Cuenta']];
const NAV_VENDOR = [['/', 'Resumen'], ['/keys', 'Mis keys'], ['/cuenta', 'Cuenta']];
async function page(env, me, active, title, body, flash) {
  let nav, banner = '';
  if (me.admin) {
    const pend = (await env.KEYS.list({ prefix: UP, limit: 1000 })).keys.filter(k => k.metadata?.s === 'pending').length;
    nav = NAV_ADMIN.map(([h, l]) => `<a href="${h}" class="${h === active ? 'on' : ''}">${l}${h === '/udids' && pend ? `<span class="badge">${pend}</span>` : ''}</a>`).join('');
  } else nav = NAV_VENDOR.map(([h, l]) => `<a href="${h}" class="${h === active ? 'on' : ''}">${l}</a>`).join('');
  const cfg = await getCfg(env);
  if (cfg.maintenance.on) banner += `<div class="banner">🔧 Mantenimiento activo: nadie puede entrar y el tiempo de las keys está congelado.</div>`;
  if (cfg.pauseAll.on) banner += `<div class="banner">⏸ Todas las keys están pausadas. El tiempo no corre.</div>`;
  if (!me.admin && me.vendor?.paused) banner += `<div class="banner">⏸ Tus keys están pausadas. El tiempo de tus clientes no corre.</div>`;
  const fl = flash ? `<div class="flash ${flash.err ? 'err' : ''}">${esc(flash.msg)}</div>` : '';
  return html(shell(title, `<header><div class="hrow">${brand()}<div><span class="who">${esc(me.admin ? 'Admin' : me.vendor.name || me.user)}</span> <a class="btn ghost sm" href="/logout">Salir</a></div></div><nav>${nav}</nav></header><main><h1>${esc(title)}</h1>${banner}${fl}${body}</main>${SCRIPT}`));
}
const flashOf = url => url.searchParams.get('ok') ? { msg: url.searchParams.get('ok') } : url.searchParams.get('err') ? { msg: url.searchParams.get('err'), err: 1 } : null;
const back = (path, msg, err) => redirect(`${path}${path.includes('?') ? '&' : '?'}${err ? 'err' : 'ok'}=${encodeURIComponent(msg)}`);
const STATE_LABEL = { active: 'ACTIVA', unused: 'SIN USAR', expired: 'VENCIDA', paused: 'PAUSADA', pending: 'PENDIENTE', approved: 'APROBADO', rejected: 'RECHAZADO' };
const hidden = o => Object.entries(o).map(([k, v]) => `<input type="hidden" name="${esc(k)}" value="${esc(v)}">`).join('');
const postBtn = (action, fields, label, cls = 'ghost', conf) => `<form method="post" action="${action}" ${conf ? `data-confirm="${esc(conf)}"` : ''}>${hidden(fields)}<button class="btn sm ${cls}">${label}</button></form>`;
const stat = (n, l) => `<div class="stat glass"><b>${n}</b><span>${l}</span></div>`;

function loginPage(err) {
  return html(shell('Entrar', `<div class="center"><form method="post" action="/login" class="card glass narrow">${brand()}
  <h2>Panel de licencias</h2>${err ? `<div class="flash err">${esc(err)}</div>` : ''}
  <label>Usuario</label><input name="user" autocomplete="username" autocapitalize="none" placeholder="admin" value="admin" required>
  <div style="height:10px"></div><label>Contraseña</label><input type="password" name="password" autocomplete="current-password" autofocus required>
  <button class="btn wide">Entrar</button></form></div>`));
}

async function viewResumen(env, me, url) {
  const ctx = await loadCtx(env);
  const keys = (await loadKeys(env)).filter(x => me.admin || x.r.vendor === me.user);
  const c = { active: 0, unused: 0, expired: 0, paused: 0 }; let soon = 0, today = 0;
  for (const { r } of keys) {
    const s = keyState(r, ctx); c[s]++;
    const rem = remainingSec(r, ctx);
    if (s === 'active' && rem != null && rem < 86400) soon++;
    if (r.lastSeen && ctx.t - r.lastSeen < DAY) today++;
  }
  let body = `<div class="grid">${stat(c.active, 'Keys activas')}${stat(c.unused, 'Sin usar')}${stat(soon, 'Vencen en menos de 24 h')}${stat(today, 'Usadas hoy')}</div>`;
  if (me.admin) {
    const ud = await listAll(env, UP);
    const uc = { pending: 0, approved: 0, rejected: 0 }; for (const k of ud) uc[k.metadata?.s] = (uc[k.metadata?.s] || 0) + 1;
    body += `<div class="grid">${stat(uc.pending, 'UDIDs pendientes')}${stat(uc.approved, 'UDIDs aprobados')}${stat(c.paused, 'Keys pausadas')}${stat(c.expired, 'Keys vencidas')}</div>
    ${uc.pending ? `<a class="btn" href="/udids">Revisar ${uc.pending} UDID${uc.pending > 1 ? 's' : ''} pendiente${uc.pending > 1 ? 's' : ''}</a>` : ''}`;
  } else {
    const v = me.vendor;
    body += `<div class="grid">${stat(v.credits == null ? '∞' : v.credits, 'Créditos (keys que puedes crear)')}${stat(c.paused, 'Pausadas')}${stat(c.expired, 'Vencidas')}</div>
    <div class="card glass"><h2>Pausar todas mis keys</h2><p class="mut small">Congela el tiempo de todos tus clientes y no podrán entrar hasta que reanudes.</p>
    ${v.paused ? (v.pausedBy === 'admin' ? '<p class="mut">El administrador pausó tus keys. Solo él puede reanudarlas.</p>' : postBtn('/mis-keys', { a: 'resume' }, 'Reanudar mis keys', 'ok')) : postBtn('/mis-keys', { a: 'pause' }, 'Pausar mis keys', 'warn', '¿Pausar todas tus keys? Tus clientes no podrán entrar hasta que reanudes.')}</div>`;
  }
  return page(env, me, '/', 'Resumen', body, flashOf(url));
}

async function viewKeys(env, me, url, created) {
  const f = url.searchParams.get('f') || 'active';
  const ctx = await loadCtx(env);
  const keys = (await loadKeys(env)).filter(x => me.admin || x.r.vendor === me.user).map(x => ({ ...x, s: keyState(x.r, ctx), rem: remainingSec(x.r, ctx) }));
  const isSoon = x => x.s === 'active' && x.rem != null && x.rem < 2 * 86400;
  const match = (x, k) => k === 'all' || (k === 'soon' ? isSoon(x) : x.s === k);
  const TABS = [['active', 'Activas'], ['soon', 'Por vencer (48 h)'], ['unused', 'Sin usar'], ['paused', 'Pausadas'], ['expired', 'Vencidas'], ['all', 'Todas']];
  const tabs = TABS.map(([k, l]) => `<a href="/keys?f=${k}" class="${k === f ? 'on' : ''}">${l} · ${keys.filter(x => match(x, k)).length}</a>`).join('');
  const list = keys.filter(x => match(x, f)).sort((a, b) => f === 'soon' ? a.rem - b.rem : (b.r.lastSeen || b.r.created || 0) - (a.r.lastSeen || a.r.created || 0));
  const items = list.slice(0, 500).map(({ key, r, s, rem }) => {
    const d = durSec(r), exp = expiresAt(r, ctx);
    const dev = r.udid ? `<span>UDID <b class="mono">${esc(r.udid.slice(0, 8))}…${esc(r.udid.slice(-4))}</b></span>` : r.hwid ? '<span>Dispositivo anterior (aún sin UDID)</span>' : '<span>Sin dispositivo</span>';
    const why = s === 'paused' && !r.paused ? ' · VENDEDOR' : '';
    return `<div class="item glass" data-q="${esc((key + ' ' + (r.note || '') + ' ' + (r.vendor || '') + ' ' + (r.udid || '')).toUpperCase())}">
      <div class="ihead"><span class="mono">${esc(key)}</span><span class="chip c-${isSoon({ s, rem }) ? 'soon' : s}">${STATE_LABEL[s]}${why}${r.trial ? ' · PRUEBA' : ''}</span></div>
      <div class="meta"><span>Plan <b>${planLabel(d)}</b></span><span>${r.activated ? 'Restante' : 'Duración'} <b>${fmtDur(rem)}</b></span>${r.activated ? `<span>Activada <b>${fmtDate(r.activated)}</b></span>` : ''}${exp ? `<span>Vence <b>${s === 'paused' ? 'congelada' : fmtDate(exp)}</b></span>` : ''}${dev}<span>Usos <b>${r.uses || 0}</b></span>${r.device?.model ? `<span>${esc(r.device.model)} ${r.device.ios ? '· iOS ' + esc(r.device.ios) : ''}</span>` : ''}${me.admin && r.vendor ? `<span>Vendedor <b>${esc(r.vendor)}</b></span>` : ''}${r.price ? `<span>Precio <b>${money(r.price)}</b></span>` : ''}${r.note ? `<span>Nota <b>${esc(r.note)}</b></span>` : ''}</div>
      <div class="acts"><button class="btn sm ghost" data-copy="${esc(key)}">Copiar</button>
        ${s === 'expired' ? '' : r.paused ? postBtn('/keys/act', { key, a: 'resume', f }, 'Reanudar') : postBtn('/keys/act', { key, a: 'pause', f }, 'Pausar')}
        ${me.admin ? `<form method="post" action="/keys/act" class="inline">${hidden({ key, a: 'add', f })}<input name="days" type="number" step="any" min="-3650" max="3650" placeholder="días" required><button class="btn sm ghost">+ Tiempo</button></form>` : ''}
        ${(r.udid || r.hwid) ? postBtn('/keys/act', { key, a: 'reset', f }, 'Liberar dispositivo', 'ghost', 'La key se podrá usar en otro iPhone. ¿Continuar?') : ''}
        ${postBtn('/keys/act', { key, a: 'delete', f }, 'Borrar', 'bad', `¿Mandar ${key} a la papelera? Se puede restaurar durante 7 días.`)}</div></div>`;
  }).join('') || `<div class="empty">No hay keys en esta lista.</div>`;
  const newBox = created ? `<div class="card glass"><h2>${created.length} key${created.length > 1 ? 's' : ''} creada${created.length > 1 ? 's' : ''}</h2>
    <div class="newkeys mono">${created.map(k => `<div>${esc(k)}</div>`).join('')}</div><button class="btn" data-copy="${esc(created.join('\n'))}">Copiar todas</button></div>` : '';
  const credits = !me.admin && me.vendor.credits != null ? `<p class="mut small">Te quedan <b>${me.vendor.credits}</b> créditos. Cada key usa 1.</p>` : '';
  const vendOpts = me.admin ? `<div><label>Vendedor (opcional)</label><input name="vendor" maxlength="40" list="vlist"><datalist id="vlist">${Object.keys(ctx.vendors).map(v => `<option value="${esc(v)}">`).join('')}</datalist></div>` : '';
  const body = `${newBox}<details class="card glass" ${created ? '' : 'open'}><summary><b>Crear keys</b></summary><form method="post" action="/keys/new" style="margin-top:14px">${credits}
    <div class="row"><div><label>Cantidad</label><input name="count" type="number" min="1" max="100" value="1" required></div>
    <div><label>Duración</label><input name="amount" type="number" step="any" min="1" max="3650" value="7" required></div>
    <div><label>Unidad</label><select name="unit"><option value="days">Días</option><option value="hours">Horas</option>${me.admin ? '<option value="perm">Permanente</option>' : ''}</select></div></div>
    <div class="row"><div><label>Precio por key (opcional)</label><input name="price" type="number" step="any" min="0" placeholder="0"></div><div><label>Nota (opcional)</label><input name="note" maxlength="80" placeholder="Cliente, pago…"></div>${vendOpts}</div>
    <label class="chk"><input type="checkbox" name="trial" value="1"> Es de prueba</label>
    <p class="mut small">El tiempo empieza a contar cuando el cliente entra por primera vez con su UDID aprobado.</p>
    <button class="btn">Crear</button></form></details>
    <input id="q" class="search" placeholder="Buscar key, nota, vendedor o UDID…"><div class="tabs">${tabs}</div>${items}${list.length > 500 ? `<p class="mut small">Mostrando 500 de ${list.length}. Usa el buscador.</p>` : ''}`;
  return page(env, me, '/keys', me.admin ? 'Keys' : 'Mis keys', body, flashOf(url));
}

async function viewUdids(env, me, url) {
  const f = url.searchParams.get('f') || 'pending';
  const all = await listAll(env, UP);
  const cnt = s => all.filter(k => k.metadata?.s === s).length;
  const tabs = [['pending', 'Pendientes'], ['approved', 'Aprobados'], ['rejected', 'Rechazados']].map(([k, l]) => `<a href="/udids?f=${k}" class="${k === f ? 'on' : ''}">${l} · ${cnt(k)}</a>`).join('');
  const names = all.filter(k => k.metadata?.s === f).map(k => k.name);
  const vals = await getMany(env, names);
  const rows = names.map((n, i) => ({ udid: n.slice(UP.length), u: vals[i] })).filter(x => x.u).sort((a, b) => (b.u.lastSeen || 0) - (a.u.lastSeen || 0));
  const items = rows.map(({ udid, u }) => `<div class="item glass" data-q="${esc((udid + ' ' + (u.key || '') + ' ' + (u.note || '')).toUpperCase())}">
    <div class="ihead"><span class="mono">${esc(udid)}</span><span class="chip c-${u.status}">${STATE_LABEL[u.status]}</span></div>
    <div class="meta">${u.model ? `<span><b>${esc(u.model)}</b>${u.ios ? ' · iOS ' + esc(u.ios) : ''}</span>` : ''}${u.key ? `<span>Key <b class="mono">${esc(u.key)}</b></span>` : ''}<span>Pidió acceso <b>${fmtDate(u.created)}</b></span><span>Último intento <b>${fmtDate(u.lastSeen)}</b></span>${u.note ? `<span>Nota <b>${esc(u.note)}</b></span>` : ''}</div>
    <div class="acts">${u.status !== 'approved' ? postBtn('/udids/act', { udid, a: 'approve', f }, 'Aprobar', 'ok') : ''}${u.status === 'pending' ? postBtn('/udids/act', { udid, a: 'reject', f }, 'Rechazar', 'bad') : ''}${u.status === 'approved' ? postBtn('/udids/act', { udid, a: 'reject', f }, 'Quitar acceso', 'bad', 'Este iPhone ya no podrá entrar. ¿Continuar?') : ''}${postBtn('/udids/act', { udid, a: 'delete', f }, 'Borrar', 'ghost', 'Se borra el registro. Si vuelve a intentar, aparecerá como pendiente.')}</div></div>`).join('') || `<div class="empty">Nada por aquí.</div>`;
  const body = `<div class="card glass"><h2>Aprobar un UDID manualmente</h2><form method="post" action="/udids/act">${hidden({ a: 'add', f })}
    <div class="row"><div><label>UDID</label><input name="udid" class="mono" required placeholder="00008110-…"></div><div><label>Nota (opcional)</label><input name="note" maxlength="80"></div></div><button class="btn">Aprobar</button></form>
    <p class="mut small">Los clientes sacan su UDID en <b>/udid</b> desde Safari.</p></div>
    <input id="q" class="search" placeholder="Buscar UDID, key o nota…"><div class="tabs">${tabs}</div>${items}`;
  return page(env, me, '/udids', 'UDIDs', body, flashOf(url));
}

async function viewVendedores(env, me, url) {
  const ctx = await loadCtx(env), keys = await loadKeys(env);
  const stats = {};
  for (const { r } of keys) {
    if (!r.vendor) continue;
    const s = stats[r.vendor] ||= { active: 0, unused: 0, expired: 0, paused: 0 };
    s[keyState(r, ctx)]++;
  }
  const names = [...new Set([...Object.keys(ctx.vendors), ...Object.keys(stats)])].sort();
  const items = names.map(n => {
    const v = ctx.vendors[n], s = stats[n] || { active: 0, unused: 0, expired: 0, paused: 0 };
    const hasAcc = !!(v && v.hash);
    return `<div class="item glass" data-q="${esc((n + ' ' + (v?.name || '')).toUpperCase())}"><div class="ihead"><span><b>${esc(v?.name || n)}</b> <span class="mut mono small">${esc(n)}</span></span>
      <span>${v?.paused ? '<span class="chip c-paused">KEYS PAUSADAS</span> ' : ''}<span class="chip c-${hasAcc ? (v.active ? 'on' : 'off') : 'off'}">${hasAcc ? (v.active ? 'CON ACCESO' : 'SIN ACCESO') : 'SIN CUENTA'}</span></span></div>
      <div class="meta"><span>Activas <b>${s.active}</b></span><span>Sin usar <b>${s.unused}</b></span><span>Pausadas <b>${s.paused}</b></span><span>Vencidas <b>${s.expired}</b></span>${hasAcc ? `<span>Créditos <b>${v.credits == null ? '∞' : v.credits}</b></span>` : ''}</div>
      <div class="acts">${v?.paused ? postBtn('/vendedores/act', { u: n, a: 'resume' }, 'Reanudar sus keys', 'ok') : postBtn('/vendedores/act', { u: n, a: 'pause' }, 'Pausar sus keys', 'warn', `¿Pausar todas las keys de ${n}? Sus clientes no podrán entrar y el tiempo se congela.`)}
      ${hasAcc ? `<form method="post" action="/vendedores/act" class="inline">${hidden({ u: n, a: 'credits' })}<input name="n" type="number" step="1" placeholder="±" required><button class="btn sm ghost">Créditos</button></form>
      ${postBtn('/vendedores/act', { u: n, a: 'unlimited' }, 'Ilimitado', 'ghost')}
      ${postBtn('/vendedores/act', { u: n, a: v.active ? 'disable' : 'enable' }, v.active ? 'Quitar acceso' : 'Dar acceso', v.active ? 'bad' : 'ok')}
      <form method="post" action="/vendedores/act" class="inline">${hidden({ u: n, a: 'password' })}<input name="pw" type="text" minlength="8" placeholder="nueva clave" style="width:130px" required><button class="btn sm ghost">Cambiar clave</button></form>` : ''}</div></div>`;
  }).join('') || '<div class="empty">Todavía no hay vendedores.</div>';
  const body = `<details class="card glass"><summary><b>Crear cuenta de vendedor</b></summary><form method="post" action="/vendedores/act" style="margin-top:14px">${hidden({ a: 'create' })}
    <div class="row"><div><label>Usuario (minúsculas, sin espacios)</label><input name="u" required pattern="[a-z0-9_]{3,20}" autocapitalize="none"></div><div><label>Nombre</label><input name="name" maxlength="40"></div></div>
    <div class="row"><div><label>Contraseña (mínimo 8)</label><input name="pw" type="text" minlength="8" required></div><div><label>Créditos (vacío = ilimitado)</label><input name="credits" type="number" min="0" step="1"></div></div>
    <p class="mut small">El vendedor entra al mismo panel con su usuario. Solo ve y crea sus propias keys; cada key gasta 1 crédito. No puede aprobar UDIDs ni sumar tiempo.</p>
    <button class="btn">Crear vendedor</button></form></details>
    <p class="mut small">Aquí también salen los vendedores que vienen en las keys migradas aunque no tengan cuenta, para que puedas pausar sus keys.</p>
    <input id="q" class="search" placeholder="Buscar vendedor…">${items}`;
  return page(env, me, '/vendedores', 'Vendedores', body, flashOf(url));
}

async function viewVentas(env, me, url) {
  const keys = await loadKeys(env), t = now();
  const ranges = [['Hoy', DAY], ['7 días', 7 * DAY], ['30 días', 30 * DAY]];
  const by = {}; const tot = ranges.map(() => ({ n: 0, m: 0 }));
  for (const { r } of keys) {
    if (!r.created) continue;
    const who = r.soldBy || r.vendor || 'admin';
    const row = by[who] ||= ranges.map(() => ({ n: 0, m: 0 }));
    ranges.forEach(([, ms], i) => { if (t - r.created <= ms) { row[i].n++; row[i].m += r.price || 0; tot[i].n++; tot[i].m += r.price || 0; } });
  }
  const recent = keys.filter(x => x.r.created && x.r.keyType === 'v2').sort((a, b) => b.r.created - a.r.created).slice(0, 50);
  const body = `<div class="grid">${ranges.map(([l], i) => stat(`${tot[i].n} · ${money(tot[i].m)}`, `Keys creadas ${l.toLowerCase()}`)).join('')}</div>
  <div class="card glass"><h2>Por vendedor</h2><div class="tw"><table><thead><tr><th>Quién</th>${ranges.map(([l]) => `<th>${l}</th>`).join('')}</tr></thead><tbody>
  ${Object.entries(by).sort((a, b) => b[1][2].n - a[1][2].n).map(([w, row]) => `<tr><td>${esc(w)}</td>${row.map(c => `<td>${c.n} · ${money(c.m)}</td>`).join('')}</tr>`).join('') || '<tr><td colspan="4" class="mut">Sin ventas todavía.</td></tr>'}</tbody></table></div></div>
  <div class="card glass"><h2>Últimas keys creadas</h2><div class="tw"><table><thead><tr><th>Key</th><th>Plan</th><th>Precio</th><th>Quién</th><th>Fecha</th></tr></thead><tbody>
  ${recent.map(({ key, r }) => `<tr><td class="mono">${esc(key)}</td><td>${planLabel(durSec(r))}</td><td>${money(r.price)}</td><td>${esc(r.soldBy || r.vendor || 'admin')}</td><td>${fmtDate(r.created)}</td></tr>`).join('') || '<tr><td colspan="5" class="mut">Nada todavía.</td></tr>'}</tbody></table></div></div>
  <p class="mut small">Cuenta las keys creadas en el panel, por API o por vendedores. El precio es el que pongas al crear.</p>`;
  return page(env, me, '/ventas', 'Ventas', body, flashOf(url));
}

async function viewSistema(env, me, url) {
  const c = await getCfg(env), n = c.notice || {};
  const lv = v => `<option value="${v}" ${n.level === v ? 'selected' : ''}>${{ info: 'Información', warn: 'Advertencia', ok: 'Buenas noticias' }[v]}</option>`;
  const backups = (await env.KEYS.list({ prefix: BKP, limit: 30 })).keys.sort((a, b) => b.name.localeCompare(a.name));
  const body = `
  <div class="card glass"><h2>Mantenimiento</h2><p class="mut small">Bloquea la app para todos y <b>congela el tiempo</b> de todas las keys mientras esté activo.</p>
    ${c.maintenance.on ? `<p><span class="chip c-on">ACTIVO</span> desde ${fmtDate((c.freezes || []).find(f => f.why === 'mant' && f.to == null)?.from)}</p>${postBtn('/sistema/estado', { a: 'mant_off' }, 'Quitar mantenimiento', 'ok')}`
      : `<form method="post" action="/sistema/estado">${hidden({ a: 'mant_on' })}<label>Mensaje para los clientes</label><input name="msg" maxlength="160" value="${esc(c.maintenance.msg)}" placeholder="Estamos actualizando, vuelve en un rato. Tu tiempo no corre."><button class="btn warn wide">Activar mantenimiento</button></form>`}</div>
  <div class="card glass"><h2>Pausar todas las keys</h2><p class="mut small">Nadie con key puede entrar y el tiempo de todas se congela. Al reanudar, cada cliente recupera el tiempo exacto.</p>
    ${c.pauseAll.on ? `<p><span class="chip c-paused">PAUSADAS</span> desde ${fmtDate((c.freezes || []).find(f => f.why === 'all' && f.to == null)?.from)}</p>${postBtn('/sistema/estado', { a: 'all_off' }, 'Reanudar todas', 'ok')}`
      : postBtn('/sistema/estado', { a: 'all_on' }, 'Pausar todas las keys', 'warn', '¿Pausar TODAS las keys? Nadie podrá entrar hasta que reanudes.')}</div>
  <form method="post" action="/sistema/ajustes">
  <div class="card glass"><h2>Anuncio en la app</h2><p class="mut small">Sale como aviso glass al abrir Nyxel.</p>
    <label class="chk"><input type="checkbox" name="n_on" value="1" ${n.on ? 'checked' : ''}> Mostrar anuncio</label>
    <div class="row"><div><label>Título</label><input name="n_title" maxlength="60" value="${esc(n.title)}"></div><div><label>Tipo</label><select name="n_level">${lv('info')}${lv('warn')}${lv('ok')}</select></div></div>
    <label>Mensaje</label><textarea name="n_body" rows="3" maxlength="400">${esc(n.body)}</textarea></div>
  <div class="card glass"><h2>Botón "Comprar key"</h2><label>Link de WhatsApp</label><input name="whatsapp" maxlength="200" placeholder="https://wa.me/52…" value="${esc(c.whatsapp)}"></div>
  <button class="btn">Guardar ajustes</button></form>
  <div class="card glass" style="margin-top:14px"><h2>Respaldos</h2><p class="mut small">Se hace uno solo cada día (keys, UDIDs y vendedores) y se guardan 15 días.</p>
    <div class="acts">${postBtn('/sistema/respaldo', {}, 'Hacer respaldo ahora', 'ghost')}<a class="btn sm ghost" href="/sistema/descargar?d=live">Descargar todo ahora (JSON)</a></div>
    ${backups.map(b => `<div class="meta"><span class="mono">${esc(b.name.slice(BKP.length))}</span><span>${b.metadata?.n ?? '?'} keys</span><a href="/sistema/descargar?d=${encodeURIComponent(b.name.slice(BKP.length))}">Descargar</a></div>`).join('') || '<p class="mut small">Todavía no hay respaldos.</p>'}</div>`;
  return page(env, me, '/sistema', 'Sistema', body, flashOf(url));
}

async function viewApiTokens(env, me, url, shown) {
  const toks = (await listAll(env, AP)).map(k => k.name);
  const vals = await getMany(env, toks);
  const vendors = await loadVendors(env);
  const items = toks.map((n, i) => ({ id: n.slice(AP.length), t: vals[i] })).filter(x => x.t && !x.t.revoked).sort((a, b) => b.t.created - a.t.created).map(({ id, t }) => `<div class="item glass"><div class="ihead"><b>${esc(t.name)}</b><span class="mut small mono">nxk_…${esc(t.tail || '')}</span></div>
    <div class="meta"><span>Permisos <b>${['create', 'check', 'pause'].filter(p => t.perms?.[p]).map(p => ({ create: 'crear', check: 'consultar', pause: 'pausar' }[p])).join(', ') || 'ninguno'}</b></span>${t.vendor ? `<span>Solo vendedor <b>${esc(t.vendor)}</b></span>` : '<span>Todas las keys</span>'}<span>Creado <b>${fmtDate(t.created)}</b></span><span>Último uso <b>${fmtDate(t.last)}</b></span></div>
    <div class="acts">${postBtn('/api-tokens', { a: 'revoke', id }, 'Revocar', 'bad', `¿Revocar el token ${t.name}? Lo que lo use dejará de funcionar.`)}</div></div>`).join('') || '<div class="empty">No hay tokens.</div>';
  const host = url.origin;
  const body = `${shown ? `<div class="card glass"><h2>Token creado</h2><p class="mut small">Cópialo ahora. <b>No se vuelve a mostrar.</b></p><div class="udid mono">${esc(shown)}</div><button class="btn" data-copy="${esc(shown)}">Copiar token</button></div>` : ''}
  <details class="card glass" ${shown ? '' : 'open'}><summary><b>Crear token</b></summary><form method="post" action="/api-tokens" style="margin-top:14px">${hidden({ a: 'create' })}
    <div class="row"><div><label>Nombre</label><input name="name" maxlength="40" required placeholder="Bot dispensador"></div><div><label>Limitar a un vendedor (opcional)</label><select name="vendor"><option value="">Todas las keys</option>${Object.keys(vendors).map(v => `<option value="${esc(v)}">${esc(v)}</option>`).join('')}</select></div></div>
    <label class="chk"><input type="checkbox" name="p_create" value="1" checked> Crear keys</label><label class="chk"><input type="checkbox" name="p_check" value="1" checked> Consultar keys</label><label class="chk"><input type="checkbox" name="p_pause" value="1"> Pausar / reanudar keys</label>
    <button class="btn">Crear token</button></form></details>
  ${items}
  <div class="card glass"><h2>Cómo usarla</h2><p class="mut small">Manda el token en el encabezado <code>Authorization: Bearer nxk_…</code>.</p>
<pre>Crear keys
POST ${esc(host)}/api/v1/keys
{"count": 1, "days": 7, "note": "cliente", "price": 150}
(usa "hours": 12 o "permanent": true si quieres)
→ {"success": true, "keys": ["NX-XXXX-XXXX"]}

Consultar una key
GET ${esc(host)}/api/v1/keys/NX-XXXX-XXXX
→ {"success": true, "data": {"state": "active", "remaining_seconds": …}}

Pausar / reanudar
POST ${esc(host)}/api/v1/keys/NX-XXXX-XXXX/pause
POST ${esc(host)}/api/v1/keys/NX-XXXX-XXXX/resume</pre></div>`;
  return page(env, me, '/api-tokens', 'API', body, flashOf(url));
}

async function viewPapelera(env, me, url) {
  const ks = (await listAll(env, TP)).map(k => k.name);
  const vals = await getMany(env, ks);
  const items = ks.map((n, i) => ({ key: n.slice(TP.length), r: vals[i] })).filter(x => x.r).sort((a, b) => (b.r.trashedAt || 0) - (a.r.trashedAt || 0)).map(({ key, r }) => `<div class="item glass" data-q="${esc((key + ' ' + (r.note || '') + ' ' + (r.vendor || '')).toUpperCase())}"><div class="ihead"><span class="mono">${esc(key)}</span><span class="mut small">Borrada ${fmtDate(r.trashedAt)}${r.trashedBy ? ' por ' + esc(r.trashedBy) : ''}</span></div>
    <div class="meta"><span>Plan <b>${planLabel(durSec(r))}</b></span>${r.vendor ? `<span>Vendedor <b>${esc(r.vendor)}</b></span>` : ''}${r.note ? `<span>Nota <b>${esc(r.note)}</b></span>` : ''}<span>Se borra sola <b>${fmtDate((r.trashedAt || 0) + 7 * DAY)}</b></span></div>
    <div class="acts">${postBtn('/papelera', { key, a: 'restore' }, 'Restaurar', 'ok')}${postBtn('/papelera', { key, a: 'purge' }, 'Borrar para siempre', 'bad', `¿Borrar ${key} para siempre?`)}</div></div>`).join('') || '<div class="empty">La papelera está vacía.</div>';
  return page(env, me, '/papelera', 'Papelera', `<p class="mut">Las keys borradas se quedan aquí 7 días.</p><input id="q" class="search" placeholder="Buscar…">${items}`, flashOf(url));
}

async function viewReportes(env, me, url) {
  const id = url.searchParams.get('id');
  if (id) {
    const r = await getJSON(env, REPP + id);
    if (!r) return back('/reportes', 'Ese reporte ya no existe', 1);
    return page(env, me, '/reportes', 'Reporte', `<div class="card glass"><div class="meta" style="margin:0 0 10px"><span>Key <b class="mono">${esc(r.key)}</b></span><span>UDID <b class="mono">${esc(r.udid)}</b></span>${r.model ? `<span>${esc(r.model)}</span>` : ''}<span>${fmtDate(r.ts)}</span></div>
      <button class="btn sm ghost" data-copy="${esc(r.text)}">Copiar</button> <a class="btn sm ghost" href="/reportes">Volver</a><pre>${esc(r.text)}</pre></div>`);
  }
  const ks = (await env.KEYS.list({ prefix: REPP, limit: 200 })).keys;
  const items = ks.map(k => `<a class="item glass" style="display:block;text-decoration:none" href="/reportes?id=${encodeURIComponent(k.name.slice(REPP.length))}"><div class="ihead"><span class="mono">${esc(k.metadata?.k || '')}</span><span class="mut small">${fmtDate(k.metadata?.t)}</span></div><div class="meta"><span>${k.metadata?.n || 0} caracteres</span></div></a>`).join('') || `<div class="empty">Todavía no llegan reportes. Los clientes los envían desde Cuenta → Logs.</div>`;
  return page(env, me, '/reportes', 'Reportes', `<p class="mut">Logs enviados desde la app. Se borran solos a los 30 días.</p>${items}`, flashOf(url));
}

async function viewActividad(env, me, url) {
  const ks = (await env.KEYS.list({ prefix: LOGP, limit: 200 })).keys;
  const vals = await getMany(env, ks.map(k => k.name));
  const L = { udid_nuevo: 'UDID nuevo', key_activada: 'Key activada', reporte: 'Reporte', admin: 'Panel', vendedor: 'Vendedor', api: 'API', sistema: 'Sistema' };
  const C = { udid_nuevo: 'pending', key_activada: 'active', sistema: 'soon' };
  const items = vals.filter(Boolean).map(v => `<div class="item glass"><div class="ihead"><span class="chip c-${C[v.type] || 'paused'}">${esc(L[v.type] || v.type)}</span><span class="mut small">${fmtDate(v.ts)}</span></div><div class="meta"><span class="mono">${esc(v.detail)}</span></div></div>`).join('') || `<div class="empty">Sin actividad todavía.</div>`;
  return page(env, me, '/actividad', 'Actividad', `<p class="mut">Últimos 15 días.</p>${items}`, flashOf(url));
}

function viewCuenta(env, me, url) {
  const body = `<form method="post" action="/cuenta" class="card glass narrow"><h2>Cambiar contraseña</h2>
    <label>Contraseña actual</label><input type="password" name="cur" required autocomplete="current-password">
    <div style="height:10px"></div><label>Nueva contraseña (mínimo 10)</label><input type="password" name="new1" minlength="10" required autocomplete="new-password">
    <div style="height:10px"></div><label>Repite la nueva</label><input type="password" name="new2" minlength="10" required autocomplete="new-password">
    <button class="btn wide">Cambiar</button></form>`;
  return page(env, me, '/cuenta', 'Cuenta', body, flashOf(url));
}

// ---------- Acciones ----------
async function form(req) { const f = await req.formData(); return k => String(f.get(k) ?? '').trim(); }

async function doKeysNew(req, env, me, url) {
  const g = await form(req);
  let count = Math.min(100, Math.max(1, parseInt(g('count'), 10) || 1));
  const unit = g('unit'), amount = Math.min(3650, Math.max(1, parseFloat(g('amount')) || 1));
  if (unit === 'perm' && !me.admin) return back('/keys', 'No puedes crear keys permanentes', 1);
  const secs = unit === 'perm' ? 0 : Math.round(amount * (unit === 'hours' ? 3600 : 86400));
  let vendor = me.admin ? clip(g('vendor'), 40) : me.user;
  if (!me.admin) {
    const v = await getJSON(env, VP + me.user);
    if (v.credits != null && v.credits < count) return back('/keys', v.credits ? `Solo te quedan ${v.credits} créditos` : 'Ya no tienes créditos. Pídele más al administrador.', 1);
    if (v.credits != null) { v.credits -= count; await putJSON(env, VP + me.user, v); me.vendor = v; }
  }
  const out = await createKeys(env, count, secs, { note: g('note'), vendor, trial: g('trial') === '1', price: g('price'), soldBy: me.admin ? (vendor || 'admin') : me.user });
  await ev(env, me.admin ? 'admin' : 'vendedor', `${me.user} creó ${count} key(s) · ${secs ? fmtDur(secs) : 'permanente'}`);
  url.searchParams.set('f', 'unused');
  return viewKeys(env, me, url, out);
}

async function doKeysAct(req, env, me) {
  const g = await form(req), key = normKey(g('key')), a = g('a'), f = g('f') || 'active';
  const ret = `/keys?f=${encodeURIComponent(f)}`;
  const rec = await getJSON(env, KP + key);
  if (!rec || (!me.admin && rec.vendor !== me.user)) return back(ret, 'Esa key no existe', 1);
  const t = now(), who = me.admin ? 'admin' : me.user, type = me.admin ? 'admin' : 'vendedor';
  if (a === 'delete') {
    await putJSON(env, TP + key, { ...rec, trashedAt: t, trashedBy: who }, { expirationTtl: 7 * 86400 });
    await env.KEYS.delete(KP + key);
    await ev(env, type, `${who} mandó ${key} a la papelera`);
    return back(ret, `Key ${key} enviada a la papelera`);
  }
  let msg;
  if (a === 'pause') { setKeyPaused(rec, true, t); msg = 'pausada: su tiempo está congelado'; }
  else if (a === 'resume') { setKeyPaused(rec, false, t); msg = 'reanudada'; }
  else if (a === 'reset') { rec.udid = ''; rec.hwid = ''; msg = 'liberada: se puede usar en otro iPhone'; }
  else if (a === 'add' && me.admin) {
    const days = parseFloat(g('days'));
    if (!isFinite(days) || !days) return back(ret, 'Pon cuántos días sumar', 1);
    const cur = durSec(rec);
    if (!cur) return back(ret, 'Es permanente, no necesita tiempo', 1);
    rec.durationSeconds = Math.max(3600, cur + Math.round(days * 86400));
    rec.days = Math.floor(rec.durationSeconds / 86400);
    const ctx = await loadCtx(env);
    msg = `ahora tiene ${fmtDur(remainingSec(rec, ctx))}`;
  } else return back(ret, 'Acción no válida', 1);
  await putJSON(env, KP + key, rec);
  await ev(env, type, `${who}: ${key} ${msg}`);
  return back(ret, `Key ${key} ${msg}`);
}

async function doMisKeys(req, env, me) {
  const g = await form(req), a = g('a'), t = now();
  const v = await getJSON(env, VP + me.user);
  if (a === 'pause') { if (!v.paused) { v.paused = true; v.pausedBy = 'self'; startFreeze(v, 'vend', t); } }
  else if (a === 'resume') {
    if (v.paused && v.pausedBy === 'admin') return back('/', 'El administrador pausó tus keys; solo él puede reanudarlas', 1);
    v.paused = false; delete v.pausedBy; endFreeze(v, 'vend', t);
  } else return back('/', 'Acción no válida', 1);
  await putJSON(env, VP + me.user, v);
  await ev(env, 'vendedor', `${me.user} ${a === 'pause' ? 'pausó' : 'reanudó'} todas sus keys`);
  return back('/', a === 'pause' ? 'Tus keys quedaron pausadas y su tiempo congelado' : 'Tus keys se reanudaron');
}

async function doUdidsAct(req, env) {
  const g = await form(req), a = g('a'), f = g('f') || 'pending', udid = normUdid(g('udid'));
  const ret = `/udids?f=${encodeURIComponent(f)}`;
  if (!RE_UDID.test(udid)) return back(ret, 'UDID no válido', 1);
  let u = await getJSON(env, UP + udid);
  if (a === 'delete') { await env.KEYS.delete(UP + udid); await ev(env, 'admin', `Borró UDID ${udid}`); return back(ret, 'UDID borrado'); }
  if (a === 'add') { u = u || { created: now(), lastSeen: 0 }; u.note = clip(g('note'), 80) || u.note || ''; u.status = 'approved'; }
  else if (!u) return back(ret, 'Ese UDID no existe', 1);
  else if (a === 'approve') u.status = 'approved';
  else if (a === 'reject') u.status = 'rejected';
  else return back(ret, 'Acción no válida', 1);
  u.decidedAt = now();
  await putUdid(env, udid, u);
  const msg = u.status === 'approved' ? 'aprobado' : 'rechazado';
  await ev(env, 'admin', `UDID ${udid} ${msg}`);
  return back(ret, `UDID ${msg}`);
}

async function doVendedores(req, env) {
  const g = await form(req), a = g('a'), t = now();
  const user = a === 'create' ? g('u').toLowerCase() : g('u');
  if (!user || user.length > 40) return back('/vendedores', 'Vendedor no válido', 1);
  let v = await getJSON(env, VP + user);
  if (a === 'create') {
    if (!RE_USER.test(user) || user === 'admin') return back('/vendedores', 'Usuario no válido: 3 a 20 letras minúsculas, números o _', 1);
    if (v?.hash) return back('/vendedores', 'Ese usuario ya existe', 1);
    if (g('pw').length < 8) return back('/vendedores', 'La contraseña debe tener mínimo 8 caracteres', 1);
    const salt = rand(12), cr = g('credits');
    v = { ...(v || {}), user, name: clip(g('name'), 40) || user, salt, hash: await pwHash(env, salt, g('pw')), active: true, credits: cr === '' ? null : Math.max(0, parseInt(cr, 10) || 0), created: t, paused: v?.paused || false, freezes: v?.freezes || [] };
    await putJSON(env, VP + user, v);
    await ev(env, 'admin', `Creó vendedor ${user}`);
    return back('/vendedores', `Vendedor ${user} creado. Entra con su usuario en esta misma página.`);
  }
  v = v || { user, name: user, active: false, freezes: [], paused: false, created: t };
  let msg;
  if (a === 'pause') { if (!v.paused) { v.paused = true; v.pausedBy = 'admin'; startFreeze(v, 'vend', t); } msg = 'keys pausadas'; }
  else if (a === 'resume') { v.paused = false; delete v.pausedBy; endFreeze(v, 'vend', t); msg = 'keys reanudadas'; }
  else if (a === 'credits' && v.hash) { const n = parseInt(g('n'), 10); if (!n) return back('/vendedores', 'Pon cuántos créditos sumar o restar', 1); v.credits = Math.max(0, (v.credits ?? 0) + n); msg = `ahora tiene ${v.credits} créditos`; }
  else if (a === 'unlimited' && v.hash) { v.credits = null; msg = 'créditos ilimitados'; }
  else if (a === 'disable' && v.hash) { v.active = false; msg = 'sin acceso al panel'; }
  else if (a === 'enable' && v.hash) { v.active = true; msg = 'con acceso al panel'; }
  else if (a === 'password' && v.hash) { if (g('pw').length < 8) return back('/vendedores', 'Mínimo 8 caracteres', 1); v.salt = rand(12); v.hash = await pwHash(env, v.salt, g('pw')); msg = 'contraseña cambiada'; }
  else return back('/vendedores', 'Acción no válida', 1);
  await putJSON(env, VP + user, v);
  await ev(env, 'admin', `Vendedor ${user}: ${msg}`);
  return back('/vendedores', `${user}: ${msg}`);
}

async function doSistemaEstado(req, env) {
  const g = await form(req), a = g('a'), c = await getCfg(env), t = now();
  let msg;
  if (a === 'mant_on') { c.maintenance = { on: true, msg: clip(g('msg'), 160) }; startFreeze(c, 'mant', t); msg = 'Mantenimiento activado: el tiempo de las keys está congelado'; }
  else if (a === 'mant_off') { c.maintenance.on = false; endFreeze(c, 'mant', t); msg = 'Mantenimiento quitado: cada key recuperó el tiempo que estuvo congelada'; }
  else if (a === 'all_on') { c.pauseAll = { on: true }; startFreeze(c, 'all', t); msg = 'Todas las keys pausadas'; }
  else if (a === 'all_off') { c.pauseAll = { on: false }; endFreeze(c, 'all', t); msg = 'Todas las keys reanudadas con su tiempo completo'; }
  else return back('/sistema', 'Acción no válida', 1);
  await putCfg(env, c);
  await ev(env, 'sistema', msg);
  return back('/sistema', msg);
}

async function doSistemaAjustes(req, env) {
  const g = await form(req), c = await getCfg(env);
  const prev = c.notice || {};
  const notice = { on: g('n_on') === '1', title: clip(g('n_title'), 60), body: clip(g('n_body'), 400), level: ['info', 'warn', 'ok'].includes(g('n_level')) ? g('n_level') : 'info' };
  notice.id = (prev.title === notice.title && prev.body === notice.body && prev.id) ? prev.id : rand(6);
  const wa = g('whatsapp');
  if (wa && !/^https:\/\/(wa\.me|api\.whatsapp\.com|chat\.whatsapp\.com)\//.test(wa)) return back('/sistema', 'El link de WhatsApp debe empezar con https://wa.me/', 1);
  c.notice = notice; c.whatsapp = wa;
  await putCfg(env, c);
  await ev(env, 'admin', `Ajustes guardados · anuncio ${notice.on ? 'activo' : 'apagado'}`);
  return back('/sistema', 'Guardado');
}

async function doBackup(env) {
  const grab = async prefix => { const names = (await listAll(env, prefix)).map(k => k.name); const vals = await getMany(env, names); return names.map((n, i) => vals[i] ? { k: n, v: vals[i] } : null).filter(Boolean); };
  const data = { at: now(), keys: await grab(KP), udids: await grab(UP), vendors: await grab(VP) };
  const d = new Date().toISOString().slice(0, 10);
  await putJSON(env, BKP + d, data, { expirationTtl: 15 * 86400, metadata: { n: data.keys.length, at: data.at } });
  return data;
}
async function doDescargar(env, url) {
  const d = url.searchParams.get('d') || 'live';
  let data;
  if (d === 'live') data = await doBackup(env);
  else { if (!/^\d{4}-\d{2}-\d{2}$/.test(d)) return back('/sistema', 'Fecha no válida', 1); data = await getJSON(env, BKP + d); }
  if (!data) return back('/sistema', 'Ese respaldo ya no existe', 1);
  return new Response(JSON.stringify(data), { headers: { 'content-type': 'application/json', 'content-disposition': `attachment; filename="nyxel-respaldo-${d === 'live' ? new Date().toISOString().slice(0, 10) : d}.json"`, 'cache-control': 'no-store' } });
}

async function doApiTokens(req, env, me, url) {
  const g = await form(req), a = g('a');
  if (a === 'revoke') {
    const id = g('id');
    if (!/^[0-9a-f]{64}$/.test(id)) return back('/api-tokens', 'Token no válido', 1);
    const t = await getJSON(env, AP + id);
    if (!t) return back('/api-tokens', 'Ese token no existe', 1);
    await env.KEYS.delete(AP + id);
    await ev(env, 'admin', `Revocó token API ${t.name}`);
    return back('/api-tokens', `Token ${t.name} revocado`);
  }
  if (a === 'create') {
    const name = clip(g('name'), 40);
    if (!name) return back('/api-tokens', 'Ponle nombre', 1);
    const vendor = g('vendor');
    if (vendor && !await env.KEYS.get(VP + vendor)) return back('/api-tokens', 'Ese vendedor no existe', 1);
    const raw = 'nxk_' + b64url(crypto.getRandomValues(new Uint8Array(30)));
    const perms = { create: g('p_create') === '1', check: g('p_check') === '1', pause: g('p_pause') === '1' };
    await putJSON(env, AP + await sha256hex(raw), { name, perms, vendor, created: now(), last: 0, tail: raw.slice(-4) });
    await ev(env, 'admin', `Creó token API ${name}`);
    return viewApiTokens(env, me, url, raw);
  }
  return back('/api-tokens', 'Acción no válida', 1);
}

async function doPapelera(req, env) {
  const g = await form(req), key = normKey(g('key')), a = g('a');
  const r = await getJSON(env, TP + key);
  if (!r) return back('/papelera', 'Esa key ya no está en la papelera', 1);
  if (a === 'restore') {
    if (await env.KEYS.get(KP + key)) return back('/papelera', 'Ya existe una key con ese nombre', 1);
    delete r.trashedAt; delete r.trashedBy;
    await putJSON(env, KP + key, r);
    await env.KEYS.delete(TP + key);
    await ev(env, 'admin', `Restauró ${key}`);
    return back('/papelera', `Key ${key} restaurada`);
  }
  if (a === 'purge') { await env.KEYS.delete(TP + key); await ev(env, 'admin', `Borró para siempre ${key}`); return back('/papelera', `Key ${key} borrada para siempre`); }
  return back('/papelera', 'Acción no válida', 1);
}

async function doCuenta(req, env, me) {
  const g = await form(req);
  if (g('new1').length < 10) return back('/cuenta', 'La nueva debe tener mínimo 10 caracteres', 1);
  if (g('new1') !== g('new2')) return back('/cuenta', 'Las contraseñas nuevas no coinciden', 1);
  const salt = rand(12), hash = await pwHash(env, salt, g('new1'));
  if (me.admin) {
    if (!await checkAdminPw(env, g('cur'))) return back('/cuenta', 'La contraseña actual no es correcta', 1);
    await putJSON(env, APW, { salt, hash, at: now() });
  } else {
    const v = await getJSON(env, VP + me.user);
    if ((await pwHash(env, v.salt, g('cur'))) !== v.hash) return back('/cuenta', 'La contraseña actual no es correcta', 1);
    v.salt = salt; v.hash = hash;
    await putJSON(env, VP + me.user, v);
  }
  await ev(env, me.admin ? 'admin' : 'vendedor', `${me.user} cambió su contraseña`);
  return back('/cuenta', 'Contraseña cambiada');
}

async function doLogin(req, env) {
  const ip = req.headers.get('cf-connecting-ip') || '0';
  if (!await hit(env, 'a:' + ip, 8, 900)) return loginPage('Demasiados intentos. Espera 15 minutos.');
  const g = await form(req), user = (g('user') || 'admin').toLowerCase(), pw = g('password');
  let ok = false;
  if (user === 'admin') ok = await checkAdminPw(env, pw);
  else if (RE_USER.test(user)) {
    const v = await getJSON(env, VP + user);
    ok = !!(v && v.active && v.hash && (await pwHash(env, v.salt, pw)) === v.hash);
  }
  if (!ok) return loginPage('Usuario o contraseña incorrectos');
  await env.KEYS.delete(RLP + 'a:' + ip);
  return redirect('/', { 'set-cookie': cookie(await makeSession(env, user), 12 * 3600) });
}

// ---------- Router ----------
const CORS = { 'access-control-allow-origin': '*', 'access-control-allow-methods': 'GET,POST,OPTIONS', 'access-control-allow-headers': 'content-type,authorization' };
const ADMIN_ONLY = ['/udids', '/vendedores', '/ventas', '/sistema', '/api-tokens', '/papelera', '/reportes', '/actividad'];

export default {
  async fetch(req, env, ctxw) {
    const url = new URL(req.url), p = url.pathname, m = req.method;
    try {
      if (p.startsWith('/api/')) {
        if (m === 'OPTIONS') return new Response(null, { headers: CORS });
        let r;
        if (p === '/api/v1/login' && m === 'POST') r = await apiLogin(req, env, ctxw);
        else if (p === '/api/v1/logs' && m === 'POST') r = await apiLogs(req, env);
        else if (p === '/api/v1/config' && m === 'GET') r = await apiConfig(env);
        else if (p === '/api/v1/keys' || p.startsWith('/api/v1/keys/')) r = await apiKeys(req, env, p);
        else if (p === '/api/health') r = json({ ok: true, ts: now() });
        else r = fail('NOT_FOUND', 'Ruta no encontrada', 404);
        for (const [k, v] of Object.entries(CORS)) r.headers.set(k, v);
        return r;
      }
      if (p === '/udid' && m === 'GET') return udidLanding();
      if (p === '/udid/profile' && m === 'GET') return udidProfile(url.origin);
      if (p === '/udid/cb' && m === 'POST') return udidCallback(req, url.origin);
      if (p === '/udid/ok' && m === 'GET') return udidOk(url);

      if (!env.SESSION_SECRET) return html('Falta configurar SESSION_SECRET.', 500);
      if (m === 'POST') {
        const o = req.headers.get('origin'), site = req.headers.get('sec-fetch-site');
        const same = o === url.origin || ((!o || o === 'null') && (!site || site === 'same-origin'));
        if (!same) return html('Origen no permitido', 403);
      }
      if (p === '/login') return m === 'POST' ? doLogin(req, env) : loginPage();
      if (p === '/logout') return redirect('/login', { 'set-cookie': cookie('', 0) });
      const me = await getUser(req, env);
      if (!me) return m === 'GET' ? redirect('/login') : html('Sesión vencida. Vuelve a entrar.', 401);
      if (!me.admin && ADMIN_ONLY.some(x => p === x || p.startsWith(x + '/'))) return redirect('/');

      if (m === 'GET') {
        if (p === '/') return viewResumen(env, me, url);
        if (p === '/keys') return viewKeys(env, me, url);
        if (p === '/cuenta') return viewCuenta(env, me, url);
        if (p === '/udids') return viewUdids(env, me, url);
        if (p === '/vendedores') return viewVendedores(env, me, url);
        if (p === '/ventas') return viewVentas(env, me, url);
        if (p === '/sistema') return viewSistema(env, me, url);
        if (p === '/sistema/descargar') return doDescargar(env, url);
        if (p === '/api-tokens') return viewApiTokens(env, me, url);
        if (p === '/papelera') return viewPapelera(env, me, url);
        if (p === '/reportes') return viewReportes(env, me, url);
        if (p === '/actividad') return viewActividad(env, me, url);
      } else if (m === 'POST') {
        if (p === '/keys/new') return doKeysNew(req, env, me, url);
        if (p === '/keys/act') return doKeysAct(req, env, me);
        if (p === '/mis-keys' && !me.admin) return doMisKeys(req, env, me);
        if (p === '/cuenta') return doCuenta(req, env, me);
        if (p === '/udids/act') return doUdidsAct(req, env);
        if (p === '/vendedores/act') return doVendedores(req, env);
        if (p === '/sistema/estado') return doSistemaEstado(req, env);
        if (p === '/sistema/ajustes') return doSistemaAjustes(req, env);
        if (p === '/sistema/respaldo') { const d = await doBackup(env); return back('/sistema', `Respaldo hecho: ${d.keys.length} keys`); }
        if (p === '/api-tokens') return doApiTokens(req, env, me, url);
        if (p === '/papelera') return doPapelera(req, env);
      }
      return html(shell('No encontrado', `<div class="center"><div class="card glass narrow">${brand()}<p>Página no encontrada.</p><a class="btn" href="/">Ir al panel</a></div></div>`), 404);
    } catch (e) {
      console.error(e);
      return p.startsWith('/api/') ? fail('SERVER_ERROR', 'Error del servidor', 500) : html('Error del servidor', 500);
    }
  },
  async scheduled(event, env, ctxw) {
    ctxw.waitUntil(doBackup(env));
  }
};
