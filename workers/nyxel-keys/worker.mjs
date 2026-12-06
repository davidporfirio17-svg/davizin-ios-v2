// Nyxel · servidor de licencias (key + UDID aprobado) y panel de administración.
const KP = 'dz_key:', UP = 'udid:', CFG = 'cfg:app', LOGP = 'log:', REPP = 'rep:', RLP = 'rl:';
const ALPH = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const enc = new TextEncoder();
const MAXTS = 9999999999999;

const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const clip = (s, n) => String(s ?? '').slice(0, n);
const now = () => Date.now();
const json = (o, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' } });
const fail = (code, message, s = 403, extra = {}) => json({ success: false, error_code: code, message, ...extra }, s);
const redirect = (loc, headers = {}) => new Response(null, { status: 303, headers: { location: loc, ...headers } });
const rev = () => String(MAXTS - now()).padStart(13, '0') + ':' + rand(4);

function rand(n) {
  const b = crypto.getRandomValues(new Uint8Array(n));
  let s = '';
  for (const x of b) s += ALPH[x % ALPH.length];
  return s;
}
const newKey = () => `NX-${rand(4)}-${rand(4)}`;

const durSec = r => r.durationSeconds || (r.days || 0) * 86400;
function expiresAt(r) { const d = durSec(r); return r.activated && d ? r.activated + d * 1000 : null; }
function keyState(r, t = now()) {
  const e = expiresAt(r);
  if (e && e <= t) return 'expired';
  if (r.paused) return 'paused';
  return r.activated ? 'active' : 'unused';
}
function remainingSec(r, t = now()) {
  const d = durSec(r);
  if (!d) return null;
  if (!r.activated) return d;
  return Math.max(0, Math.floor((r.activated + d * 1000 - t) / 1000));
}
function fmtDur(sec) {
  if (sec == null) return '∞';
  if (sec <= 0) return '0m';
  const d = Math.floor(sec / 86400), h = Math.floor(sec % 86400 / 3600), m = Math.floor(sec % 3600 / 60);
  return d ? `${d}d ${h}h` : h ? `${h}h ${m}m` : `${m}m`;
}
function planLabel(sec) {
  if (!sec) return 'Permanente';
  const d = sec / 86400;
  if (d < 1) return `${Math.round(sec / 3600)} horas`;
  if (d <= 1) return 'Día';
  if (d <= 7) return 'Semana';
  if (d <= 15) return 'Quincena';
  if (d <= 31) return 'Mes';
  return `${Math.round(d)} días`;
}
const fmtDate = ms => ms ? new Date(ms).toLocaleString('es-MX', { timeZone: 'America/Mexico_City', dateStyle: 'short', timeStyle: 'short' }) : '—';
const mask = k => k.length > 6 ? k.slice(0, 3) + '•'.repeat(Math.max(3, k.length - 7)) + k.slice(-4) : k;

async function getJSON(env, k) { const v = await env.KEYS.get(k); if (!v) return null; try { return JSON.parse(v); } catch { return null; } }
async function getCfg(env) { return (await getJSON(env, CFG)) || { whatsapp: '', notice: { on: false }, maintenance: { on: false } }; }
async function putUdid(env, udid, u) {
  await env.KEYS.put(UP + udid, JSON.stringify(u), { metadata: { s: u.status, k: u.key || '', m: clip(u.model, 30), c: u.created, l: u.lastSeen || 0 } });
}
async function ev(env, type, detail) {
  await env.KEYS.put(LOGP + rev(), JSON.stringify({ type, detail: clip(detail, 300), ts: now() }), { expirationTtl: 15 * 86400 });
}
async function hit(env, id, limit, win) {
  const k = RLP + id, c = parseInt(await env.KEYS.get(k) || '0', 10) + 1;
  if (c > limit) return false;
  await env.KEYS.put(k, String(c), { expirationTtl: win });
  return true;
}
async function listAll(env, prefix, max = 5000) {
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
function noticeOf(cfg) {
  const n = cfg.notice || {};
  return n.on ? { id: n.id, title: n.title || '', body: n.body || '', level: n.level || 'info' } : null;
}

// ---------- API de la app ----------
async function apiLogin(req, env) {
  const ip = req.headers.get('cf-connecting-ip') || '0';
  let b; try { b = await req.json(); } catch { return fail('BAD_REQUEST', 'Solicitud inválida', 400); }
  const key = String(b.key || '').trim().toUpperCase();
  const udid = String(b.udid || '').trim().toUpperCase();
  if (!/^[A-Z0-9-]{4,40}$/.test(key)) return fail('KEY_INVALID', 'Key no válida', 400);
  if (!/^[0-9A-F-]{24,40}$/.test(udid)) return fail('UDID_INVALID', 'UDID no válido', 400);
  const cfg = await getCfg(env);
  if (cfg.maintenance?.on) return fail('MAINTENANCE', cfg.maintenance.msg || 'Servidor en mantenimiento. Intenta más tarde.', 503);

  const rec = await getJSON(env, KP + key);
  if (!rec) {
    if (!await hit(env, 'k:' + ip, 30, 600)) return fail('RATE_LIMIT', 'Demasiados intentos. Espera unos minutos.', 429);
    return fail('KEY_NOT_FOUND', 'Key no válida', 404);
  }
  const st = keyState(rec);
  if (st === 'expired') return fail('KEY_EXPIRED', 'Tu key ya venció');
  if (rec.paused) return fail('KEY_PAUSED', 'Key pausada. Contacta a soporte.');
  if (rec.udid && rec.udid !== udid && !rec.unlimitedDevices) return fail('KEY_OTHER_DEVICE', 'Esta key ya está vinculada a otro dispositivo');

  const t = now();
  const info = { model: clip(b.model, 40), ios: clip(b.ios, 20), build: clip(b.build, 20) };
  let u = await getJSON(env, UP + udid);
  if (!u) {
    u = { status: 'pending', created: t, lastSeen: t, key, ...info };
    await putUdid(env, udid, u);
    await ev(env, 'udid_nuevo', `${udid} · ${key} · ${info.model}`);
    return fail('UDID_PENDING', 'Tu dispositivo está pendiente de aprobación', 403, { udid_status: 'pending' });
  }
  if (u.status !== 'approved') {
    if (t - (u.lastSeen || 0) > 60000) { u.lastSeen = t; u.key = key; Object.assign(u, info); await putUdid(env, udid, u); }
    return u.status === 'rejected'
      ? fail('UDID_REJECTED', 'Tu dispositivo no fue aprobado', 403, { udid_status: 'rejected' })
      : fail('UDID_PENDING', 'Tu dispositivo está pendiente de aprobación', 403, { udid_status: 'pending' });
  }

  const first = !rec.activated;
  if (first) rec.activated = t;
  if (!rec.udid) rec.udid = udid;
  rec.uses = (rec.uses || 0) + 1;
  rec.lastSeen = t;
  rec.device = { ...(rec.device || {}), ...info };
  await env.KEYS.put(KP + key, JSON.stringify(rec));
  u.lastSeen = t; u.key = key; Object.assign(u, info);
  await putUdid(env, udid, u);
  if (first) await ev(env, 'key_activada', `${key} · ${udid}`);

  const d = durSec(rec), exp = expiresAt(rec);
  return json({
    success: true, message: 'ok',
    data: {
      key_masked: mask(key), plan: planLabel(d), trial: !!rec.trial,
      activated_at: rec.activated, duration_seconds: d || null, expires_at: exp,
      remaining_seconds: remainingSec(rec, t), udid_status: 'approved',
      notice: noticeOf(cfg), whatsapp: cfg.whatsapp || ''
    }
  });
}

async function apiLogs(req, env) {
  let b; try { b = await req.json(); } catch { return fail('BAD_REQUEST', 'Solicitud inválida', 400); }
  const key = String(b.key || '').trim().toUpperCase(), udid = String(b.udid || '').trim().toUpperCase();
  const text = clip(b.text, 20000);
  if (!text) return fail('EMPTY', 'Sin logs', 400);
  const rec = await getJSON(env, KP + key), u = await getJSON(env, UP + udid);
  if (!rec || !u || u.status !== 'approved') return fail('UNAUTHORIZED', 'No autorizado', 401);
  const ip = req.headers.get('cf-connecting-ip') || '0';
  if (!await hit(env, 'l:' + ip, 10, 3600)) return fail('RATE_LIMIT', 'Ya enviaste varios reportes. Intenta más tarde.', 429);
  await env.KEYS.put(REPP + rev(), JSON.stringify({ key, udid, text, ts: now(), model: u.model || '' }),
    { expirationTtl: 30 * 86400, metadata: { k: key, u: udid, n: text.length, t: now() } });
  await ev(env, 'reporte', `${key} · ${text.length} caracteres`);
  return json({ success: true, message: 'Reporte enviado' });
}

async function apiConfig(env) {
  const cfg = await getCfg(env);
  return json({ success: true, data: { notice: noticeOf(cfg), whatsapp: cfg.whatsapp || '', maintenance: cfg.maintenance?.on ? (cfg.maintenance.msg || 'Mantenimiento') : null } });
}

// ---------- Obtener UDID (perfil de iOS) ----------
function udidProfile(origin) {
  const uuid = crypto.randomUUID().toUpperCase();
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
<key>PayloadUUID</key><string>${uuid}</string>
<key>PayloadVersion</key><integer>1</integer>
<key>PayloadType</key><string>Profile Service</string>
</dict></plist>`;
  return new Response(body, { headers: { 'content-type': 'application/x-apple-aspen-config', 'content-disposition': 'attachment; filename="nyxel-udid.mobileconfig"' } });
}
async function udidCallback(req, origin) {
  const buf = new Uint8Array(await req.arrayBuffer());
  let s = ''; for (let i = 0; i < buf.length; i++) s += String.fromCharCode(buf[i]);
  const pick = k => (s.match(new RegExp(`<key>${k}</key>\\s*<string>([^<]{1,64})</string>`)) || [])[1] || '';
  const udid = pick('UDID').toUpperCase().replace(/[^0-9A-F-]/g, '');
  const q = new URLSearchParams({ u: udid, p: pick('PRODUCT'), v: pick('VERSION') });
  return new Response(null, { status: 301, headers: { location: `${origin}/udid/ok?${q}` } });
}
function udidOk(url) {
  const u = (url.searchParams.get('u') || '').toUpperCase().replace(/[^0-9A-F-]/g, '');
  const p = url.searchParams.get('p') || '', v = url.searchParams.get('v') || '';
  const inner = u ? `
    <p class="mut">Tu UDID</p>
    <div class="udid mono" id="u">${esc(u)}</div>
    <p class="mut small">${esc(p)} ${v ? '· iOS ' + esc(v) : ''}</p>
    <button class="btn wide" onclick="navigator.clipboard.writeText('${esc(u)}').then(()=>{this.textContent='Copiado ✓'})">Copiar UDID</button>
    <a class="btn ghost wide" href="nyxelext://udid?value=${encodeURIComponent(u)}">Abrir Nyxel</a>
    <p class="mut small">Pégalo en Nyxel en el paso <b>UDID</b>. Ya puedes borrar el perfil en Ajustes → General → VPN y gestión de dispositivos.</p>`
    : `<p>No se pudo leer el UDID. Vuelve a intentarlo desde Safari.</p><a class="btn wide" href="/udid">Reintentar</a>`;
  return html(shell('Tu UDID', `<div class="center"><div class="card glass narrow">${brand()}${inner}</div></div>`));
}
function udidLanding() {
  return html(shell('Obtener UDID', `<div class="center"><div class="card glass narrow">${brand()}
    <h2>Obtener UDID</h2>
    <p class="mut">Abre esta página en <b>Safari</b> desde el iPhone donde usarás Nyxel.</p>
    <ol class="steps"><li>Toca <b>Descargar perfil</b> y acepta.</li><li>Ve a <b>Ajustes → Perfil descargado → Instalar</b>.</li><li>Te regresa aquí con tu UDID listo para copiar.</li></ol>
    <a class="btn wide" href="/udid/profile">Descargar perfil</a></div></div>`));
}

// ---------- Sesión de admin ----------
async function hmac(secret, msg) {
  const k = await crypto.subtle.importKey('raw', enc.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  const sig = new Uint8Array(await crypto.subtle.sign('HMAC', k, enc.encode(msg)));
  return btoa(String.fromCharCode(...sig)).replace(/[+/=]/g, c => ({ '+': '-', '/': '_', '=': '' }[c]));
}
async function makeSession(env) { const exp = now() + 12 * 3600e3; return `${exp}.${await hmac(env.SESSION_SECRET, 'nx' + exp)}`; }
async function isAdmin(req, env) {
  const m = (req.headers.get('cookie') || '').match(/(?:^|;\s*)nx_s=([^;]+)/);
  if (!m) return false;
  const [exp, sig] = m[1].split('.');
  if (!exp || !sig || +exp < now()) return false;
  return sig === await hmac(env.SESSION_SECRET, 'nx' + exp);
}
const cookie = (v, age) => `nx_s=${v}; Path=/; HttpOnly; Secure; SameSite=Strict; Max-Age=${age}`;

// ---------- Vistas ----------
const html = (b, s = 200, h = {}) => new Response(b, { status: s, headers: { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store', 'x-frame-options': 'DENY', 'referrer-policy': 'same-origin', ...h } });
const brand = () => `<div class="brand"><span class="logo">N</span><span>NYXEL</span><span class="tag">STUDIO</span></div>`;
const CSS = `
:root{--bg:#050507;--card:rgba(255,255,255,.045);--line:rgba(255,255,255,.09);--txt:#f4f4f6;--mut:#8d8d98;--ok:#34d399;--warn:#fbbf24;--bad:#f87171;--off:#9ca3af}
*{box-sizing:border-box}html,body{margin:0}body{background:radial-gradient(1200px 600px at 80% -10%,#1b1b22 0,transparent 60%),radial-gradient(900px 500px at -10% 110%,#15151b 0,transparent 55%),var(--bg);color:var(--txt);font:15px/1.45 -apple-system,BlinkMacSystemFont,"SF Pro Text",Inter,system-ui,sans-serif;min-height:100vh;-webkit-font-smoothing:antialiased}
a{color:inherit}.mono{font-family:ui-monospace,"SF Mono",Menlo,monospace}.mut{color:var(--mut)}.small{font-size:12.5px}
.glass{background:linear-gradient(180deg,rgba(255,255,255,.07),rgba(255,255,255,.025));border:1px solid var(--line);box-shadow:inset 0 1px 0 rgba(255,255,255,.08),0 20px 50px rgba(0,0,0,.45);backdrop-filter:blur(22px);-webkit-backdrop-filter:blur(22px)}
.card{border-radius:20px;padding:18px;margin:0 0 14px}.narrow{max-width:420px;width:100%}.center{min-height:100vh;display:grid;place-items:center;padding:20px}
.brand{display:flex;align-items:center;gap:9px;font-weight:800;letter-spacing:.14em;margin-bottom:14px}.logo{width:30px;height:30px;border-radius:10px;display:grid;place-items:center;background:linear-gradient(145deg,#fff,#8a8a94);color:#000;font-weight:900;letter-spacing:0}.tag{font-size:10px;padding:2px 7px;border:1px solid var(--line);border-radius:99px;color:var(--mut)}
header{position:sticky;top:0;z-index:5;padding:12px 16px 0;background:linear-gradient(180deg,rgba(5,5,7,.96),rgba(5,5,7,.75));backdrop-filter:blur(14px);-webkit-backdrop-filter:blur(14px);border-bottom:1px solid var(--line)}
.hrow{display:flex;justify-content:space-between;align-items:center}.hrow .brand{margin:0}
nav{display:flex;gap:6px;overflow-x:auto;padding:12px 0;scrollbar-width:none}nav::-webkit-scrollbar{display:none}
nav a{white-space:nowrap;text-decoration:none;padding:7px 13px;border-radius:99px;color:var(--mut);border:1px solid transparent;font-size:14px}nav a.on{color:#000;background:#fff;font-weight:600}nav a:not(.on):hover{border-color:var(--line);color:var(--txt)}
.badge{display:inline-block;min-width:18px;padding:0 6px;margin-left:4px;border-radius:99px;background:var(--warn);color:#000;font-size:11px;font-weight:700;text-align:center}
main{max-width:980px;margin:0 auto;padding:18px 16px 60px}h1{font-size:24px;margin:4px 0 16px;letter-spacing:-.02em}h2{font-size:17px;margin:0 0 12px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;margin-bottom:14px}.stat{border-radius:18px;padding:16px}.stat b{display:block;font-size:28px;letter-spacing:-.02em}.stat span{color:var(--mut);font-size:13px}
.btn{display:inline-flex;align-items:center;justify-content:center;gap:6px;padding:10px 16px;border-radius:12px;border:0;background:#fff;color:#000;font:600 14px/1 inherit;text-decoration:none;cursor:pointer}.btn.ghost{background:transparent;color:var(--txt);border:1px solid var(--line)}.btn.sm{padding:7px 11px;font-size:13px;border-radius:10px}.btn.bad{background:transparent;color:var(--bad);border:1px solid rgba(248,113,113,.35)}.btn.ok{background:var(--ok);color:#000}.wide{width:100%;margin-top:10px}
input,select,textarea{width:100%;background:rgba(255,255,255,.04);border:1px solid var(--line);color:var(--txt);border-radius:12px;padding:11px 12px;font:inherit;outline:none}input:focus,textarea:focus,select:focus{border-color:rgba(255,255,255,.35)}label{display:block;font-size:12.5px;color:var(--mut);margin:0 0 6px}
.row{display:grid;gap:10px;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));margin-bottom:12px}.chk{display:flex;align-items:center;gap:8px;color:var(--txt)}.chk input{width:auto}
.chip{display:inline-block;padding:3px 9px;border-radius:99px;font-size:11.5px;font-weight:700;letter-spacing:.04em}.c-active{background:rgba(52,211,153,.14);color:var(--ok)}.c-unused{background:rgba(251,191,36,.14);color:var(--warn)}.c-expired{background:rgba(248,113,113,.14);color:var(--bad)}.c-paused{background:rgba(156,163,175,.16);color:var(--off)}.c-pending{background:rgba(251,191,36,.14);color:var(--warn)}.c-approved{background:rgba(52,211,153,.14);color:var(--ok)}.c-rejected{background:rgba(248,113,113,.14);color:var(--bad)}
.tabs{display:flex;gap:6px;flex-wrap:wrap;margin:0 0 12px}.tabs a{text-decoration:none;font-size:13px;padding:6px 11px;border-radius:99px;border:1px solid var(--line);color:var(--mut)}.tabs a.on{color:var(--txt);border-color:rgba(255,255,255,.4)}
.item{border-radius:16px;padding:14px;margin-bottom:10px}.ihead{display:flex;justify-content:space-between;align-items:center;gap:10px}.ihead .mono{font-size:15.5px;font-weight:600;word-break:break-all}.meta{display:flex;flex-wrap:wrap;gap:4px 14px;margin-top:8px;color:var(--mut);font-size:13px}.meta b{color:var(--txt);font-weight:600}
.acts{display:flex;flex-wrap:wrap;gap:6px;margin-top:10px}.acts form{margin:0}.inline{display:flex;gap:6px}.inline input{width:74px;padding:7px 9px}
.search{margin-bottom:12px}.flash{border-radius:14px;padding:12px 14px;margin-bottom:14px;border:1px solid rgba(52,211,153,.35);background:rgba(52,211,153,.08)}.flash.err{border-color:rgba(248,113,113,.4);background:rgba(248,113,113,.08)}
.udid{font-size:17px;padding:14px;border-radius:14px;border:1px solid var(--line);background:rgba(255,255,255,.04);word-break:break-all;text-align:center;margin:6px 0}
.steps{color:var(--mut);padding-left:20px}.steps li{margin:4px 0}.empty{color:var(--mut);text-align:center;padding:28px 10px}pre{white-space:pre-wrap;word-break:break-word;font-size:12.5px;background:rgba(0,0,0,.35);border:1px solid var(--line);border-radius:14px;padding:14px;max-height:70vh;overflow:auto}
.newkeys{display:grid;gap:6px;margin:10px 0}.newkeys div{padding:10px 12px;border-radius:12px;background:rgba(255,255,255,.05);border:1px solid var(--line)}
`;
const shell = (title, body) => `<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover"><meta name="theme-color" content="#050507"><title>${esc(title)} · Nyxel</title><style>${CSS}</style></head><body>${body}</body></html>`;
const NAV = [['/', 'Resumen'], ['/keys', 'Keys'], ['/udids', 'UDIDs'], ['/anuncio', 'Anuncio y ajustes'], ['/reportes', 'Reportes'], ['/actividad', 'Actividad']];
async function page(env, active, title, body, flash) {
  const pend = (await env.KEYS.list({ prefix: UP, limit: 1000 })).keys.filter(k => k.metadata?.s === 'pending').length;
  const nav = NAV.map(([h, l]) => `<a href="${h}" class="${h === active ? 'on' : ''}">${l}${h === '/udids' && pend ? `<span class="badge">${pend}</span>` : ''}</a>`).join('');
  const fl = flash ? `<div class="flash ${flash.err ? 'err' : ''}">${esc(flash.msg)}</div>` : '';
  return html(shell(title, `<header><div class="hrow">${brand()}<a class="btn ghost sm" href="/logout">Salir</a></div><nav>${nav}</nav></header><main><h1>${esc(title)}</h1>${fl}${body}</main>
<script>document.querySelectorAll('[data-copy]').forEach(b=>b.onclick=()=>navigator.clipboard.writeText(b.dataset.copy).then(()=>{const t=b.textContent;b.textContent='Copiado ✓';setTimeout(()=>b.textContent=t,1200)}));
const s=document.querySelector('#q');if(s)s.oninput=()=>{const v=s.value.trim().toUpperCase();document.querySelectorAll('[data-q]').forEach(e=>e.style.display=e.dataset.q.includes(v)?'':'none')};
document.querySelectorAll('form[data-confirm]').forEach(f=>f.onsubmit=()=>confirm(f.dataset.confirm));</script>`));
}
const flashOf = url => url.searchParams.get('ok') ? { msg: url.searchParams.get('ok') } : url.searchParams.get('err') ? { msg: url.searchParams.get('err'), err: 1 } : null;
const back = (path, msg, err) => redirect(`${path}${path.includes('?') ? '&' : '?'}${err ? 'err' : 'ok'}=${encodeURIComponent(msg)}`);
const STATE_LABEL = { active: 'ACTIVA', unused: 'SIN USAR', expired: 'VENCIDA', paused: 'PAUSADA', pending: 'PENDIENTE', approved: 'APROBADO', rejected: 'RECHAZADO' };

function loginPage(err) {
  return html(shell('Entrar', `<div class="center"><form method="post" action="/login" class="card glass narrow">${brand()}
  <h2>Panel de licencias</h2>${err ? `<div class="flash err">${esc(err)}</div>` : ''}
  <label>Contraseña</label><input type="password" name="password" autocomplete="current-password" autofocus required>
  <button class="btn wide">Entrar</button></form></div>`));
}

async function loadKeys(env) {
  const names = (await listAll(env, KP)).map(k => k.name);
  const vals = await getMany(env, names);
  return names.map((n, i) => ({ key: n.slice(KP.length), r: vals[i] })).filter(x => x.r);
}

async function viewResumen(env, url) {
  const t = now(), keys = await loadKeys(env);
  const c = { active: 0, unused: 0, expired: 0, paused: 0 }; let soon = 0, today = 0;
  for (const { r } of keys) {
    const s = keyState(r, t); c[s]++;
    const rem = remainingSec(r, t);
    if (s === 'active' && rem != null && rem < 86400) soon++;
    if (r.lastSeen && t - r.lastSeen < 86400e3) today++;
  }
  const ud = await listAll(env, UP);
  const uc = { pending: 0, approved: 0, rejected: 0 }; for (const k of ud) uc[k.metadata?.s] = (uc[k.metadata?.s] || 0) + 1;
  const st = (n, l) => `<div class="stat glass"><b>${n}</b><span>${l}</span></div>`;
  const body = `<div class="grid">${st(c.active, 'Keys activas')}${st(c.unused, 'Sin usar')}${st(soon, 'Vencen en menos de 24 h')}${st(today, 'Usadas hoy')}</div>
  <div class="grid">${st(uc.pending, 'UDIDs pendientes')}${st(uc.approved, 'UDIDs aprobados')}${st(c.paused, 'Keys pausadas')}${st(c.expired, 'Keys vencidas')}</div>
  ${uc.pending ? `<a class="btn" href="/udids">Revisar ${uc.pending} UDID${uc.pending > 1 ? 's' : ''} pendiente${uc.pending > 1 ? 's' : ''}</a>` : ''}`;
  return page(env, '/', 'Resumen', body, flashOf(url));
}

async function viewKeys(env, url, created) {
  const f = url.searchParams.get('f') || 'active', t = now();
  const keys = (await loadKeys(env)).map(x => ({ ...x, s: keyState(x.r, t) }));
  const cnt = s => keys.filter(x => s === 'all' || x.s === s).length;
  const tabs = [['active', 'Activas'], ['unused', 'Sin usar'], ['paused', 'Pausadas'], ['expired', 'Vencidas'], ['all', 'Todas']]
    .map(([k, l]) => `<a href="/keys?f=${k}" class="${k === f ? 'on' : ''}">${l} · ${cnt(k)}</a>`).join('');
  const list = keys.filter(x => f === 'all' || x.s === f).sort((a, b) => (b.r.lastSeen || b.r.created || 0) - (a.r.lastSeen || a.r.created || 0));
  const act = (k, a, label, cls = 'ghost', conf) => `<form method="post" action="/keys/act" ${conf ? `data-confirm="${esc(conf)}"` : ''}><input type="hidden" name="key" value="${esc(k)}"><input type="hidden" name="a" value="${a}"><button class="btn sm ${cls}">${label}</button></form>`;
  const items = list.map(({ key, r, s }) => {
    const rem = remainingSec(r, t), d = durSec(r);
    const dev = r.udid ? `<span>UDID <b class="mono">${esc(r.udid.slice(0, 8))}…${esc(r.udid.slice(-4))}</b></span>` : r.hwid ? '<span>Dispositivo anterior (sin UDID aún)</span>' : '<span>Sin dispositivo</span>';
    return `<div class="item glass" data-q="${esc((key + ' ' + (r.note || '') + ' ' + (r.vendor || '') + ' ' + (r.udid || '')).toUpperCase())}">
      <div class="ihead"><span class="mono">${esc(key)}</span><span class="chip c-${s}">${STATE_LABEL[s]}${r.trial ? ' · PRUEBA' : ''}</span></div>
      <div class="meta"><span>Plan <b>${planLabel(d)}</b></span><span>${r.activated ? 'Restante' : 'Duración'} <b>${fmtDur(rem)}</b></span>${r.activated ? `<span>Activada <b>${fmtDate(r.activated)}</b></span>` : ''}${expiresAt(r) ? `<span>Vence <b>${fmtDate(expiresAt(r))}</b></span>` : ''}${dev}<span>Usos <b>${r.uses || 0}</b></span>${r.device?.model ? `<span>${esc(r.device.model)} ${r.device.ios ? '· iOS ' + esc(r.device.ios) : ''}</span>` : ''}${r.vendor ? `<span>Vendedor <b>${esc(r.vendor)}</b></span>` : ''}${r.note ? `<span>Nota <b>${esc(r.note)}</b></span>` : ''}</div>
      <div class="acts"><button class="btn sm ghost" data-copy="${esc(key)}">Copiar</button>
        ${s === 'expired' ? '' : r.paused ? act(key, 'resume', 'Reanudar') : act(key, 'pause', 'Pausar')}
        <form method="post" action="/keys/act" class="inline"><input type="hidden" name="key" value="${esc(key)}"><input type="hidden" name="a" value="add"><input name="days" type="number" step="any" min="-3650" max="3650" placeholder="días" required><button class="btn sm ghost">+ Tiempo</button></form>
        ${r.udid || r.hwid ? act(key, 'reset', 'Liberar dispositivo', 'ghost', 'La key se podrá usar en otro iPhone. ¿Continuar?') : ''}
        ${act(key, 'delete', 'Borrar', 'bad', `¿Borrar la key ${key}? No se puede deshacer.`)}</div></div>`;
  }).join('') || `<div class="empty">No hay keys en esta lista.</div>`;
  const newBox = created ? `<div class="card glass"><h2>${created.length} key${created.length > 1 ? 's' : ''} creada${created.length > 1 ? 's' : ''}</h2>
    <div class="newkeys mono">${created.map(k => `<div>${esc(k)}</div>`).join('')}</div><button class="btn" data-copy="${esc(created.join('\n'))}">Copiar todas</button></div>` : '';
  const body = `${newBox}<details class="card glass" ${created ? '' : 'open'}><summary><b>Crear keys</b></summary><form method="post" action="/keys/new" style="margin-top:14px">
    <div class="row"><div><label>Cantidad</label><input name="count" type="number" min="1" max="100" value="1" required></div>
    <div><label>Duración</label><input name="amount" type="number" min="1" max="3650" value="7" required></div>
    <div><label>Unidad</label><select name="unit"><option value="days">Días</option><option value="hours">Horas</option><option value="perm">Permanente</option></select></div></div>
    <div class="row"><div><label>Nota (opcional)</label><input name="note" maxlength="80" placeholder="Cliente, pago…"></div><div><label>Vendedor (opcional)</label><input name="vendor" maxlength="40"></div></div>
    <label class="chk"><input type="checkbox" name="trial" value="1"> Es de prueba</label>
    <p class="mut small">El tiempo empieza a contar cuando el cliente entra por primera vez con su UDID aprobado.</p>
    <button class="btn">Crear</button></form></details>
    <input id="q" class="search" placeholder="Buscar key, nota, vendedor o UDID…"><div class="tabs">${tabs}</div>${items}`;
  return page(env, '/keys', 'Keys', body, flashOf(url));
}

async function viewUdids(env, url) {
  const f = url.searchParams.get('f') || 'pending';
  const all = await listAll(env, UP);
  const cnt = s => all.filter(k => k.metadata?.s === s).length;
  const tabs = [['pending', 'Pendientes'], ['approved', 'Aprobados'], ['rejected', 'Rechazados']].map(([k, l]) => `<a href="/udids?f=${k}" class="${k === f ? 'on' : ''}">${l} · ${cnt(k)}</a>`).join('');
  const names = all.filter(k => k.metadata?.s === f).map(k => k.name);
  const vals = await getMany(env, names);
  const rows = names.map((n, i) => ({ udid: n.slice(UP.length), u: vals[i] })).filter(x => x.u).sort((a, b) => (b.u.lastSeen || 0) - (a.u.lastSeen || 0));
  const act = (udid, a, label, cls = 'ghost', conf) => `<form method="post" action="/udids/act" ${conf ? `data-confirm="${esc(conf)}"` : ''}><input type="hidden" name="udid" value="${esc(udid)}"><input type="hidden" name="a" value="${a}"><input type="hidden" name="f" value="${f}"><button class="btn sm ${cls}">${label}</button></form>`;
  const items = rows.map(({ udid, u }) => `<div class="item glass" data-q="${esc((udid + ' ' + (u.key || '') + ' ' + (u.note || '')).toUpperCase())}">
    <div class="ihead"><span class="mono">${esc(udid)}</span><span class="chip c-${u.status}">${STATE_LABEL[u.status]}</span></div>
    <div class="meta">${u.model ? `<span><b>${esc(u.model)}</b>${u.ios ? ' · iOS ' + esc(u.ios) : ''}</span>` : ''}${u.key ? `<span>Key <b class="mono">${esc(u.key)}</b></span>` : ''}<span>Pidió acceso <b>${fmtDate(u.created)}</b></span><span>Último intento <b>${fmtDate(u.lastSeen)}</b></span>${u.note ? `<span>Nota <b>${esc(u.note)}</b></span>` : ''}</div>
    <div class="acts">${u.status !== 'approved' ? act(udid, 'approve', 'Aprobar', 'ok') : ''}${u.status === 'pending' ? act(udid, 'reject', 'Rechazar', 'bad') : ''}${u.status === 'approved' ? act(udid, 'reject', 'Quitar acceso', 'bad', 'Este iPhone ya no podrá entrar. ¿Continuar?') : ''}${act(udid, 'delete', 'Borrar', 'ghost', 'Se borra el registro. Si vuelve a intentar, aparecerá como pendiente.')}</div></div>`).join('') || `<div class="empty">Nada por aquí.</div>`;
  const body = `<div class="card glass"><h2>Aprobar un UDID manualmente</h2><form method="post" action="/udids/act"><input type="hidden" name="a" value="add"><input type="hidden" name="f" value="${f}">
    <div class="row"><div><label>UDID</label><input name="udid" class="mono" required placeholder="00008110-…"></div><div><label>Nota (opcional)</label><input name="note" maxlength="80"></div></div><button class="btn">Aprobar</button></form>
    <p class="mut small">Los clientes también pueden sacar su UDID en <b>/udid</b> desde Safari.</p></div>
    <input id="q" class="search" placeholder="Buscar UDID, key o nota…"><div class="tabs">${tabs}</div>${items}`;
  return page(env, '/udids', 'UDIDs', body, flashOf(url));
}

async function viewAnuncio(env, url) {
  const c = await getCfg(env), n = c.notice || {}, m = c.maintenance || {};
  const lv = v => `<option value="${v}" ${n.level === v ? 'selected' : ''}>${{ info: 'Información', warn: 'Advertencia', ok: 'Buenas noticias' }[v]}</option>`;
  const body = `<form method="post" action="/anuncio">
  <div class="card glass"><h2>Anuncio en la app</h2><p class="mut small">Sale como aviso glass al abrir Nyxel.</p>
    <label class="chk" style="margin-bottom:12px"><input type="checkbox" name="n_on" value="1" ${n.on ? 'checked' : ''}> Mostrar anuncio</label>
    <div class="row"><div><label>Título</label><input name="n_title" maxlength="60" value="${esc(n.title)}"></div><div><label>Tipo</label><select name="n_level">${lv('info')}${lv('warn')}${lv('ok')}</select></div></div>
    <label>Mensaje</label><textarea name="n_body" rows="3" maxlength="400">${esc(n.body)}</textarea></div>
  <div class="card glass"><h2>Botón "Comprar key"</h2><label>Link de WhatsApp</label><input name="whatsapp" maxlength="200" placeholder="https://wa.me/52…" value="${esc(c.whatsapp)}"></div>
  <div class="card glass"><h2>Mantenimiento</h2><label class="chk" style="margin-bottom:12px"><input type="checkbox" name="m_on" value="1" ${m.on ? 'checked' : ''}> Bloquear el acceso a la app</label>
    <label>Mensaje para los clientes</label><input name="m_msg" maxlength="160" value="${esc(m.msg)}" placeholder="Estamos actualizando, vuelve en un rato."></div>
  <button class="btn">Guardar</button></form>`;
  return page(env, '/anuncio', 'Anuncio y ajustes', body, flashOf(url));
}

async function viewReportes(env, url) {
  const id = url.searchParams.get('id');
  if (id) {
    const r = await getJSON(env, REPP + id);
    if (!r) return back('/reportes', 'Ese reporte ya no existe', 1);
    return page(env, '/reportes', 'Reporte', `<div class="card glass"><div class="meta" style="margin:0 0 10px"><span>Key <b class="mono">${esc(r.key)}</b></span><span>UDID <b class="mono">${esc(r.udid)}</b></span>${r.model ? `<span>${esc(r.model)}</span>` : ''}<span>${fmtDate(r.ts)}</span></div>
      <button class="btn sm ghost" data-copy="${esc(r.text)}">Copiar</button> <a class="btn sm ghost" href="/reportes">Volver</a><pre>${esc(r.text)}</pre></div>`);
  }
  const ks = (await env.KEYS.list({ prefix: REPP, limit: 200 })).keys;
  const items = ks.map(k => `<a class="item glass" style="display:block;text-decoration:none" href="/reportes?id=${encodeURIComponent(k.name.slice(REPP.length))}"><div class="ihead"><span class="mono">${esc(k.metadata?.k || '')}</span><span class="mut small">${fmtDate(k.metadata?.t)}</span></div><div class="meta"><span>${k.metadata?.n || 0} caracteres</span></div></a>`).join('') || `<div class="empty">Todavía no llegan reportes. Los clientes los envían desde Cuenta → Logs.</div>`;
  return page(env, '/reportes', 'Reportes', `<p class="mut">Logs enviados desde la app. Se borran solos a los 30 días.</p>${items}`, flashOf(url));
}

async function viewActividad(env, url) {
  const ks = (await env.KEYS.list({ prefix: LOGP, limit: 200 })).keys;
  const vals = await getMany(env, ks.map(k => k.name));
  const L = { udid_nuevo: 'UDID nuevo', key_activada: 'Key activada', reporte: 'Reporte', admin: 'Panel' };
  const items = vals.filter(Boolean).map(v => `<div class="item glass"><div class="ihead"><span class="chip c-${v.type === 'udid_nuevo' ? 'pending' : v.type === 'key_activada' ? 'active' : 'paused'}">${esc(L[v.type] || v.type)}</span><span class="mut small">${fmtDate(v.ts)}</span></div><div class="meta"><span class="mono">${esc(v.detail)}</span></div></div>`).join('') || `<div class="empty">Sin actividad todavía.</div>`;
  return page(env, '/actividad', 'Actividad', `<p class="mut">Últimos 15 días.</p>${items}`, flashOf(url));
}

// ---------- Acciones del panel ----------
async function form(req) { const f = await req.formData(); return k => String(f.get(k) ?? '').trim(); }

async function doKeysNew(req, env, url) {
  const g = await form(req);
  const count = Math.min(100, Math.max(1, parseInt(g('count'), 10) || 1));
  const unit = g('unit'), amount = Math.min(3650, Math.max(1, parseFloat(g('amount')) || 1));
  const secs = unit === 'perm' ? 0 : Math.round(amount * (unit === 'hours' ? 3600 : 86400));
  const out = [], t = now();
  for (let i = 0; i < count; i++) {
    let k; do { k = newKey(); } while (await env.KEYS.get(KP + k));
    await env.KEYS.put(KP + k, JSON.stringify({ key: k, days: Math.floor(secs / 86400), durationSeconds: secs, created: t, activated: 0, hwid: '', udid: '', paused: false, note: clip(g('note'), 80), vendor: clip(g('vendor'), 40), device: {}, uses: 0, trial: g('trial') === '1', keyType: 'v2' }));
    out.push(k);
  }
  await ev(env, 'admin', `Creó ${count} key(s) · ${unit === 'perm' ? 'permanente' : fmtDur(secs)}`);
  url.searchParams.set('f', 'unused');
  return viewKeys(env, url, out);
}

async function doKeysAct(req, env) {
  const g = await form(req), key = g('key').toUpperCase(), a = g('a');
  const rec = await getJSON(env, KP + key);
  const ret = `/keys?f=${keyState(rec || {})}`;
  if (!rec) return back('/keys', 'Esa key no existe', 1);
  if (a === 'delete') { await env.KEYS.delete(KP + key); await ev(env, 'admin', `Borró ${key}`); return back(ret, `Key ${key} borrada`); }
  if (a === 'pause') { rec.paused = true; rec.pausedAt = now(); }
  else if (a === 'resume') { rec.paused = false; delete rec.pausedAt; }
  else if (a === 'reset') { rec.udid = ''; rec.hwid = ''; }
  else if (a === 'add') {
    const days = parseFloat(g('days'));
    if (!isFinite(days) || !days) return back(ret, 'Pon cuántos días sumar', 1);
    const cur = durSec(rec);
    if (!cur) return back(ret, 'Es permanente, no necesita tiempo', 1);
    rec.durationSeconds = Math.max(3600, cur + Math.round(days * 86400));
    rec.days = Math.floor(rec.durationSeconds / 86400);
  } else return back(ret, 'Acción no válida', 1);
  await env.KEYS.put(KP + key, JSON.stringify(rec));
  const msg = { pause: 'pausada', resume: 'reanudada', reset: 'liberada: se puede usar en otro iPhone', add: `ahora tiene ${fmtDur(remainingSec(rec))}` }[a];
  await ev(env, 'admin', `${key} ${msg}`);
  return back(`/keys?f=${keyState(rec)}`, `Key ${key} ${msg}`);
}

async function doUdidsAct(req, env) {
  const g = await form(req), a = g('a'), f = g('f') || 'pending';
  const udid = g('udid').toUpperCase().replace(/\s/g, '');
  if (!/^[0-9A-F-]{24,40}$/.test(udid)) return back(`/udids?f=${f}`, 'UDID no válido', 1);
  let u = await getJSON(env, UP + udid);
  if (a === 'delete') { await env.KEYS.delete(UP + udid); await ev(env, 'admin', `Borró UDID ${udid}`); return back(`/udids?f=${f}`, 'UDID borrado'); }
  if (a === 'add') { u = u || { created: now(), lastSeen: 0 }; u.note = clip(g('note'), 80) || u.note || ''; u.status = 'approved'; }
  else if (!u) return back(`/udids?f=${f}`, 'Ese UDID no existe', 1);
  else if (a === 'approve') u.status = 'approved';
  else if (a === 'reject') u.status = 'rejected';
  else return back(`/udids?f=${f}`, 'Acción no válida', 1);
  u.decidedAt = now();
  await putUdid(env, udid, u);
  const msg = u.status === 'approved' ? 'aprobado' : 'rechazado';
  await ev(env, 'admin', `UDID ${udid} ${msg}`);
  return back(`/udids?f=${f}`, `UDID ${msg}`);
}

async function doAnuncio(req, env) {
  const g = await form(req), c = await getCfg(env);
  const prev = c.notice || {};
  const notice = { on: g('n_on') === '1', title: clip(g('n_title'), 60), body: clip(g('n_body'), 400), level: ['info', 'warn', 'ok'].includes(g('n_level')) ? g('n_level') : 'info' };
  notice.id = (prev.title === notice.title && prev.body === notice.body && prev.id) ? prev.id : rand(6);
  const wa = g('whatsapp');
  if (wa && !/^https:\/\/(wa\.me|api\.whatsapp\.com|chat\.whatsapp\.com)\//.test(wa)) return back('/anuncio', 'El link de WhatsApp debe empezar con https://wa.me/', 1);
  const cfg = { whatsapp: wa, notice, maintenance: { on: g('m_on') === '1', msg: clip(g('m_msg'), 160) } };
  await env.KEYS.put(CFG, JSON.stringify(cfg));
  await ev(env, 'admin', `Ajustes guardados · anuncio ${notice.on ? 'activo' : 'apagado'} · mantenimiento ${cfg.maintenance.on ? 'activo' : 'apagado'}`);
  return back('/anuncio', 'Guardado');
}

async function doLogin(req, env) {
  const ip = req.headers.get('cf-connecting-ip') || '0';
  if (!await hit(env, 'a:' + ip, 8, 900)) return loginPage('Demasiados intentos. Espera 15 minutos.');
  const g = await form(req), pw = g('password');
  const ok = env.ADMIN_PASSWORD && await hmac(env.SESSION_SECRET, 'pw' + pw) === await hmac(env.SESSION_SECRET, 'pw' + env.ADMIN_PASSWORD);
  if (!ok) return loginPage('Contraseña incorrecta');
  await env.KEYS.delete(RLP + 'a:' + ip);
  return redirect('/', { 'set-cookie': cookie(await makeSession(env), 12 * 3600) });
}

// ---------- Router ----------
const CORS = { 'access-control-allow-origin': '*', 'access-control-allow-methods': 'GET,POST,OPTIONS', 'access-control-allow-headers': 'content-type' };

export default {
  async fetch(req, env) {
    const url = new URL(req.url), p = url.pathname, m = req.method;
    try {
      if (p.startsWith('/api/')) {
        if (m === 'OPTIONS') return new Response(null, { headers: CORS });
        let r;
        if (p === '/api/v1/login' && m === 'POST') r = await apiLogin(req, env);
        else if (p === '/api/v1/logs' && m === 'POST') r = await apiLogs(req, env);
        else if (p === '/api/v1/config' && m === 'GET') r = await apiConfig(env);
        else if (p === '/api/health') r = json({ ok: true, ts: now() });
        else r = fail('NOT_FOUND', 'Ruta no encontrada', 404);
        for (const [k, v] of Object.entries(CORS)) r.headers.set(k, v);
        return r;
      }
      if (p === '/udid' && m === 'GET') return udidLanding();
      if (p === '/udid/profile' && m === 'GET') return udidProfile(url.origin);
      if (p === '/udid/cb' && m === 'POST') return udidCallback(req, url.origin);
      if (p === '/udid/ok' && m === 'GET') return udidOk(url);

      if (!env.ADMIN_PASSWORD || !env.SESSION_SECRET) return html('Falta configurar ADMIN_PASSWORD y SESSION_SECRET.', 500);
      if (m === 'POST') {
        const o = req.headers.get('origin');
        const site = req.headers.get('sec-fetch-site');
        const sameSite = o === url.origin || (!o || o === 'null') && (!site || site === 'same-origin');
        if (!sameSite) return html('Origen no permitido', 403);
      }
      if (p === '/login') return m === 'POST' ? doLogin(req, env) : loginPage();
      if (p === '/logout') return redirect('/login', { 'set-cookie': cookie('', 0) });
      if (!await isAdmin(req, env)) return m === 'GET' ? redirect('/login') : html('Sesión vencida', 401);

      if (m === 'GET') {
        if (p === '/') return viewResumen(env, url);
        if (p === '/keys') return viewKeys(env, url);
        if (p === '/udids') return viewUdids(env, url);
        if (p === '/anuncio') return viewAnuncio(env, url);
        if (p === '/reportes') return viewReportes(env, url);
        if (p === '/actividad') return viewActividad(env, url);
      } else if (m === 'POST') {
        if (p === '/keys/new') return doKeysNew(req, env, url);
        if (p === '/keys/act') return doKeysAct(req, env);
        if (p === '/udids/act') return doUdidsAct(req, env);
        if (p === '/anuncio') return doAnuncio(req, env);
      }
      return html(shell('No encontrado', `<div class="center"><div class="card glass narrow">${brand()}<p>Página no encontrada.</p><a class="btn" href="/">Ir al panel</a></div></div>`), 404);
    } catch (e) {
      console.error(e);
      return p.startsWith('/api/') ? fail('SERVER_ERROR', 'Error del servidor', 500) : html('Error del servidor', 500);
    }
  }
};
