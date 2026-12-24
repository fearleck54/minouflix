import 'perf.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'auth.dart';
import 'choice.dart';
import 'l10n.dart';
import 'connect.dart';
import 'store.dart';
import 'sync.dart';
import 'pairing.dart';
import 'onboarding.dart' show Aurora;
import 'phone_entry.dart';
import 'xtream.dart';
import 'intro.dart';
import 'osk.dart';
import 'ui.dart';

/// ---------- connexion / création de compte ----------
/// tout premier écran : la langue (les écrans suivants s'affichent déjà dans la bonne langue)
class LanguageFirstScreen extends StatefulWidget {
  final VoidCallback onDone;
  const LanguageFirstScreen({super.key, required this.onDone});
  @override
  State<LanguageFirstScreen> createState() => _LanguageFirstState();
}

class _LanguageFirstState extends State<LanguageFirstScreen> {
  FocusNode? _btn;      // zone du bouton « Continuer » (télé : le curseur y passe dès qu'une langue est choisie)

  void _toContinue() {
    if (!Device.tv) return;
    for (final n in _btn?.traversalDescendants ?? const <FocusNode>[]) {
      if (n.canRequestFocus && !n.skipTraversal) {
        n.requestFocus();
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
        valueListenable: L.changed,
        builder: (_, __, ___) => DsBg(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: ListView(shrinkWrap: true, padding: EdgeInsets.symmetric(horizontal: 28, vertical: Device.tv ? 12 : 24), children: [
                    Row(children: [
                      SvgPicture.asset('assets/logo.svg', width: Device.tv ? 56 : 64, height: Device.tv ? 56 : 64, placeholderBuilder: (_) => const SizedBox(width: 56, height: 56)),
                      const SizedBox(width: 14),
                      Text('MinouFlix', style: T(Device.tv ? 44 : 38, w: 850, ls: -0.04)),
                    ]),
                    const SizedBox(height: 14),
                    Text('Langue · Language', style: T(Device.tv ? 30 : 26, w: 800, ls: -0.03)),
                    const SizedBox(height: 4),
                    Text('Choisis la langue de l\'appli · Choose the app language', style: T(16, color: kMut)),
                    const SizedBox(height: 10),
                    ChoiceGrid(
                      flags: true,
                      nativeNames: true,
                      options: [for (final c in L.supported) (c, L.names[c]!)],
                      selected: L.lang,
                      onPick: (v) async {
                        await L.set(v);
                        WidgetsBinding.instance.addPostFrameCallback((_) => _toContinue());
                      },
                    ),
                    const SizedBox(height: 14),
                    Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      child: Builder(builder: (c) {
                        _btn = Focus.of(c);
                        return PillButton(
                          primary: true,
                          height: 56,
                          label: L.tr('Continuer'),
                          onTap: () async {
                            await Store.setFlag('lang_chosen', true);
                            widget.onDone();
                          },
                        );
                      }),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

class AuthScreen extends StatefulWidget {
  final VoidCallback onDone;
  final VoidCallback? onBack;      // Retour depuis le premier écran : revient au choix de la langue
  const AuthScreen({super.key, required this.onDone, this.onBack});
  @override
  State<AuthScreen> createState() => _AuthState();
}

class _AuthState extends State<AuthScreen> {
  final mail = TextEditingController(), pw = TextEditingController();
  bool create = true, busy = false;
  bool _intro = true;      // premier écran : avantages du compte, puis choix (créer · se connecter · continuer sans compte)
  String? msg;
  late final PhoneEntry phone = PhoneEntry(const [('mail', 'E-mail', false), ('pw', 'Mot de passe', true)], (f) {
    mail.text = f['mail'] ?? '';
    pw.text = f['pw'] ?? '';
    if (mounted) go();
  });

  final code = Pairing.newCode();
  Timer? _poll;
  bool _polling = false;
  bool _linked = false;
  bool _ready = false;      // QR affiché seulement quand le serveur répond et que la clé est calculée
  bool _keyOk = false;

  @override
  void initState() {
    super.initState();
    if (Connect.tvNow) {
      phone.start(() {
        if (mounted) setState(() {});
      });
    }
    if (Connect.tvNow) {
      unawaited(Pairing.warm(code).then((_) => _keyOk = true).catchError((_) => false));
      _poll = Timer.periodic(const Duration(seconds: 2), (_) => _tick());
      _tick();
    }
  }

  Future<void> _tick() async {
      if (_polling || busy) return;      // une requête lente ne doit pas en lancer une deuxième
      _polling = true;
      final m = await Pairing.poll(code);
      if (m == null) {
        _polling = false;
        if (mounted) setState(() => _ready = _ready || (Pairing.last.isEmpty && _keyOk));      // l'incident éventuel (Pairing.last) s'affiche
        return;
      }
      if (!mounted) return;
      setState(() => _linked = true);      // le téléphone a répondu : on le montre tout de suite
      var e = await Account.signIn('${m['e']}', '${m['p']}');
      if (e != null) {
        await Future<void>.delayed(const Duration(seconds: 2));
        e = await Account.signIn('${m['e']}', '${m['p']}');      // un 2e essai avant d'abandonner (coupure brève)
      }
      if (e != null) {
        // échec : on garde l'écoute (le paquet reste sur le serveur), un nouveau scan ou le prochain tour réessaie
        _polling = false;
        if (mounted) setState(() {
          _linked = false;
          msg = e;
        });
        return;
      }
      _poll?.cancel();
      unawaited(Pairing.clear(code));      // le paquet n'est effacé qu'une fois la connexion réussie
      if (m['c'] is Map) {
        final c = Creds.fromJson((m['c'] as Map).cast<String, dynamic>());
        if (c != null) await Store.saveCreds(c);
      }
      if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _coolT?.cancel();
    phone.stop();
    super.dispose();
  }

  // e-mail de confirmation : renvoi possible (avec un délai de 60 s entre deux envois)
  bool _pending = false;
  int _cool = 0;
  Timer? _coolT;
  bool get _showResend => _pending || (msg?.startsWith('Confirme d') ?? false);

  void _startCool() {
    _coolT?.cancel();
    setState(() => _cool = 60);
    _coolT = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cool = _cool > 0 ? _cool - 1 : 0);
      if (_cool == 0) t.cancel();
    });
  }

  Future<void> _resend() async {
    if (_cool > 0 || busy || mail.text.trim().isEmpty) return;
    setState(() {
      busy = true;
      msg = null;
    });
    final e = await Account.resendConfirmation(mail.text);
    if (!mounted) return;
    setState(() {
      busy = false;
      msg = e ?? 'Compte créé. E-mail renvoyé : regarde aussi les courriers indésirables.';
    });
    if (e == null) _startCool();
  }

  Future<void> go() async {
    if (busy) return;
    if (mail.text.trim().isEmpty || pw.text.isEmpty || (create && pw.text.length < 8)) {
      setState(() => msg = 'E-mail et mot de passe (8 caractères minimum).');
      return;
    }
    setState(() {
      busy = true;
      msg = null;
    });
    final e = create ? await Account.signUp(mail.text, pw.text) : await Account.signIn(mail.text, pw.text);
    if (!mounted) return;
    if (e == null) {
      widget.onDone();
      return;
    }
    setState(() {
      busy = false;
      msg = e == 'confirm' ? 'Compte créé. Confirme ton e-mail (lien reçu), puis connecte-toi.' : (e == 'exists' ? 'Un compte existe déjà avec cet e-mail : connecte-toi, ou touche « Mot de passe oublié ? ».' : e);
      if (e == 'confirm' || e == 'exists') create = false;
      if (e == 'confirm') _pending = true;
    });
    if (e == 'confirm') _startCool();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _intro && widget.onBack == null,      // Retour depuis le formulaire : retour au choix (créer, se connecter, continuer) ; l'appli ne se ferme que depuis le premier écran
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_intro && widget.onBack != null) {
            widget.onBack!();
          } else {
            setState(() => _intro = true);
          }
        },
        child: _stack(),
      );

  Widget _stack() => Stack(children: [
        _layout(),
        if (_linked)
          Positioned.fill(
            child: Stack(fit: StackFit.expand, children: [
              const ColoredBox(color: kBg),
              const Aurora(page: 0, still: true),
              Center(
                child: Container(
                  width: 460,
                  padding: const EdgeInsets.fromLTRB(36, 40, 36, 36),
                  decoration: BoxDecoration(
                    color: const Color(0x14FFFFFF),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(color: const Color(0x1FFFFFFF)),
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: kAccent.withOpacity(0.16), border: Border.all(color: kAccent.withOpacity(0.5), width: 2)),
                      child: const Icon(Icons.smartphone_rounded, color: kAccent, size: 36),
                    ),
                    const SizedBox(height: 24),
                    Text('Téléphone connecté', textAlign: TextAlign.center, style: T(28, w: 800)),
                    const SizedBox(height: 10),
                    Text('Ton compte et tes sources arrivent sur la télé.', textAlign: TextAlign.center, style: T(17, color: kMut, h: 1.4)),
                    const SizedBox(height: 28),
                    const Spinner(),
                  ]),
                ),
              ),
            ]),
          ),
      ]);

  List<Widget> _introForm() => [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Avec un compte MinouFlix', style: T(16, w: 750)),
            const SizedBox(height: 10),
            for (final t in [
              'Ta liste et ta reprise sur tous tes appareils',
              'Réinstalle ou change d\'appareil sans rien refaire',
              if (!Device.tv) 'Connecte ta télé en scannant un code',
              'Identifiants IPTV chiffrés, illisibles par le serveur',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF30D158))),
                  const SizedBox(width: 9),
                  Expanded(child: Text(t, style: T(14, h: 1.3))),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Text('Sans compte, tout marche aussi : seulement sur cet appareil.', style: T(13, color: kMut, h: 1.35)),
        const SizedBox(height: 14),
        if (Device.tv) ...[
          // télé : le QR de droite est le chemin le plus simple ; ici seulement la saisie à la main et « sans compte » (tout tient à l'écran)
          PillButton(primary: true, height: 54, autofocus: true, label: 'Saisir à la main', onTap: () => setState(() {      // le curseur est déjà sur le premier choix à l'arrivée
                _intro = false;
                create = true;
              })),
          const SizedBox(height: 10),
          PillButton(label: 'Continuer sans compte', onTap: () async {
            await Store.setFlag('noacct', true);
            if (mounted) widget.onDone();
          }),
        ] else ...[
          PillButton(primary: true, height: 54, label: 'Créer mon compte', onTap: () => setState(() {
                _intro = false;
                create = true;
              })),
          const SizedBox(height: 10),
          PillButton(label: 'J\'ai déjà un compte', onTap: () => setState(() {
                _intro = false;
                create = false;
              })),
          const SizedBox(height: 10),
          PillButton(label: 'Continuer sans compte', onTap: () async {
            await Store.setFlag('noacct', true);
            if (mounted) widget.onDone();
          }),
        ],
      ];

  Widget _layout() => AuthLayout(
        step: 0,
        text: _intro ? 'Bienvenue sur MinouFlix.' : (create ? 'Crée ton compte pour retrouver ta liste et ta reprise partout.' : 'Connecte-toi à ton compte.'),
        side: !Connect.tvNow ? const [] : [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(18)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Plus simple : scanne avec ton téléphone', textAlign: TextAlign.center, style: T(20, w: 750)),
              const SizedBox(height: 4),
              Text('Crée ton compte et saisis ton abonnement sur ton téléphone : la télé se connecte toute seule.', textAlign: TextAlign.center, style: T(15, color: kMut, h: 1.35)),
              const SizedBox(height: 12),
              Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)), child: _ready ? QrImageView(data: 'https://fearleck54.github.io/minouflix/?c=$code', size: 190, padding: EdgeInsets.zero, backgroundColor: Colors.white) : const SizedBox(width: 150, height: 150, child: Center(child: SizedBox(width: 36, height: 36, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFF2D45)))))),
              const SizedBox(height: 10),
              Text(Pairing.show(code), style: T(24, w: 850, ls: 0.08)),
              Text('Pas d\'appareil photo ? Va sur fearleck54.github.io/minouflix et saisis ce code', textAlign: TextAlign.center, style: T(13, color: kMut, h: 1.35)),
              if (Pairing.last.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(Pairing.last, textAlign: TextAlign.center, style: T(13, color: const Color(0xFFFFB86B), h: 1.35))),
            ]),
          ),
        ],
        form: _intro ? _introForm() : [
          AppField(controller: mail, focusFirst: Device.tv, keyboardType: TextInputType.emailAddress, autocorrect: false, autofillHints: const [AutofillHints.email], decoration: InputDecoration(labelText: 'E-mail', filled: true, fillColor: const Color(0x1AFFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kEdge)))),
          const SizedBox(height: 14),
          AppField(controller: pw, obscureText: true, onSubmitted: (_) => go(), decoration: InputDecoration(labelText: 'Mot de passe', filled: true, fillColor: const Color(0x1AFFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kEdge)))),
          if (msg != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(msg!, style: T(14, color: msg!.startsWith('Compte créé') ? const Color(0xFF30D158) : const Color(0xFFFF6B7A)))),
          if (_showResend) Padding(padding: const EdgeInsets.only(top: 10), child: PillButton(height: 48, label: _cool > 0 ? L.tr('Renvoyer l\'e-mail dans {} s').replaceFirst('{}', '$_cool') : L.tr('Renvoyer l\'e-mail'), onTap: _resend)),
          const SizedBox(height: 22),
          PillButton(primary: true, height: 54, label: busy ? 'Connexion…' : (create ? 'Créer mon compte' : 'Se connecter'), onTap: () {
            if (!busy) go();
          }),
          if (Device.tv)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(spacing: 10, runSpacing: 10, children: [
                if (!create)
                  PillButton(label: 'Mot de passe oublié ?', onTap: () async {
                    await Navigator.push<bool>(context, softRoute((_) => ResetPasswordScreen(mail: mail.text)));
                  }),
                PillButton(label: create ? 'J\'ai déjà un compte' : 'Créer un compte', onTap: () => setState(() {
                      create = !create;
                      msg = null;
                    })),
                PillButton(label: 'Continuer sans compte', onTap: () async {
                  await Store.setFlag('noacct', true);
                  if (mounted) widget.onDone();
                }),
              ]),
            )
          else ...[
          if (!create) ...[
            const SizedBox(height: 10),
            PillButton(label: 'Mot de passe oublié ?', onTap: () async {
              await Navigator.push<bool>(context, softRoute((_) => ResetPasswordScreen(mail: mail.text)));
            }),
          ],
          const SizedBox(height: 10),
          PillButton(label: create ? 'J\'ai déjà un compte' : 'Créer un compte', onTap: () => setState(() {
                create = !create;
                msg = null;
              })),
          const SizedBox(height: 10),
          PillButton(label: 'Continuer sans compte', onTap: () async {
            await Store.setFlag('noacct', true);
            if (mounted) widget.onDone();
          }),
          ],
        ],
      );
}

