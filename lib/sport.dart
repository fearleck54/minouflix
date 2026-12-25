import 'store.dart';
import 'choice.dart';
import 'rights.dart';
import 'l10n.dart';
import 'onboarding.dart';
import 'dart:ui' as ui;
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb, ValueNotifier;
import 'package:path_provider/path_provider.dart';
import 'dart:async';
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:http/http.dart' as http;
import 'names.dart';
import 'osk.dart';
import 'perf.dart';
import 'package:flutter/scheduler.dart' show Ticker, TickerCallback;
import 'ui.dart';

/// Sport Center : matchs ESPN (public, sans clé), mêmes compétitions que l'appli web.
class League {
  final String k, n, espn;
  final bool def;
  final Color color;
  final List<String> ch;      // chaînes habituelles (motifs sur le nom normalisé)
  const League(this.k, this.n, this.espn, this.def, this.color, this.ch);
}

const leagues = [
  League('l1', 'Ligue 1', 'soccer/fra.1', true, Color(0xFF1552D8), [r'^ligue ?1\+', r'^bein sports 1$']),
  League('top14', 'Top 14', 'rugby/270559', true, Color(0xFFC0392B), [r'^canal\+ sport$', r'^canal\+$', r'^canal\+ sport 360$', r'^canal\+ live \d+$']),
  League('ucl', 'Ligue des champions', 'soccer/uefa.champions', true, Color(0xFF2A3BD6), [r'^canal\+ foot$', r'^canal\+$', r'^canal\+ sport$', r'^canal\+ live \d+$', r'^bein sports 1$']),
  League('el', 'Ligue Europa', 'soccer/uefa.europa', false, Color(0xFFD9641A), [r'^canal\+ foot$', r'^canal\+ sport$', r'^canal\+ live \d+$']),
  League('pl', 'Premier League', 'soccer/eng.1', false, Color(0xFF7C3AED), [r'^canal\+ premier league$', r'^canal\+ foot$', r'^canal\+ live \d+$']),
  League('liga', 'Liga', 'soccer/esp.1', false, Color(0xFFD92D3A), [r'^bein sports [123]$', r'^bein sports max']),
  League('l2', 'Ligue 2', 'soccer/fra.2', false, Color(0xFF0F8A7A), [r'^bein sports [12]$', r'^bein sports max']),
  League('ufc', 'UFC (MMA)', 'mma/ufc', false, Color(0xFFD20A0A), [r'^rmc sport', r'^canal\+ sport$', r'^canal\+ live \d+$', r'^bein sports']),
  League('f1', 'Formule 1', 'racing/f1', true, Color(0xFFE10600), [r'^canal\+ (formula|formule) ?1$', r'^canal\+ sport 360$', r'^canal\+ sport$', r'^canal\+$']),
  League('cc', 'Champions Cup (rugby)', 'rugby/271937', false, Color(0xFF0E8A55), [r'^bein sports [123]$', r'^france 2$']),
  // football
  League('seriea', 'Serie A', 'soccer/ita.1', false, Color(0xFF1E6FD9), _chFoot),
  League('bund', 'Bundesliga', 'soccer/ger.1', false, Color(0xFFD9342B), _chFoot),
  League('cdf', 'Coupe de France', 'soccer/fra.coupe_de_france', false, Color(0xFF2E7D6B), _chFoot),
  League('ecl', 'Ligue Conférence', 'soccer/uefa.europa.conf', false, Color(0xFF23A455), _chFoot),
  League('nl', 'Ligue des nations', 'soccer/uefa.nations', false, Color(0xFF3F51B5), _chFoot),
  League('euro', 'Euro', 'soccer/uefa.euro', false, Color(0xFF1565C0), _chFoot),
  League('wc', 'Coupe du monde', 'soccer/fifa.world', false, Color(0xFF8E1B3E), _chFoot),
  League('cwc', 'Coupe du monde des clubs', 'soccer/fifa.cwc', false, Color(0xFFB8860B), _chFoot),
  League('por', 'Liga Portugal', 'soccer/por.1', false, Color(0xFF2E8B57), _chFoot),
  League('ned', 'Eredivisie', 'soccer/ned.1', false, Color(0xFFE65100), _chFoot),
  // rugby
  League('six', 'Tournoi des Six Nations', 'rugby/180659', false, Color(0xFF7B1FA2), _chRugby),
  League('trc', 'Rugby Championship', 'rugby/244293', false, Color(0xFF00897B), _chRugby),
  League('rwc', 'Coupe du monde de rugby', 'rugby/164205', false, Color(0xFFAD1457), _chRugby),
  League('prem', 'Premiership', 'rugby/267979', false, Color(0xFF5E35B1), _chRugby),
  League('urc', 'United Rugby Championship', 'rugby/270557', false, Color(0xFF00838F), _chRugby),
  League('chal', 'Challenge Cup (rugby)', 'rugby/272073', false, Color(0xFF558B2F), _chRugby),
  // basketball, football américain, hockey
  League('nba', 'NBA', 'basketball/nba', false, Color(0xFFC8102E), _chUs),
  League('nfl', 'NFL', 'football/nfl', false, Color(0xFF013369), _chUs),
  League('nhl', 'NHL', 'hockey/nhl', false, Color(0xFF1D6FA5), _chUs),
];

const _chFoot = [r'^canal\+ foot$', r'^canal\+ sport$', r'^canal\+ live \d+$', r'^bein sports', r'^rmc sport'];
const _chRugby = [r'^canal\+ sport$', r'^canal\+ live \d+$', r'^bein sports', r'^france [23]$', r'^tf1$'];
const _chUs = [r'^bein sports', r'^rmc sport', r'^canal\+ sport$'];

/// sport d'une compétition (d'après la source des matchs) et ordre d'affichage
String sportName(League l) => switch (l.espn.split('/').first) {
      'soccer' => 'Football',
      'rugby' => 'Rugby',
      'basketball' => 'Basketball',
      'football' => 'Football américain',
      'hockey' => 'Hockey sur glace',
      'racing' => 'Formule 1',
      'mma' => 'MMA',
      _ => 'Autres',
    };
const sportOrder = ['Football', 'Rugby', 'Basketball', 'Football américain', 'Hockey sur glace', 'Formule 1', 'MMA'];
IconData sportIcon(String sp) => switch (sp) {
      'Football' => Icons.sports_soccer,
      'Rugby' => Icons.sports_rugby,
      'Basketball' => Icons.sports_basketball,
      'Football américain' => Icons.sports_football,
      'Hockey sur glace' => Icons.sports_hockey,
      'Formule 1' => Icons.sports_motorsports,
      'MMA' => Icons.sports_mma,
      _ => Icons.sports,
    };

const _lgLogo = {'top14': 'asset:assets/clubs/lg-top14.webp', 'l1': 'asset:assets/clubs/lg-l1.png', 'ucl': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/2.png', 'el': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/2310.png', 'pl': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/23.png', 'liga': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/15.png', 'l2': 'asset:assets/clubs/lg-l2.png', 'f1': 'https://a.espncdn.com/i/teamlogos/leagues/500/f1.png', 'ufc': 'https://a.espncdn.com/i/teamlogos/leagues/500/ufc.png', 'seriea': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/12.png', 'bund': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/10.png', 'cdf': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/182.png', 'ecl': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/20296.png', 'nl': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/2395.png', 'euro': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/74.png', 'wc': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/4.png', 'cwc': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/1932.png', 'por': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/14.png', 'ned': 'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/11.png', 'nba': 'https://a.espncdn.com/i/teamlogos/leagues/500-dark/nba.png', 'nfl': 'https://a.espncdn.com/i/teamlogos/leagues/500-dark/nfl.png', 'nhl': 'https://a.espncdn.com/i/teamlogos/leagues/500-dark/nhl.png'};

String lgInit(String k) => k == 'top14' ? 'TOP 14' : k == 'cc' ? 'CC' : lgOf(k).n.split(RegExp(r'[ (]')).where((x) => x.length > 1).map((x) => x[0]).join().toUpperCase();

/// logo d'une compétition (ou ses initiales, comme l'appli web)
class LgIcon extends StatelessWidget {
  final String k;
  final double size;
  const LgIcon(this.k, {super.key, this.size = 20});
  @override
  Widget build(BuildContext context) {
    final u = _lgLogo[k];
    final fallback = Container(width: size, height: size, alignment: Alignment.center, child: Text(lgInit(k), textAlign: TextAlign.center, style: T(size * (k == 'top14' ? 0.34 : 0.42), w: 800, h: 1)));
    if (u == null) return fallback;
    Widget im = u.startsWith('asset:') ? Image.asset(u.substring(6), width: size, height: size, fit: BoxFit.contain) : CachedNetworkImage(imageUrl: u, width: size, height: size, memCacheWidth: (size * 3).round(), fit: BoxFit.contain, errorWidget: (_, __, ___) => fallback);
    if (k == 'l1') im = ColorFiltered(colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn), child: im);
    return SizedBox(width: size, height: size, child: k == 'top14' ? ClipRRect(borderRadius: BorderRadius.circular(size * 0.22), child: im) : im);
  }
}

bool lgHasLogo(String k) => _lgLogo.containsKey(k);

League lgOf(String k) => leagues.firstWhere((l) => l.k == k);

/// compétitions connues seulement (une clé inconnue, venue d'une autre version par la synchro, ferait tout échouer)
List<String> knownLeagues(Iterable<String> keys) => [for (final k in keys) if (leagues.any((l) => l.k == k)) k];

const _f1Lab = {'FP1': 'Essais libres 1', 'FP2': 'Essais libres 2', 'FP3': 'Essais libres 3', 'Qual': 'Qualifications', 'Race': 'Course', 'SS': 'Qualif. sprint', 'SQ': 'Qualif. sprint', 'Sprint': 'Sprint', 'SR': 'Sprint'};

class Side {
  final String name, short, logo;
  final String? score;
  final int? color;      // couleur officielle du club (ESPN), 0xFFRRGGBB
  const Side(this.name, this.short, this.logo, this.score, [this.color]);
}

/// écusson d'une équipe ; sans logo (ou logo pas encore arrivé) : pastille aux couleurs du club avec ses initiales, jamais un vide
Widget crestOf(Side x, double s) {
  if (x.logo.isEmpty) return _initialsBadge(x, s);
  if (x.logo.startsWith('asset:')) return _logo(x.logo, s: s);
  return netLogo(x.logo, s, fallback: _initialsBadge(x, s));
}

