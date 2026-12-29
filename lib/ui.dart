import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageRoute, CupertinoIcons, CupertinoActivityIndicator;
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as mat show Text;
import 'journal.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' show GlassTab, GlassTabBar, GlassTabBarExtraButton, GlassContainer, LiquidRoundedSuperellipse, LiquidGlassSettings;
import 'l10n.dart';
export 'l10n.dart' show L, kPlay;
import 'package:flutter/rendering.dart' show RenderProxyBox, PipelineOwner, PaintingContext;
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'cinema.dart';
import 'epg.dart';
import 'extras.dart' show collectionSheet;
import 'icons_data.dart';
import 'ios_ui.dart';
import 'onboarding.dart' show Aurora;
import 'effects.dart';
import 'perf.dart';
import 'version.dart';
export 'perf.dart' show Perf, Device, Quality;
import 'names.dart';
import 'store.dart';
import 'tmdb.dart';
import 'xtream.dart';

// ---------- jetons de design (identiques à l'appli web MinouFlix) ----------
const kBg = Color(0xFF0A0A0C);
const kBg2 = Color(0xFF141418);
const kBg3 = Color(0xFF1C1C22);
const kLine = Color(0xFF26262C);
const kText = Color(0xFFEEF2F8);
const kMut = Color(0xFF95A0B4);     // relevé un peu (lisibilité du texte secondaire sur fond sombre)
const kAccent = Color(0xFFE5484D);
const kGlass = Color(0xB8161B26);
const kEdge = Color(0x1FFFFFFF);

bool isWide(BuildContext c) => MediaQuery.sizeOf(c).width >= 700;

/// ordinateur (souris et clavier) : Windows, macOS, Linux
bool get isPc => !kIsWeb && (defaultTargetPlatform == TargetPlatform.windows || defaultTargetPlatform == TargetPlatform.macOS || defaultTargetPlatform == TargetPlatform.linux);

/// style de texte Inter (police variable : graisse exacte)
/// police : celle du système sur iPhone (SF Pro), Inter ailleurs
final String? kFont = (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) ? null : 'Inter';

TextStyle T(double size, {double w = 400, Color color = kText, double ls = 0, double? h}) => TextStyle(
      fontFamily: kFont,
      fontSize: size,
      fontWeight: FontWeight.values[((w / 100).round() - 1).clamp(0, 8)],
      fontVariations: [ui.FontVariation('wght', w)],
      color: color,
      letterSpacing: (ls != 0 ? ls : (size >= 30 ? -0.024 : (size >= 22 ? -0.014 : (size >= 17 && w >= 650 ? -0.006 : 0)))) * size,      // 09/12 : titres plus serrés, comme une police d'affichage
      height: h,
    );

/// icône de l'appli web (mêmes tracés)
class Ic extends StatelessWidget {
  final String name;
  final double size;
  final Color color;
  final double stroke;
  const Ic(this.name, {super.key, this.size = 22, this.color = kText, this.stroke = 1.7});

  @override
  Widget build(BuildContext context) => SvgPicture.string(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#FFFFFF" stroke-width="$stroke" stroke-linecap="round" stroke-linejoin="round">${kIcons[name] ?? ''}</svg>',
        width: size,
        height: size,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
}

/// élément sélectionnable à la télécommande : zoom léger + cadre blanc au focus, OK / Entrée = action
/// banc d'essai télé (scripts/outils/tv_parcours.sh) : compiler avec --dart-define=TVTRACE=true
const kTvTrace = bool.fromEnvironment('TVTRACE');

class FocusCard extends StatefulWidget {
  static void reanchor() => _FocusCardState.reanchor();
  final Widget child;
  final VoidCallback onTap;
  final double radius;
  final bool ring;
  final VoidCallback? onLong;       // appui long (OK maintenu à la télécommande)
  final bool autofocus;
  final Color ringColor;        // anneau de sélection (bleu sur les fonds clairs)
  final double focusScale;      // agrandissement quand la ligne est sélectionnée (1 = aucun : lignes de liste dans un cadre)
  final VoidCallback? onFocus;      // appelé quand l'élément prend le focus (télécommande) : les onglets changent de page dès qu'on s'y arrête
  final FocusNode? focusNode;
  final VoidCallback? onLeftEdge, onRightEdge;      // télé : ← sur la 1re touche / → sur la dernière (clavier) : on boucle sur l'autre bout de la rangée
  final String glow;      // Premium : image dont la couleur fait le halo de sélection
  final bool preferred;      // télé : quand on arrive sur cette rangée avec ↑ ↓, cet élément est choisi en premier (onglet actif de la barre)
  const FocusCard({super.key, required this.child, required this.onTap, this.radius = 15, this.ring = true, this.onLong, this.autofocus = false, this.focusScale = 1.06, this.onFocus, this.focusNode, this.preferred = false, this.ringColor = Colors.white, this.onLeftEdge, this.onRightEdge, this.glow = ''});
  @override
  State<FocusCard> createState() => _FocusCardState();
}

class _FocusCardState extends State<FocusCard> {
  bool focused = false, pressed = false, _long = false, _down = false;
  Color? _halo;
  bool _large = false;      // télé : élément très large, pas de zoom (il déborderait)
  static bool _repeat = false;      // touche maintenue : défilement immédiat, la sélection ne doit pas le dépasser
  int _sweeps = 0;      // Premium (télé) : reflet qui traverse l'affiche à chaque arrivée de la sélection
  bool get _sweep => Perf.rich && Device.tv && widget.glow.isNotEmpty && widget.ring;
  @override
  void didUpdateWidget(FocusCard old) {
    super.didUpdateWidget(old);
    if (old.glow != widget.glow) {
      _halo = null;      // carte recyclée
      if (focused) _loadHalo();
    }
  }

  void _loadHalo() {
    if (!Perf.rich || widget.glow.isEmpty) return;
    posterColor(widget.glow).then((c) {
      if (mounted && c != null && c != _halo) setState(() => _halo = c);
    });
  }
  static _FocusCardState? _current;

  /// accueil cinéma : une rangée du dessus a changé de hauteur (chargement terminé) → on recale la sélection
  static void reanchor() {
    final c = _current;
    if (c != null && c.mounted && c.focused) c._reveal();
  }
  /// appui long : l'action part au bout de 1,5 s de maintien, touche enfoncée. Jusqu'au relâchement, les événements de OK (répétitions comprises) sont avalés : sinon la fenêtre ouverte les recevait et son bouton par défaut (Annuler) se déclenchait aussitôt
  Timer? _swT;
  KeyEventResult _swallow(KeyEvent e) {
    final k = e.logicalKey;
    if (k != LogicalKeyboardKey.select && k != LogicalKeyboardKey.enter && k != LogicalKeyboardKey.numpadEnter && k != LogicalKeyboardKey.gameButtonA) return KeyEventResult.ignored;
    if (e is KeyUpEvent) _endSwallow();
    return KeyEventResult.handled;
  }

  /// gestionnaire « précoce » : il passe avant l'arbre de focus (la fenêtre ouverte ne voit donc pas les répétitions de OK)
  void _beginSwallow() {
    FocusManager.instance.removeEarlyKeyEventHandler(_swallow);
    FocusManager.instance.addEarlyKeyEventHandler(_swallow);
    _swT?.cancel();
    _swT = Timer(const Duration(seconds: 4), _endSwallow);      // sécurité : si le relâchement n'arrive jamais, OK redevient normal
  }

  void _endSwallow() {
    _swT?.cancel();
    FocusManager.instance.removeEarlyKeyEventHandler(_swallow);
  }

  Timer? _holdT;      // 09/12 : appui long à la télécommande = l'action part après 1,2 s de maintien (avant : au relâchement)
  FocusNode? _own;
  FocusNode get _node => widget.focusNode ?? (_own ??= FocusNode(debugLabel: 'carte'));

  @override
  void dispose() {
    if (_current == this) _current = null;
    _holdT?.cancel();
    _endSwallow();
    _own?.dispose();
    super.dispose();
  }

  /// banc d'essai (scripts/outils/tv_parcours.sh) : chaque élément qui prend le focus est noté dans le journal système (texte, position)
  void _trace() {
    String? out;
    var n = 0;
    void v(Element e) {
      if (out != null || n++ > 80) return;
      final w = e.widget;
      if (w is Text) {
        out = w.data;
        return;
      }
      if (w is mat.Text) {
        out = w.data;
        return;
      }
      e.visitChildren(v);
    }

    (context as Element).visitChildren(v);
    final r = _node.rect;
    // ignore: avoid_print
    print('TVFOCUS|${(out ?? '').replaceAll('|', ' ').replaceAll('\n', ' ')}|${r.center.dx.round()}|${r.center.dy.round()}');
  }

  /// rangée horizontale qui contient ce widget (null : hors rangée)
  static ScrollableState? _hScroll(BuildContext c) {
    ScrollableState? r;
    c.visitAncestorElements((e) {
      if (e is StatefulElement && e.state is ScrollableState) {
        final st = e.state as ScrollableState;
        if (st.axisDirection == AxisDirection.left || st.axisDirection == AxisDirection.right) r = st;
        return false;
      }
      return true;
    });
    return r;
  }

  /// dernier élément ayant eu le focus dans chaque rangée : en y revenant avec ↑ ↓, on le retrouve
  static final Map<ScrollableState, FocusNode> _mem = {};

  /// liste verticale qui contient ce widget (null : hors de toute liste, ex. barre d'onglets)
  static ScrollableState? _vScroll(BuildContext c) {
    ScrollableState? r;
    c.visitAncestorElements((e) {
      if (e is StatefulElement && e.state is ScrollableState) {
        final st = e.state as ScrollableState;
        if (st.axisDirection == AxisDirection.down || st.axisDirection == AxisDirection.up) {
          r = st;
          return false;
        }
      }
      return true;
    });
    return r;
  }

  /// télé : fait défiler chaque liste parente juste ce qu'il faut ; près du début d'une liste, on remonte tout en haut (le grand visuel redevient visible)
  void _reveal() {
    final me = context.findRenderObject();
    if (me is! RenderBox || !me.attached) return;
    context.visitAncestorElements((el) {
      if (el is StatefulElement && el.state is ScrollableState) {
        final st = el.state as ScrollableState;
        final pos = st.position;
        final vp = st.context.findRenderObject();
        if (pos is PageMetrics || vp is! RenderBox || !vp.attached || !pos.hasPixels) return true;
        final horiz = st.axisDirection == AxisDirection.left || st.axisDirection == AxisDirection.right;
        final o = me.localToGlobal(Offset.zero, ancestor: vp);
        if (TvCinema.of(context) != null) {
          // accueil cinéma : l'élément reste à gauche et la rangée reste sous le visuel ; c'est le contenu qui glisse
          final t = (pos.pixels + (horiz ? o.dx - 20 : o.dy - kCinemaHead)).clamp(pos.minScrollExtent, pos.maxScrollExtent).toDouble();
          if ((t - pos.pixels).abs() > 1) {
            if (Perf.lite) {
              pos.jumpTo(t);
            } else {
              pos.animateTo(t, duration: const Duration(milliseconds: 160), curve: Curves.easeOut);
            }
          }
          return true;
        }
        final top = horiz ? o.dx : o.dy, len = horiz ? me.size.width : me.size.height, vpLen = horiz ? vp.size.width : vp.size.height;
        final cont = pos.pixels + top;
        // position fixe pour la rangée / la tuile active (centrage régulier) ; près du début de la liste : tout en haut
        // rangée horizontale : on ne la fait défiler que si l'élément n'est pas entièrement visible (monter / descendre ne la déplace plus)
        if (horiz && top >= 40 && top + len <= vpLen - 40) return true;
        double target = cont < vpLen * (horiz ? 0.45 : 0.8) ? pos.minScrollExtent : (horiz ? cont - vpLen * 0.2 : cont + len / 2 - vpLen * 0.42);
        target = target.clamp(pos.minScrollExtent, pos.maxScrollExtent);
        if ((target - pos.pixels).abs() > 1) {
          if (Perf.lite || (Device.tv && _repeat)) {      // touche maintenue : la sélection ne doit pas dépasser le défilement
            pos.jumpTo(target);
          } else {
            pos.animateTo(target, duration: const Duration(milliseconds: 130), curve: Curves.easeOut);
          }
        }
      }
      return true;
    });
  }

  /// élément à choisir en premier en arrivant dans une zone : « preferred », ou première ligne d'un bloc marqué ZoneFirst (Réglages : → depuis la colonne de gauche arrive en haut du panneau)
  static bool _isPref(FocusNode n) => n.context?.findAncestorWidgetOfExactType<FocusCard>()?.preferred == true || n.context?.findAncestorWidgetOfExactType<ZoneFirst>() != null;