/// ---------- choix des informations synchronisées ----------
class SyncChoiceScreen extends StatefulWidget {
  final VoidCallback onDone;
  final bool first;
  const SyncChoiceScreen({super.key, required this.onDone, this.first = true});
  @override
  State<SyncChoiceScreen> createState() => _SyncChoiceState();
}

class _SyncChoiceState extends State<SyncChoiceScreen> {
  Future<void> done() async {
    await Store.setSyncAsked();
    await Sync.run().timeout(const Duration(seconds: 15), onTimeout: () => false);
    if (mounted) widget.onDone();
  }

  @override
  Widget build(BuildContext context) => DsBg(child: Scaffold(backgroundColor: Colors.transparent, 
        appBar: widget.first ? null : AppBar(title: const Text('Compte et synchronisation'), backgroundColor: Colors.transparent),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
                if (widget.first) ...[Text('Que veux-tu synchroniser ?', style: T(26, w: 800, ls: -0.03)), const SizedBox(height: 6)],
                Text(Account.signedIn ? 'Compte : ${Account.email}' : 'Pas de compte : rien n\'est synchronisé.', style: T(14, color: kMut)),
                const SizedBox(height: 14),
                if (!Account.signedIn && !widget.first)
                  FilledButton(
                    onPressed: () async {
                      await Navigator.push(context, softRoute((_) => AuthScreen(onDone: () => Navigator.pop(context))));
                      if (mounted) setState(() {});
                    },
                    child: const Padding(padding: EdgeInsets.all(14), child: Text('Se connecter / créer un compte')),
                  ),
                if (Account.signedIn)
                  for (final o in Sync.opts)
                    SwitchListTile(
                      value: Sync.opt(o.$1),
                      activeColor: Colors.white,
                      activeTrackColor: const Color(0xFF30D158),
                      title: Text(o.$2, style: T(16, w: 650)),
                      subtitle: Text(o.$3, style: T(13, color: kMut)),
                      onChanged: (v) async {
                        await Store.setFlag('sync_${o.$1}', v);
                        setState(() {});
                      },
                    ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: done,
                  style: Device.tv
                      ? ButtonStyle(
                          backgroundColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.focused) ? Colors.white : Colors.transparent),
                          foregroundColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.focused) ? kBg : Colors.white),
                          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                        )
                      : null,
                  child: Padding(padding: const EdgeInsets.all(14), child: Text(widget.first ? 'Continuer' : 'Enregistrer'))),
                if (!widget.first && Account.signedIn) Padding(padding: const EdgeInsets.only(top: 10), child: Text('Pour te déconnecter ou supprimer ton compte : Réglages › Déconnexion et suppression.', textAlign: TextAlign.center, style: T(13, color: kMut, h: 1.35))),
              ]),
            ),
          ),
        ),
      ));
}