Widget _initialsBadge(Side x, double s) {
  final words = x.short.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final ini = (words.length >= 2 ? '${words[0][0]}${words[1][0]}' : (words.isEmpty ? '?' : x.short.trim().substring(0, x.short.trim().length >= 2 ? 2 : 1))).toUpperCase();
  final c = Color(x.color ?? 0xFF3A4668);
  final dark = c.computeLuminance() < 0.5;
  return Container(
    width: s,
    height: s,
    alignment: Alignment.center,
    decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c, Color.lerp(c, Colors.black, 0.35)!]), border: Border.all(color: Colors.white24, width: s > 40 ? 2 : 1)),
    child: Text(ini, style: T(s * 0.38, w: 800, color: dark ? Colors.white : const Color(0xFF111111))),
  );
}

class Ev {
  final String id, lg, st, det, lieu;
  final int ts;
  final Side h, a;
  final bool f1;
  const Ev(this.id, this.lg, this.ts, this.st, this.det, this.h, this.a, this.lieu, this.f1);
  bool get live => st == 'in';
  bool get post => st == 'post';
}

/// scores cachés (Sport › « Scores masqués ») : matchs terminés et en direct ; toucher une carte terminée le dévoile
bool spoilHide(Ev e) => Store.flag('sport_nospoil', false) && !e.f1 && (e.post || e.live) && !SportCard.revealed.contains(e.id);

/// l'une des deux équipes est suivie (Réglages › Sport › Mes équipes)
bool followed(Ev e) {
  if (e.f1) return false;
  final t = {for (final x in Store.sportTeams) x.toLowerCase()};
  return t.contains(e.h.name.toLowerCase()) || t.contains(e.a.name.toLowerCase());
}

/// derniers matchs chargés (sert à proposer les équipes à suivre sans tout recharger)
List<Ev> lastEvents = const [];

String _clubLogo(String name, String logo) {
  if (logo.isNotEmpty && !logo.contains('/countries/')) return logo;
  final n = name.toLowerCase();
  for (final c in const ['perpignan', 'bayonne', 'vannes']) {
    if (n.contains(c)) return 'asset:assets/clubs/$c.png';
  }
  return logo.contains('/countries/') ? '' : logo;
}

/// accès partagé (écran de détail d'un événement terminé)
Future<dynamic> espnJson(String url) => _json(url);

int? _hex(Object? v) {
  final t = '${v ?? ''}'.replaceAll('#', '');
  final n = t.length == 6 ? int.tryParse(t, radix: 16) : null;
  return n == null ? null : 0xFF000000 | n;
}

/// couleurs des deux équipes : couleur du club si elle est assez claire pour se voir sur fond noir, sinon celle de la compétition ; si elles se ressemblent, l'extérieur passe en clair
(Color, Color) evColors(Ev e) {
  final l = lgOf(e.lg);
  Color pick(Side s) {
    final c = s.color;
    if (c == null) return l.color;
    final col = Color(c);
    return col.computeLuminance() < 0.035 ? l.color : col;
  }
  final a = pick(e.h);
  var b = pick(e.a);
  final d = (a.red - b.red).abs() + (a.green - b.green).abs() + (a.blue - b.blue).abs();
  if (d < 110) b = Color.lerp(l.color, const Color(0xFFE9ECF3), 0.7)!;
  return (a, b);
}
Widget evLogo(String u, {double s = 26}) => _logo(u, s: s);

String _d(DateTime t) => '${t.year}${t.month.toString().padLeft(2, '0')}${t.day.toString().padLeft(2, '0')}';

/// au plus 10 appels à la fois : des centaines de demandes simultanées saturent la box (délais, essais en double) et ralentissent tout
int _inflight = 0;
final _waiters = <Completer<void>>[];
Future<void> _slot() async {
  if (_inflight < 10) {
    _inflight++;
    return;
  }
  final c = Completer<void>();
  _waiters.add(c);
  await c.future;
}

void _free() {
  if (_waiters.isNotEmpty) {
    _waiters.removeAt(0).complete();
  } else {
    _inflight--;
  }
}

Future<dynamic> _json(String url) async {
  await _slot();
  try {
    final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) throw Exception('http ${r.statusCode}');
    return jsonDecode(utf8.decode(r.bodyBytes));
  } finally {
    _free();
  }
}

/// compétitions sans match prévu (pause) : le balayage lointain n'est refait que toutes les 6 h
final _lgPause = <String, int>{};
bool _paused(String k) => (_lgPause[k] ?? 0) > DateTime.now().millisecondsSinceEpoch;


Future<List<Ev>> fetchLeague(League l) async {
  final out = <Ev>[];
  final now = DateTime.now().toUtc();
  try {
    if (l.k == 'f1') {
      for (final y in {now.year, if (now.month >= 11) now.year + 1}) {
        try {
          final d = await _json('https://site.api.espn.com/apis/site/v2/sports/${l.espn}/scoreboard?dates=$y');
          for (final e in (d['events'] as List? ?? [])) {
            for (final c in (e['competitions'] as List? ?? [])) {
              final ab = (c['type']?['abbreviation'] ?? '?') as String;
              final st = (c['status']?['type'] ?? {}) as Map;
              final gp = '${e['shortName'] ?? e['name'] ?? ''}'.replaceFirst(RegExp(r'^.*? (?=[A-ZÉ][^ ]+ (Grand Prix|GP)$)'), '').trim();
              final lab = _f1Lab[ab] ?? ab;
              final win = (c['competitors'] as List? ?? []).cast<Map>().where((x) => x['winner'] == true).toList();
              out.add(Ev('f1:${e['id']}:$ab', 'f1', DateTime.parse('${c['date']}').millisecondsSinceEpoch ~/ 1000, '${st['state'] ?? 'pre'}', '${st['shortDetail'] ?? ''}',
                  Side('${e['name'] ?? gp}', gp, '', null), Side(lab, lab, '', st['state'] == 'post' && win.isNotEmpty ? '${win.first['athlete']?['shortName'] ?? ''}' : null),
                  '${e['circuit']?['fullName'] ?? ''}', true));
            }
          }
        } catch (_) {}
      }
    } else if (l.k == 'ufc') {
      // une carte = un événement : on affiche le combat principal (dernier de la liste), un seul appel pour toute l'année
      for (final y in {now.year, if (now.month >= 11) now.year + 1}) {
        try {
          final d = await _json('https://site.api.espn.com/apis/site/v2/sports/${l.espn}/scoreboard?dates=$y');
          for (final e in (d['events'] as List? ?? [])) {
            try {
              final comps = (e['competitions'] as List).cast<Map>();
              final main = comps.last;
              final fs = (main['competitors'] as List).cast<Map>();
              if (fs.length < 2) continue;
              Side side(Map x) {
                final a = (x['athlete'] ?? {}) as Map;
                final nm = '${a['displayName'] ?? a['fullName'] ?? '?'}';
                return Side(nm, '${a['shortName'] ?? nm}', '${(a['flag'] ?? {})['href'] ?? ''}', null);
              }
              final st = ((e['status'] ?? main['status'])?['type'] ?? {}) as Map;
              out.add(Ev('ufc:${e['id']}', 'ufc', DateTime.parse('${main['date'] ?? e['date']}').millisecondsSinceEpoch ~/ 1000, '${st['state'] ?? 'pre'}', '${e['name'] ?? ''}',
                  side(fs[0]), side(fs[1]), '${main['venue']?['fullName'] ?? ''}', false));
            } catch (_) {}
          }
        } catch (_) {}
      }
    } else {
      // l'API n'accepte qu'un jour à la fois : hier jusqu'à +14 jours, puis plus loin si rien n'est prévu (pause du championnat)
      var failed = 0;
      Future<void> scan(int from, int to) async {
        // un jour qui échoue est redemandé une fois ; s'il échoue encore, on le signale pour garder les matchs déjà connus
        Future<dynamic> day(int i) async {
          final u = 'https://site.api.espn.com/apis/site/v2/sports/${l.espn}/scoreboard?dates=${_d(now.add(Duration(days: i)))}';
          for (var t = 0; t < 2; t++) {
            try {
              return await _json(u);
            } catch (_) {
              if (t == 0) await Future<void>.delayed(const Duration(milliseconds: 700));
            }
          }
          failed++;
          return null;
        }

        final days = await Future.wait([for (var i = from; i <= to; i++) day(i)]);
        for (final d in days) {
          if (d == null) continue;
          for (final e in (d['events'] as List? ?? [])) {
            try {
              final c = (e['competitions'] as List).first as Map;
              final st = ((c['status'] ?? e['status'])?['type'] ?? {}) as Map;
              final t = <String, Side>{};
              for (final x in (c['competitors'] as List).cast<Map>()) {
                final tm = (x['team'] ?? {}) as Map;
                final nm = '${tm['displayName'] ?? tm['name'] ?? '?'}';
                final lg0 = tm['logos'];
                final logo = '${tm['logo'] ?? (lg0 is List && lg0.isNotEmpty ? lg0[0]['href'] : '')}';
                t['${x['homeAway'] ?? (t.containsKey('home') ? 'away' : 'home')}'] = Side(nm, '${tm['shortDisplayName'] ?? nm}', _clubLogo(nm, logo), x['score'] == null ? null : '${x['score']}', _hex(tm['color']));
              }
              final ts0 = DateTime.parse('${e['date']}').millisecondsSinceEpoch ~/ 1000;
              var det0 = '${st['shortDetail'] ?? ''}';
              final stat = (c['status'] ?? e['status']) as Map?;
              // rugby : le fournisseur de scores renvoie une horloge figée (« 1' ») ; on estime la minute d'après le coup d'envoi (2 × 40 min, mi-temps ~15 min)
              if ('${st['state']}' == 'in' && l.espn.startsWith('rugby/') && ((stat?['clock'] as num?) ?? 0) == 0) {
                final el = (DateTime.now().millisecondsSinceEpoch ~/ 1000 - ts0) / 60;
                final per = (stat?['period'] as num?)?.toInt() ?? (el > 50 ? 2 : 1);
                final m = per <= 1 ? el.clamp(1, 40) : (40 + (el - 55)).clamp(41, 80);
                det0 = "${m.round()}'";
              }
              out.add(Ev('${l.k}:${e['id']}', l.k, ts0, '${st['state'] ?? 'pre'}', det0,
                  t['home'] ?? const Side('?', '?', '', null), t['away'] ?? const Side('?', '?', '', null), '${c['venue']?['fullName'] ?? ''}', false));
            } catch (_) {}
          }
        }
      }

      await scan(-1, 8);
      final nowS = now.millisecondsSinceEpoch ~/ 1000;
      bool upcoming() => out.any((e) => e.st != 'post' && e.ts > nowS - 10800);
      if (!upcoming() && !_paused(l.k)) {
        await scan(9, 24);      // d'abord les deux prochaines semaines, la suite seulement si rien n'est trouvé
        if (!upcoming()) await scan(25, 70);
        if (!upcoming() && failed == 0) _lgPause[l.k] = DateTime.now().millisecondsSinceEpoch + 6 * 3600 * 1000;
      }
      // le serveur n'a pas répondu pour certains jours : on garde les matchs déjà connus de cette compétition plutôt que de les faire disparaître
      final old = _lgCache[l.k];
      if (failed > 0 && old != null) {
        final have = {for (final e in out) e.id};
        out.addAll(old.where((e) => !have.contains(e.id)));
      }
      if (failed == 0 || out.isNotEmpty) _lgCache[l.k] = List.of(out);
    }
  } catch (_) {
    final old = _lgCache[l.k];
    if (out.isEmpty && old != null) out.addAll(old);
  }
  return out;
}