  /// télécommande : on choisit nous-mêmes l'élément voisin (même rangée pour ← →, rangée la plus proche pour ↑ ↓, élément le plus aligné) :
  /// jamais de saut par-dessus une rangée, jamais de changement de ligne au bout d'une rangée
  bool _nav(KeyEvent e) {
    final k = e.logicalKey;
    if (!Device.tv || e is KeyUpEvent) return false;
    _repeat = e is KeyRepeatEvent;
    final horiz = k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.arrowRight;
    final vert = k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.arrowDown;
    if (!horiz && !vert) return false;
    final sc = Scrollable.maybeOf(context);
    if (sc != null && sc.position is PageMetrics) return false;
    // une pression de touche ne doit rien recalculer deux fois : position et liste de chaque candidat gardées le temps du calcul
    final rects = <FocusNode, Rect>{};
    Rect rc(FocusNode n) => rects[n] ??= n.rect;
    final vsm = <FocusNode, ScrollableState?>{};
    ScrollableState? vs(FocusNode n) => vsm.containsKey(n) ? vsm[n] : (vsm[n] = _vScroll(n.context!));
    final me = rc(_node);
    final scope = _node.nearestScope;
    if (scope == null) return false;
    final cand = <FocusNode>[
      for (final n in scope.traversalDescendants)
        if (n != _node && n.context != null && n.canRequestFocus && !n.skipTraversal && rc(n).width > 0) n
    ];
    FocusNode? best;
    if (horiz) {
      final right = k == LogicalKeyboardKey.arrowRight;
      var bd = double.infinity;
      for (final n in cand) {
        final r = rc(n);
        if ((r.center.dy - me.center.dy).abs() > me.height * 0.6) continue;      // même rangée seulement
        final d = right ? r.center.dx - me.center.dx : me.center.dx - r.center.dx;
        if (d > 4 && d < bd) {
          bd = d;
          best = n;
        }
      }
      if (best == null) {
        final edge = right ? widget.onRightEdge : widget.onLeftEdge;
        if (edge != null) {
          edge();
          return true;
        }
      }
      // on change de zone (grille → colonne de filtres, et inversement) : on arrive sur l'élément actif de la zone, sinon le plus proche en hauteur
      final mine = _vScroll(context);
      if (mine != null && (best == null || vs(best) != mine)) {      // zone fixe (barre du haut) : jamais de saut vers une rangée du dessous
        final others = [
          for (final n in cand)
            if (vs(n) != null && vs(n) != mine && (right ? rc(n).center.dx > me.center.dx : rc(n).center.dx < me.center.dx)) n
        ];
        final pref = others.where(_isPref).toList();
        if (pref.isNotEmpty) {
          best = pref.first;
        } else if (best == null && others.isNotEmpty) {
          others.sort((x, y) => (rc(x).center.dy - me.center.dy).abs().compareTo((rc(y).center.dy - me.center.dy).abs()));
          best = others.first;
        }
      }
      // colonne fixe (hors liste défilante : « Continuer », colonne de gauche…) de l'autre côté : on y passe, ou on en revient, au plus près en hauteur
      // (la barre du haut, au-dessus de 140 px, est exclue : on n'y saute jamais depuis une liste)
      if (best == null && me.center.dy > 140) {
        final side = [
          for (final n in cand)
            if ((right ? rc(n).center.dx > me.center.dx : rc(n).center.dx < me.center.dx) && rc(n).center.dy > 140 && (mine == null ? vs(n) != null : vs(n) == null)) n
        ];
        if (side.isNotEmpty) {
          final pf = side.where(_isPref).toList();
          final pool = pf.isNotEmpty ? pf : side;
          pool.sort((x, y) => (rc(x).center.dy - me.center.dy).abs().compareTo((rc(y).center.dy - me.center.dy).abs()));
          best = pool.first;
        }
      }
      if (best == null && mine == null) return true;      // bout de la barre du haut (réglages, recherche…) : on ne descend pas à la ligne du dessous
      if (best == null && sc != null && (sc.axisDirection == AxisDirection.left || sc.axisDirection == AxisDirection.right)) return true;      // bout de rangée : on ne bouge pas
      if (best == null) return false;      // pas de rangée défilante : navigation habituelle (colonne de gauche → grille…)
    } else {
      final down = k == LogicalKeyboardKey.arrowDown;
      double dist(FocusNode n) => down ? rc(n).center.dy - me.center.dy : me.center.dy - rc(n).center.dy;
      final mine = _vScroll(context);
      // 1) la même liste d'abord (rangées au-dessus / au-dessous), 2) sinon ce qui est hors de la liste (barre d'onglets…)
      var group = [for (final n in cand) if (vs(n) == mine && dist(n) > me.height * 0.5) n];
      if (group.isEmpty) group = [for (final n in cand) if (vs(n) != mine && dist(n) > me.height * 0.5) n];
      if (group.isEmpty) return false;
      List<FocusNode> row;
      var fromBar = false;     // on entre dans une liste depuis le menu
      if (mine == null && down) {
        // on entre dans la liste depuis la barre : toujours sa toute première rangée (même si la liste est défilée)
        double content(FocusNode n) => rc(n).center.dy + (vs(n)?.position.pixels ?? 0);
        final inList = group.where((n) => vs(n) != null).toList();
        if (inList.isNotEmpty) {
          group = inList;
          fromBar = true;
        }
        final top = group.map(content).reduce((a, b) => a < b ? a : b);
        row = [for (final n in group) if ((content(n) - top).abs() <= 40) n];
      } else {
        final nearest = group.map(dist).reduce((a, b) => a < b ? a : b);
        row = [for (final n in group) if ((dist(n) - nearest).abs() <= 40) n];
      }
      final pref = row.where(_isPref).toList();
      if (pref.isNotEmpty) {
        pref.first.requestFocus();
        return true;
      }
      // rangée déjà visitée : on retombe sur l'élément où l'on s'était arrêté
      for (final n in row) {
        final h = _hScroll(n.context!);
        final m = h == null ? null : _mem[h];
        if (m != null && m.context != null && row.contains(m)) {
          m.requestFocus();
          return true;
        }
      }
      // on arrive du menu : première affiche à gauche, pas celle qui se trouve sous le bouton
      final ref = fromBar ? 0.0 : me.center.dx;
      var bd = double.infinity;
      for (final n in fromBar ? [for (final n in row) if (rc(n).center.dx > 0) n] : row) {
        final dx = (rc(n).center.dx - ref).abs();
        if (dx < bd) {
          bd = dx;
          best = n;
        }
      }
    }
    best?.requestFocus();
    return best != null || horiz;
  }

  @override
  Widget build(BuildContext context) {
    final cine = TvCinema.of(context) != null;
    final dim = !focused && widget.glow.isNotEmpty && (context.dependOnInheritedWidgetOfExactType<_RowHas>()?.notifier?.value ?? false);
    return Semantics(
        button: true,
        child: Focus(
        focusNode: _node,
        autofocus: widget.autofocus,
        onFocusChange: (f) {
          setState(() {
            focused = f;
            if (f) _large = Device.tv && (context.size?.width ?? 0) > 420;
            if (f && _sweep) _sweeps++;
          });
          if (f) {
            _current = this;
            _loadHalo();
            if (Device.tv) {
              if (kTvTrace) _trace();
              final h = _hScroll(context);
              _mem.removeWhere((row, _) => !row.mounted);      // rangées des pages quittées
              if (h != null) _mem[h] = _node;
            }
            if (Device.tv) {
              _reveal();
            } else {
              Scrollable.ensureVisible(context, alignment: 0.5, duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
            }
            widget.onFocus?.call();
          }
        },
        onKeyEvent: (_, e) {
          final k = e.logicalKey;
          if (_nav(e)) return KeyEventResult.handled;
          if (e is KeyDownEvent && widget.onLong != null && (k == LogicalKeyboardKey.contextMenu || k == LogicalKeyboardKey.gameButtonX)) {
            widget.onLong!();
            return KeyEventResult.handled;
          }
          final ok = k == LogicalKeyboardKey.select || k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter || k == LogicalKeyboardKey.gameButtonA;
          if (ok && widget.onLong != null) {
            // appui bref = action, OK maintenu 1,2 s = action longue (elle part pendant le maintien, pas au relâchement)
            if (e is KeyDownEvent) {
              _long = false;
              _down = true;
              _holdT?.cancel();
              _holdT = Timer(const Duration(milliseconds: 1500), () {
                if (_down && !_long && mounted) {
                  _long = true;
                  _beginSwallow();
                  widget.onLong!();
                }
              });
            }
            if (e is KeyUpEvent) {
              _holdT?.cancel();
              if (_down && !_long) widget.onTap();
              _down = false;
              _long = false;
            }
            return KeyEventResult.handled;
          }
          if (e is KeyDownEvent && ok) {
            widget.onTap();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();     // iPhone : léger retour au doigt sur chaque appui (sans effet sur la télé)
            widget.onTap();
          },
          onLongPress: widget.onLong == null
              ? null
              : () {
                  HapticFeedback.mediumImpact();
                  widget.onLong!();
                },
          onTapDown: (_) => setState(() => pressed = true),
          onTapUp: (_) => setState(() => pressed = false),
          onTapCancel: () => setState(() => pressed = false),
          child: AnimatedScale(
            // Léger : rien ne bouge ; Standard : zoom sur tout (sauf les lignes larges) ; Premium : zoom fort sur les affiches
            scale: pressed ? 0.955 : (!focused || Perf.lite ? 1 : (cine ? (Perf.rich ? 1.14 : 1.06) : (Perf.rich && widget.glow.isNotEmpty ? 1 + (widget.focusScale - 1) * 2 : (_large ? 1 : widget.focusScale)))),
            duration: Duration(milliseconds: Perf.lite ? 60 : 200),
            curve: Perf.lite ? Curves.easeOut : (pressed ? Curves.easeOut : Curves.easeOutBack),      // 09/12 : léger ressort quand on relâche
            child: AnimatedContainer(
              duration: Duration(milliseconds: Perf.lite ? 0 : 150),
              // anneau à deux tons (blanc + noir : contraste de luminosité, lisible aussi en cas de daltonisme) : visible aussi bien sur une affiche claire que sur un fond sombre
              foregroundDecoration: widget.ring && focused ? BoxDecoration(borderRadius: BorderRadius.circular(widget.radius), border: Border.all(color: widget.ringColor, width: 3)) : (dim ? BoxDecoration(borderRadius: BorderRadius.circular(widget.radius), color: const Color(0x73000000)) : null),
              // liseré lumineux autour de l'anneau : un simple trait, sans flou
              // élément clair (bouton blanc) : l'anneau noir se perdait sur le fond sombre, un anneau blanc l'entoure à l'extérieur
              // le liseré reste présent (transparent) : apparu pendant l'animation, il passait à l'intérieur et faisait grossir le bouton
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(widget.radius), border: widget.ring && widget.ringColor != Colors.white ? Border.all(color: focused ? Colors.white : const Color(0x00FFFFFF), width: 3, strokeAlign: BorderSide.strokeAlignOutside) : (cine ? Border.all(color: focused ? const Color(0x4DFFFFFF) : const Color(0x00FFFFFF), width: 4, strokeAlign: BorderSide.strokeAlignOutside) : null), boxShadow: Perf.rich && focused && widget.glow.isNotEmpty ? [BoxShadow(color: (_halo ?? Colors.white).withOpacity(0.75), blurRadius: 30, spreadRadius: 2), const BoxShadow(color: Color(0xCC000000), blurRadius: 24, offset: Offset(0, 16))] : null),
              child: Stack(fit: StackFit.passthrough, children: [
                ClipRRect(borderRadius: BorderRadius.circular(widget.radius), clipBehavior: Perf.lite ? Clip.hardEdge : Clip.antiAlias, child: RepaintBoundary(child: widget.child)),
                if (focused && _sweep && !MediaQuery.of(context).disableAnimations)
                  Positioned.fill(child: IgnorePointer(child: ClipRRect(borderRadius: BorderRadius.circular(widget.radius), child: Sheen(key: ValueKey(_sweeps))))),
                if (widget.ring && focused)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular((widget.radius - 3).clamp(0, 999).toDouble()), border: Border.all(color: widget.ringColor == Colors.white ? Colors.black : Colors.white, width: 3))),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
        ),
      );
  }
}

Widget _placeholder(String title) => Container(
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF222B3D), Color(0xFF141A27)])),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: Text(title, textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: T(12, w: 600, color: const Color(0xFF7F8BA0))),
    );

int _imgErrs = 0;
final _badHosts = <String, DateTime>{};      // serveur d'images injoignable (DNS) : on n'y retourne pas pendant 10 min (chaque échec relançait un chargement et un message)

bool _hostBad(String url) {
  final h = Uri.tryParse(url)?.host ?? '';
  final t = _badHosts[h];
  return t != null && DateTime.now().difference(t) < const Duration(minutes: 10);
}

/// les premiers échecs de chargement d'image sont notés dans le journal (adresse sans paramètres) : l'écran « Test de la source » permet de les relire
void _imgErr(String url, Object e) {
  if ('$e'.contains('Failed host lookup')) _badHosts[Uri.tryParse(url)?.host ?? ''] = DateTime.now();
  if (_imgErrs++ >= 6) return;
  Journal.add('Image non chargée (${Uri.tryParse(url)?.host ?? '?'})', e);
}

/// w : largeur de décodage en pixels (les images ne sont plus décodées à leur taille d'origine : moins de mémoire, défilement plus fluide)
Widget netImage(String url, String title, {BoxFit fit = BoxFit.cover, Alignment alignment = Alignment.center, int w = 520, Item? item}) => url.isEmpty || _hostBad(url)
    ? (item == null ? _placeholder(title) : _tmdbPoster(item, title, fit, alignment, w))
    : CachedNetworkImage(imageUrl: url, fit: fit, alignment: alignment, memCacheWidth: Perf.img(w), fadeInDuration: Duration(milliseconds: Perf.lite ? 0 : 200), placeholder: (_, __) => _placeholder(''), errorWidget: (_, u, e) {
      _imgErr(u, e);
      return item == null ? _placeholder(title) : _tmdbPoster(item, title, fit, alignment, w);      // affiche du fournisseur absente (404) : on prend celle de TMDB
    });

Widget _tmdbPoster(Item item, String title, BoxFit fit, Alignment alignment, int w) => FutureBuilder<Fiche?>(
      future: Tmdb.fiche(item),
      builder: (_, sn) {
        final p = sn.data?.poster ?? '';
        if (p.isEmpty) return _placeholder(title);
        return CachedNetworkImage(imageUrl: 'https://image.tmdb.org/t/p/w342$p', fit: fit, alignment: alignment, memCacheWidth: Perf.img(w), errorWidget: (_, __, ___) => _placeholder(title));
      },
    );

/// précharge l'image de fond d'un titre (dès qu'on sait laquelle) pour qu'elle soit déjà là à l'ouverture
void warmBackdrop(BuildContext context, Item it) {
  if (Perf.lite || it.kind == Kind.live) return;
  Tmdb.fiche(it).then((f) {
    if (f == null || f.bg.isEmpty || !context.mounted) return;
    precacheImage(CachedNetworkImageProvider(tmImg(f.bg, 'w1280')), context).catchError((_) {});
  }).catchError((_) {});
}

/// visuel de fond d'une fiche : l'affiche floutée en dessous, puis fondu vers l'image de fond dès qu'elle est prête
/// (l'ancienne image reste affichée tant que la suivante charge : plus de clignotement)
Widget fadeBackdrop(String url, String poster, {int w = 1280}) {
  Widget img(String u, {int fade = 500}) => CachedNetworkImage(
        imageUrl: u,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        memCacheWidth: Perf.img(w),
        useOldImageOnUrlChange: true,
        fadeInDuration: Duration(milliseconds: fade),
        fadeOutDuration: Duration.zero,
        placeholder: (_, __) => const SizedBox.shrink(),
        errorWidget: (_, __, ___) => const SizedBox.shrink(),
      );
  return ClipRect(
      child: Stack(fit: StackFit.expand, children: [
    const ColoredBox(color: Color(0xFF0A0A0C)),
    // télé : pas d'affiche étirée en attendant l'image de fond (elle faisait « deux images » qui se remplaçaient d'un coup) : fond sombre uni, puis l'image de fond apparaît en fondu
    if (poster.isNotEmpty && !Perf.lite && !Device.tv) ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22, tileMode: TileMode.clamp), child: img(poster, fade: 200)),
    if (url.isNotEmpty) KenBurns(child: img(url, fade: Perf.lite ? 380 : 500)),
  ]));
}

/// verre liquide : iPhone / iPad, hors mode léger, réglage « Verre liquide »
bool get liquidOn => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS && !Perf.lite;

/// verre dépoli (barre d'onglets, boutons)
class Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color color;
  final double blur;
  final Color edge;
  const Glass({super.key, required this.child, this.radius = 28, this.color = kGlass, this.blur = 22, this.edge = kEdge});

  @override
  Widget build(BuildContext context) => liquidOn
      ? GlassContainer(useOwnLayer: true, shape: LiquidRoundedSuperellipse(borderRadius: radius), child: child)
      : !Perf.blur
      ? Container(decoration: BoxDecoration(color: Color.alphaBlend(color, const Color(0xF20B0D12)), borderRadius: BorderRadius.circular(radius), border: Border.all(color: edge)), child: child)
      : ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius), border: Border.all(color: edge)), child: child),
        ),
      );
}

