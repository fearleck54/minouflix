// Relais MinouFlix : lit les catégories d'un abonnement IPTV pour la page web de configuration.
// Les navigateurs ne peuvent pas interroger un serveur IPTV (http, pas de CORS) : ce relais le fait à leur place.
// Rien n'est stocké ni journalisé. Réservé aux comptes MinouFlix (jeton Supabase vérifié) et aux seules listes de catégories.
const SB = 'https://huvxeflutvbmjryvmyzg.supabase.co';
const KEY = 'sb_publishable_54QMEMeqIcD33p-akCzsdw_V_YJNDLm';
const ORIGINS = ['https://fearleck54.github.io', 'https://minouflix.fearleck.org'];

function cors(req) {
  const o = req.headers.get('Origin') || '';
  return {
    'Access-Control-Allow-Origin': ORIGINS.includes(o) ? o : ORIGINS[0],
    'Access-Control-Allow-Headers': 'Authorization, Content-Type',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    'Vary': 'Origin',
  };
}
const out = (req, obj, status = 200) => new Response(JSON.stringify(obj), { status, headers: { ...cors(req), 'Content-Type': 'application/json' } });

// pas de réseau local ni d'adresse interne : le relais ne doit pas servir à sonder autre chose qu'un serveur public
function hostOk(u) {
  if (!/^https?:$/.test(u.protocol)) return false;
  const h = u.hostname.toLowerCase();
  if (h === 'localhost' || h.endsWith('.local') || h.endsWith('.internal') || h.includes(':')) return false;
  const m = h.match(/^(\d+)\.(\d+)\.(\d+)\.(\d+)$/);
  if (m) {
    const [a, b] = [+m[1], +m[2]];
    if (a === 10 || a === 127 || a === 0 || a >= 224 || (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) || (a === 192 && b === 168) || (a === 100 && b >= 64 && b <= 127)) return false;
  } else if (!h.includes('.')) return false;
  return true;
}

// les serveurs IPTV refusent souvent les clients inconnus : on essaie les mêmes identités que l'appli (VLC, okhttp, IPTV Smarters, ffmpeg)
const UAS = ['VLC/3.0.20 LibVLC/3.0.20', 'okhttp/4.12.0', 'IPTVSmartersPro', 'Lavf/60.3.100'];
async function fetchUa(url, ms) {
  let last;
  for (const ua of UAS) {
    try {
      const r = await fetch(url, { headers: { 'User-Agent': ua }, signal: AbortSignal.timeout(ms), redirect: 'manual' });
      if (r.ok) return r;
      last = r;
    } catch (e) {
      last = last || e;
    }
  }
  if (last instanceof Response) return last;
  throw last || new Error('Serveur injoignable');
}

async function getJson(url) {
  const r = await fetchUa(url, 12000);
  if (!r.ok) {
    let t = '';
    try { t = (await r.text()).replace(/\s+/g, ' ').slice(0, 160); } catch (e) {}
    throw new Error('Serveur IPTV : réponse ' + r.status + ' (' + (r.headers.get('server') || '?') + ') ' + t + ' [' + new URL(url).host + ']');
  }
  return r.json();
}

export default {
  async fetch(req, env) {
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors(req) });
    if (req.method !== 'POST') return out(req, { error: 'méthode' }, 405);
    try {
      // seulement un compte MinouFlix connecté
      const auth = req.headers.get('Authorization') || '';
      const v = await fetch(SB + '/auth/v1/user', { headers: { apikey: KEY, Authorization: auth } });
      if (!v.ok) return out(req, { error: 'Connecte-toi à ton compte.' }, 401);
      // plafond par compte (30 requêtes par minute) : le relais ne sert pas de proxy ouvert
      if (env && env.RL) {
        const u = await v.json();
        const r = await env.RL.limit({ key: String(u.id || 'x') });
        if (!r.success) return out(req, { error: 'Trop de demandes, réessaie dans une minute.' }, 429);
      }

      let { server, user, pass } = await req.json();
      let base = String(server || '').trim();
      if (!/^https?:\/\//i.test(base)) base = 'http://' + base;
      base = base.replace(/\/+$/, '');
      const u = new URL(base);
      if (!hostOk(u)) return out(req, { error: 'Adresse de serveur refusée.' }, 400);

      // lien M3U « get.php?username=…&password=… » : le même serveur parle Xtream, bien plus léger qu'une playlist de plusieurs dizaines de Mo
      let converted = null;
      if (user === '@m3u' && /\/get\.php$/.test(u.pathname) && u.searchParams.get('username') && u.searchParams.get('password')) {
        user = u.searchParams.get('username');
        pass = u.searchParams.get('password');
        base = u.origin + u.pathname.replace(/\/get\.php$/, '');
        converted = { server: base, user, pass };
      }
      // playlist M3U : les catégories sont les groupes (group-title)
      if (user === '@m3u') {
        const r = await fetchUa(u.toString(), 25000);
        if (!r.ok) return out(req, { error: 'Playlist : réponse ' + r.status }, 502);
        const t = (await r.text()).slice(0, 40_000_000);
        const g = new Map();
        for (const m of t.matchAll(/#EXTINF[^\n]*?group-title="([^"]*)"/g)) g.set(m[1], (g.get(m[1]) || 0) + 1);
        return out(req, { m3u: [...g].map(([name, n]) => ({ name, n })) });
      }

      const q = `${base}/player_api.php?username=${encodeURIComponent(user)}&password=${encodeURIComponent(pass)}`;
      const [live, vod, series] = await Promise.all(['get_live_categories', 'get_vod_categories', 'get_series_categories'].map((a) => getJson(`${q}&action=${a}`)));
      const slim = (l) => (Array.isArray(l) ? l.map((c) => ({ id: String(c.category_id), name: String(c.category_name) })) : []);
      return out(req, { live: slim(live), vod: slim(vod), series: slim(series), ...(converted ? { converted } : {}) });
    } catch (e) {
      return out(req, { error: String(e.message || e) }, 502);
    }
  },
};