/// derniers matchs connus par compétition (secours si ESPN ne répond pas)
final _lgCache = <String, List<Ev>>{};

// ---- copie des derniers matchs sur l'appareil : l'onglet Sport s'affiche tout de suite, la mise à jour arrive ensuite
final sportFresh = ValueNotifier<List<Ev>?>(null);
/// avancement de la mise à jour des compétitions (terminées, total) ; null = rien en cours
final sportProgress = ValueNotifier<(int, int)?>(null);
int _sportRun = 0;
int _cacheAt = 0;      // heure de la copie lue sur l'appareil
String _curKeys = '';

Map<String, dynamic> _sideJ(Side x) => {'n': x.name, 's': x.short, 'g': x.logo, 'c': x.score, 'k': x.color};
Side _sideFrom(Map m) => Side('${m['n']}', '${m['s']}', '${m['g']}', m['c'] == null ? null : '${m['c']}', (m['k'] as num?)?.toInt());

Future<File?> _sportFile() async {
  if (kIsWeb) return null;
  try {
    return File('${(await getApplicationSupportDirectory()).path}/sport_cache.json');
  } catch (_) {
    return null;
  }
}

Future<List<Ev>> _readSportCache(String keys) async {
  try {
    final f = await _sportFile();
    if (f == null || !await f.exists()) return [];
    final m = jsonDecode(await f.readAsString()) as Map;
    _cacheAt = (m['at'] as num?)?.toInt() ?? 0;
    if (m['k'] != keys || DateTime.now().millisecondsSinceEpoch - ((m['at'] as num?)?.toInt() ?? 0) > 36 * 3600 * 1000) return [];
    return [
      for (final x in (m['ev'] as List).cast<Map>())
        Ev('${x['i']}', '${x['l']}', (x['t'] as num).toInt(), '${x['s']}', '${x['d']}', _sideFrom((x['h'] as Map)), _sideFrom((x['a'] as Map)), '${x['p']}', x['f'] == true),
    ];
  } catch (_) {
    return [];
  }
}

Future<void> _writeSportCache(String keys, List<Ev> l) async {
  try {
    final f = await _sportFile();
    if (f == null) return;
    await f.writeAsString(jsonEncode({
      'k': keys,
      'at': DateTime.now().millisecondsSinceEpoch,
      'ev': [for (final e in l.take(400)) {'i': e.id, 'l': e.lg, 't': e.ts, 's': e.st, 'd': e.det, 'p': e.lieu, 'f': e.f1, 'h': _sideJ(e.h), 'a': _sideJ(e.a)}],
    }));
  } catch (_) {}
}

/// affiche tout de suite les derniers matchs connus (si on en a), puis remplace par les matchs à jour dès qu'ils arrivent (`sportFresh`)
Future<List<Ev>> fetchSport(Iterable<String> keys) async {
  final ks = keys.toList()..sort();
  final id = ks.join(',');
  _curKeys = id;
  final cached = await _readSportCache(id);
  if (cached.isNotEmpty && DateTime.now().millisecondsSinceEpoch - _cacheAt < 5 * 60 * 1000) {      // mis à jour il y a moins de 5 min : pas de nouveau tour (le direct a sa propre mise à jour)
    lastEvents = cached;
    return cached;
  }
  // sinon, ce qu'on sait déjà des compétitions conservées : l'onglet s'affiche tout de suite, la nouvelle compétition arrive dès qu'elle est chargée
  final known = cached.isNotEmpty ? cached : [for (final e in lastEvents) if (ks.contains(e.lg)) e];
  if (known.isNotEmpty) {
    lastEvents = known;
    unawaited(_fetchSportNet(keys, base: known, onPart: (p) {
      if (_curKeys == id) sportFresh.value = p;
    }).then((f) {
      if (f.isEmpty) return;
      unawaited(_writeSportCache(id, f));
      if (_curKeys == id) sportFresh.value = f;
    }));
    return known;
  }
  final f = await _fetchSportNet(keys);
  if (f.isNotEmpty) unawaited(_writeSportCache(id, f));
  return f;
}

/// scores en direct : redemande seulement les compétitions qui ont un match en cours, puis met à jour l'affichage
Future<void> refreshLive() async {
  final ks = {for (final e in lastEvents) if (e.live) e.lg};
  if (ks.isEmpty) return;
  try {
    final fresh = await Future.wait([for (final k in ks) fetchLeague(lgOf(k))]);
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final merged = [
      ...lastEvents.where((e) => !ks.contains(e.lg)),
      for (final f in fresh) ...f.where((e) => e.live || (e.ts > now - 86400 && e.ts < now + 75 * 86400)),
    ]..sort((a, b) => a.live != b.live ? (a.live ? -1 : 1) : a.ts.compareTo(b.ts));
    if (merged.isEmpty) return;
    String sig(List<Ev> l) => l.map((e) => '${e.id}|${e.st}|${e.h.score}|${e.a.score}|${e.det}').join(',');
    if (sig(merged) == sig(lastEvents)) return;      // rien n'a changé : on ne refait pas l'accueil pour rien
    lastEvents = merged;
    unawaited(_writeSportCache(_curKeys, merged));
    sportFresh.value = merged;
  } catch (_) {}
}

/// matchs en cours ou à venir (15 jours) + derniers résultats (24 h)
Future<List<Ev>> _fetchSportNet(Iterable<String> keys, {List<Ev> base = const [], void Function(List<Ev>)? onPart}) async {
  final ls = knownLeagues(keys);
  final run = ++_sportRun;
  final done = <String, List<Ev>>{};
  sportProgress.value = (0, ls.length);
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  List<Ev> assemble() {
    final l = [
      for (final k in ls) ...(done[k] ?? [for (final e in base) if (e.lg == k) e])
    ].where((e) => e.live || (e.ts > now - 86400 && e.ts < now + 75 * 86400)).toList();
    l.sort((a, b) {
      if (a.live != b.live) return a.live ? -1 : 1;
      return a.ts.compareTo(b.ts);
    });
    return l;
  }

  await Future.wait([
    for (final k in ls)
      fetchLeague(lgOf(k)).then((r) {
        done[k] = r;
        if (run == _sportRun) {
          sportProgress.value = (done.length, ls.length);
          if (done.length < ls.length && onPart != null && r.isNotEmpty) onPart(assemble());      // la compétition qui vient d'arriver s'affiche sans attendre les autres
        }
      })
  ]);
  if (run == _sportRun) sportProgress.value = null;
  final l = assemble();
  lastEvents = l;
  return l;
}

const _jours = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];

String whenLabel(Ev e, {bool day = true}) {
  final t = DateTime.fromMillisecondsSinceEpoch(e.ts * 1000);
  final hm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  if (!day) return hm;
  final n = DateTime.now();
  final d0 = DateTime(n.year, n.month, n.day), d1 = DateTime(t.year, t.month, t.day);
  final diff = d1.difference(d0).inDays;
  final dn = diff == 0 ? L.tr('Aujourd\'hui') : diff == 1 ? L.tr('Demain') : diff == -1 ? L.tr('Hier') : '${L.tr(_jours[t.weekday - 1])} ${t.day}';
  return '$dn · $hm';
}

Widget _logo(String u, {double s = 26}) {
  if (u.isEmpty) return SizedBox(width: s, height: s);
  if (u.startsWith('asset:')) return Image.asset(u.substring(6), width: s, height: s, fit: BoxFit.contain);
  return netLogo(u, s);
}

class _PulseVsync implements TickerProvider {
  const _PulseVsync();
  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
}

/// une seule horloge pour toutes les pastilles « direct » : elle ne tourne que tant qu'au moins une est affichée
class _PulseClock {
  static AnimationController? _c;
  static int _n = 0;
  static AnimationController attach() {
    _c ??= AnimationController(vsync: const _PulseVsync(), duration: const Duration(milliseconds: 1800));
    if (_n++ == 0) _c!.repeat();
    return _c!;
  }

  static void detach() {
    if (--_n <= 0) {
      _n = 0;
      _c?.stop();
    }
  }
}

class _PulseDot extends StatefulWidget {
  final Color color;
  final double size;
  const _PulseDot({required this.color, this.size = 7});
  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> {
  AnimationController? _c;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // page cachée (vidéo par-dessus) : l'horloge s'arrête
    final on = !Perf.lite && !Device.tv && TickerMode.of(context);
    if (on && _c == null) {
      _c = _PulseClock.attach();
    } else if (!on && _c != null) {
      _PulseClock.detach();
      _c = null;
    }
  }

  @override
  void dispose() {
    if (_c != null) _PulseClock.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    Widget dot(double t) => Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle, boxShadow: t == 0 ? null : [BoxShadow(color: widget.color.withOpacity(0.55 * (1 - t)), spreadRadius: 6 * t)]),
        );
    if (c == null) return dot(0);
    return SizedBox(width: widget.size + 12, height: widget.size + 12, child: Center(child: AnimatedBuilder(animation: c, builder: (_, __) => dot(c.value))));
  }
}

const _tab = [ui.FontFeature.tabularFigures()];

/// carte de match COMPACTE (grille et rangée de l'accueil) : deux équipes, heure ou score, chaîne de couleur de la compétition ; équipes suivies en surbrillance, mode sans spoil
class SportCard extends StatelessWidget {
  final Ev e;
  final double? width;
  final VoidCallback onTap;
  final bool noDay;
  final VoidCallback? onLong;      // appui long : suivre / ne plus suivre une des deux équipes
  const SportCard({super.key, required this.e, required this.onTap, this.width, this.noDay = false, this.onLong});