/// note : pastille « ★ 7.2 »
class RatingPill extends StatelessWidget {
  final double rating;
  const RatingPill(this.rating, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: const Color(0xA6000000), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0x14FFFFFF))),
        child: Text('★ ${rating == rating.roundToDouble() ? rating.toInt() : rating.toStringAsFixed(1)}', style: T(13.5, w: 700)),
      );
}

/// marque la première ligne d'un panneau : la télécommande y arrive d'abord quand on change de zone avec ← →
class ZoneFirst extends StatelessWidget {
  final Widget child;
  const ZoneFirst({super.key, required this.child});
  @override
  Widget build(BuildContext context) => child;
}

/// affiche (2:3) : coins 15, liseré fin, ombre, note, titre et sous-titre dessous
class Poster extends StatelessWidget {
  final Item item;
  final double width;
  final VoidCallback onTap;
  final VoidCallback? onLong;      // appui long (OK maintenu à la télécommande)
  final Widget? badge;             // pastille en surimpression (ex. « − » pour retirer d'une playlist)
  final FocusNode? focusNode;
  const Poster({super.key, required this.item, required this.width, required this.onTap, this.onLong, this.badge, this.focusNode});

  /// menu d'appui long (tactile), fourni par l'écran principal
  static void Function(BuildContext, Item)? menu;
  static (String, Object)? _picked;

  /// repère de l'affiche touchée, lu une fois par la fiche qui s'ouvre
  static Object? takeHero(Item it) {
    final p = _picked;
    _picked = null;
    return p != null && p.$1 == '${it.kind.name}:${it.id}' ? p.$2 : null;
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), boxShadow: Perf.lite ? null : const [BoxShadow(color: Color(0x99000000), blurRadius: 26, spreadRadius: -16, offset: Offset(0, 14))]),
            child: Semantics(
              label: item.year.isEmpty ? item.title : '${item.title}, ${item.year}',
              child: FocusCard(
              onTap: onTap,
              onLong: onLong ?? (Device.tv || menu == null || item.kind == Kind.live ? null : () => menu!(context, item)),
              focusNode: focusNode,
              glow: item.icon,
              onFocus: () => TvCinema.of(context)?.spot.value = item,
              radius: 15,
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: Stack(fit: StackFit.expand, children: [
                  _PosterImage(item: item),
                  if (badge != null) Positioned(bottom: 8, right: 8, child: badge!),
                  if (item.rating >= 1 && item.rating < 9.5) Positioned(top: 8, right: 8, child: RatingPill(item.rating)),
                  if (item.quality.isNotEmpty) Positioned(top: 8, left: 8, child: _Badge(item.quality)),
                  if (item.isNew && item.quality.isEmpty) Positioned(top: 8, left: 8, child: _Badge(item.kind == Kind.series ? 'Nouvel épisode' : 'Nouveau', accent: true)),
                  Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0x1AFFFFFF), width: 0.6))))),
                ]),
              ),
            ),
            ),
          ),
          const SizedBox(height: 8),
          if (foreignScript(item.title))
            FutureBuilder<Fiche?>(
              future: Tmdb.fiche(item),      // titre dans ta langue à la place de l'alphabet inconnu
              builder: (_, sn) => Text(sn.data != null && sn.data!.title.isNotEmpty ? sn.data!.title : item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(14, w: 600, ls: -0.01)),
            )
          else
            Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(14, w: 600, ls: -0.01)),
          if (item.year.isNotEmpty) Text(item.year, style: T(13, w: 450, color: kMut)),
        ]),
      );
}

/// image de l'affiche ; au toucher, elle est marquée pour « grandir » jusqu'à la fiche
class _PosterImage extends StatefulWidget {
  final Item item;
  const _PosterImage({required this.item});
  @override
  State<_PosterImage> createState() => _PosterImageState();
}

class _PosterImageState extends State<_PosterImage> {
  final _tag = Object();

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final img = netImage(it.icon, it.title, item: it);
    if (Device.tv || Perf.lite) return img;
    return Listener(
      onPointerDown: (_) => Poster._picked = ('${it.kind.name}:${it.id}', _tag),
      child: Hero(tag: _tag, child: img),
    );
  }
}

class _Badge extends StatelessWidget {
  final String t;
  final bool accent;
  const _Badge(this.t, {this.accent = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: accent ? kAccent : const Color(0xB30A0D14), borderRadius: BorderRadius.circular(99), border: Border.all(color: accent ? Colors.transparent : const Color(0x26FFFFFF), width: 0.5)),
        child: Text(t, style: T(9.5, w: 700, ls: 0.02)),
      );
}

Widget netLogo(String u, double s, {Widget? fallback}) => CachedNetworkImage(imageUrl: u, width: s, height: s, memCacheWidth: Perf.img((s * 2.5).round()), fit: BoxFit.contain, fadeInDuration: const Duration(milliseconds: 120), placeholder: fallback == null ? null : (_, __) => fallback, errorWidget: (_, __, ___) => fallback ?? SizedBox(width: s, height: s));

/// luminance d'un logo (même règle que l'appli web) : un logo sombre est posé sur une case claire
final _darkCache = <String, bool>{};

/// résultat déjà connu (null sinon) : à donner en valeur de départ des FutureBuilder, pour que le logo ne clignote pas à chaque reconstruction
bool? knownDarkLogo(String url) => _darkCache[url];

Future<bool> isDarkLogo(String url) async {
  if (_darkCache.containsKey(url)) return _darkCache[url]!;
  final c = Completer<ui.Image?>();
  // décodé en 64 × 64 seulement (la mesure lit une grille de 32 × 32) : avant, chaque logo était décodé en taille réelle une seconde fois, rien que pour cette mesure
  final stream = ResizeImage(CachedNetworkImageProvider(url), width: 64, height: 64).resolve(ImageConfiguration.empty);
  late ImageStreamListener l;
  l = ImageStreamListener((info, _) {
    if (!c.isCompleted) c.complete(info.image);
    stream.removeListener(l);
  }, onError: (_, __) {
    if (!c.isCompleted) c.complete(null);
    stream.removeListener(l);
  });
  stream.addListener(l);
  final img = await c.future.timeout(const Duration(seconds: 12), onTimeout: () => null);
  var dark = false;
  if (img != null) {
    final ByteData? bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (bd != null) {
      double a = 0, y = 0;
      for (var yy = 0; yy < 32; yy++) {
        for (var xx = 0; xx < 32; xx++) {
          final px = ((yy * img.height ~/ 32) * img.width + (xx * img.width ~/ 32)) * 4;
          final al = bd.getUint8(px + 3) / 255;
          a += al;
          y += al * (0.2126 * bd.getUint8(px) + 0.7152 * bd.getUint8(px + 1) + 0.0722 * bd.getUint8(px + 2));
        }
      }
      dark = a > 8 && y / a < 105;
    }
  }
  _darkCache[url] = dark;
  return dark;
}

/// case de logo de chaîne
class LogoBox extends StatelessWidget {
  final String url;
  final double w, h, radius;
  const LogoBox(this.url, {super.key, this.w = 58, this.h = 44, this.radius = 9});

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
        future: url.isEmpty ? Future.value(false) : isDarkLogo(url),
        initialData: _darkCache[url],      // déjà connu : pas de clignotement du fond
        builder: (_, s) {
          final dark = s.data == true;
          return Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient: dark ? const LinearGradient(begin: Alignment(-.5, -1), end: Alignment(.5, 1), colors: [Color(0xFFF4F6FA), Color(0xFFD8DDE6)]) : null,
              color: dark ? null : kBg3,
            ),
            padding: EdgeInsets.symmetric(horizontal: w * .07, vertical: h * .09),
            // décodé à la taille de la case (×3 : écrans denses) et non à 520 px : une liste de chaînes ne remplit plus le cache d'images au détriment des affiches
            child: url.isEmpty ? const Icon(Icons.tv, color: Colors.white38) : netImage(url, '', fit: BoxFit.contain, w: (w * 3).round()),
          );
        },
      );
}

/// ligne de la liste Direct : logo, nom, programme en cours avec sa progression, 4K, favori
class ChannelRow extends StatelessWidget {
  final Chan item;
  final VoidCallback onTap;
  final bool separator;
  final VoidCallback? onLong;
  final int num;      // numéro de la chaîne dans la liste (télé, TNT) ; 0 : rien
  final bool show4k;      // masqué quand toutes les chaînes de la liste sont en 4K (information inutile)
  const ChannelRow({super.key, required this.item, required this.onTap, this.separator = true, this.onLong, this.num = 0, this.show4k = true});

  @override
  Widget build(BuildContext context) {
    final e = _epgFor(item);
    return FocusCard(
      onTap: onTap,
      onLong: onLong,
      radius: 14,
      focusScale: Device.tv ? 1.0 : 1.06,
      child: Container(
        decoration: BoxDecoration(border: separator ? const Border(bottom: BorderSide(color: Color(0x14FFFFFF), width: 0.6)) : null),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
        child: Row(children: [
          if (num > 0) SizedBox(width: 46, child: Text('$num', style: T(22, w: 800, color: kMut))),
          LogoBox(item.logo),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(16.5, w: 650, ls: -0.01)),
              if (e != null) ...[
                const SizedBox(height: 2),
                Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(14, w: 450, color: const Color(0xFFC4CBD9))),
                const SizedBox(height: 5),
                ClipRRect(borderRadius: BorderRadius.circular(2), child: LinearProgressIndicator(value: e.progress, minHeight: 2.5, backgroundColor: const Color(0x26FFFFFF), color: const Color(0xFFB8C2D6))),
                const SizedBox(height: 4),
                Row(children: [
                  Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFFE5484D), shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text('encore ${e.leftMin} min  ·  jusqu\'à ${e.until}', style: T(11.5, w: 450, color: const Color(0xFF7D879B))),
                ]),
              ],
            ]),
          ),
          if (item.is4k && show4k)
            Container(
              margin: const EdgeInsets.only(left: 10),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(color: const Color(0x0FFFFFFF), borderRadius: BorderRadius.circular(7)),
              child: Text('4K', style: T(Device.tv ? 14 : 11.5, w: 700, color: const Color(0xFF8F99AB))),
            ),
          const SizedBox(width: 6),
          if (Device.tv) ExcludeFocus(child: IgnorePointer(child: FavButton(favKey: 'live:${item.best.item.id}', size: 44, plain: true))) else FavButton(favKey: 'live:${item.best.item.id}', size: 44, plain: true),
        ]),
      ),
    );
  }
}

/// programme en cours d'une chaîne (le demande au fournisseur s'il n'est pas encore connu)
EpgNow? _epgFor(Chan c) {
  if (c.epgId.isEmpty) return null;
  Epg.want(c.epgId, [for (final v in c.v) v.item.id]);
  return Epg.now(c.epgId);
}

/// tuile de chaîne (rangée « Mes chaînes »)
class ChannelTile extends StatelessWidget {
  final Chan item;
  final VoidCallback onTap;
  const ChannelTile({super.key, required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 132,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FocusCard(onTap: onTap, radius: 18, child: Container(decoration: BoxDecoration(border: Border.all(color: const Color(0x14FFFFFF))), child: LogoBox(item.logo, w: 132, h: 88, radius: 18))),
          const SizedBox(height: 8),
          Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(14, w: 600)),
          if (_epgFor(item) != null) Text(_epgFor(item)!.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(12.5, w: 450, color: kMut)),
        ]),
      );
}

/// titre de section (« Tout voir › » facultatif)
class SectionTitle extends StatelessWidget {
  final String title;
  final VoidCallback? onMore;
  final String moreLabel;
  const SectionTitle(this.title, {super.key, this.onMore, this.moreLabel = 'Tout voir'});

  /// iPhone / iPad : le titre lui-même ouvre la suite, avec un chevron (comme l'app TV d'Apple) au lieu de « Tout voir › » à droite
  Widget _ios() {
    final head = Row(mainAxisSize: MainAxisSize.min, children: [
      Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(22, w: 750, ls: -0.02, h: 1.2))),
      if (onMore != null) const Padding(padding: EdgeInsets.only(left: 3, top: 2), child: Icon(CupertinoIcons.chevron_forward, size: 19, color: kMut)),
    ]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: onMore == null ? head : IosPress(onTap: onMore, scale: 0.97, label: moreLabel.isEmpty ? 'Tout voir' : moreLabel, child: head),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => iosLook && TvCinema.of(context) == null ? _ios() : Padding(
        padding: TvCinema.of(context) != null ? const EdgeInsets.fromLTRB(20, 12, 20, 10) : const EdgeInsets.fromLTRB(20, 30, 20, 12),
        child: Row(children: [
          Expanded(child: Text(title, maxLines: 1, style: T(TvCinema.of(context) != null ? 23 : 22, w: 780, ls: -0.025, h: 1.2))),
          // sélectionnable à la télécommande aussi (avant : toucher seulement)
          if (onMore != null)
            FocusCard(
              onTap: onMore!,
              radius: 12,
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), child: Text(moreLabel.isEmpty ? 'Tout voir ›' : '$moreLabel ›', style: T(15, w: 500, color: kMut))),
            ),
        ]),
      );
}

/// rangée horizontale avec titre
class Rail extends StatelessWidget {
  final String title;
  final double height;
  final int count;
  final Widget Function(BuildContext, int) builder;
  final VoidCallback? onMore;
  final String moreLabel;
  const Rail({super.key, required this.title, required this.height, required this.count, required this.builder, this.onMore, this.moreLabel = 'Tout voir'});

  @override
  Widget build(BuildContext context) => count == 0
      ? const SizedBox.shrink()
      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionTitle(title, onMore: Device.tv ? null : onMore, moreLabel: moreLabel),
          SizedBox(
            height: height,
            child: HRail(
              cacheExtent: Device.tv ? 700 : null,
              itemCount: count + (Device.tv && onMore != null ? 1 : 0),
              itemBuilder: (c, i) => i < count
                  ? builder(c, i)
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 44),
                      child: FocusCard(
                        onTap: onMore!,
                        radius: 16,
                        child: Container(
                          width: 150,
                          alignment: Alignment.center,
                          color: const Color(0x14FFFFFF),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.arrow_forward_rounded, size: 34, color: Colors.white),
                            const SizedBox(height: 8),
                            Text(moreLabel.isEmpty ? 'Tout voir' : moreLabel, style: T(16, w: 650)),
                          ]),
                        ),
                      ),
                    ),
            ),
          ),
        ]);
}

