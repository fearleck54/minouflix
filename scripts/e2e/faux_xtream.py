#!/usr/bin/env python3
"""Faux abonnement Xtream pour les essais sur émulateur (films, séries, direct, guide). Vidéos libres, identifiants fictifs : essai / essai."""
import base64, json, os, re, subprocess, tempfile, time, urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

FILM = 'https://download.blender.org/durian/trailer/sintel_trailer-480p.mp4'      # 52 s : la fin du film se teste vite
def fetch(url, n=5):
    for k in range(n):
        try:
            return urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'essai'}), timeout=120).read()
        except Exception as e:
            print('essai %d : %s' % (k + 1, e), flush=True)
            time.sleep(3)
    raise SystemExit('vidéo introuvable : ' + url)

video = fetch(FILM)

FILM_CATS = [('1', 'FR| ACTION'), ('2', 'FR| FAMILLE'), ('3', 'FR| CLASSIQUES'), ('4', 'EN| MOVIES')]
FILMS = ['Big Buck Bunny (2008)', 'Sintel (2010)', 'Tears of Steel (2012)', 'Elephants Dream (2006)', 'The General (1926)', 'Nosferatu (1922)',
         'Metropolis (1927)', 'Night of the Living Dead (1968)', 'Charade (1963)', 'His Girl Friday (1940)', 'Sherlock Jr. (1924)', 'The Kid (1921)',
         'Safety Last! (1923)', 'The Gold Rush (1925)', 'Detour (1945)', 'Carnival of Souls (1962)']
SERIES_CATS = [('11', 'FR| SERIES'), ('12', 'FR| ANIMATION')]
SERIES = ['Sherlock Holmes (1954)', 'The Beverly Hillbillies (1962)', 'One Step Beyond (1959)', 'Popeye the Sailor (1960)', 'Bonanza (1959)', 'Dragnet (1951)']
LIVE_CATS = [('21', 'FR| GENERALISTES'), ('22', 'FR| SPORT'), ('23', 'FR| INFO')]
LIVE = ['FR: TF1 HD', 'FR: France 2 HD', 'FR: M6 HD', 'FR: beIN SPORTS 1', 'FR: Canal+ Sport', 'FR: France 24', 'FR: BFM TV', 'FR: Arte HD']
now = int(time.time())

def films(cat=None):
    l = [{'num': i + 1, 'name': n, 'stream_id': 100 + i, 'stream_icon': '', 'rating': '7.%d' % (i % 9), 'added': str(now - i * 3600),
          'category_id': FILM_CATS[3 if i > 7 else i % 3][0], 'container_extension': 'mp4'} for i, n in enumerate(FILMS)]
    return [x for x in l if cat is None or x['category_id'] == cat]

def series(cat=None):
    l = [{'num': i + 1, 'name': n, 'series_id': 500 + i, 'cover': '', 'rating': '8', 'last_modified': str(now - i * 3600), 'category_id': SERIES_CATS[i % 2][0]} for i, n in enumerate(SERIES)]
    return [x for x in l if cat is None or x['category_id'] == cat]

def live(cat=None):
    l = [{'num': i + 1, 'name': n, 'stream_id': 900 + i, 'stream_icon': '', 'epg_channel_id': 'c%d' % i, 'added': str(now), 'category_id': LIVE_CATS[0 if i < 3 else 1 if i < 5 else 2][0],
          'tv_archive': 1 if i < 2 else 0, 'tv_archive_duration': 3 if i < 2 else 0} for i, n in enumerate(LIVE)]
    return [x for x in l if cat is None or x['category_id'] == cat]

def programmes(i):
    start = now - now % 3600 - 3600
    return [(start + k * 3600, start + (k + 1) * 3600, 'Programme %d de %s' % (k + 1, LIVE[i])) for k in range(8)]