  /// matchs terminés dont le score a été découvert en touchant la carte (mode sans spoil)
  static final revealed = <String>{};
  static final tick = ValueNotifier<int>(0);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: tick,
        builder: (_, __, ___) {
          final z = Device.tv ? 1.3 : (isWide(context) ? 1.15 : 1.0);      // télé : textes plus grands (lisibles à 3 m)
          final l = lgOf(e.lg);
          final hide = spoilHide(e);
          final mine = followed(e);
          final w = e.post && !e.f1 && !hide ? (int.tryParse(e.h.score ?? '') ?? 0).compareTo(int.tryParse(e.a.score ?? '') ?? 0) : 0;
          final star = Store.sportTeams.map((x) => x.toLowerCase()).toSet();
          Widget row(Side s, bool lost) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.5),
                child: Row(children: [
                  crestOf(s, 20 * z),
                  const SizedBox(width: 9),
                  Expanded(child: Text(s.short, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(14 * z, w: star.contains(s.name.toLowerCase()) ? 800 : 600, color: lost ? kMut : kText))),
                  if (star.contains(s.name.toLowerCase())) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.star_rounded, size: 13, color: Color(0xFFFFC857))),
                  if (!e.f1 && e.st != 'pre' && s.score != null && !hide) Padding(padding: const EdgeInsets.only(left: 8), child: Text(s.score!, style: T(17 * z, w: 900, color: lost ? kMut : kText).copyWith(fontFeatures: _tab))),
                ]),
              );
          final when = whenLabel(e, day: !noDay);
          final mins = e.st == 'pre' ? ((e.ts * 1000 - DateTime.now().millisecondsSinceEpoch) / 60000).ceil() : 0;
          final (c1, c2) = evColors(e);
          final minute = e.live && !e.f1 ? int.tryParse(RegExp(r'\d+').firstMatch(e.det)?.group(0) ?? '') : null;
          final total = l.espn.startsWith('rugby') ? 80 : (l.espn.startsWith('soccer') ? 90 : 0);
          final right = e.live
              ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const _PulseDot(color: Color(0xFFE5484D)),
                  const SizedBox(height: 2),
                  Text('DIRECT', style: T(10 * z, w: 800, ls: 0.04, color: const Color(0xFFFF7A80))),
                ])
              : e.post
                  ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(hide ? Icons.visibility_off_rounded : Icons.check_rounded, size: 15 * z, color: kMut),
                      const SizedBox(height: 3),
                      Text(hide ? 'Score\nmasqué' : 'Terminé', textAlign: TextAlign.center, style: T(10 * z, w: 600, color: kMut, h: 1.15)),
                    ])
                  : (mins > 0 && mins <= 90)
                      ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text('dans', style: T(10 * z, w: 650, color: const Color(0xFF7DFFB0))),
                          Text('$mins min', maxLines: 1, style: T(15 * z, w: 850, color: const Color(0xFF7DFFB0)).copyWith(fontFeatures: _tab)),
                        ])
                      : FittedBox(fit: BoxFit.scaleDown, child: Text(when.replaceFirst(' · ', '\n'), textAlign: TextAlign.center, softWrap: false, style: T(12.5 * z, w: 700, h: 1.25).copyWith(fontFeatures: _tab)));
          return SizedBox(
            width: width,
            child: FocusCard(
              onTap: hide && e.post
                  ? () {
                      revealed.add(e.id);
                      tick.value++;
                    }
                  : onTap,
              radius: 14,
              onLong: hide ? null : onLong,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color.alphaBlend(l.color.withOpacity(mine ? 0.40 : 0.22), const Color(0xFF12151C)), const Color(0xFF12151C)]),
                  border: Border.all(color: e.live ? const Color(0xFFE5484D) : (mine ? const Color(0xFFFFC857).withOpacity(0.7) : l.color.withOpacity(0.38)), width: mine ? 1.2 : 0.8),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(fit: StackFit.passthrough, children: [
                  if (Device.tv && !e.f1)
                    IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Container(width: 4, decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c1, c2]))),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
                            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              Row(children: [
                                LgIcon(e.lg, size: 22 * z),
                                const SizedBox(width: 8),
                                Flexible(child: Text(l.n, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(11.5 * z, w: 650, color: kMut))),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        e.live ? (minute != null ? '● $minute\'' : '● EN DIRECT') : e.post ? (hide ? 'Score masqué' : 'Terminé') : (mins > 0 && mins <= 90) ? 'dans $mins min' : when,
                                        maxLines: 1,
                                        style: T(12 * z, w: 800, color: e.live ? const Color(0xFFFF7A80) : (e.post ? kMut : ((mins > 0 && mins <= 90) ? const Color(0xFF7DFFB0) : Colors.white))).copyWith(fontFeatures: _tab),
                                      ),
                                    ),
                                  ),
                                ),
                              ]),
                              const SizedBox(height: 6),
                              row(e.h, w < 0),
                              row(e.a, w > 0),
                            ]),
                          ),
                        ),
                      ]),
                    )
                  else
                  IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Container(width: 4, decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c1, c2]))),
                    Container(width: 56 * z, alignment: Alignment.center, color: const Color(0x1F000000), child: LgIcon(e.lg, size: 34 * z)),      // logo de la compétition, à gauche et en grand
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(11, 8, 8, 8),
                        child: e.f1
                            ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                                Text(e.h.short, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(14.5 * z, w: 720)),
                                const SizedBox(height: 2),
                                Text(e.a.short + (e.post && e.a.score != null && e.a.score!.isNotEmpty ? '  ·  🏆 ${e.a.score}' : ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: T(12.5 * z, w: 500, color: kMut)),
                              ])
                            : Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [row(e.h, w < 0), row(e.a, w > 0)]),
                      ),
                    ),
                    if (!(e.post && !hide && !e.f1))      // match terminé avec score visible : pas de colonne « Terminé », le score suffit
                      Container(
                        width: 78 * z,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        color: const Color(0x14000000),
                        child: Center(child: right),
                      ),
                  ]),
                  ),
                  if (minute != null && total > 0) Positioned(left: 0, right: 0, bottom: 0, child: LinearProgressIndicator(value: (minute / total).clamp(0.0, 1.0), minHeight: 3, backgroundColor: const Color(0x14FFFFFF), color: const Color(0xFFE5484D))),
                ]),
              ),
            ),
          );
        },
      );
}

/// motif discret selon le sport : ligne et rond de touche (foot), lignes du terrain (rugby), damier (course)
class _Motif extends CustomPainter {
  final League l;
  const _Motif(this.l);
  @override
  void paint(Canvas c, Size s) {
    final sport = l.espn.split('/').first;
    final line = Paint()
      ..color = Colors.white.withOpacity(0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    if (sport == 'soccer') {
      c.drawCircle(Offset(s.width * 0.8, s.height * 0.5), s.height * 0.42, line);
      c.drawLine(Offset(s.width * 0.8, 0), Offset(s.width * 0.8, s.height), line);
    } else if (sport == 'rugby') {
      for (var i = 0; i < 4; i++) {
        final x = s.width * (0.55 + i * 0.13);
        c.drawLine(Offset(x, 0), Offset(x, s.height), line);
      }
    } else if (sport == 'racing') {
      final f = Paint()..color = Colors.white.withOpacity(0.05);
      final cell = s.height / 4;
      for (var r = 0; r < 4; r++) {
        for (var q = 0; q < 5; q++) {
          if ((r + q).isEven) c.drawRect(Rect.fromLTWH(s.width - cell * 5 + q * cell, r * cell, cell, cell), f);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Motif old) => old.l.k != l.k;
}

const _jfull = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];
const _mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];

String dayTitle(Ev e) {
  final t = DateTime.fromMillisecondsSinceEpoch(e.ts * 1000);
  final n = DateTime.now();
  final diff = DateTime(t.year, t.month, t.day).difference(DateTime(n.year, n.month, n.day)).inDays;
  if (diff == 0) return L.tr('Aujourd\'hui');
  if (diff == 1) return L.tr('Demain');
  return '${L.tr(_jfull[t.weekday - 1])} ${t.day} ${L.tr(_mois[t.month - 1])}';
}

/// décor de la grande carte : projecteurs en haut, terrain (ou piste) en bas ; dessin simple, sans image ni flou (léger pour les boîtiers)
class _Stadium extends CustomPainter {
  final League l;
  final bool live;
  const _Stadium(this.l, this.live);
  @override
  void paint(Canvas c, Size s) {
    final sport = l.espn.split('/').first;
    final tint = Color.lerp(l.color, Colors.white, 0.35)!;
    for (final x in [0.12, 0.88]) {
      c.drawCircle(Offset(s.width * x, 0), s.height * 0.7, Paint()..shader = ui.Gradient.radial(Offset(s.width * x, 0), s.height * 0.7, [tint.withOpacity(0.30), tint.withOpacity(0)]));
    }
    final top = s.height * 0.70;
    if (sport == 'racing') {
      c.drawRect(Rect.fromLTWH(0, top, s.width, s.height - top), Paint()..shader = ui.Gradient.linear(Offset(0, top), Offset(0, s.height), [const Color(0x00000000), const Color(0xFF1B1D24)]));
      final k = s.height * 0.035;
      for (var i = 0; i * k * 2 < s.width; i++) {
        c.drawRect(Rect.fromLTWH(i * k * 2, s.height - k, k, k), Paint()..color = const Color(0xFFE5484D).withOpacity(0.8));
        c.drawRect(Rect.fromLTWH(i * k * 2 + k, s.height - k, k, k), Paint()..color = Colors.white.withOpacity(0.8));
      }
    } else {
      final g = sport == 'basketball' ? const Color(0xFFB8742E) : const Color(0xFF1E8A4C);
      c.drawRect(Rect.fromLTWH(0, top, s.width, s.height - top), Paint()..shader = ui.Gradient.linear(Offset(0, top), Offset(0, s.height), [g.withOpacity(0), g.withOpacity(0.55)]));
      final line = Paint()
        ..color = Colors.white.withOpacity(0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      c.drawLine(Offset(0, top + (s.height - top) * 0.45), Offset(s.width, top + (s.height - top) * 0.45), line);
      c.drawOval(Rect.fromCenter(center: Offset(s.width / 2, top + (s.height - top) * 0.45), width: s.height * 0.5, height: s.height * 0.14), line);
    }
    if (live) {
      final dot = Paint()..color = Colors.white.withOpacity(0.18);
      for (var i = 0; i < 26; i++) {
        c.drawCircle(Offset(s.width * (i / 25), s.height * (0.58 + (i % 3) * 0.018)), 1.3, dot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Stadium o) => o.l.k != l.k || o.live != live;
}

/// pastille « EN DIRECT » (rouge, point blanc) + minute / état
Widget livePill(Ev e) => Container(
      padding: const EdgeInsets.fromLTRB(11, 5, 13, 5),
      decoration: BoxDecoration(color: const Color(0xFFE5484D), borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const _PulseDot(color: Colors.white),
        const SizedBox(width: 4),
        Text('EN DIRECT', style: T(12, w: 850, ls: 0.06)),
        if (e.det.isNotEmpty && !e.f1 && e.det.length <= 10) ...[const SizedBox(width: 8), Text(e.det, style: T(12, w: 650))],
      ]),
    );

/// tableau de score : écussons, score, minute (grande carte et feuille « Où le voir »)
class EvScoreboard extends StatelessWidget {
  final Ev e;
  final double crest, scoreSize;
  const EvScoreboard({super.key, required this.e, this.crest = 84, this.scoreSize = 52});

  @override
  Widget build(BuildContext context) {
    final l = lgOf(e.lg);
    if (e.f1) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Text(e.h.short.toUpperCase(), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: T(scoreSize * 0.62, w: 850, ls: -0.02)),
        const SizedBox(height: 4),
        Text(e.a.short, textAlign: TextAlign.center, style: T(scoreSize * 0.36, w: 650, color: Color.lerp(l.color, Colors.white, 0.75)!)),
        if (e.lieu.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(e.lieu, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(13, color: kMut))),
      ]);
    }
    Widget side(Side x) => Column(mainAxisSize: MainAxisSize.min, children: [
          crestOf(x, crest),
          const SizedBox(height: 8),
          Text(x.short, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: T(15, w: 750)),
        ]);
    final hide = spoilHide(e);
    final mid = hide
        ? Text('Score masqué', style: T(16, w: 650, color: kMut))
        : e.live || e.post
        ? Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${e.h.score ?? 0}  –  ${e.a.score ?? 0}', style: T(scoreSize, w: 900, ls: -0.02).copyWith(fontFeatures: _tab)),
            if (e.live && e.det.isNotEmpty) Text(e.det, style: T(15, w: 700, color: const Color(0xFFFF8A8F))),
          ])
        : Text('VS', style: T(scoreSize * 0.45, w: 800, color: kMut));
    final nameLine = e.lg == 'ufc' && e.det.isNotEmpty ? Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(e.det, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(14, w: 700, color: Color.lerp(l.color, Colors.white, 0.7)!))) : null;
    final row = Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: side(e.h)),
      Padding(padding: EdgeInsets.only(top: crest * 0.18), child: mid),
      Expanded(child: side(e.a)),
    ]);
    return nameLine == null ? row : Column(mainAxisSize: MainAxisSize.min, children: [nameLine, row]);
  }
}