/// « Top 10 » : gros chiffre en contour à côté de l'affiche
class Top10Card extends StatelessWidget {
  final int rank;
  final Item item;
  final double width;
  final VoidCallback onTap;
  const Top10Card({super.key, required this.rank, required this.item, required this.width, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final digits = '$rank';
    final numW = digits.length > 1 ? 150.0 : 92.0;
    // iPhone / iPad : chiffre plein qui s'efface vers le bas (classement de l'app TV d'Apple) ; ailleurs le contour habituel
    final numStyle = iosLook
        ? T(150, w: 900, ls: -0.07, h: 0.9).copyWith(foreground: Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xEBFFFFFF), Color(0x26FFFFFF)]).createShader(const Rect.fromLTWH(0, 10, 150, 125)))
        : T(150, w: 800, ls: -0.06, h: 0.9).copyWith(foreground: Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = const Color(0xAAB0B8C8));
    return SizedBox(
      width: numW - 40 + width,
      child: Stack(children: [
        Positioned(
          left: 0,
          bottom: 38,
          child: Text(digits, style: numStyle),
        ),
        Positioned(left: numW - 40, top: 0, bottom: 0, child: Poster(item: item, width: width, onTap: onTap)),
      ]),
    );
  }
}

/// pastilles de filtre (catégories)
class Chips extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final void Function(int) onSelect;
  final List<Widget?>? leading;
  final List<Color?>? tints;      // couleur de la puce choisie (ex. couleur d'une compétition)
  const Chips({super.key, required this.labels, required this.selected, required this.onSelect, this.leading, this.tints});

  Color? _t(int i) => tints != null && i < tints!.length ? tints![i] : null;

  /// iPhone, iPad, Android, PC : sélecteurs façon iOS. Peu de choix courts = capsule unique avec un curseur qui glisse (et se tire au doigt) ; sinon rangée de pastilles qui se colorent en douceur.
  Widget _ios(BuildContext context) {
    final n = labels.length;
    final short = n <= 4 && n >= 2 && labels.fold<int>(0, (a, e) => a + e.length) <= 36;
    Widget? lead(int i) => leading != null && i < leading!.length ? leading![i] : null;
    if (short) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        child: LayoutBuilder(builder: (_, c) {
          final cell = (c.maxWidth - 6) / n;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (d) {
              final i = ((d.localPosition.dx - 3) / cell).floor().clamp(0, n - 1);
              if (i != selected) {
                HapticFeedback.selectionClick();
                onSelect(i);
              }
            },
            child: Container(
              height: 42,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: const Color(0x3D787880), borderRadius: BorderRadius.circular(14)),
              child: Stack(children: [
                if (selected >= 0 && selected < n)
                  AnimatedAlign(
                    alignment: Alignment(n <= 1 ? 0 : -1 + 2 * selected / (n - 1), 0),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    child: FractionallySizedBox(
                      widthFactor: 1 / n,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _t(selected)?.withOpacity(0.85) ?? const Color(0x47FFFFFF),
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 8, offset: Offset(0, 3))],
                        ),
                      ),
                    ),
                  ),
                Row(children: [
                  for (var i = 0; i < n; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i != selected) HapticFeedback.selectionClick();
                          onSelect(i);
                        },
                        child: Center(
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            if (lead(i) != null) ...[lead(i)!, const SizedBox(width: 6)],
                            Flexible(child: Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: T(14, w: i == selected ? 700 : 600, color: i == selected ? Colors.white : const Color(0xFFD4D4DC)))),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ]),
            ),
          );
        }),
      );
    }
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
        itemCount: n,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final on = i == selected;
          return GestureDetector(
            onTap: () {
              if (!on) HapticFeedback.selectionClick();
              onSelect(i);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: on ? (_t(i) ?? const Color(0xFFF2F2F7)) : const Color(0x3D787880), borderRadius: BorderRadius.circular(99)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (lead(i) != null) ...[lead(i)!, const SizedBox(width: 6)],
                Text(labels[i], style: T(14, w: 600, color: on ? (_t(i) != null ? Colors.white : const Color(0xFF0A0A0C)) : const Color(0xFFD4D4DC))),
              ]),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => !Device.tv ? _ios(context) : SizedBox(
        height: 56,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          itemCount: labels.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => FocusCard(
            onTap: () => onSelect(i),
            radius: 22,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: i == selected ? (_t(i) ?? kText) : const Color(0x14FFFFFF), border: Border.all(color: i == selected ? (_t(i) ?? kText) : (_t(i)?.withOpacity(0.45) ?? const Color(0x1FFFFFFF))), borderRadius: BorderRadius.circular(22)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [if (leading != null && i < leading!.length && leading![i] != null) ...[leading![i]!, const SizedBox(width: 7)], Text(labels[i], style: T(14.5, w: 600, color: i == selected ? (_t(i) != null ? Colors.white : kBg) : const Color(0xFFC9D2E2)))]),
            ),
          ),
        ),
      );
}

/// bouton rond (réglages, retour, +)
class RoundButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double size;
  final Color color;
  final String label;     // lu par VoiceOver / TalkBack
  const RoundButton({super.key, required this.child, this.onTap, this.size = 44, this.color = const Color(0xFF0B0D12), this.label = ''});

  @override
  Widget build(BuildContext context) {
    // iPhone / iPad : gris translucide d'iOS (au lieu du rond presque noir) quand la couleur n'est pas imposée
    final ios = iosLook && color == const Color(0xFF0B0D12);
    return Semantics(
      label: label.isEmpty ? null : label,
      button: true,
      child: FocusCard(
        onTap: onTap ?? () {},
        radius: size / 2,
        child: Container(width: size, height: size, alignment: Alignment.center, decoration: BoxDecoration(color: ios ? const Color(0x5C787880) : color, shape: BoxShape.circle, border: Border.all(color: ios ? const Color(0x14FFFFFF) : const Color(0x2EFFFFFF), width: 0.6)), child: child),
      ),
    );
  }
}

/// bouton pilule : blanc (principal) ou verre
class PillButton extends StatelessWidget {
  final String label;
  final String? icon;
  final bool primary;
  final VoidCallback onTap;
  final VoidCallback? onLong;
  final double height;
  final bool autofocus;
  const PillButton({super.key, required this.label, this.icon, this.primary = false, required this.onTap, this.onLong, this.height = 50, this.autofocus = false});

  @override
  Widget build(BuildContext context) => FocusCard(
        autofocus: autofocus && Device.tv,
        onTap: onTap,
        onLong: onLong,
        radius: height / 2,
        ringColor: primary ? Colors.black : Colors.white,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(color: primary ? Colors.white : const Color(0x24FFFFFF), borderRadius: BorderRadius.circular(height / 2), border: primary ? null : Border.all(color: kEdge)),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[Ic(icon!, size: 20, color: primary ? kBg : kText, stroke: 1.9), const SizedBox(width: 8)],
            Text(label, style: T(17, w: 700, color: primary ? kBg : kText, ls: -0.01)),
          ]),
        ),
      );
}

/// grande affiche d'accueil : visuel pleine largeur, titre, infos, résumé, boutons ; défile toute seule
class HeroBanner extends StatefulWidget {
  final List<Item> items;
  final Future<Detail?> Function(Item) detailFor;
  final void Function(Item) onPlay, onInfo;
  const HeroBanner({super.key, required this.items, required this.detailFor, required this.onPlay, required this.onInfo});
  @override
  State<HeroBanner> createState() => _HeroState();
}

class _HeroState extends State<HeroBanner> {
  final page = PageController();
  int i = 0;
  bool _regain = false;      // télé : la nouvelle affiche reprend le focus de la précédente
  Timer? t;

  @override
  void initState() {
    super.initState();
    if (!Perf.lite && !Device.tv) t = Timer.periodic(const Duration(seconds: 9), (_) {
      if (!mounted || widget.items.length < 2 || !page.hasClients) return;
      page.animateToPage((i + 1) % widget.items.length, duration: const Duration(milliseconds: 600), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    t?.cancel();
    page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final size = MediaQuery.sizeOf(context);
    final h = wide ? 480.0 : (size.height * 0.64).clamp(460.0, 600.0);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, e) {
        // télé : ← → changent de grande affiche (pas de glissement : le bouton garde le focus)
        if (!Device.tv || e is KeyUpEvent) return KeyEventResult.ignored;
        final k = e.logicalKey;
        if (k != LogicalKeyboardKey.arrowLeft && k != LogicalKeyboardKey.arrowRight) return KeyEventResult.ignored;
        final n = i + (k == LogicalKeyboardKey.arrowLeft ? -1 : 1);
        if (n >= 0 && n < widget.items.length && e is KeyDownEvent) {
          setState(() => i = n);
          _regain = true;
          if (n + 1 < widget.items.length) warmBackdrop(context, widget.items[n + 1]);
        }
        return KeyEventResult.handled;
      },
      child: SizedBox(
      height: h,
      child: Stack(children: [
        if (Device.tv)
          KeyedSubtree(key: ValueKey(i), child: _Slide(item: widget.items[i], detailFor: widget.detailFor, wide: wide, onPlay: widget.onPlay, onInfo: widget.onInfo, autofocus: _regain))
        else
        PageView.builder(
          controller: page,
          itemCount: widget.items.length,
          onPageChanged: (v) {
            setState(() => i = v);
            if (widget.items.length > 1) warmBackdrop(context, widget.items[(v + 1) % widget.items.length]);
          },
          itemBuilder: (_, k) => _Slide(item: widget.items[k], detailFor: widget.detailFor, wide: wide, onPlay: widget.onPlay, onInfo: widget.onInfo),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 4,
          child: Row(mainAxisAlignment: wide ? MainAxisAlignment.start : MainAxisAlignment.center, children: [
            if (wide) const SizedBox(width: 28),
            for (var k = 0; k < widget.items.length; k++)
              AnimatedContainer(duration: const Duration(milliseconds: 250), margin: const EdgeInsets.symmetric(horizontal: 3), height: 6, width: k == i ? 18 : 6, decoration: BoxDecoration(color: k == i ? Colors.white : const Color(0x55FFFFFF), borderRadius: BorderRadius.circular(3))),
          ]),
        ),
      ]),
    ));
  }
}

class _Slide extends StatelessWidget {
  final Item item;
  final Future<Detail?> Function(Item) detailFor;
  final bool wide;
  final void Function(Item) onPlay, onInfo;
  final bool autofocus;
  const _Slide({required this.item, required this.detailFor, required this.wide, required this.onPlay, required this.onInfo, this.autofocus = false});

  @override
  Widget build(BuildContext context) => FutureBuilder<List<dynamic>>(
        // le serveur du fournisseur peut être lent ou injoignable (Wi-Fi maison) : on n'attend pas plus de 5 s ses détails, l'image vient de TMDB
        future: Future.wait<dynamic>([
          detailFor(item).timeout(const Duration(seconds: 5), onTimeout: () => null).catchError((_) => null),
          Tmdb.fiche(item).timeout(const Duration(seconds: 10), onTimeout: () => null).catchError((_) => null),
        ]),
        builder: (_, s) {
          final d = s.data?[0] as Detail?;
          final f = s.data?[1] as Fiche?;
          final ready = s.connectionState == ConnectionState.done;      // tant que ça charge : l'affiche floutée seulement
          final img = !ready ? '' : (f != null && f.bg.isNotEmpty ? tmImg(f.bg, 'w1280') : (d != null && d.backdrop.isNotEmpty ? d.backdrop : item.icon));
          final meta = [item.kind == Kind.series ? 'Série' : 'Film', if (d != null && d.year.isNotEmpty) d.year else if (item.year.isNotEmpty) item.year, if (item.rating >= 1) '★ ${item.rating.toStringAsFixed(1)}'].join('  ·  ');
          final plot = f != null && f.plot.isNotEmpty ? f.plot : (d?.plot ?? '');
          return Stack(fit: StackFit.expand, children: [
            // Premium (téléphone) : l'image défile moins vite que la page
            Perf.lite ? fadeBackdrop(img, item.icon) : (Perf.rich ? (Device.tv ? fadeBackdrop(img, item.icon) : ScrollParallax(child: fadeBackdrop(img, item.icon))) : Opacity(opacity: 0.92, child: fadeBackdrop(img, item.icon))),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, .22, .42, .97], colors: [Color(0x6606080D), Color(0x0006080D), Color(0x0006080D), kBg]))),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, wide ? 400 : 20, 34),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                TitleLogo(ready: ready, url: f != null && f.logo.isNotEmpty ? tmImg(f.logo, 'w500') : '', title: f != null && f.title.isNotEmpty ? f.title : item.title, big: true, wide: wide),
                const SizedBox(height: 10),
                Text(meta, style: T(16, w: 500, color: const Color(0xFFC4CBD9))),
                if (plot.isNotEmpty) ...[const SizedBox(height: 8), Text(plot, maxLines: 2, overflow: TextOverflow.ellipsis, style: T(16, w: 400, color: const Color(0xFFDFE5F0), h: 1.35))],
                const SizedBox(height: 18),
                if (Device.tv)
                  // télé : un seul bouton, OK = lecture, appui long = détails
                  Row(children: [
                    PillButton(label: item.kind == Kind.series ? 'Voir la série' : kPlay, icon: 'play', primary: true, height: 52, autofocus: autofocus, onTap: () => onPlay(item), onLong: () => onInfo(item)),
                    const SizedBox(width: 14),
                    Text('Maintiens OK : détails', style: T(13.5, color: kMut)),
                  ])
                else
                  Row(children: [
                    Expanded(child: PillButton(label: item.kind == Kind.series ? 'Voir la série' : kPlay, icon: 'play', primary: true, height: 48, onTap: () => onPlay(item))),
                    const SizedBox(width: 10),
                    PillButton(label: 'Détails', height: 48, onTap: () => onInfo(item)),
                    const SizedBox(width: 10),
                    FavButton(favKey: '${item.kind.name}:${item.id}', size: 48),
                  ]),
                const SizedBox(height: 14),
              ]),
            ),
          ]);
        },
      );
}

/// titre : logo TMDB (blanc si sombre) ou texte
class TitleLogo extends StatelessWidget {
  final String url, title;
  final bool big, wide;
  final bool ready;      // faux tant que la fiche charge : on réserve la place sans afficher de titre provisoire
  final bool center;     // iPhone / iPad : titre centré sous l'image de la fiche
  const TitleLogo({super.key, required this.url, required this.title, this.big = false, this.wide = false, this.ready = true, this.center = false});

  double get _h => center ? 84.0 : (big ? 96.0 : 64.0);