/// ---------- page de chargement : logo, message et barre d'avancement ----------
class LoadingScreen extends StatelessWidget {
  final String status;
  const LoadingScreen({super.key, this.status = 'Chargement du catalogue…'});

  @override
  Widget build(BuildContext context) => BrandIntro(status: status);
}


/// ---------- mot de passe oublié : e-mail → lien reçu → page web pour choisir le nouveau mot de passe ----------
class ResetPasswordScreen extends StatefulWidget {
  final String mail;
  const ResetPasswordScreen({super.key, this.mail = ''});
  @override
  State<ResetPasswordScreen> createState() => _ResetState();
}

class _ResetState extends State<ResetPasswordScreen> {
  late final mail = TextEditingController(text: widget.mail);
  bool sent = false, busy = false;
  String? msg;

  InputDecoration _dec(String l) => InputDecoration(labelText: l, filled: true, fillColor: const Color(0x1AFFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none));

  Future<void> _send() async {
    if (busy) return;
    if (!mail.text.contains('@')) {
      setState(() => msg = 'Saisis ton adresse e-mail.');
      return;
    }
    setState(() {
      busy = true;
      msg = null;
    });
    final e = await Account.sendReset(mail.text);
    if (!mounted) return;
    setState(() {
      busy = false;
      sent = e == null;
      msg = e;
    });
  }