/// poids d'une affiche : la plus grosse passe en grande carte quand plusieurs matchs sont en direct (mes équipes d'abord, géré avant)
const _lgWeight = {'ucl': 100, 'wc': 100, 'euro': 100, 'cwc': 95, 'cc': 92, 'pl': 90, 'liga': 88, 'bund': 86, 'seriea': 85, 'top14': 84, 'l1': 82, 'el': 78, 'f1': 76, 'six': 90, 'rwc': 100, 'nba': 80, 'nfl': 80, 'ufc': 72, 'cdf': 70, 'chal': 70, 'l2': 55};
Ev bestEv(List<Ev> l) {
  final o = [...l];
  o.sort((a, b) => (_lgWeight[b.lg] ?? 50).compareTo(_lgWeight[a.lg] ?? 50));
  return o.first;
}

/// grande carte du prochain match / du match en cours
class SportHero extends StatefulWidget {
  final Ev e;
  final VoidCallback onTap;
  const SportHero({super.key, required this.e, required this.onTap});
  @override
  State<SportHero> createState() => _SportHeroState();
}

class _SportHeroState extends State<SportHero> {
  @override
  Widget build(BuildContext context) {
    final e = widget.e;
    final l = lgOf(e.lg);
    final hidden = spoilHide(e);
    final hc = evColors(e);
    final scoreNow = !e.f1 && !hidden && (e.live || e.post);
    String sc(Side x) => '${x.score ?? 0}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: FocusCard(
        onTap: hidden && e.post ? () => setState(() => SportCard.revealed.add(e.id)) : widget.onTap,
        radius: 30,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: e.live ? const Color(0x99E5484D) : const Color(0x24FFFFFF), width: 1.2),
            color: const Color(0xFF0B0C13),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(children: [
            // lueurs aux couleurs des deux équipes + écussons géants très estompés derrière
            Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(-1.0, -0.2), radius: 1.15, colors: [hc.$1.withOpacity(0.55), hc.$1.withOpacity(0)])))))),
            Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(1.0, 0.9), radius: 1.15, colors: [hc.$2.withOpacity(0.55), hc.$2.withOpacity(0)])))))),
            Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [l.color.withOpacity(0.0), l.color.withOpacity(0.22)])))))
            ,
            if (!Perf.lite && lgHasLogo(e.lg) && e.lg != 'l2')
              Positioned(right: -70, top: -80, child: IgnorePointer(child: RepaintBoundary(child: ColorFiltered(colorFilter: const ColorFilter.matrix(<double>[0.33, 0.33, 0.33, 0, 60, 0.33, 0.33, 0.33, 0, 60, 0.33, 0.33, 0.33, 0, 60, 0, 0, 0, 0.09, 0]), child: LgIcon(e.lg, size: 300))))),
            Positioned(left: 0, right: 0, bottom: 0, height: 5, child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [l.color, Color.lerp(l.color, Colors.white, 0.5)!])))),
            if (!Perf.lite && !e.f1) ...[
              Positioned(left: -70, top: 10, child: IgnorePointer(child: Opacity(opacity: 0.12, child: _logo(e.h.logo, s: 240)))),
              Positioned(right: -70, bottom: -10, child: IgnorePointer(child: Opacity(opacity: 0.12, child: _logo(e.a.logo, s: 240)))),
            ],
            Padding(
              padding: EdgeInsets.fromLTRB(18, Device.tv ? 9 : 16, 18, Device.tv ? 8 : 16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
              Center(
                child: e.live
                    ? livePill(e)
                    : Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(color: const Color(0x38000000), borderRadius: BorderRadius.circular(99), border: Border.all(color: const Color(0x26FFFFFF), width: 0.6)),
                        child: Text(whenLabel(e).toLowerCase(), style: T(13, w: 650)),
                      ),
              ),
              SizedBox(height: Device.tv ? 4 : 10),
              if (scoreNow)
                // score géant au centre, noms de chaque côté en bas
                Column(mainAxisSize: MainAxisSize.min, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
                      Text(sc(e.h), style: T(Device.tv ? 48 : 96, w: 900, ls: -0.04).copyWith(fontFeatures: _tab)),
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Container(width: 26, height: 5, decoration: BoxDecoration(color: const Color(0x66FFFFFF), borderRadius: BorderRadius.circular(3)))),
                      Text(sc(e.a), style: T(Device.tv ? 48 : 96, w: 900, ls: -0.04).copyWith(fontFeatures: _tab)),
                    ]),
                  ),
                  if (e.det.isNotEmpty && !e.live) Text(e.det, style: T(14, w: 650, color: kMut)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: Row(children: [crestOf(e.h, Device.tv ? 30 : 46), const SizedBox(width: 10), Flexible(child: Text(e.h.short, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(18, w: 800)))])),
                    const SizedBox(width: 10),
                    Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [Flexible(child: Text(e.a.short, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: T(18, w: 800))), const SizedBox(width: 10), crestOf(e.a, Device.tv ? 30 : 46)])),
                  ]),
                ])
              else
                EvScoreboard(e: e, crest: Device.tv ? 56 : 88, scoreSize: Device.tv ? 42 : 62),
              SizedBox(height: Device.tv ? 5 : 14),
              if (Device.tv)
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [LgIcon(e.lg, size: 24), const SizedBox(width: 9), Text(l.n, style: T(15, w: 750, color: Color.lerp(l.color, Colors.white, 0.75)!))])
              else
                Column(mainAxisSize: MainAxisSize.min, children: [
                  LgIcon(e.lg, size: 40),
                  const SizedBox(height: 6),
                  Text(l.n, style: T(14, w: 750, color: Color.lerp(l.color, Colors.white, 0.75)!)),
                ]),
              if (l.espn.startsWith('racing')) const SizedBox(height: 18),
            ]),
            ),
          ]),
        ),
      ),
    );
  }
}

const _lgSub = {
  'l1': 'Football · France',
  'l2': 'Football · France',
  'top14': 'Rugby · France',
  'cc': 'Rugby · Europe',
  'ucl': 'Football · Europe',
  'el': 'Football · Europe',
  'pl': 'Football · Angleterre',
  'liga': 'Football · Espagne',
  'f1': 'Course · Monde',
  'ufc': 'MMA · Monde',
  'seriea': 'Football · Italie',
  'bund': 'Football · Allemagne',
  'cdf': 'Football · France',
  'ecl': 'Football · Europe',
  'nl': 'Football · Europe',
  'euro': 'Football · Europe',
  'wc': 'Football · Monde',
  'cwc': 'Football · Monde',
  'por': 'Football · Portugal',
  'ned': 'Football · Pays-Bas',
  'six': 'Rugby · Europe',
  'trc': 'Rugby · Hémisphère sud',
  'rwc': 'Rugby · Monde',
  'prem': 'Rugby · Angleterre',
  'urc': 'Rugby · Europe',
  'chal': 'Rugby · Europe',
  'nba': 'Basketball · États-Unis',
  'nfl': 'Football américain · États-Unis',
  'nhl': 'Hockey · Amérique du Nord',
};

/// bandeau de la compétition choisie : couleurs, motif du sport, grand logo
class LeagueBanner extends StatelessWidget {
  final League l;
  final int matches;
  const LeagueBanner({super.key, required this.l, required this.matches});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
        child: Container(
          height: 104,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color.alphaBlend(l.color.withOpacity(0.62), const Color(0xFF0F1218)), Color.alphaBlend(l.color.withOpacity(0.14), const Color(0xFF0F1218))]),
            border: Border.all(color: l.color.withOpacity(0.6), width: 1),
          ),
          child: Stack(children: [
            Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Motif(l)))),
            if (!Perf.lite) Positioned(right: -10, top: -14, bottom: -14, child: IgnorePointer(child: Opacity(opacity: 0.2, child: LgIcon(l.k, size: 132)))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(children: [
                Container(width: 58, height: 58, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x26FFFFFF), width: 0.8)), child: LgIcon(l.k, size: 38)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.n, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(24, w: 850, ls: -0.03)),
                    const SizedBox(height: 3),
                    Text('${_lgSub[l.k] ?? ''}${matches > 0 ? ' · $matches match${matches > 1 ? 's' : ''} à venir' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T(13.5, w: 550, color: const Color(0xCCFFFFFF))),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      );
}