  @override
  Widget build(BuildContext context) {
    final txt = Text(title.toUpperCase(), maxLines: 3, overflow: TextOverflow.ellipsis, textAlign: center ? TextAlign.center : null, style: T(center ? 34 : (big ? (wide ? 54 : 44) : 28), w: 900, ls: -0.03, h: 0.98).copyWith(shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 14, offset: Offset(0, 2))]));
    if (!ready) return SizedBox(height: _h);
    final a = center ? Alignment.center : Alignment.centerLeft;
    // le fondu garde les deux versions du titre alignées à gauche (par défaut elles étaient centrées, d'où le titre qui glissait vers la gauche à la fin du fondu)
    Widget left(Widget? cur, List<Widget> prev) => Stack(alignment: a, children: [...prev, if (cur != null) cur]);
    if (url.isEmpty) return AnimatedSwitcher(duration: const Duration(milliseconds: 350), layoutBuilder: left, child: KeyedSubtree(key: const ValueKey('txt'), child: txt));
    return AnimatedSwitcher(duration: const Duration(milliseconds: 350), layoutBuilder: left, child: KeyedSubtree(key: ValueKey(url), child: _logo(context, txt)));
  }

  Widget _logo(BuildContext context, Widget txt) {
    final a = center ? Alignment.center : Alignment.centerLeft;
    return FutureBuilder<bool>(
      future: isDarkLogo(url),
      initialData: knownDarkLogo(url),
      builder: (_, s) {
        Widget im = CachedNetworkImage(imageUrl: url, height: _h, memCacheHeight: (_h * MediaQuery.devicePixelRatioOf(context)).round(), fit: BoxFit.contain, alignment: a, errorWidget: (_, __, ___) => txt);
        if (s.data == true) im = ColorFiltered(colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn), child: im);
        return Align(alignment: a, child: ConstrainedBox(constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * (center ? 0.72 : 0.7)), child: im));
      },
    );
  }
}

/// barre de navigation « pastille » en verre (en bas sur téléphone, en haut sur grand écran)
class NavPill extends StatefulWidget {
  final int index;
  final void Function(int) onSelect;
  final VoidCallback onSearch;
  final List<int> order;      // onglets affichés, dans l'ordre choisi (0 Accueil, 1 Direct, 2 Films, 3 Séries, 4 Sport)
  final PageController? pages;      // glissement entre onglets : la pastille suit le doigt
  const NavPill({super.key, required this.index, required this.onSelect, required this.onSearch, this.order = const [0, 1, 2, 3, 4], this.pages});

  /// télé : nœuds de focus des onglets ; `jump` donne le focus à l'onglet choisi (ex. « Tout voir » d'une rangée) sans repasser par l'Accueil
  static final nodes = {for (var k = 0; k < 5; k++) k: FocusNode(debugLabel: 'tab$k')};
  static bool hold = false;
  static void jump(int k) {
    hold = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      nodes[k]?.requestFocus();
      Future.delayed(const Duration(milliseconds: 400), () => hold = false);
    });
  }

  static const _tabs = [
    (CupertinoIcons.house_fill, 'Accueil'),
    (CupertinoIcons.tv_fill, 'Direct'),
    (CupertinoIcons.film_fill, 'Films'),
    (CupertinoIcons.rectangle_stack_fill, 'Séries'),
    (CupertinoIcons.sportscourt_fill, 'Sport'),
  ];
  static const _ink = Color(0xFFF2F4FA);

  /// verre dépoli : flou fort, teinte claire translucide, reflet en haut, liseré lumineux, ombre douce
  static Widget glass({required Widget child, double radius = 34}) {
    final deco = BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      color: const Color(0x1FFFFFFF),
      border: Border.all(color: const Color(0x40FFFFFF), width: 0.8),
    );
    // télé (tous niveaux) : pas de flou d'arrière-plan, comme le prévoit Perf.blur ; en Premium, le zoom lent du grand visuel juste dessous
    // obligeait à recalculer ce flou à chaque image (lourd pour une petite puce graphique)
    if (Perf.lite || Device.tv) return Container(decoration: BoxDecoration(color: const Color(0xF2171A22), borderRadius: BorderRadius.circular(radius), border: Border.all(color: const Color(0x33FFFFFF))), child: child);
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 22, offset: Offset(0, 8))]),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 38, sigmaY: 38), child: DecoratedBox(decoration: deco, child: child)),
      ),
    );
  }

  @override
  State<NavPill> createState() => _NavPillState();
}

class _NavPillState extends State<NavPill> {
  /// position (en onglets, fractionnaire) du doigt pendant qu'il glisse sur la barre : la pastille et la couleur le suivent, au lieu d'attendre le changement de page
  final _drag = ValueNotifier<double?>(null);
  Timer? _rel;

  @override
  void dispose() {
    _rel?.cancel();
    _drag.dispose();
    super.dispose();
  }

  /// iPhone : vraie barre « verre liquide » (pilule à ressort qui s'étire, loupe sur l'onglet, glisser du doigt) ; le reste garde la barre simple ci-dessous
  static bool get glassOn => liquidOn;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(valueListenable: Aurora.tick, builder: (_, __, ___) => _bar(context));      // « Verre liquide » (Réglages) s'applique tout de suite

  Widget _bar(BuildContext context) {
    final wide = isWide(context);
    final vis = widget.order;
    final n = vis.length;
    final pages = widget.pages;
    if (!wide && _NavPillState.glassOn) {
      return GlassTabBar.bottom(
        tabs: [for (final k in vis) GlassTab(icon: Icon(NavPill._tabs[k].$1), label: NavPill._tabs[k].$2)],
        selectedIndex: vis.indexOf(widget.index).clamp(0, n - 1),
        onTabSelected: (i) {
          HapticFeedback.selectionClick();
          widget.onSelect(vis[i]);
        },
        extraButton: GlassTabBarExtraButton(icon: const Icon(CupertinoIcons.search), onTap: widget.onSearch, label: 'Recherche', size: 64),
        horizontalPadding: 0,
        verticalPadding: 0,
        barHeight: 64,
        selectedIconColor: kAccent,
        selectedLabelColor: kAccent,
        unselectedIconColor: NavPill._ink,
        unselectedLabelColor: NavPill._ink,
      );
    }
    final bar = NavPill.glass(
      child: SizedBox(
        height: 64,
        child: LayoutBuilder(builder: (ctx, c) {
          final w = wide ? 0.0 : (c.maxWidth - 8) / n;
          double fingerPos(Offset p) => ((p.dx - 4) / w - 0.5).clamp(0.0, n - 1.0);
          void drag(DragUpdateDetails d) {
            // le doigt qui glisse sur la barre change d'onglet
            _rel?.cancel();
            final f = fingerPos(d.localPosition);
            _drag.value = f;
            final i = f.round();
            if (vis[i] != widget.index) {
              HapticFeedback.selectionClick();
              widget.onSelect(vis[i]);
            }
          }
          void release([DragEndDetails? _]) {
            // doigt levé : la pastille se pose sur l'onglet choisi, puis la page reprend la main une fois arrivée
            final cur = vis.indexOf(widget.index);
            _drag.value = (cur < 0 ? 0 : cur).toDouble();
            _rel?.cancel();
            _rel = Timer(const Duration(milliseconds: 450), () => mounted ? _drag.value = null : null);
          }
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: wide ? null : drag,
            onHorizontalDragEnd: wide ? null : release,
            onHorizontalDragCancel: wide ? null : release,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: AnimatedBuilder(
                animation: Listenable.merge([pages ?? const AlwaysStoppedAnimation(0), _drag]),
                builder: (_, __) {
                  final cur = vis.indexOf(widget.index).toDouble();
                  final pagePos = (pages != null && pages.hasClients ? (pages.page ?? cur) : cur).clamp(0.0, n - 1.0);
                  final pos = (_drag.value ?? pagePos).clamp(0.0, n - 1.0);
                  final active = pos.round().clamp(0, n - 1);      // la couleur suit la pastille, jamais l'inverse
                  return Stack(children: [
                    if (!wide)
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment(n <= 1 ? 0 : -1 + 2 * pos / (n - 1), 0),
                          child: FractionallySizedBox(
                            widthFactor: 1 / n,
                            heightFactor: 1,
                            child: Container(decoration: BoxDecoration(color: const Color(0x2EFFFFFF), borderRadius: BorderRadius.circular(30))),
                          ),
                        ),
                      ),
                    Row(mainAxisSize: wide ? MainAxisSize.min : MainAxisSize.max, children: [for (var j = 0; j < n; j++) _item(vis[j], wide, vis[active])]),
                  ]);
                },
              ),
            ),
          );
        }),
      ),
    );
    final search = NavPill.glass(
      child: Semantics(label: 'Recherche', button: true, child: FocusCard(onTap: widget.onSearch, radius: 32, child: const SizedBox(width: 64, height: 64, child: Center(child: Icon(CupertinoIcons.search, size: 26, color: NavPill._ink))))),
    );
    return wide ? Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [bar, const SizedBox(width: 10), search]) : Row(children: [Expanded(child: bar), const SizedBox(width: 10), search]);
  }

  Widget _item(int k, bool wide, int active) {
    final on = wide ? k == widget.index : k == active;
    final col = on ? kAccent : NavPill._ink;
    final w = FocusCard(
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onSelect(k);
      },
      focusNode: NavPill.nodes[k],
      preferred: on,
      autofocus: Device.tv && on,      // télé : au lancement, le focus est sur l'onglet ouvert (flèche bas = entrer dans la page)
      radius: 30,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: wide ? 22 : 2),
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: on && wide ? const Color(0x4D000000) : Colors.transparent, borderRadius: BorderRadius.circular(30)),
        child: wide
            ? Row(mainAxisSize: MainAxisSize.min, children: [Icon(NavPill._tabs[k].$1, size: 24, color: col), const SizedBox(width: 8), Text(NavPill._tabs[k].$2, style: T(15, w: 700, color: col))])
            : Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(NavPill._tabs[k].$1, size: 26, color: col), const SizedBox(height: 3), Text(NavPill._tabs[k].$2, maxLines: 1, style: T(11.5, w: 650, color: col))]),
      ),
    );
    return wide ? w : Expanded(child: w);
  }
}

/// tuile de plateforme (rangée « Plateformes »)
class PlatTile extends StatefulWidget {
  final String keyName, name;
  final VoidCallback onTap;
  const PlatTile({super.key, required this.keyName, required this.name, required this.onTap});
  @override
  State<PlatTile> createState() => _PlatTileState();
}

class _PlatTileState extends State<PlatTile> {
  // le logo en ligne n'est demandé qu'une fois (un nouvel appel à chaque reconstruction, p. ex. au passage de la sélection, faisait clignoter la tuile)
  static final _res = <String, String?>{};      // logos déjà trouvés : affichés tout de suite, sans repasser par le libellé (clignotement sur Max, Starz…)
  late final Future<String?>? _logo = platLogos[widget.keyName] == null && !_res.containsKey(widget.keyName) ? Providers.logoFor(widget.keyName, widget.name).then((v) => _res[widget.keyName] = v) : null;

  Widget _img(String path) => CachedNetworkImage(imageUrl: 'https://image.tmdb.org/t/p/w185$path', fit: BoxFit.cover, width: 96, height: 96, fadeInDuration: const Duration(milliseconds: 100), fadeOutDuration: Duration.zero, placeholder: (_, __) => const SizedBox.shrink(), errorWidget: (_, __, ___) => _label());
  Widget _label() => Padding(padding: const EdgeInsets.all(8), child: Center(child: Text(widget.name, textAlign: TextAlign.center, style: T(13, w: 700))));

  @override
  Widget build(BuildContext context) {
    if (kStore) return StudioTile(name: widget.name, icon: '', onTap: widget.onTap);      // version Play Store : le nom seul sur une teinte neutre, comme les studios (ni logo ni couleur de marque)
    final logo = platLogos[widget.keyName];
    return SizedBox(
      width: 104,
      child: Column(children: [
        FocusCard(
          onTap: widget.onTap,
          radius: 22,
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(color: kBg3, borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0x14FFFFFF), width: 0.6)),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: logo != null
                ? _img(logo)
                : FutureBuilder<String?>(
                    future: _logo,
                    initialData: _res[widget.keyName],
                    builder: (_, sn) => sn.data != null ? _img(sn.data!) : (sn.connectionState == ConnectionState.done || _res.containsKey(widget.keyName) ? _label() : const SizedBox.shrink()),
                  ),
          ),
        ),
        const SizedBox(height: 7),
        Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(12, w: 600, color: kMut)),
      ]),
    );
  }
}

/// tuile de genre (teinte propre à chaque genre)
class GenreTile extends StatelessWidget {
  final String name;
  final VoidCallback onTap;
  const GenreTile({super.key, required this.name, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hu = genreHue(name).toDouble();
    return SizedBox(
      width: 178,
      height: 88,
      child: FocusCard(
        onTap: onTap,
        radius: 20,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x22FFFFFF), width: 0.8),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [HSLColor.fromAHSL(1, hu, 0.55, 0.24).toColor(), HSLColor.fromAHSL(1, (hu + 40) % 360, 0.50, 0.13).toColor()]),
          ),
          child: Row(children: [
            Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0x1CFFFFFF), borderRadius: BorderRadius.circular(12)), child: Center(child: Ic(genreIcon(name), size: 24))),
            const SizedBox(width: 10),
            Expanded(child: Text(pretty(name), maxLines: 2, overflow: TextOverflow.ellipsis, style: T(15, w: 750, h: 1.15))),
          ]),
        ),
      ),
    );
  }
}


/// bouton « + » / ✓ (ma liste) ou étoile (chaînes)
class FavButton extends StatefulWidget {
  final String favKey;
  final double size;
  final bool plain;
  const FavButton({super.key, required this.favKey, this.size = 48, this.plain = false});
  @override
  State<FavButton> createState() => _FavButtonState();
}

class _FavButtonState extends State<FavButton> {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(valueListenable: Store.favTick, builder: (_, __, ___) => _body(context));

  Widget _body(BuildContext context) {
    final on = Store.isFav(widget.favKey);
    // « + » d'un film ou d'une série : même menu partout (Ma liste et playlists) ; l'étoile d'une chaîne reste un simple interrupteur
    final tap = () async {
      HapticFeedback.selectionClick();
      if (widget.plain) {
        await Store.toggleFav(widget.favKey);
        if (mounted) setState(() {});
      } else {
        collectionSheet(context, widget.favKey);
      }
    };
    final lab = widget.plain ? (on ? 'Retirer des chaînes favorites' : 'Ajouter aux chaînes favorites') : (on ? 'Retirer de ma liste' : 'Ajouter à ma liste');
    if (widget.plain) {
      return Semantics(label: lab, button: true, child: FocusCard(onTap: tap, radius: widget.size / 2, child: SizedBox(width: widget.size, height: widget.size, child: Icon(on ? Icons.star_rounded : Icons.star_border_rounded, size: 24, color: on ? const Color(0xFFFFD166) : const Color(0xFF6F7A90)))));
    }
    return Semantics(
      label: lab,
      button: true,
      child: FocusCard(
        onTap: tap,
        radius: widget.size / 2,
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x2EFFFFFF), border: Border.all(color: const Color(0x38FFFFFF), width: 0.6)),
          child: Icon(on ? Icons.check_rounded : Icons.add_rounded, size: 24, color: kText),
        ),
      ),
    );
  }
}

/// carte « Continuer à regarder »
class ContinueCard extends StatelessWidget {
  final Prog p;
  final VoidCallback onTap, onRemove;
  final FocusNode? focusNode;      // télé : après un retrait, la sélection va sur la carte suivante
  final VoidCallback? onFocus;
  final Item? item;      // le film ou la série du catalogue (iPhone / iPad : son image de fond TMDB sur la carte)
  const ContinueCard({super.key, required this.p, required this.onTap, required this.onRemove, this.focusNode, this.onFocus, this.item});