  @override
  Widget build(BuildContext context) => DsBg(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: const Text('Mot de passe oublié'), backgroundColor: Colors.transparent),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
                  Text(sent ? 'Un e-mail vient d\'être envoyé à ${mail.text.trim()}. Ouvre le lien qu\'il contient sur cet appareil (celui où MinouFlix est installé) : l\'appli s\'ouvre et te laisse choisir ton nouveau mot de passe. Pense à regarder dans les courriers indésirables.' : 'Saisis l\'e-mail de ton compte : tu recevras un lien pour choisir un nouveau mot de passe.', style: T(15, color: kMut, h: 1.4)),
                  const SizedBox(height: 16),
                  if (!sent) AppField(controller: mail, keyboardType: TextInputType.emailAddress, autocorrect: false, autofillHints: const [AutofillHints.email], decoration: _dec('E-mail'), onSubmitted: (_) => _send()),
                  if (msg != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(msg!, style: T(14, color: const Color(0xFFFF6B7A)))),
                  const SizedBox(height: 22),
                  if (!sent) PillButton(primary: true, height: 54, label: busy ? 'Un instant…' : 'Envoyer le lien', onTap: _send),
                  if (sent) ...[
                    PillButton(primary: true, height: 54, label: 'Retour à la connexion', onTap: () => Navigator.pop(context)),
                    const SizedBox(height: 10),
                    PillButton(label: busy ? 'Un instant…' : 'Renvoyer le lien', onTap: _send),
                  ],
                  const SizedBox(height: 14),
                  Text('Tes sources IPTV sont chiffrées avec ton mot de passe : après un changement de mot de passe, il faudra peut-être les ressaisir une fois.', style: T(12.5, color: kMut, h: 1.35)),
                ]),
              ),
            ),
          ),
        ),
      );
}