/// onglet Sport
class SportTab extends StatefulWidget {
  final Future<List<Ev>> future;
  final void Function(Ev) onOpen;
  final void Function(List<String>) onKeys;
  const SportTab({super.key, required this.future, required this.onOpen, required this.onKeys});
  @override
  State<SportTab> createState() => _SportTabState();
}

class _SportTabState extends State<SportTab> {
  bool onlyLive = false;
  String day = '';      // jour choisi dans le ruban (téléphone) ; vide = tous
  Timer? _liveT;
  String _savedKey = '';      // choix (sport, compétition, mes équipes, en direct) déjà enregistré : il est retrouvé à chaque ouverture et suit le compte sur tes autres appareils

  String _selKey() => '$sp|$lg|${mine ? 1 : 0}|${onlyLive ? 1 : 0}';

  void _loadSel() {
    final p = Store.str('sport_sel').split('|');
    if (p.length == 4) {
      sp = p[0];
      lg = p[1];
      mine = p[2] == '1';
      onlyLive = p[3] == '1';
    }
    _savedKey = _selKey();
  }

  /// la synchro du compte vient d'apporter un autre choix : on le reprend
  void _remoteSel() {
    if (!mounted) return;
    final v = Store.str('sport_sel');
    if (v.isNotEmpty && v != _selKey() && v != _savedKey) setState(_loadSel);
  }

  @override
  void initState() {
    super.initState();
    _loadSel();
    Aurora.tick.addListener(_remoteSel);
    // scores en direct : mise à jour toutes les minutes, seulement des compétitions qui ont un match en cours
    _liveT = Timer.periodic(const Duration(seconds: 60), (_) {
      if (mounted && lastEvents.any((e) => e.live)) unawaited(refreshLive());
    });
  }

  @override
  void dispose() {
    Aurora.tick.removeListener(_remoteSel);
    _liveT?.cancel();
    super.dispose();
  }

  /// appui long sur un match : suivre ou ne plus suivre l'une des deux équipes
  Future<void> _follow(Ev e) async {
    if (e.f1) return;
    final mineT = {...Store.sportTeams};
    await appSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.fromLTRB(22, 18, 22, 8), child: Align(alignment: Alignment.centerLeft, child: Text('Suivre une équipe', style: T(20, w: 750)))),
            for (final t in [e.h, e.a])
              ListTile(
                autofocus: t == e.h,
                focusColor: kAccent.withOpacity(0.38),
                leading: Icon(mineT.contains(t.name) ? Icons.star_rounded : Icons.star_outline_rounded, color: const Color(0xFFFFC857)),
                title: Text(t.name),
                onTap: () async {
                  mineT.contains(t.name) ? mineT.remove(t.name) : mineT.add(t.name);
                  await Store.setSportTeams(mineT.toList());
                  set(() {});
                  if (mounted) setState(() {});
                },
              ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }

  Widget _liveChip(int n) => FocusCard(
        radius: 99,
        onTap: () => setState(() => onlyLive = !onlyLive),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: onlyLive ? const Color(0x33E5484D) : const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const _PulseDot(color: Color(0xFFE5484D)),
            const SizedBox(width: 3),
            Text('En direct', style: T(13, w: 700, color: onlyLive ? const Color(0xFFFF8A8F) : kText)),
          ]),
        ),
      );

  Future<void> _toggleScores() async {
    await Store.setFlag('sport_nospoil', !Store.flag('sport_nospoil', false));
    SportCard.tick.value++;
    if (mounted) setState(() {});
  }

  /// bouton rapide : afficher ou cacher les scores (anti-spoil)
  Widget _scoreToggle() {
    final off = Store.flag('sport_nospoil', false);
    return FocusCard(
      radius: 99,
      onTap: _toggleScores,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: off ? const Color(0x33FF9F0A) : const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(off ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 18, color: off ? const Color(0xFFFFB86B) : kMut),
          const SizedBox(width: 7),
          Text(off ? 'Scores masqués' : 'Scores affichés', style: T(13, w: 650, color: off ? const Color(0xFFFFB86B) : kText)),
        ]),
      ),
    );
  }

  String sp = '';      // sport choisi (« Football »…), vide = tous
  String lg = '';      // compétition choisie, vide = toutes celles du sport
  bool mine = false;   // seulement mes équipes

  Future<void> _more(BuildContext ctx) async {
    final r = await appSheet<String>(
      context: ctx,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 6),
          ListTile(focusColor: kAccent.withOpacity(0.38), leading: const Icon(Icons.emoji_events_outlined), title: const Text('Championnats et sports'), subtitle: const Text('Foot, rugby, basket… rangés par sport'), onTap: () => Navigator.pop(ctx, 'lg')),
          ListTile(focusColor: kAccent.withOpacity(0.38), leading: const Icon(Icons.star_outline_rounded), title: const Text('Mes équipes'), subtitle: const Text('Leurs matchs passent en tête'), onTap: () => Navigator.pop(ctx, 'teams')),
          ListTile(focusColor: kAccent.withOpacity(0.38), leading: const Icon(Icons.tune_rounded), title: const Text('Réglages du Sport'), subtitle: const Text('Scores masqués, rangée de l\'accueil'), onTap: () => Navigator.pop(ctx, 'set')),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (!ctx.mounted) return;
    if (r == 'lg') {
      final keys = await editSports(ctx, part: 1);
      if (keys == null) return;
      final spn = {for (final k in keys) sportName(lgOf(k))};
      if (sp.isNotEmpty && !spn.contains(sp)) sp = '';
      if (lg.isNotEmpty && !keys.contains(lg)) lg = '';
      widget.onKeys(keys);
    } else if (r == 'teams') {
      await editSports(ctx, part: 2);
      if (mounted) setState(() {});
    } else if (r == 'set') {
      await Navigator.push(ctx, softRoute((_) => SportSettings(onKeys: widget.onKeys)));
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final selKey = _selKey();
    if (selKey != _savedKey) {      // le choix change : on l'enregistre (et il part vers le compte)
      _savedKey = selKey;
      WidgetsBinding.instance.addPostFrameCallback((_) => Store.setStr('sport_sel', selKey));
    }
    final top = MediaQuery.paddingOf(context).top + 64;
    final wide = isWide(context);
    final bar = Positioned(left: 0, right: 0, bottom: Device.tv ? 28 : 96, child: const IgnorePointer(child: _SportProgressPill()));
    return Stack(children: [
      Positioned.fill(child: FutureBuilder<List<Ev>>(
      future: widget.future,
      builder: (_, snap) {
        // repli visible : « Réessayer » redemande les matchs (sélectionnable à la télécommande)
        if (snap.hasError) return EmptyState(icon: Icons.cloud_off_rounded, title: 'Matchs indisponibles', sub: 'Vérifie ta connexion, puis réessaie.', action: 'Réessayer', onAction: () => widget.onKeys(Store.sportKeys));
        if (!snap.hasData) return const SkeletonPage(rows: true);
        final all = snap.data!;
        final keys = [for (final k in knownLeagues(Store.sportKeys)) lgOf(k)];
        final sports = [for (final n in sportOrder) if (keys.any((k) => sportName(k) == n)) n];
        final hasTeams = Store.sportTeams.isNotEmpty;
        final inSport = keys.where((k) => sp.isEmpty || sportName(k) == sp).toList();
        final liveCount = all.where((e) => e.live).length;
        if (liveCount == 0 && onlyLive) onlyLive = false;
        final days = <String>[];
        for (final e in all.where((e) => !e.live && (sp.isEmpty || sportName(lgOf(e.lg)) == sp) && (lg.isEmpty || e.lg == lg) && (!mine || followed(e)))) {
          final d = dayTitle(e);
          if (!days.contains(d)) days.add(d);
        }
        if (day.isNotEmpty && !days.contains(day)) day = '';
        final l = all.where((e) => (sp.isEmpty || sportName(lgOf(e.lg)) == sp) && (lg.isEmpty || e.lg == lg) && (!mine || followed(e)) && (!onlyLive || e.live) && (day.isEmpty || e.live || dayTitle(e) == day)).toList();
        final live = l.where((e) => e.live).toList();
        final nm = all.where((e) => !e.live && !e.post && followed(e)).toList();
        final emptyMsg = mine
            ? (nm.isNotEmpty ? 'Prochain match de tes équipes : ${nm.first.h.short} – ${nm.first.a.short} · ${whenLabel(nm.first).toLowerCase()}' : 'Aucun match prévu pour tes équipes dans les 8 prochains jours.')
            : (onlyLive ? 'Aucun match en direct.' : 'Aucun match prévu ces prochains jours.');
        final next = l.where((e) => !e.live && !e.post).toList();
        // grande fiche : d'abord le match en cours de mes équipes, puis le leur qui commence dans moins de 2 h, sinon l'ordre habituel
        final nowS = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final liveF = live.where(followed).toList(), nextF = next.where((e) => followed(e) && e.ts - nowS < 7200).toList();
        final hero = liveF.isNotEmpty ? bestEv(liveF) : (nextF.isNotEmpty ? nextF.first : (live.isNotEmpty ? bestEv(live) : (next.isNotEmpty ? next.first : null)));
        final groups = <String, List<Ev>>{};
        for (final e in l.where((e) => !e.live)) {
          groups.putIfAbsent(dayTitle(e), () => []).add(e);
        }
        // dans une journée, les matchs de mes équipes d'abord
        for (final g in groups.values) {
          g.sort((a, b) => (followed(a) == followed(b)) ? a.ts.compareTo(b.ts) : (followed(a) ? -1 : 1));
        }
        final cw = wide ? 330.0 : 256.0;
        // 1re ligne : Tout · Mes équipes · sports · +
        final r1 = ['Tout', if (hasTeams) '★ Mes équipes', ...sports, '+'];
        int sel1() {
          if (mine) return 1;
          if (sp.isEmpty) return 0;
          return r1.indexOf(sp);
        }
        if (Device.tv) {
          Widget item(String label, IconData? ic, bool on, VoidCallback f, {Color? tint}) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FocusCard(
                  radius: 18,
                  focusScale: 1.0,
                  preferred: on,
                  onTap: f,
                  child: Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: on ? Colors.white.withOpacity(0.16) : Colors.white.withOpacity(0.06), borderRadius: BorderRadius.circular(18)),
                    child: Icon(ic ?? Icons.circle, size: 28, color: tint ?? (on ? Colors.white : kMut)),
                  ),
                ),
              );
          void pick(String s, String g, bool m) => setState(() {
                sp = s;
                lg = g;
                mine = m;
              });
          final side = ListView(padding: const EdgeInsets.fromLTRB(0, 8, 0, 40), children: [
            item('Tout', Icons.emoji_events_rounded, sp.isEmpty && !mine, () => pick('', '', false)),
            if (hasTeams) item('Mes équipes', Icons.star_rounded, mine, () => pick('', '', true), tint: const Color(0xFFFFC857)),
            for (final n in sports) ...[
              item(n, sportIcon(n), sp == n && !mine, () => pick(n, '', false)),
            ],
            const SizedBox(height: 10),
            if (liveCount > 0) item('En direct', Icons.fiber_manual_record_rounded, onlyLive, () => setState(() => onlyLive = !onlyLive), tint: const Color(0xFFE5484D)),
            item(Store.flag('sport_nospoil', false) ? 'Scores masqués' : 'Scores affichés', Store.flag('sport_nospoil', false) ? Icons.visibility_off_rounded : Icons.visibility_rounded, Store.flag('sport_nospoil', false), _toggleScores),
            item('Réglages', Icons.tune_rounded, false, () => _more(context)),
          ]);
          Widget grid(List<Ev> evs) => LayoutBuilder(builder: (_, c) {
                final w = ((c.maxWidth - 24) / 3).floorToDouble();
                return Wrap(spacing: 12, runSpacing: 12, children: [for (final e in evs) SportCard(e: e, width: w, onLong: () => _follow(e), onTap: () => widget.onOpen(e))]);
              });
          // télé : en-têtes et marges resserrés pour que la grande tuile ET la première rangée de matchs tiennent entièrement à l'écran
          final main = ListView(padding: EdgeInsets.fromLTRB(0, Device.tv ? 0 : 8, 0, 60), children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, Device.tv ? 0 : 4, 20, Device.tv ? 2 : 8),
              child: Row(children: [
                Expanded(child: Text(mine ? L.tr('Mes équipes') : (sp.isEmpty ? L.tr('Tout le sport') : sp), style: T(Device.tv ? 30 : 34, w: 800, ls: -0.02))),
                if (liveCount > 0) Text('● En direct · $liveCount', style: T(18, w: 700, color: const Color(0xFFE5484D))),
              ]),
            ),
            if (sp.isNotEmpty && !mine && inSport.length > 1)
              Chips(
                labels: ['Toutes', for (final k in inSport) k.n],
                selected: lg.isEmpty ? 0 : inSport.indexWhere((k) => k.k == lg) + 1,
                onSelect: (v) => setState(() => lg = v == 0 ? '' : inSport[v - 1].k),
              ),
            if (l.isEmpty) Padding(padding: const EdgeInsets.all(40), child: Center(child: Text(emptyMsg, style: T(20, color: kMut)))),
            if (lg.isNotEmpty) LeagueBanner(l: lgOf(lg), matches: next.length),
            if (hero != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: SportHero(e: hero, onTap: () => widget.onOpen(hero))),
            if (live.length > 1) ...[
              Padding(padding: EdgeInsets.fromLTRB(20, Device.tv ? 6 : 14, 20, Device.tv ? 6 : 10), child: Text('🔴 En direct', style: T(24, w: 750))),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: grid(live)),
            ],
            for (final g in groups.entries) ...[
              Padding(
                padding: EdgeInsets.fromLTRB(20, Device.tv ? 10 : 26, 20, Device.tv ? 8 : 12),
                child: Row(children: [Expanded(child: Text(g.key, style: T(24, w: 750, ls: -0.02))), Text(g.value.length > 1 ? L.tr('{} matchs').replaceFirst('{}', '${g.value.length}') : L.tr('1 match'), style: T(16, w: 500, color: kMut))]),
              ),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: grid(g.value)),
            ],
          ]);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(children: [SizedBox(width: 64, child: side), const SizedBox(width: 8), Expanded(child: main)]),
          );
        }
        return ListView(cacheExtent: Device.tv ? 1800 : null, padding: EdgeInsets.only(top: wide ? 8 : top, bottom: wide ? 40 : 110), children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [if (liveCount > 0) _liveChip(liveCount) else const SizedBox.shrink(), _scoreToggle()])),
          // style Apple Sports : capsule Tout / Mes équipes, icônes de sports, jours façon calendrier
          if (hasTeams)
            Chips(
              labels: const ['Tout', '★ Mes équipes'],
              selected: mine ? 1 : 0,
              onSelect: (v) => setState(() {
                mine = v == 1;
                if (mine) {
                  sp = '';
                  lg = '';
                }
              }),
            ),
          _SportIcons(
            sports: sports,
            sel: mine ? '' : sp,
            onPick: (n) => setState(() {
              mine = false;
              sp = sp == n ? '' : n;
              lg = '';
            }),
            onMore: () => _more(context),
          ),
          if (days.length > 1) _DayStrip(days: days, sel: day, onPick: (d) => setState(() => day = d)),
          // 2e ligne : compétitions du sport choisi
          if (sp.isNotEmpty && inSport.length > 1)
            Chips(
              labels: ['Toutes', for (final k in inSport) k.n],
              leading: [null, for (final k in inSport) LgIcon(k.k, size: 18)],
              tints: [null, for (final k in inSport) k.color],
              selected: lg.isEmpty ? 0 : inSport.indexWhere((k) => k.k == lg) + 1,
              onSelect: (v) => setState(() => lg = v == 0 ? '' : inSport[v - 1].k),
            ),
          if (l.isEmpty) Padding(padding: const EdgeInsets.all(40), child: Center(child: Text(emptyMsg, style: T(15, color: kMut)))),
          if (lg.isNotEmpty) LeagueBanner(l: lgOf(lg), matches: next.length),
          if (hero != null) SportHero(e: hero, onTap: () => widget.onOpen(hero)),
          if (live.length > 1) ...[
            const SectionTitle('🔴 En direct'),
            SizedBox(height: wide ? 92 : 78, child: HRail(itemCount: live.length, itemBuilder: (_, i) => SportCard(e: live[i], width: cw, onLong: () => _follow(live[i]), onTap: () => widget.onOpen(live[i])))),
          ],
          for (final g in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
              child: Row(children: [Expanded(child: Text(g.key, style: T(19, w: 700, ls: -0.02))), Text(g.value.length > 1 ? L.tr('{} matchs').replaceFirst('{}', '${g.value.length}') : L.tr('1 match'), style: T(14, w: 500, color: kMut))]),
            ),
            SizedBox(height: wide ? 92 : 78, child: HRail(itemCount: g.value.length, itemBuilder: (_, i) => SportCard(e: g.value[i], width: cw, noDay: true, onLong: () => _follow(g.value[i]), onTap: () => widget.onOpen(g.value[i])))),
          ],
        ]);
      },
    )),
      bar,
    ]);
  }
}