  /// largeur de la carte large (iPhone / iPad) ; sa hauteur totale avec le titre dessous
  static double iosW(BuildContext c) => isWide(c) ? 300.0 : 262.0;
  static double iosH(BuildContext c) => iosW(c) * 9 / 16 + 60;      // marge pour les grands textes (taille du système)

  String _dur(int ms) {
    final m = ms ~/ 60000;
    return m >= 60 ? '${m ~/ 60} h ${(m % 60).toString().padLeft(2, '0')}' : '$m min';
  }

  /// iPhone / iPad : carte 16:9 avec l'image du film (comme « À suivre » sur l'app TV d'Apple), barre d'avancement dans l'image, titre dessous
  Widget _ios(BuildContext context) {
    final w = iosW(context);
    final ih = w * 9 / 16;
    final left = p.dur > 0 && !p.nextUp ? '${_dur(p.dur - p.pos)} restantes' : '';
    final v = p.nextUp || p.dur <= 0 ? 0.0 : (p.pos / p.dur).clamp(0.0, 1.0);
    final it = item;
    Widget poster() => netImage(p.icon, p.name, alignment: const Alignment(0, -0.45), w: 560);
    final img = it == null
        ? poster()
        : FutureBuilder<Fiche?>(
            future: Tmdb.fiche(it),
            builder: (_, s) {
              final bg = s.data?.bg ?? '';
              if (bg.isNotEmpty) return netImage(tmImg(bg, 'w780'), p.name, w: 640);
              return s.connectionState == ConnectionState.done ? poster() : const ColoredBox(color: kBg3);
            },
          );
    return SizedBox(
      width: w,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FocusCard(
          focusNode: focusNode,
          onFocus: onFocus,
          onTap: onTap,
          onLong: onRemove,
          radius: 14,
          child: SizedBox(
            width: w,
            height: ih,
            child: Stack(fit: StackFit.expand, children: [
              img,
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.42, 1], colors: [Color(0x00000000), Color(0xC7000000)]))),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  if (p.nextUp)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: const ShapeDecoration(color: Color(0xE6FFFFFF), shape: StadiumBorder()),
                      child: Text('Épisode suivant', style: T(11.5, w: 700, color: const Color(0xFF0A0A0C))),
                    )
                  else if (left.isNotEmpty)
                    Text(left, style: T(12.5, w: 600, color: const Color(0xEBFFFFFF))),
                  if (v > 0) ...[const SizedBox(height: 7), IosBar(value: v, height: 4)],
                ]),
              ),
              Positioned.fill(child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x1AFFFFFF), width: 0.6))))),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Text(p.sname.isEmpty ? p.name : p.sname, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(15, w: 650, ls: -0.01)),
        if (p.sname.isNotEmpty) Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(13, w: 500, color: kMut)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (iosLook) return _ios(context);
    final left = p.dur > 0 ? '${_dur(p.dur - p.pos)} restantes' : '';
    return SizedBox(
      width: 300,
      child: FocusCard(
        focusNode: focusNode,
        onFocus: onFocus,
        onTap: onTap,
        onLong: onRemove,
        radius: 20,
        child: GestureDetector(
          onLongPress: onRemove,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: const Color(0xB8161B26), border: Border.all(color: const Color(0x1FFFFFFF), width: 0.8)),
            child: Row(children: [
              SizedBox(
                width: 62,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: AspectRatio(aspectRatio: 2 / 3, child: Stack(fit: StackFit.expand, children: [
                    netImage(p.icon, p.name),
                    Center(child: Container(width: 30, height: 30, decoration: const BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle), child: const Center(child: Ic('play', size: 15)))),
                  ])),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.sname.isEmpty ? p.name : p.sname, maxLines: 2, overflow: TextOverflow.ellipsis, style: T(15, w: 700, h: 1.2)),
                  if (p.sname.isNotEmpty) Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(12.5, w: 500, color: kMut)),
                  const SizedBox(height: 6),
                  if (p.nextUp) Text('Épisode suivant', style: T(12.5, w: 600, color: kMut)) else if (p.dur > 0) Text('${_dur(p.dur)}  ·  $left', style: T(12.5, w: 500, color: kMut)),
                  const SizedBox(height: 8),
                  ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(value: p.nextUp ? 0 : (p.dur > 0 ? (p.pos / p.dur).clamp(0.0, 1.0) : 0), minHeight: 3, backgroundColor: const Color(0x26FFFFFF), color: Colors.white)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// studio : son logo sur une plaque claire, le nom dessous (si TMDB n'a pas de logo : le nom sur plaque sombre)
/// teintes sobres des tuiles sans logo : une par nom, toujours la même, sans rapport avec les couleurs réelles des marques
const _tileHues = [
  (Color(0xFF2B3A67), Color(0xFF1B2440)),
  (Color(0xFF2F5D62), Color(0xFF1B3A3E)),
  (Color(0xFF5B3A6B), Color(0xFF38234A)),
  (Color(0xFF3E4C59), Color(0xFF262F38)),
  (Color(0xFF6B4F2A), Color(0xFF42301A)),
  (Color(0xFF2F5E45), Color(0xFF1B3A2B)),
  (Color(0xFF6B2F3F), Color(0xFF431C28)),
  (Color(0xFF33557A), Color(0xFF1F3550)),
];
(Color, Color) tileHue(String name) {
  var x = 0;
  for (final c in name.codeUnits) {
    x = (x * 31 + c) % 1000003;
  }
  return _tileHues[x % _tileHues.length];
}

class StudioTile extends StatelessWidget {
  final String name, icon, logo;
  final VoidCallback onTap;
  const StudioTile({super.key, required this.name, required this.icon, this.logo = '', required this.onTap});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 150,
        child: Column(children: [
          FocusCard(
            onTap: onTap,
            radius: 18,
            ringColor: logo.isEmpty ? Colors.white : Colors.black,
            child: Container(
              width: 150,
              height: 96,
              padding: const EdgeInsets.all(16),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: logo.isEmpty ? null : const Color(0xFFEDEEF2), gradient: logo.isEmpty ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [tileHue(name).$1, tileHue(name).$2]) : null, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x24FFFFFF), width: 0.8)),
              child: logo.isEmpty
                  ? Text(name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: T(15, w: 700))
                  : CachedNetworkImage(imageUrl: logo, fit: BoxFit.contain, errorWidget: (_, __, ___) => Text(name, maxLines: 2, textAlign: TextAlign.center, style: T(14, w: 700, color: const Color(0xFF14161C)))),
            ),
          ),
          if (logo.isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(12, w: 600, color: kMut)),
          ],
        ]),
      );
}


/// transition douce entre écrans (fondu + léger glissement)
/// remplace l'écran courant ; celui qui l'avait ouvert n'est prévenu qu'à la fermeture du remplaçant
void replaceRoute(BuildContext context, Route<dynamic> route) => Navigator.pushReplacement(context, route, result: route.popped);

Route<T> softRoute<T>(WidgetBuilder builder) => !Device.tv ? CupertinoPageRoute<T>(builder: builder) : PageRouteBuilder<T>(
      pageBuilder: (c, _, __) => builder(c),
      transitionDuration: Duration(milliseconds: Perf.lite ? 0 : (Perf.rich ? 420 : 260)),
      reverseTransitionDuration: Duration(milliseconds: Perf.lite ? 0 : 160),
      // l'écran s'ouvre en grossissant légèrement (97 % → 100 %) avec un fondu doux : on sent l'ouverture depuis l'affiche, sans saut
      transitionsBuilder: (_, a, __, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeIn);
        return FadeTransition(opacity: c, child: ScaleTransition(scale: Tween<double>(begin: Perf.rich ? 0.9 : 0.97, end: 1.0).animate(c), child: RepaintBoundary(child: child)));
      },
    );

/// écran de chargement : cases grises qui respirent à la place des affiches
class SkeletonPage extends StatefulWidget {
  final bool rows;
  const SkeletonPage({super.key, this.rows = false});
  @override
  State<SkeletonPage> createState() => _SkeletonState();
}

class _SkeletonState extends State<SkeletonPage> with SingleTickerProviderStateMixin {
  late final AnimationController c = _pulse(this);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Widget box(double w, double h, [double r = 14]) => Container(width: w, height: h, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(r)));

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top + 70;
    return SkelPaint(
      c: c,
      base: Perf.lite ? 0.07 : 0.065,
      child: ListView(physics: const NeverScrollableScrollPhysics(), padding: EdgeInsets.fromLTRB(20, top, 20, 0), children: [
          if (widget.rows) ...[
            for (var i = 0; i < 8; i++) Padding(padding: const EdgeInsets.only(bottom: 16), child: Row(children: [box(56, 56, 12), const SizedBox(width: 14), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [box(150, 14, 6), const SizedBox(height: 8), box(230, 11, 6)]))])),
          ] else ...[
            box(double.infinity, 300, 22),
            const SizedBox(height: 26),
            for (var r = 0; r < 2; r++) ...[
              box(160, 18, 6),
              const SizedBox(height: 12),
              Row(children: [for (var i = 0; i < 3; i++) Padding(padding: const EdgeInsets.only(right: 10), child: box(112, 168, 14))]),
              const SizedBox(height: 24),
            ],
          ],
        ]),
    );
  }
}

/// peinture des cases de chargement (dessinées en blanc plein) : Premium = reflet qui glisse (comme Netflix, Disney+) ; téléphone = pulsation ;
/// télé hors Premium et Léger = cases fixes. Rien n'est reconstruit à chaque image : seule la peinture change.
class SkelPaint extends StatelessWidget {
  final Animation<double> c;
  final double base;      // opacité moyenne des cases
  final Widget child;
  const SkelPaint({super.key, required this.c, required this.base, required this.child});

  @override
  Widget build(BuildContext context) {
    if (Perf.rich && !MediaQuery.of(context).disableAnimations) {
      return AnimatedBuilder(
        animation: c,
        child: child,
        builder: (_, ch) => ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => LinearGradient(
            colors: [Color.fromRGBO(255, 255, 255, base), Color.fromRGBO(255, 255, 255, base * 2.2), Color.fromRGBO(255, 255, 255, base)],
            stops: const [0.4, 0.5, 0.6],
            transform: _SlideX(c.value * 2.2 - 1.1),
          ).createShader(r),
          child: ch,
        ),
      );
    }
    return FadeTransition(opacity: c.drive(Tween<double>(begin: base * 0.6, end: base * 1.4)), child: child);
  }
}

/// décale un dégradé horizontalement (en largeurs de la zone)
class _SlideX extends GradientTransform {
  final double p;
  const _SlideX(this.p);
  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) => Matrix4.translationValues(bounds.width * p, 0, 0);
}

/// état vide : icône, phrase, action facultative (sélectionnable à la télécommande)
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final String? action;
  final VoidCallback? onAction;
  final bool compact;     // dans une rangée de l'accueil
  const EmptyState({super.key, required this.icon, required this.title, this.sub = '', this.action, this.onAction, this.compact = false});

  /// iPhone / iPad : grande icône sans cadre, titre affirmé, texte secondaire, bouton plein (comme les écrans vides d'iOS)
  Widget _ios() => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 54, color: const Color(0xFF6F7888)),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: T(21, w: 700, h: 1.2)),
            if (sub.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 7), child: Text(sub, textAlign: TextAlign.center, style: T(15, color: kMut, h: 1.38))),
            if (action != null && onAction != null) ...[const SizedBox(height: 22), IosActionButton(label: action!, onTap: onAction, height: 46)],
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (iosLook && !compact) return _ios();
    final box = Container(
      width: compact ? 56 : 76,
      height: compact ? 56 : 76,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: kGlass, borderRadius: BorderRadius.circular(compact ? 18 : 24), border: Border.all(color: kEdge, width: 0.8)),
      child: Icon(icon, size: compact ? 26 : 32, color: kMut),
    );
    final texts = <Widget>[
      Text(title, textAlign: compact ? TextAlign.start : TextAlign.center, style: T(compact ? 15.5 : 17, w: 700)),
      if (sub.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(sub, textAlign: compact ? TextAlign.start : TextAlign.center, style: T(13.5, color: kMut, h: 1.35))),
    ];
    final act = action != null && onAction != null ? PillButton(label: action!, height: 44, onTap: onAction!) : null;
    if (compact) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
        child: Row(children: [
          box,
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: texts)),
          if (act != null) ...[const SizedBox(width: 10), act],
        ]),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          box,
          const SizedBox(height: 18),
          ...texts,
          if (act != null) ...[const SizedBox(height: 18), act],
        ]),
      ),
    );
  }
}

/// premier lancement : « Compte → Source → Catégories », étape en cours en couleur
class Steps extends StatelessWidget {
  final int current;     // 0, 1 ou 2
  const Steps(this.current, {super.key});
  static const _names = ['Compte', 'Source', 'Catégories'];

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Étape ${current + 1} sur 3 : ${_names[current]}',
        child: ExcludeSemantics(
          child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 4, children: [
            for (var i = 0; i < _names.length; i++) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: i == current ? kAccent : (i < current ? const Color(0x2E5B8CFF) : const Color(0x14FFFFFF)), borderRadius: BorderRadius.circular(99)),
                child: Text('${i + 1}. ${L.tr(_names[i])}', style: T(12.5, w: 700, color: i == current ? Colors.white : (i < current ? const Color(0xFFB9CCFF) : kMut))),
              ),
              if (i < _names.length - 1) const Icon(Icons.chevron_right_rounded, size: 16, color: kMut),
            ],
          ]),
        ),
      );
}

/// bloc de chargement (cases qui respirent) à placer dans une liste : fiche, recherche
class SkeletonBlock extends StatefulWidget {
  final int lines;
  const SkeletonBlock({super.key, this.lines = 4});
  @override
  State<SkeletonBlock> createState() => _SkeletonBlockState();
}

class _SkeletonBlockState extends State<SkeletonBlock> with SingleTickerProviderStateMixin {
  late final AnimationController c = _pulse(this);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Widget _box(double? w, double h, [double r = 8]) => Container(width: w, height: h, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(r)));

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SkelPaint(
          c: c,
          base: 0.075,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _box(double.infinity, 54, 27),
              const SizedBox(height: 10),
              _box(double.infinity, 44, 22),
              const SizedBox(height: 22),
              for (var i = 0; i < widget.lines; i++) Padding(padding: const EdgeInsets.only(bottom: 10), child: _box(i == widget.lines - 1 ? 180 : double.infinity, 13, 6)),
            ]),
          ),
        ),
      );
}

