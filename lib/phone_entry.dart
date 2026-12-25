import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide Text;
import 'package:qr_flutter/qr_flutter.dart';
import 'l10n.dart';
import 'ui.dart';

/// saisie depuis le téléphone : petit formulaire servi sur le réseau local, protégé par un code ; l'écran affiche un QR code à scanner
class PhoneEntry {
  final List<(String, String, bool)> fields;      // (nom, libellé, secret)
  final void Function(Map<String, String>) onData;
  PhoneEntry(this.fields, this.onData);

  HttpServer? _srv;
  String? url;
  final pin = '${100000 + Random.secure().nextInt(900000)}';
  int _fails = 0;
  static String _esc(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

  Future<void> start(VoidCallback changed) async {
    if (kIsWeb) return;
    try {
      final ip = (await NetworkInterface.list(type: InternetAddressType.IPv4)).expand((n) => n.addresses).map((a) => a.address).firstWhere((a) => a.startsWith('192.168.') || a.startsWith('10.') || a.startsWith('172.'), orElse: () => '');
      if (ip.isEmpty) return;
      final srv = await HttpServer.bind(InternetAddress.anyIPv4, 8080, shared: true);
      _srv = srv;
      url = 'http://$ip:8080';
      changed();
      srv.listen((r) async {
        r.response.headers.contentType = ContentType.html;
        if (r.method == 'POST') {
          final f = r.contentLength > 4096 ? <String, String>{} : Uri.splitQueryString(await utf8.decoder.bind(r).join());
          if (_fails >= 5 || f['pin'] != pin) {
            if (f['pin'] != pin) _fails++;
            r.response.write(_page(L.tr(_fails >= 5 ? 'Trop d\'essais : relance l\'écran sur la télé.' : 'Code incorrect.'), ''));
          } else {
            onData(f);
            r.response.write(_page(L.tr('Regarde la télé : la suite se passe là-bas.'), '', sent: true));
          }
        } else {
          r.response.write(_page('', _esc(r.uri.queryParameters['p'] ?? '')));
        }
        await r.response.close();
      });
    } catch (_) {}
  }

  void stop() => _srv?.close(force: true);

  static const _logo = '''<svg class=cat xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><defs><radialGradient id="bg" gradientUnits="userSpaceOnUse" cx="50" cy="42" r="70"><stop offset="0" stop-color="#7a0d19"/><stop offset=".55" stop-color="#450209"/><stop offset="1" stop-color="#0f0002"/></radialGradient></defs><rect width="100" height="100" rx="22" fill="url(#bg)"/><g transform="translate(7 7) scale(.86)"><defs><linearGradient id="k" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1c0b10"/><stop offset="1" stop-color="#050203"/></linearGradient></defs><ellipse cx="50" cy="62" rx="28" ry="24" fill="url(#k)"/><ellipse cx="50" cy="38" rx="22" ry="20" fill="url(#k)"/><polygon points="30,24 22,6 40,18" fill="#000000"/><polygon points="32,22 26,10 38,19" fill="#ff8a96"/><polygon points="70,24 78,6 60,18" fill="#000000"/><polygon points="68,22 74,10 62,19" fill="#ff8a96"/><ellipse cx="42" cy="36" rx="5.2" ry="6.2" fill="#fff"/><ellipse cx="42" cy="36.8" rx="3.6" ry="4.5" fill="#12070a"/><circle cx="43.4" cy="34.6" r="1.5" fill="#fff"/><circle cx="40.7" cy="38.6" r=".65" fill="#fff"/><ellipse cx="58" cy="36" rx="5.2" ry="6.2" fill="#fff"/><ellipse cx="58" cy="36.8" rx="3.6" ry="4.5" fill="#12070a"/><circle cx="59.4" cy="34.6" r="1.5" fill="#fff"/><circle cx="56.7" cy="38.6" r=".65" fill="#fff"/><path d="M47.4 42.4Q50 41.4 52.6 42.4Q51.6 45 50 45.2Q48.4 45 47.4 42.4Z" fill="#ff8a96"/><path d="M50 45Q48.5 48 46 46.5M50 45Q51.5 48 54 46.5" fill="none" stroke="#ff8a96" stroke-width=".8" stroke-linecap="round"/><g stroke="#fff" stroke-opacity=".75" stroke-width=".6" stroke-linecap="round"><path d="M42 44L28 42M42 46L29 48M58 44L72 42M58 46L71 48"/></g><path d="M78,72 Q92,60 88,45 Q84,38 80,42 Q84,55 76,68 Z" fill="#000000"/><ellipse cx="36" cy="83" rx="10" ry="6" fill="#000000"/><ellipse cx="64" cy="83" rx="10" ry="6" fill="#000000"/></g></svg>''';

  /// page du téléphone : même direction artistique que la page de configuration en ligne (fond rouge/prune, verre dépoli, grand bouton blanc, chat)
  static const _css = '''*{box-sizing:border-box;margin:0;-webkit-tap-highlight-color:transparent}
html{background:#0a0a0c}
body{min-height:100vh;color:#f4f5f8;font:500 16px/1.45 -apple-system,"Inter",system-ui,sans-serif;background:radial-gradient(70% 45% at 12% 0%,rgba(229,72,77,.5),transparent 70%),radial-gradient(60% 40% at 100% 28%,rgba(122,31,61,.55),transparent 72%),radial-gradient(70% 45% at 30% 100%,rgba(59,42,122,.5),transparent 70%),#0a0a0c;background-attachment:fixed}
main{max-width:460px;margin:0 auto;padding:max(28px,env(safe-area-inset-top)) 20px 48px}
.brand{display:flex;flex-direction:column;align-items:center;margin:8px 0 20px}
.cat{width:64px;height:64px;filter:drop-shadow(0 10px 24px rgba(229,72,77,.45))}
h1{font-size:36px;font-weight:850;letter-spacing:-.045em;margin-top:6px}
.sub{color:#95a0b4;text-align:center;font-size:15px;margin:2px 0 0}
.card{background:rgba(255,255,255,.07);border:1px solid rgba(255,255,255,.12);border-radius:26px;padding:22px 20px 20px;backdrop-filter:blur(14px);-webkit-backdrop-filter:blur(14px)}
label{display:block;font-size:13px;font-weight:650;color:#95a0b4;margin:16px 0 6px}
label:first-child{margin-top:0}
input{width:100%;height:54px;padding:0 16px;border-radius:16px;border:1px solid rgba(255,255,255,.12);background:rgba(255,255,255,.08);color:#fff;font:500 17px -apple-system,"Inter",system-ui,sans-serif;outline:0}
input:focus{border-color:#e5484d;background:rgba(255,255,255,.11)}
button{display:flex;align-items:center;justify-content:center;width:100%;height:56px;margin-top:22px;border:0;border-radius:99px;background:#fff;color:#0a0a0c;font:700 17px -apple-system,"Inter",system-ui,sans-serif}
button:active{transform:scale(.97)}
.ok{display:flex;gap:12px;align-items:center;background:rgba(48,209,88,.12);border:1px solid rgba(48,209,88,.4);border-radius:18px;padding:12px 14px;margin-bottom:6px;font-weight:650}
.ck{flex:none;width:30px;height:30px;border-radius:50%;background:#30d158;color:#06210f;display:flex;align-items:center;justify-content:center;font-weight:900}
.err{color:#ffb86b;margin:0 0 14px;font-size:15px;font-weight:600}
.done{text-align:center;padding:10px 4px}
.done .ck{width:64px;height:64px;font-size:34px;margin:0 auto 14px}
.done h2{font-size:24px;font-weight:800;letter-spacing:-.03em}
.done p{color:#95a0b4;margin-top:6px}
small{display:block;color:#95a0b4;font-size:13px;margin-top:16px;text-align:center}''';

  String _page(String msg, String p, {bool sent = false}) {
    final known = p.isNotEmpty;
    final body = sent
        ? '<div class=done><div class=ck>✓</div><h2>${_esc(L.tr('C\'est envoyé'))}</h2><p>$msg</p></div>'
        : '<form method=post>${msg.isEmpty ? '' : '<p class=err>$msg</p>'}'
            '${known ? '<div class=ok><span class=ck>✓</span>${_esc(L.tr('Code de la télé reconnu'))}</div><input type=hidden name=pin value="$p">' : '<label>${_esc(L.tr('Code affiché sur la télé'))}</label><input name=pin placeholder="${_esc(L.tr('6 chiffres'))}" inputmode=numeric autocomplete=off>'}'
            '${fields.map((f) => '<label>${_esc(L.tr(f.$2))}</label><input name=${f.$1} type=${f.$3 ? 'password' : 'text'} autocapitalize=off autocorrect=off spellcheck=false autocomplete=off${f.$1 == 'server' ? ' inputmode=url' : ''}>').join()}'
            '<button>${_esc(L.tr('Envoyer à la télé'))}</button></form>';
    return '<!doctype html><html lang=${L.lang}><head><meta charset=utf-8><meta name=viewport content="width=device-width,initial-scale=1,viewport-fit=cover"><meta name=color-scheme content=dark><title>MinouFlix</title><style>$_css</style></head><body><main>'
        '<div class=brand>$_logo<h1>MinouFlix</h1><p class=sub>${_esc(L.tr('Saisie sur ton téléphone'))}</p></div>'
        '<div class=card>$body</div>'
        '<small>${_esc(L.tr('Reste sur ce Wi-Fi : rien ne passe par Internet.'))}</small></main></body></html>';
  }

  /// carte à poser dans l'écran : QR code + adresse + code
  Widget card({double qr = 110}) {
    final u = url;
    if (u == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)), child: QrImageView(data: '$u/?p=$pin', size: qr, padding: EdgeInsets.zero, backgroundColor: Colors.white)),
        const SizedBox(width: 14),
        Expanded(child: Text('${L.tr('Plus simple : scanne ce code avec ton téléphone (même Wi-Fi)')}\n${L.tr('ou ouvre')} $u\n${L.tr('et saisis')} $pin', style: T(14, w: 600))),
      ]),
    );
  }
}