/// bandeau « Mise à jour du sport · 3 / 8 » avec barre d'avancement : visible tant que les compétitions se chargent
class _SportProgressPill extends StatelessWidget {
  const _SportProgressPill();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<(int, int)?>(
        valueListenable: sportProgress,
        builder: (_, p, __) {
          if (p == null || p.$2 == 0) return const SizedBox.shrink();
          final v = p.$1 / p.$2;
          return Center(
            child: Container(
              width: Device.tv ? 420 : 300,
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
              decoration: BoxDecoration(color: const Color(0xE60A0D14), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x33FFFFFF), width: 0.8)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(L.tr('Mise à jour du sport · {} / {}').replaceFirst('{}', '${p.$1}').replaceFirst('{}', '${p.$2}'), style: T(Device.tv ? 16 : 14, w: 650)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(value: v.clamp(0.04, 1.0), minHeight: 6, backgroundColor: const Color(0x22FFFFFF), color: kAccent),
                ),
              ]),
            ),
          );
        },
      );
}

/// championnats et sports, rangés par sport (Football : Ligue 1, Ligue des champions… ; Rugby : Top 14, Champions Cup…) ; null si rien n'a changé
Future<List<String>?> manageLeagues(BuildContext ctx) async {
  final sel = {...knownLeagues(Store.sportKeys)};
  final open = <String>{for (final k in sel) sportName(lgOf(k))};
  await appSheet<void>(
    context: ctx,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(c).height * 0.78,
          child: Column(children: [
            Padding(padding: const EdgeInsets.fromLTRB(22, 18, 22, 4), child: Align(alignment: Alignment.centerLeft, child: Text('Championnats et sports', style: T(20, w: 750)))),
            Padding(padding: const EdgeInsets.fromLTRB(22, 0, 22, 8), child: Align(alignment: Alignment.centerLeft, child: Text('Déplie un sport et coche ses compétitions.', style: T(13, color: kMut)))),
            Expanded(
              child: ListView(children: [
                for (final sp in [...sportOrder, 'Autres'])
                  if (leagues.any((l) => sportName(l) == sp)) ...[
                    ListTile(
                      focusColor: kAccent.withOpacity(0.38),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      leading: Icon(sportIcon(sp), color: kAccent),
                      title: Text(sp, style: T(16.5, w: 700)),
                      subtitle: Text('${leagues.where((l) => sportName(l) == sp && sel.contains(l.k)).length} sur ${leagues.where((l) => sportName(l) == sp).length} choisies'),
                      trailing: Icon(open.contains(sp) ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: kMut),
                      onTap: () => set(() => open.contains(sp) ? open.remove(sp) : open.add(sp)),
                    ),
                    if (open.contains(sp))
                      for (final l in leagues.where((l) => sportName(l) == sp))
                        _fx(CheckboxListTile(
                          value: sel.contains(l.k),
                          activeColor: kAccent,
                          checkColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: const EdgeInsets.only(left: 40, right: 16),
                          title: Row(children: [LgIcon(l.k, size: 22), const SizedBox(width: 10), Expanded(child: Text(l.n, style: T(15.5, w: 600)))]),
                          onChanged: (v) => set(() => v == true ? sel.add(l.k) : sel.remove(l.k)),
                        )),
                  ],
              ]),
            ),
          ]),
        ),
      ),
    ),
  );
  // l'ordre suit les sports puis la liste des compétitions
  final keys = [for (final l in leagues) if (sel.contains(l.k)) l.k]
    ..sort((a, b) {
      final sa = sportOrder.indexOf(sportName(lgOf(a))), sb = sportOrder.indexOf(sportName(lgOf(b)));
      return sa != sb ? sa.compareTo(sb) : leagues.indexWhere((l) => l.k == a).compareTo(leagues.indexWhere((l) => l.k == b));
    });
  if (keys.isEmpty || keys.join() == Store.sportKeys.join()) return null;
  return keys;
}

/// surbrillance bleue de la télécommande (la teinte par défaut, blanche, disparaît sur les fonds clairs)
Widget _fx(Widget w) => Builder(builder: (c) => Theme(data: Theme.of(c).copyWith(focusColor: kAccent.withOpacity(0.38)), child: w));