/// écrans de démarrage (compte, source) : sur grand écran (télé), deux colonnes qui occupent toute la largeur — formulaire à gauche,
/// connexion par le téléphone (code, QR) à droite ; sur téléphone, une seule colonne comme avant
/// fond dégradé de la configuration, fixe, derrière une page ordinaire
class DsBg extends StatelessWidget {
  final Widget child;
  const DsBg({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Stack(children: [const Positioned.fill(child: FixedAurora()), child]);
}

/// fond fixe à l'écran : pendant une transition, la page glisse mais son fond ne bouge pas. 10/12 : plus de formule (elle ne suivait pas la courbe d'animation d'iOS, d'où l'effet
/// bizarre) : le fond MESURE la position réelle de la page à chaque image et se peint exactement au même endroit de l'écran, quelle que soit la courbe ou le geste.
class FixedAurora extends StatelessWidget {
  const FixedAurora({super.key});
  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    final a = route?.animation, b = route?.secondaryAnimation;
    if (Device.tv || route is! CupertinoPageRoute || a == null || b == null) return const Aurora(page: 0, still: true, shared: true);
    final nav = Navigator.of(context).context.findRenderObject();
    return _FixedToScreen(repaint: Listenable.merge([a, b]), nav: nav is RenderBox ? nav : null, child: const Aurora(page: 0, still: true, shared: true));
  }
}

class _FixedToScreen extends SingleChildRenderObjectWidget {
  final Listenable repaint;
  final RenderBox? nav;      // le Navigator qui porte la page : plein écran, ou la fenêtre flottante des réglages
  const _FixedToScreen({required this.repaint, this.nav, super.child});
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFixedToScreen(repaint)..nav = nav;
  @override
  void updateRenderObject(BuildContext context, _RenderFixedToScreen renderObject) {
    renderObject.repaint = repaint;
    renderObject.nav = nav;
  }
}

class _RenderFixedToScreen extends RenderProxyBox {
  _RenderFixedToScreen(this._repaint);
  Listenable _repaint;
  RenderBox? nav;
  set repaint(Listenable v) {
    if (identical(v, _repaint)) return;
    if (attached) _repaint.removeListener(markNeedsPaint);
    _repaint = v;
    if (attached) _repaint.addListener(markNeedsPaint);
  }

  @override
  bool get isRepaintBoundary => true;      // seule cette couche se repeint à chaque image ; le fond (déjà mis en cache) est juste repositionné

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _repaint.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _repaint.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = child;
    if (c == null) return;
    Offset g;
    try {
      final n = nav;
      g = localToGlobal(Offset.zero) - (n != null && n.attached ? n.localToGlobal(Offset.zero) : Offset.zero);      // position de la page DANS son Navigator
    } catch (_) {
      g = Offset.zero;
    }
    // le fond est peint avec son coin haut-gauche au coin de l'écran, puis découpé à la page : visible = exactement ce qu'il y a sous la page
    context.pushClipRect(true, offset, Offset.zero & size, (ctx, off) => ctx.paintChild(c, off - g));
  }
}

class AuthLayout extends StatelessWidget {
  final int step;
  final String text;
  final List<Widget> top, form, side;     // top : bloc au-dessus du texte (ex. bouton retour) ; side : colonne de droite sur grand écran
  const AuthLayout({super.key, required this.step, required this.text, required this.form, this.side = const [], this.top = const [], });

  static bool wide(BuildContext c) => Device.tv;     // télé seulement : deux colonnes ; iPad et tablettes gardent la mise en page tactile

  @override
  Widget build(BuildContext context) {
    final w = wide(context);
    final head = w
        ? [
            Row(children: [
              SvgPicture.asset('assets/logo.svg', height: 40),
              const SizedBox(width: 14),
              Text('MinouFlix', style: T(34, w: 850, ls: -0.04)),
            ]),
            const SizedBox(height: 10),
            Steps(step),
            const SizedBox(height: 10),
            Text(text, style: T(15, color: kMut, h: 1.35)),
          ]
        : [
            Center(child: SvgPicture.asset('assets/logo.svg', height: 72)),
            const SizedBox(height: 10),
            Center(child: Text('MinouFlix', style: T(36, w: 850, ls: -0.04))),
            const SizedBox(height: 12),
            Center(child: Steps(step)),
            const SizedBox(height: 12),
            Text(text, style: T(15, color: kMut)),
          ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(children: [
        Positioned.fill(child: Aurora(page: step)),
        SafeArea(
        child: w && side.isNotEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 12),
                  child: Row(children: [
                    Expanded(
                      flex: 11,
                      child: Center(
                        child: SingleChildScrollView(
                          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [...top, ...head, const SizedBox(height: 24), ...form])),
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                    Expanded(
                      flex: 9,
                      child: Center(
                        child: SingleChildScrollView(
                          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: side)),
                        ),
                      ),
                    ),
                  ]),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(28), children: [
                    ...top,
                    ...head,
                    if (side.isNotEmpty) ...[const SizedBox(height: 16), ...side.expand((x) => [x, const SizedBox(height: 12)])],
                    const SizedBox(height: 8),
                    ...form,
                  ]),
                ),
              ),
        ),
      ]),
    );
  }
}

/// pulsation des squelettes de chargement ; figée en mode léger (une animation plein écran coûte cher sur une petite télé)
AnimationController _pulse(TickerProvider v) {
  final c = AnimationController(vsync: v, duration: Duration(milliseconds: Perf.rich ? 1500 : 1100));
  if (Perf.lite || (Device.tv && !Perf.rich)) {
    c.value = 0.5;
  } else if (Perf.rich) {
    c.repeat();      // Premium : le reflet glisse toujours dans le même sens
  } else {
    c.repeat(reverse: true);
  }
  return c;
}


/// texte de l'appli : traduit à l'affichage selon la langue choisie (les textes sont écrits en français dans le code)
class Text extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;
  final bool? softWrap;
  final String? semanticsLabel;
  final TextScaler? textScaler;
  const Text(this.data, {super.key, this.style, this.maxLines, this.overflow, this.textAlign, this.softWrap, this.semanticsLabel, this.textScaler});
  @override
  Widget build(BuildContext context) => mat.Text(L.tr(data), style: style, maxLines: maxLines, overflow: overflow, textAlign: textAlign, softWrap: softWrap, semanticsLabel: semanticsLabel, textScaler: textScaler);
}

// ---------- fenêtres et feuilles façon iOS (verre dépoli, angles larges, boutons séparés par des filets) ----------

/// Boîte de dialogue : panneau en verre dépoli, titre centré, boutons côte à côte (ou empilés au-delà de deux) séparés par un filet fin.
/// Mêmes paramètres qu'AlertDialog (backgroundColor est ignoré).
class AppDialog extends StatelessWidget {
  final Widget? title, content;
  final List<Widget> actions;
  final Color? backgroundColor;
  const AppDialog({super.key, this.title, this.content, this.actions = const [], this.backgroundColor});

  /// iPhone / iPad (iOS 26) : panneau aux coins continus, titre et texte centrés, boutons en capsules côte à côte
  /// (le dernier, l'action principale, en blanc) ; verre dépoli (la fenêtre apparaît en fondu : le verre liquide clignoterait)
  Widget _ios(BuildContext context) {
    final th = Theme.of(context);
    final n = actions.length;
    ButtonStyle style(int i) {
      final main = i == n - 1;
      return TextButton.styleFrom(
        foregroundColor: main ? const Color(0xFF0A0A0C) : Colors.white,
        backgroundColor: main ? Colors.white : const Color(0x2EFFFFFF),
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: const StadiumBorder(),
        textStyle: T(16.5, w: 650),
      );
    }

    Widget cell(int i) => Theme(data: th.copyWith(textButtonTheme: TextButtonThemeData(style: style(i))), child: actions[i]);
    final buttons = n <= 2
        ? Row(children: [
            for (var i = 0; i < n; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: cell(i)),
            ],
          ])
        : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < n; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              cell(i),
            ],
          ]);
    const r = 32.0;
    final br = BorderRadius.circular(r);
    final panel = Padding(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SingleChildScrollView(
            child: Theme(
              data: th.copyWith(
                inputDecorationTheme: InputDecorationTheme(
                  filled: true,
                  fillColor: const Color(0x3D767680),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  hintStyle: T(16, color: kMut),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kAccent, width: 1.2)),
                ),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (title != null) DefaultTextStyle.merge(style: T(18, w: 700), textAlign: TextAlign.center, child: title!),
                if (title != null && content != null) const SizedBox(height: 10),
                if (content != null) DefaultTextStyle.merge(style: T(15, color: const Color(0xFFC3CAD6), h: 1.38), textAlign: TextAlign.center, child: content!),
              ]),
            ),
          ),
        ),
        if (n > 0) ...[const SizedBox(height: 20), buttons],
      ]),
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 36, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 330),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 380),
            curve: const IosSpring(0.8),
            builder: (_, v, c) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: 1.1 - .1 * v, child: c)),
            child: DecoratedBox(
              decoration: ShapeDecoration(shape: RoundedSuperellipseBorder(borderRadius: br), shadows: const [BoxShadow(color: Color(0x66000000), blurRadius: 40, offset: Offset(0, 18))]),
              child: ClipRSuperellipse(
                borderRadius: br,
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 34, sigmaY: 34),
                  child: DecoratedBox(
                    decoration: ShapeDecoration(color: const Color(0xE21E212A), shape: RoundedSuperellipseBorder(borderRadius: br, side: const BorderSide(color: Color(0x29FFFFFF), width: .6))),
                    child: panel,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (iosLook) return _ios(context);
    final tv = Device.tv, lite = Perf.lite || Device.tv;      // télé : fenêtre opaque, sans flou de ce qui est derrière (même règle que Perf.blur)
    final th = Theme.of(context);
    const line = Color(0x2EFFFFFF);
    final base = TextButton.styleFrom(
      foregroundColor: kAccent,
      minimumSize: Size.fromHeight(tv ? 60 : 52),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shape: const RoundedRectangleBorder(),
      textStyle: T(tv ? 19 : 17, w: 500),
    );
    final last = base.merge(TextButton.styleFrom(textStyle: T(tv ? 19 : 17, w: 650)));
    Widget cell(int i) => Theme(
          data: th.copyWith(textButtonTheme: TextButtonThemeData(style: i == actions.length - 1 ? last : base)),
          child: actions[i],
        );
    Widget bar() {
      if (actions.isEmpty) return const SizedBox.shrink();
      if (actions.length <= 2) {
        return IntrinsicHeight(
          child: Row(children: [
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const VerticalDivider(width: .6, thickness: .6, color: line),
              Expanded(child: cell(i)),
            ],
          ]),
        );
      }
      return Column(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) const Divider(height: .6, thickness: .6, color: line),
          cell(i),
        ],
      ]);
    }

    final panel = DecoratedBox(
      decoration: BoxDecoration(
        color: lite ? const Color(0xFF1B1F2A) : const Color(0xD91B1F2A),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0x1FFFFFFF), width: .6),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(22, tv ? 28 : 24, 22, tv ? 24 : 20),
            child: Theme(
              data: th.copyWith(
                inputDecorationTheme: InputDecorationTheme(
                  filled: true,
                  fillColor: const Color(0x3D767680),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  hintStyle: T(16, color: kMut),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide.none),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide.none),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: kAccent, width: 1.2)),
                ),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (title != null)
                  DefaultTextStyle.merge(style: T(tv ? 21 : 18, w: 650), textAlign: TextAlign.center, child: title!),
                if (title != null && content != null) const SizedBox(height: 14),
                if (content != null) DefaultTextStyle.merge(style: T(tv ? 16 : 14, color: kMut, h: 1.35), textAlign: TextAlign.center, child: content!),
              ]),
            ),
          ),
        ),
        if (actions.isNotEmpty) const Divider(height: .6, thickness: .6, color: line),
        bar(),
      ]),
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(horizontal: tv ? 60 : 34, vertical: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: tv ? 580 : 350),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            builder: (_, v, c) => Opacity(opacity: v, child: Transform.scale(scale: .94 + .06 * v, child: c)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: lite ? panel : BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28), child: panel),
            ),
          ),
        ),
      ),
    );
  }
}

/// Feuille du bas : verre dépoli, grand arrondi en haut, petite poignée ; remplace showModalBottomSheet.
/// télé : les feuilles du bas deviennent un panneau centré (lisible à 3 m, premier élément déjà sélectionné)
class _TvPanel extends StatefulWidget {
  final Widget child;
  const _TvPanel({required this.child});
  @override
  State<_TvPanel> createState() => _TvPanelState();
}

class _TvPanelState extends State<_TvPanel> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<_TvPanel>() == null) FocusScope.of(context).nextFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final th = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 780, maxHeight: MediaQuery.sizeOf(context).height * 0.88),
        child: Material(
          color: const Color(0xFF1B1F2A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26), side: const BorderSide(color: Color(0x24FFFFFF), width: .8)),
          clipBehavior: Clip.antiAlias,
          child: Theme(
            data: th.copyWith(
              listTileTheme: ListTileThemeData(contentPadding: const EdgeInsets.symmetric(horizontal: 28), minVerticalPadding: 14, horizontalTitleGap: 16, titleTextStyle: T(19, w: 550), subtitleTextStyle: T(15, color: kMut), iconColor: kText, textColor: kText),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

Future<T?> appSheet<T>({required BuildContext context, required WidgetBuilder builder, bool isScrollControlled = false}) => Device.tv
    ? showDialog<T>(context: context, barrierColor: const Color(0xB3000000), builder: (c) => _TvPanel(child: builder(c)))
    : _appSheet<T>(context: context, builder: builder, isScrollControlled: isScrollControlled);

Future<T?> _appSheet<T>({required BuildContext context, required WidgetBuilder builder, bool isScrollControlled = false}) => showModalBottomSheet<T>(
      context: context,
      useRootNavigator: false,      // dans la fenêtre des réglages, les feuilles restent dans la fenêtre
      isScrollControlled: isScrollControlled,
      backgroundColor: Colors.transparent,
      barrierColor: iosLook ? const Color(0x80000000) : const Color(0x99000000),
      elevation: 0,
      builder: (c) => _SheetFrame(child: builder(c)),
    );

class _SheetFrame extends StatelessWidget {
  final Widget child;
  const _SheetFrame({required this.child});
  @override
  Widget build(BuildContext context) {
    final th = Theme.of(context);
    final themed = Theme(
      data: th.copyWith(
        listTileTheme: ListTileThemeData(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          minVerticalPadding: 12,
          horizontalTitleGap: 14,
          titleTextStyle: T(16, w: 500),
          subtitleTextStyle: T(13, color: kMut),
          iconColor: kText,
          textColor: kText,
        ),
      ),
      child: child,
    );
    // 23/12 : iPhone / iPad : feuille flottante en verre, avec un fond toujours assez sombre pour lire (avant : fond transparent sans verre)
    if (iosLook) return _IosSheet(child: themed);
    final panel = DecoratedBox(
      decoration: BoxDecoration(
        color: !Perf.blur ? const Color(0xFF1B1F2A) : const Color(0xE61B1F2A),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: const Border(top: BorderSide(color: Color(0x24FFFFFF), width: .6)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 6),      // 09/12 : plus de petite barre grise (on ne savait pas à quoi elle servait) : les fenêtres ont un titre et une croix
        Flexible(child: themed),
      ]),
    );
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      child: !Perf.blur ? panel : BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28), child: panel),
    );
  }
}