/// ---------- nouveau mot de passe, après le lien reçu par e-mail (minouflix://reset#access_token=…&type=recovery) ----------
class NewPasswordScreen extends StatefulWidget {
  final String token;
  const NewPasswordScreen({super.key, required this.token});
  @override
  State<NewPasswordScreen> createState() => _NewPwState();
}

class _NewPwState extends State<NewPasswordScreen> {
  final a = TextEditingController(), b = TextEditingController();
  bool busy = false, done = false;
  String? msg;

  InputDecoration _dec(String l) => InputDecoration(labelText: l, filled: true, fillColor: const Color(0x1AFFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none));

  Future<void> _save() async {
    if (busy) return;
    if (a.text.length < 8) {
      setState(() => msg = '8 caractères minimum.');
      return;
    }
    if (a.text != b.text) {
      setState(() => msg = 'Les deux mots de passe sont différents.');
      return;
    }
    setState(() {
      busy = true;
      msg = null;
    });
    final e = await Account.setPasswordWithToken(widget.token, a.text);
    if (!mounted) return;
    setState(() {
      busy = false;
      done = e == null;
      msg = e;
    });
  }

  @override
  Widget build(BuildContext context) => DsBg(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: const Text('Nouveau mot de passe'), backgroundColor: Colors.transparent),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
                  Text(done ? 'Mot de passe changé. Connecte-toi avec ton nouveau mot de passe.' : 'Choisis ton nouveau mot de passe (8 caractères minimum).', style: T(15, color: done ? const Color(0xFF30D158) : kMut, h: 1.4)),
                  const SizedBox(height: 16),
                  if (!done) ...[
                    AppField(controller: a, obscureText: true, decoration: _dec('Nouveau mot de passe')),
                    const SizedBox(height: 14),
                    AppField(controller: b, obscureText: true, decoration: _dec('Confirme le mot de passe'), onSubmitted: (_) => _save()),
                  ],
                  if (msg != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(msg!, style: T(14, color: const Color(0xFFFF6B7A)))),
                  const SizedBox(height: 22),
                  PillButton(primary: true, height: 54, label: done ? 'Continuer' : (busy ? 'Un instant…' : 'Enregistrer'), onTap: () => done ? Navigator.pop(context) : _save()),
                  if (!done) ...[
                    const SizedBox(height: 14),
                    Text('Tes sources IPTV sont chiffrées avec ton mot de passe : il faudra peut-être les ressaisir une fois.', style: T(12.5, color: kMut, h: 1.35)),
                  ],
                ]),
              ),
            ),
          ),
        ),
      );
}