/// équipes suivies : on coche celles qu'on veut parmi les équipes des matchs chargés (recherche possible)
Future<void> manageTeams(BuildContext ctx, List<Ev> events) async {
  final byLg = <String, Map<String, Side>>{};
  for (final e in events) {
    if (e.f1) continue;
    for (final s in [e.h, e.a]) {
      if (s.name == '?' || s.name.isEmpty) continue;
      byLg.putIfAbsent(e.lg, () => {})[s.name] = s;
    }
  }
  final mine = {...Store.sportTeams};
  final qc = TextEditingController();
  var q = '';
  await appSheet<void>(
    context: ctx,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        final groups = [
          for (final k in knownLeagues(Store.sportKeys))
            if (byLg[k] != null) (lgOf(k), (byLg[k]!.values.where((s) => q.isEmpty || s.name.toLowerCase().contains(q)).toList()..sort((a, b) => a.name.compareTo(b.name)))),
        ];
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(c).height * 0.8,
            child: Column(children: [
              Padding(padding: const EdgeInsets.fromLTRB(22, 18, 22, 4), child: Align(alignment: Alignment.centerLeft, child: Text('Mes équipes', style: T(20, w: 750)))),
              Padding(padding: const EdgeInsets.fromLTRB(22, 0, 22, 8), child: Align(alignment: Alignment.centerLeft, child: Text('Leurs matchs passent en tête, avec une étoile.', style: T(13, color: kMut)))),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: const Color(0x3D767680), borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    const Icon(Icons.search_rounded, size: 18, color: kMut),
                    const SizedBox(width: 8),
                    Expanded(child: AppField(controller: qc, onChanged: (v) => set(() => q = v.toLowerCase().trim()), style: T(16, w: 500), decoration: InputDecoration(hintText: 'Rechercher une équipe', hintStyle: T(16, color: kMut), border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, isDense: true, filled: false, contentPadding: EdgeInsets.zero))),
                  ]),
                ),
              ),
              Expanded(
                child: groups.isEmpty
                    ? Center(child: Text('Les équipes apparaissent quand les matchs sont chargés.', style: T(14, color: kMut)))
                    : ListView(children: [
                        for (final g in groups)
                          if (g.$2.isNotEmpty) ...[
                            Padding(padding: const EdgeInsets.fromLTRB(22, 14, 22, 4), child: Row(children: [LgIcon(g.$1.k, size: 18), const SizedBox(width: 8), Text(g.$1.n, style: T(13, w: 700, color: kMut))])),
                            for (final t in g.$2)
                              _fx(CheckboxListTile(
                                value: mine.contains(t.name),
                                activeColor: const Color(0xFFFFC857),
                                checkColor: Colors.black,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                controlAffinity: ListTileControlAffinity.trailing,
                                secondary: _logo(t.logo, s: 26),
                                title: Text(t.name, style: T(15.5, w: 600)),
                                onChanged: (v) {
                                  set(() => v == true ? mine.add(t.name) : mine.remove(t.name));
                                  Store.setSportTeams(mine.toList());
                                },
                              )),
                          ],
                      ]),
              ),
            ]),
          ),
        );
      },
    ),
  );
}

/// Réglages › Personnaliser › Sport
class SportSettings extends StatefulWidget {
  final void Function(List<String>)? onKeys;
  const SportSettings({super.key, this.onKeys});
  @override
  State<SportSettings> createState() => _SportSettingsState();
}

class _SportSettingsState extends State<SportSettings> {
  Widget _card(List<Widget> rows) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(color: kGlass, borderRadius: BorderRadius.circular(16), border: Border.all(color: kEdge, width: 0.8)),
            child: Column(children: [
              for (var i = 0; i < rows.length; i++) ...[if (i > 0) const Divider(height: 0.5, thickness: 0.5, indent: 18, color: kEdge), rows[i]],
            ]),
          ),
        ),
      );

  Widget _row(String t, String sub, {Widget? trailing, required VoidCallback onTap}) => FocusCard(
        onTap: onTap,
        radius: 0,
        focusScale: 1,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 16, 12),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: T(16.5, w: 600)), if (sub.isNotEmpty) Text(sub, style: T(12.5, color: kMut, h: 1.3))])),
            if (trailing != null) trailing,
          ]),
        ),
      );

  Widget _head(String t) => Padding(padding: const EdgeInsets.fromLTRB(26, 22, 22, 8), child: Text(L.tr(t).toUpperCase(), style: T(12, w: 700, ls: 0.09, color: kMut)));
  Widget _sw(bool v) => ExcludeFocus(child: IgnorePointer(child: Switch(value: v, activeColor: Colors.white, activeTrackColor: const Color(0xFF30D158), onChanged: (_) {})));
  Widget _check(bool on) => on ? const Icon(Icons.check_rounded, color: kAccent) : const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    final spoil = Store.flag('sport_nospoil', false);
    final hs = Store.str('home_sport'), hn = int.tryParse(Store.str('home_sport_n')) ?? 10;
    return Scaffold(
      body: LargeTitle(
        title: 'Sport',
        onBack: () => Navigator.pop(context),
        children: [
          _head('Contenu'),
          _card([
            _row('Championnats et sports', '${Store.sportKeys.length} suivis, rangés par sport', trailing: const Icon(Icons.chevron_right_rounded, color: kMut), onTap: () async {
              final keys = await editSports(context, part: 1);
              if (keys != null) {
                widget.onKeys != null ? widget.onKeys!(keys) : await Store.saveSportKeys(keys);
                Store.persoTick.value++;
              }
              if (mounted) setState(() {});
            }),
            _row('Mes équipes', Store.sportTeams.isEmpty ? 'Aucune équipe suivie' : '${Store.sportTeams.length} suivie${Store.sportTeams.length > 1 ? 's' : ''}', trailing: const Icon(Icons.chevron_right_rounded, color: kMut), onTap: () async {
              await editSports(context, part: 2);
              if (mounted) setState(() {});
            }),
            _row('Pays des droits TV', Rights.countries.firstWhere((c) => c.$1 == Rights.country, orElse: () => ('', '—')).$2, trailing: const Icon(Icons.chevron_right_rounded, color: kMut), onTap: () async {
              await Navigator.push(context, softRoute((ctx) => Scaffold(
                    body: LargeTitle(title: 'Pays', onBack: () => Navigator.pop(ctx), children: [
                      ChoiceGrid(options: [for (final c in Rights.countries) (c.$1, c.$2)], selected: Rights.country, onPick: (v) async {
                        await Store.setStr('country', v);
                        Store.persoTick.value++;
                        if (ctx.mounted) Navigator.pop(ctx);
                      }),
                    ]),
                  )));
              if (mounted) setState(() {});
            }),
          ]),
          _head('Scores'),
          _card([
            _row('Masquer les scores', 'Les scores (matchs terminés et en direct) sont cachés ; touche un match terminé pour le voir', trailing: _sw(spoil), onTap: () async {
              await Store.setFlag('sport_nospoil', !spoil);
              SportCard.tick.value++;
              if (mounted) setState(() {});
            }),
          ]),
          _head('Rangée Sport de l\'accueil'),
          _card([
            _row('Tous mes championnats', '', trailing: _check(hs != 'mine'), onTap: () async {
              await Store.setStr('home_sport', 'all');
              Store.persoTick.value++;
              if (mounted) setState(() {});
            }),
            _row('Mes équipes seulement', '', trailing: _check(hs == 'mine'), onTap: () async {
              await Store.setStr('home_sport', 'mine');
              Store.persoTick.value++;
              if (mounted) setState(() {});
            }),
          ]),
          const SizedBox(height: 12),
          _card([
            for (final n in const [4, 6, 10])
              _row('$n matchs au maximum', '', trailing: _check(hn == n), onTap: () async {
                await Store.setStr('home_sport_n', '$n');
                Store.persoTick.value++;
                if (mounted) setState(() {});
              }),
          ]),
        ],
      ),
    );
  }
}

/// rangée d'icônes rondes de sports (touche un sport pour le choisir, retouche-le pour le retirer)
class _SportIcons extends StatelessWidget {
  final List<String> sports;
  final String sel;
  final void Function(String) onPick;
  final VoidCallback onMore;
  const _SportIcons({required this.sports, required this.sel, required this.onPick, required this.onMore});

  Widget _item(String label, IconData ic, bool on, VoidCallback tap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          tap();
        },
        child: SizedBox(
          width: 70,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? const Color(0xFFF2F2F7) : const Color(0x3D787880),
                border: Border.all(color: on ? kAccent : Colors.transparent, width: 3),
              ),
              child: Icon(ic, size: 26, color: on ? const Color(0xFF0A0A0C) : const Color(0xFFD4D4DC)),
            ),
            const SizedBox(height: 6),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: T(11.5, w: on ? 700 : 600, color: on ? Colors.white : kMut)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 94,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
          children: [
            _item('Tout', Icons.apps_rounded, sel.isEmpty, () => onPick('')),
            for (final n in sports) _item(n, sportIcon(n), sel == n, () => onPick(n)),
            _item('Plus', Icons.add, false, onMore),
          ],
        ),
      );
}

/// jours façon calendrier : « Auj. 12 », « Dim 13 »… ; « Tout » pour tous les jours
class _DayStrip extends StatelessWidget {
  final List<String> days;
  final String sel;
  final void Function(String) onPick;
  const _DayStrip({required this.days, required this.sel, required this.onPick});

  (String, String) _parts(String d) {
    final n = DateTime.now();
    if (d == 'Aujourd\'hui') return ('Auj.', '${n.day}');
    if (d == 'Demain') return ('Dem.', '${n.add(const Duration(days: 1)).day}');
    final w = d.split(' ');
    return (w.first.length > 3 ? '${w.first.substring(0, 3)}.' : w.first, w.length > 1 ? w[1] : '');
  }

  Widget _tile(String top, String big, bool on, VoidCallback tap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          tap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: 58,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: on ? const Color(0xFFF2F2F7) : const Color(0x3D787880), borderRadius: BorderRadius.circular(16)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(top, style: T(11.5, w: 650, color: on ? const Color(0xFF55555E) : kMut)),
            const SizedBox(height: 2),
            Text(big, style: T(19, w: 750, color: on ? const Color(0xFF0A0A0C) : kText)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 66,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
          itemCount: days.length + 1,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            if (i == 0) return _tile('Tout', '·', sel.isEmpty, () => onPick(''));
            final d = days[i - 1];
            final p = _parts(d);
            return _tile(p.$1, p.$2, sel == d, () => onPick(d));
          },
        ),
      );
}