/// iPhone / iPad (iOS 26) : la feuille flotte, décollée des bords, coins continus ; verre liquide avec un voile sombre dessous
/// (le texte reste lisible même au-dessus d'une affiche claire), sinon verre dépoli bien teinté
class _IosSheet extends StatelessWidget {
  final Widget child;
  const _IosSheet({required this.child});

  static final LiquidGlassSettings _glass = LiquidGlassSettings.ios27Dark.copyWith(backerColor: const Color(0xD10E1015), blur: 6);
  static const _r = 34.0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final view = MediaQueryData.fromView(View.of(context));      // la feuille ne reçoit plus la marge du haut : on la relit sur l'écran
    final tablet = mq.size.width >= 700;
    final gap = view.padding.bottom > 0 ? 6.0 : 10.0;
    final br = BorderRadius.circular(_r);
    final inner = MediaQuery(
      // le contenu garde juste ce qu'il faut sous lui pour la barre d'accueil de l'iPhone
      data: mq.copyWith(padding: mq.padding.copyWith(bottom: math.max(0.0, mq.padding.bottom - gap - 12))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [const SizedBox(height: 8), Flexible(child: child)]),
    );
    final Widget panel = liquidOn
        ? GlassContainer(useOwnLayer: true, shape: const LiquidRoundedSuperellipse(borderRadius: _r), settings: _glass, child: ClipRSuperellipse(borderRadius: br, child: inner))
        : ClipRSuperellipse(
            borderRadius: br,
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30),
              child: DecoratedBox(
                decoration: ShapeDecoration(color: const Color(0xEB1B1E26), shape: RoundedSuperellipseBorder(borderRadius: br, side: const BorderSide(color: Color(0x2EFFFFFF), width: .6))),
                child: inner,
              ),
            ),
          );
    return Padding(
      padding: EdgeInsets.fromLTRB(8, 0, 8, gap),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: tablet ? 560 : double.infinity, maxHeight: math.max(200.0, mq.size.height - view.padding.top - 14)),
          child: panel,
        ),
      ),
    );
  }
}


/// indicateur de chargement : roue iOS sur iPhone, cercle Material ailleurs
class Spinner extends StatelessWidget {
  final double strokeWidth;
  final Color? color;
  const Spinner({super.key, this.strokeWidth = 4, this.color});
  @override
  Widget build(BuildContext context) => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
      ? CupertinoActivityIndicator(radius: 13, color: color ?? kText)
      : CircularProgressIndicator(strokeWidth: strokeWidth, color: color);
}


/// page à grand titre : le titre se réduit au défilement dans une barre de verre (comme Réglages sur iPhone)
class LargeTitle extends StatefulWidget {
  final String title;
  final List<Widget> children;
  final VoidCallback onBack;
  final double maxWidth;
  const LargeTitle({super.key, required this.title, required this.children, required this.onBack, this.maxWidth = 760});
  @override
  State<LargeTitle> createState() => _LargeTitleState();
}

class _LargeTitleState extends State<LargeTitle> {
  final _c = ScrollController();
  double _t = 0;

  @override
  void initState() {
    super.initState();
    // télécommande : le focus arrive sur la 1re ligne (pas sur Retour, ni nulle part) sauf si la page l'a déjà pris
    if (Device.tv) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final sc = FocusScope.of(context);
        if (sc.focusedChild != null) return;
        sc.nextFocus();
        sc.nextFocus();
      });
    }
    _c.addListener(() {
      if (Perf.lite) return;
      final v = (_c.offset / 44).clamp(0.0, 1.0);
      if ((v - _t).abs() > .03) setState(() => _t = v);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final bar = Container(
      height: pad.top + 62,
      padding: EdgeInsets.fromLTRB(16 + pad.left, pad.top + 9, 16 + pad.right, 9),
      decoration: BoxDecoration(color: Color.fromRGBO(6, 8, 13, .72 * _t), border: Border(bottom: BorderSide(color: Color.fromRGBO(255, 255, 255, .10 * _t), width: .6))),
      child: Row(children: [
        RoundButton(size: 44, label: 'Retour', onTap: widget.onBack, child: const Ic('back', size: 20)),
        Expanded(child: Opacity(opacity: _t, child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: T(17, w: 650)))),
        const SizedBox(width: 44),
      ]),
    );
    return Stack(children: [
      const Positioned.fill(child: FixedAurora()),
      Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: widget.maxWidth),
          child: ListView(controller: _c, padding: EdgeInsets.fromLTRB(pad.left, pad.top + 66, pad.right, 60 + pad.bottom), children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 14), child: Opacity(opacity: 1 - _t, child: Text(widget.title, style: T(34, w: 800, ls: -0.04)))),
            ...widget.children,
          ]),
        ),
      ),
      Positioned(top: 0, left: 0, right: 0, child: !Perf.blur ? bar : ClipRect(child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 24 * _t + .01, sigmaY: 24 * _t + .01), child: bar))),
    ]);
  }
}


/// choix à deux ou trois segments, utilisable à la télécommande (le segment sous le curseur est entouré, comme les autres éléments)
class TvSegmented extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  const TvSegmented({super.key, required this.labels, required this.selected, required this.onChanged});

  /// une seule rangée (jamais de retour à la ligne : ← et → passent toujours d'un choix à l'autre) ; si la place manque, les textes se raccourcissent
  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, l) in labels.indexed) ...[
          Flexible(
            child: FocusCard(
              radius: 99,
              focusScale: 1.0,
              onTap: () => onChanged(i),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: i == selected ? kAccent : const Color(0x1AFFFFFF),
                  border: Border.all(color: i == selected ? Colors.transparent : const Color(0x33FFFFFF)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (i == selected) const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.check_rounded, size: 20, color: Colors.white)),
                  Flexible(child: Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(17, w: 700, color: i == selected ? Colors.white : kText))),
                ]),
              ),
            ),
          ),
          if (i < labels.length - 1) const SizedBox(width: 10),
        ],
      ]);
}

/// ligne de menu à la télécommande (colonne de gauche : filtres, thèmes…) : grande, lisible, sélection nette
class TvMenuItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool on;
  final VoidCallback onTap;
  final Color? tint;
  final double indent;
  final bool autofocus;
  const TvMenuItem({super.key, required this.label, required this.icon, required this.on, required this.onTap, this.tint, this.indent = 0, this.autofocus = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(left: indent, bottom: 6),
        child: FocusCard(
          radius: 14,
          focusScale: 1.0,
          preferred: on,
          autofocus: autofocus,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(color: on ? Colors.white.withOpacity(0.14) : Colors.transparent, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Icon(icon, size: 24, color: tint ?? (on ? Colors.white : kMut)),
              const SizedBox(width: 14),
              Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(19, w: on ? 750 : 550, color: on ? Colors.white : kText))),
            ]),
          ),
        ),
      );
}


/// FutureBuilder qui garde le dernier résultat en mémoire : une rangée reconstruite (défilement) reprend tout de suite sa vraie hauteur,
/// au lieu de passer par une rangée vide qui fait sauter la page quand on remonte
class CachedFuture<T> extends StatelessWidget {
  final String memKey;
  final Future<T> future;
  final AsyncWidgetBuilder<T> builder;
  const CachedFuture({super.key, required this.memKey, required this.future, required this.builder});
  static final _mem = <String, Object?>{};
  /// à appeler quand la langue ou la source change
  static void clear() => _mem.clear();

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: future,
        initialData: _mem[memKey] as T?,
        builder: (c, s) {
          if (s.hasData) _mem[memKey] = s.data;
          return builder(c, s);
        },
      );
}


/// rangée provisoire de l'accueil : titre et cartes grisées de la bonne taille, pour que le contenu arrive sans faire bouger la page (fixe, sans animation : léger pour les petites télés)
class HomeSkel extends StatefulWidget {
  final double w, h;
  final int n;
  const HomeSkel({super.key, required this.w, required this.h, this.n = 8});

  /// nombre de rangées grisées à l'écran : l'écran de chargement ne part que lorsqu'il n'en reste aucune
  static int count = 0;

  @override
  State<HomeSkel> createState() => _HomeSkelState();
}

class _HomeSkelState extends State<HomeSkel> {
  @override
  void initState() {
    super.initState();
    HomeSkel.count++;
  }

  @override
  void dispose() {
    HomeSkel.count--;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.w, h = widget.h, n = widget.n;
    return ExcludeFocus(
        child: IgnorePointer(
          child: Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 14), child: Container(width: 160, height: 18, decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(9)))),
              SizedBox(
                height: h,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: n,
                  itemBuilder: (_, i) => Padding(padding: const EdgeInsets.only(right: 12), child: Container(width: w, decoration: BoxDecoration(color: const Color(0x12FFFFFF), borderRadius: BorderRadius.circular(14)))),
                ),
              ),
            ]),
          ),
        ),
      );
  }
}


/// rangée horizontale qui défile ; sur PC : flèches gauche / droite et glisser à la souris (sans cela, la dernière carte reste coupée et rien n'indique qu'il y a une suite)
class _RowHas extends InheritedNotifier<ValueNotifier<bool>> {
  const _RowHas({required super.notifier, required super.child});
}

class HRail extends StatefulWidget {
  final int itemCount;
  final Widget Function(BuildContext, int) itemBuilder;
  final double? cacheExtent;
  final double gap;
  final double? offset;      // position de départ (puis suivie quand elle change)
  const HRail({super.key, required this.itemCount, required this.itemBuilder, this.cacheExtent, this.gap = 12, this.offset});
  @override
  State<HRail> createState() => _HRailState();
}

class _HRailState extends State<HRail> {
  late final _c = ScrollController(initialScrollOffset: widget.offset ?? 0);
  bool _l = false, _r = false;
  final _has = ValueNotifier(false);      // la sélection est dans cette rangée

  void _upd() {
    if (!mounted || !_c.hasClients || !_c.position.hasContentDimensions) return;
    final l = _c.position.pixels > 8, r = _c.position.pixels < _c.position.maxScrollExtent - 8;
    if (l != _l || r != _r) setState(() {
      _l = l;
      _r = r;
    });
  }

  @override
  void initState() {
    super.initState();
    if (isPc) {
      _c.addListener(_upd);
      WidgetsBinding.instance.addPostFrameCallback((_) => _upd());
    }
    if ((widget.offset ?? 0) > 0) _jump();
  }

  void _jump() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _c.hasClients) _c.jumpTo((widget.offset ?? 0).clamp(0.0, _c.position.maxScrollExtent).toDouble());
      });

  @override
  void didUpdateWidget(HRail old) {
    super.didUpdateWidget(old);
    if (widget.offset != old.offset) _jump();
    if (isPc) WidgetsBinding.instance.addPostFrameCallback((_) => _upd());
  }

  @override
  void dispose() {
    _c.dispose();
    _has.dispose();
    super.dispose();
  }

  void _go(int dir) {
    final p = _c.position;
    _c.animateTo((p.pixels + dir * p.viewportDimension * 0.85).clamp(0.0, p.maxScrollExtent), duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  }

  Widget _arrow(bool left) => Positioned(
        left: left ? 6 : null,
        right: left ? null : 6,
        top: 0,
        bottom: 0,
        child: Center(
          child: GestureDetector(
            onTap: () => _go(left ? -1 : 1),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: const Color(0xCC000000), shape: BoxShape.circle, border: Border.all(color: const Color(0x33FFFFFF), width: 0.8)),
              child: Icon(left ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, color: Colors.white, size: 28),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final list = ListView.separated(
      controller: isPc || widget.offset != null ? _c : null,
      cacheExtent: widget.cacheExtent,
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: EdgeInsets.only(left: 20, right: TvCinema.of(context) != null ? MediaQuery.sizeOf(context).width - 100 : 20),      // le dernier élément doit pouvoir venir tout à gauche
      itemCount: widget.itemCount,
      separatorBuilder: (_, __) => SizedBox(width: widget.gap),
      itemBuilder: widget.itemBuilder,
    );
    if (Device.tv && Perf.rich) return _RowHas(notifier: _has, child: Focus(canRequestFocus: false, skipTraversal: true, onFocusChange: (f) => _has.value = f, child: list));
    if (!isPc) return list;
    return Stack(fit: StackFit.expand, children: [
      ScrollConfiguration(behavior: ScrollConfiguration.of(context).copyWith(dragDevices: {ui.PointerDeviceKind.touch, ui.PointerDeviceKind.mouse, ui.PointerDeviceKind.trackpad, ui.PointerDeviceKind.stylus}), child: list),
      if (_l) _arrow(true),
      if (_r) _arrow(false),
    ]);
  }
}




/// retour à l'accueil depuis un sous-écran des réglages : ferme les pages, puis la fenêtre flottante des réglages si on est dedans
void leaveToHome(BuildContext c) {
  final nav = Navigator.of(c), root = Navigator.of(c, rootNavigator: true);
  nav.popUntil((r) => r.isFirst);
  root.popUntil((r) => r.isFirst);
}

/// boîte de dialogue qui s'ouvre dans le Navigator le plus proche : dans la fenêtre flottante des réglages, elle reste dans la fenêtre (et « Navigator.pop(context) » la ferme bien)
Future<T?> appDialog<T>({required BuildContext context, required WidgetBuilder builder, bool barrierDismissible = true, Color? barrierColor}) =>
    showDialog<T>(context: context, builder: builder, barrierDismissible: barrierDismissible, barrierColor: barrierColor, useRootNavigator: false);

/// en-tête des fenêtres de réglage du lecteur : flèche de retour (si sous-menu), titre, croix pour fermer
class SheetHead extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  const SheetHead({super.key, required this.title, this.onBack});

  @override
  Widget build(BuildContext context) {
    if (iosLook) {
      // iPhone / iPad : petits ronds pleins (pas de verre dans le verre de la feuille), titre au centre comme les feuilles d'iOS
      Widget btn(IconData ic, String lab, VoidCallback f) => IosPress(
            onTap: f,
            label: lab,
            scale: 0.88,
            child: Container(width: 36, height: 36, decoration: const ShapeDecoration(color: Color(0x2EFFFFFF), shape: CircleBorder()), child: Icon(ic, size: 17, color: kText)),
          );
      return SizedBox(
        height: 40,
        child: Row(children: [
          if (onBack != null) btn(CupertinoIcons.chevron_back, 'Retour', onBack!) else const SizedBox(width: 36),
          const SizedBox(width: 10),
          Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: T(18, w: 700, ls: -0.01))),
          const SizedBox(width: 10),
          btn(CupertinoIcons.xmark, 'Fermer', () => Navigator.of(context).maybePop()),
        ]),
      );
    }
    return Row(children: [
      if (onBack != null) ...[RoundButton(size: 40, label: 'Retour', onTap: onBack!, child: const Ic('back', size: 18)), const SizedBox(width: 12)],
      Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(21, w: 800, ls: -0.02))),
      RoundButton(size: 40, label: 'Fermer', onTap: () => Navigator.of(context).maybePop(), child: const Icon(Icons.close_rounded, size: 20)),
    ]);
  }
}