def api(q, port):
    a, cat = q.get('action'), q.get('category_id')
    cats = {'get_vod_categories': FILM_CATS, 'get_series_categories': SERIES_CATS, 'get_live_categories': LIVE_CATS}
    if a is None:
        return {'user_info': {'auth': 1, 'status': 'Active', 'exp_date': str(now + 90 * 86400), 'max_connections': '2', 'active_cons': '0'},
                'server_info': {'url': '10.0.2.2', 'port': str(port), 'server_protocol': 'http', 'timestamp_now': now, 'time_now': time.strftime('%Y-%m-%d %H:%M:%S', time.gmtime(now))}}
    if a in cats:
        return [{'category_id': c, 'category_name': n, 'parent_id': 0} for c, n in cats[a]]
    if a == 'get_vod_streams':
        return films(cat)
    if a == 'get_series':
        return series(cat)
    if a == 'get_live_streams':
        return live(cat)
    if a == 'get_vod_info':
        return {'info': {'plot': 'Résumé d’essai du film.', 'genre': 'Aventure', 'duration': '00:00:52', 'releasedate': '2010-01-01', 'cast': 'Acteur Un, Actrice Deux', 'director': 'Réalisateur'}}
    if a == 'get_series_info':
        sid = int(q.get('series_id', 500))
        return {'info': {'plot': 'Résumé d’essai de la série.', 'genre': 'Comédie', 'releaseDate': '1960-01-01'},
                'episodes': {str(s): [{'id': str(sid * 100 + s * 20 + e), 'title': 'Épisode %d' % e, 'container_extension': 'avi' if s == 2 else 'mp4', 'season': s, 'episode_num': e} for e in range(1, 6)] for s in (1, 2)}}
    if a == 'get_short_epg':
        i = int(q.get('stream_id', 900)) - 900
        return {'epg_listings': [{'start_timestamp': str(s), 'stop_timestamp': str(e), 'title': base64.b64encode(t.encode()).decode()} for s, e, t in programmes(i) if e > now][:3]}
    return []

def xmltv():
    d = lambda t: time.strftime('%Y%m%d%H%M%S +0000', time.gmtime(t))
    out = ['<?xml version="1.0" encoding="UTF-8"?><tv>']
    for i, n in enumerate(LIVE):
        out.append('<channel id="c%d"><display-name>%s</display-name></channel>' % (i, n))
        out += ['<programme start="%s" stop="%s" channel="c%d"><title>%s</title></programme>' % (d(s), d(e), i, t) for s, e, t in programmes(i)]
    return ''.join(out) + '</tv>'

def segments():
    """le direct, en HTTP simple comme chez la plupart des fournisseurs : la vidéo d'essai découpée en morceaux"""
    d = tempfile.mkdtemp()
    open(d + '/film.mp4', 'wb').write(video)
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', d + '/film.mp4', '-c', 'copy', '-f', 'hls', '-hls_time', '4', '-hls_playlist_type', 'vod', d + '/direct.m3u8'], check=True)
    txt = re.sub(r'^(direct\d+\.ts)$', r'/seg/\1', open(d + '/direct.m3u8').read(), flags=re.M)
    return txt.encode(), {'/seg/' + f: open(d + '/' + f, 'rb').read() for f in os.listdir(d) if f.endswith('.ts')}

LIVE_LIST, SEGS = segments()

def vieux_format():
    """la saison 2 est en AVI XviD (images B, son MP3), comme les vieilles séries de certains abonnements"""
    d = tempfile.mkdtemp()
    open(d + '/film.mp4', 'wb').write(video)
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', d + '/film.mp4', '-c:v', 'mpeg4', '-vtag', 'XVID', '-bf', '2', '-q:v', '4', '-r', '25', '-c:a', 'libmp3lame', '-b:a', '128k', d + '/film.avi'], check=True)
    return open(d + '/film.avi', 'rb').read()

AVI = vieux_format()

class H(BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def send(self, body, ctype, code=200, extra=()):
        self.send_response(code)
        self.send_header('Content-Type', ctype)
        self.send_header('Content-Length', str(len(body)))
        for k, v in extra:
            self.send_header(k, v)
        self.end_headers()
        if self.command != 'HEAD':
            self.wfile.write(body)

    def do_GET(self):
        u = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(u.query).items()}
        try:
            if u.path == '/player_api.php':
                return self.send(json.dumps(api(q, self.server.server_port)).encode(), 'application/json')
            if u.path == '/xmltv.php':
                return self.send(xmltv().encode(), 'application/xml')
            if u.path.startswith(('/movie/', '/series/', '/timeshift/')):
                video_, mime = (AVI, 'video/x-msvideo') if u.path.endswith('.avi') else (video, 'video/mp4')
                m = re.match(r'bytes=(\d*)-(\d*)', self.headers.get('Range') or '')
                if m and m.group(1):
                    a, b = int(m.group(1)), int(m.group(2) or len(video_) - 1)
                    return self.send(video_[a:b + 1], mime, 206, [('Accept-Ranges', 'bytes'), ('Content-Range', 'bytes %d-%d/%d' % (a, min(b, len(video_) - 1), len(video_)))])
                return self.send(video_, mime, extra=[('Accept-Ranges', 'bytes')])
            if u.path.startswith('/live/'):
                return self.send(LIVE_LIST, 'application/vnd.apple.mpegurl')
            if u.path in SEGS:
                return self.send(SEGS[u.path], 'video/mp2t')
            self.send(b'', 'text/plain', 404)
        except (BrokenPipeError, ConnectionResetError):
            pass

    do_HEAD = do_GET

ThreadingHTTPServer(('0.0.0.0', int(os.environ.get('PORT', 8080))), H).serve_forever()
