import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as mat show Text;
import 'package:flutter/services.dart';
import 'perf.dart';
import 'l10n.dart';
import 'ui.dart';

/// champ de saisie : clavier du système sur téléphone et tablette ; sur télé, notre clavier à l'écran
/// (AZERTY en français, QWERTY en anglais) au lieu de celui, souvent pénible, de la télé
class AppField extends StatefulWidget {
  final TextEditingController controller;
  final InputDecoration decoration;
  final bool obscureText, autocorrect, autofocus;
  final bool focusFirst;      // télé : le curseur arrive sur ce champ à l'ouverture de l'écran, sans ouvrir le clavier
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onSubmitted, onChanged;
  final TextStyle? style;
  final int? maxLength;
  final int maxLines;      // téléphone : zone de texte sur plusieurs lignes (la télé saisit sur une ligne avec son clavier)
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  const AppField({
    super.key,
    required this.controller,
    this.decoration = const InputDecoration(),
    this.obscureText = false,
    this.autocorrect = true,
    this.autofocus = false,
    this.focusFirst = false,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.onSubmitted,
    this.onChanged,
    this.style,
    this.maxLength,
    this.maxLines = 1,
    this.inputFormatters,
    this.autofillHints,
  });
  @override
  State<AppField> createState() => _AppFieldState();
}

class _AppFieldState extends State<AppField> {
  @override
  void initState() {
    super.initState();
    if (Device.tv && widget.autofocus) WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  Future<void> _open() async {
    if (!mounted) return;
    final label = widget.decoration.labelText ?? widget.decoration.hintText ?? '';
    final r = await appDialog<String>(
      context: context,
      builder: (_) => TvKeyboard(initial: widget.controller.text, title: label, obscure: widget.obscureText, numeric: widget.keyboardType == TextInputType.number, max: widget.maxLength),
    );
    if (r == null || !mounted) return;
    widget.controller.text = r;
    widget.onChanged?.call(r);
    widget.onSubmitted?.call(r);
  }

  @override
  Widget build(BuildContext context) {
    if (!Device.tv) {
      return TextField(
        controller: widget.controller,
        decoration: widget.decoration,
        obscureText: widget.obscureText,
        autocorrect: widget.autocorrect,
        autofocus: widget.autofocus,
        keyboardType: widget.keyboardType,
        textCapitalization: widget.textCapitalization,
        onSubmitted: widget.onSubmitted,
        onChanged: widget.onChanged,
        style: widget.style,
        maxLength: widget.maxLength,
        maxLines: widget.obscureText ? 1 : widget.maxLines,
        inputFormatters: widget.inputFormatters,
        autofillHints: widget.autofillHints,
      );
    }
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (_, __) {
        final t = widget.controller.text;
        final shown = widget.obscureText ? '•' * t.length : t;
        final d = widget.decoration.copyWith(
          labelText: widget.decoration.labelText == null ? null : L.tr(widget.decoration.labelText!),
          hintText: widget.decoration.hintText == null ? null : L.tr(widget.decoration.hintText!),
        );
        return FocusCard(
          radius: 12,
          autofocus: widget.focusFirst,
          onTap: _open,
          child: d.isCollapsed == true
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  decoration: BoxDecoration(color: kGlass, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    if (d.prefixIcon != null) ...[d.prefixIcon!, const SizedBox(width: 10)],
                    Expanded(child: mat.Text(t.isEmpty ? (d.hintText ?? '') : shown, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.isEmpty ? (d.hintStyle ?? T(17, w: 400, color: kMut)) : (widget.style ?? T(17, w: 500)))),
                  ]),
                )
              : InputDecorator(decoration: d, isEmpty: t.isEmpty, child: mat.Text(shown, maxLines: 1, overflow: TextOverflow.ellipsis, style: widget.style ?? T(17, w: 500))),
        );
      },
    );
  }
}

/// clavier de salon : touches larges, navigation à la télécommande
class TvKeyboard extends StatefulWidget {
  final String initial, title;
  final bool obscure, numeric;
  final int? max;
  const TvKeyboard({super.key, this.initial = '', this.title = '', this.obscure = false, this.numeric = false, this.max});
  @override
  State<TvKeyboard> createState() => _TvKeyboardState();
}

class _TvKeyboardState extends State<TvKeyboard> {
  late String t = widget.initial;
  late int cur = widget.initial.characters.length;      // position du curseur (en caractères) : ◀ ▶ pour corriger une faute au milieu du mot
  bool shift = false;
  final _nodes = <(int, int), FocusNode>{};

  static const _digits = '1234567890';
  static const _azerty = ['azertyuiop', 'qsdfghjklm', 'wxcvbn'];
  static const _qwerty = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
  static const _sym = ".,@-_/:?=&'!";

  void _add(String c, {bool raw = false}) {
    if (widget.max != null && t.length >= widget.max!) return;
    setState(() {
      final ch = t.characters;
      final at = cur.clamp(0, ch.length);
      t = ch.take(at).toString() + (shift && !raw ? c.toUpperCase() : c) + ch.skip(at).toString();
      cur = at + 1;
      if (shift) shift = false;
    });
  }

  void _move(int d) => setState(() => cur = (cur + d).clamp(0, t.characters.length));

  @override
  void dispose() {
    for (final n in _nodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  void _del() {
    final ch = t.characters;
    final at = cur.clamp(0, ch.length);
    if (at == 0) return;
    setState(() {
      t = ch.take(at - 1).toString() + ch.skip(at).toString();
      cur = at - 1;
    });
  }

  /// r / c / n : rangée, colonne et nombre de touches de la rangée ; à gauche de la 1re touche on arrive sur la dernière, à droite de la dernière sur la 1re
  Widget _key(String label, VoidCallback onTap, {int flex = 1, bool autofocus = false, Color? fill, IconData? icon, int r = -1, int c = 0, int n = 1}) {
    final node = r >= 0 ? _nodes.putIfAbsent((r, c), () => FocusNode(debugLabel: 'k$r.$c')) : null;
    final card = FocusCard(
      radius: 10,
      autofocus: autofocus,
      focusNode: node,
      onTap: onTap,
      onLeftEdge: r >= 0 && n > 1 && c == 0 ? () => _nodes[(r, n - 1)]?.requestFocus() : null,
      onRightEdge: r >= 0 && n > 1 && c == n - 1 ? () => _nodes[(r, 0)]?.requestFocus() : null,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        color: fill ?? const Color(0x1FFFFFFF),
        child: icon != null ? Icon(icon, size: 22, color: Colors.white) : mat.Text(label, style: T(19, w: 600)),
      ),
    );
    return Expanded(flex: flex, child: Padding(padding: const EdgeInsets.all(2.5), child: card));
  }

  Widget _row(String keys, {int pad = 0, bool first = false, int r = -1}) => Row(children: [
        if (pad > 0) Spacer(flex: pad),
        for (final (i, c) in keys.split('').indexed) _key(shift ? c.toUpperCase() : c, () => _add(c), flex: 2, autofocus: first && i == 0, r: r, c: i, n: keys.length),
        if (pad > 0) Spacer(flex: pad),
      ]);

  /// pavé numérique comme sur un téléphone : 1-2-3 / 4-5-6 / 7-8-9 / effacer-0-OK
  Widget _pad() {
    Widget k(String label, VoidCallback onTap, {bool focus = false, Color? fill, IconData? icon}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: FocusCard(
              radius: 18,
              autofocus: focus,
              onTap: onTap,
              child: Container(height: 62, alignment: Alignment.center, color: fill ?? const Color(0x1FFFFFFF), child: icon != null ? Icon(icon, size: 26, color: Colors.white) : mat.Text(label, style: T(28, w: 600))),
            ),
          ),
        );
    Widget row(List<String> ds) => Row(children: [for (final d in ds) k(d, () => _add(d), focus: d == '1')]);
    return Dialog(
      backgroundColor: kBg2,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (widget.title.isNotEmpty) Text(widget.title, textAlign: TextAlign.center, style: T(15, w: 600, color: kMut)),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(14)),
              child: mat.Text(widget.obscure ? '•' * t.length : t, textAlign: TextAlign.center, maxLines: 1, style: T(26, w: 600, ls: 0.2)),
            ),
            const SizedBox(height: 8),
            row(['1', '2', '3']),
            row(['4', '5', '6']),
            row(['7', '8', '9']),
            Row(children: [
              k('', _del, icon: Icons.backspace_outlined),
              k('0', () => _add('0')),
              k('OK', () { if (mounted) Navigator.pop(context, t); }, fill: const Color(0xFF3B6FE0)),
            ]),
            TextButton(onPressed: () { if (mounted) Navigator.pop(context); }, child: mat.Text(L.en ? 'Cancel' : 'Annuler', style: T(15, w: 600, color: kMut))),
          ]),
        ),
      ),
    );
  }

  /// clavier physique (USB / Bluetooth, ou saisie par adb) : les touches tapées s'ajoutent au texte, Retour arrière efface, Entrée valide
  Widget _physical(Widget child) => Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, e) {
          if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
          final k = e.logicalKey;
          if (k == LogicalKeyboardKey.backspace) {
            _del();
            return KeyEventResult.handled;
          }
          if (k == LogicalKeyboardKey.enter && e is KeyDownEvent) {
            if (mounted) Navigator.pop(context, t);
            return KeyEventResult.handled;
          }
          final ch = e.character;
          if (ch != null && ch.length == 1 && ch.codeUnitAt(0) >= 32 && ch.codeUnitAt(0) != 127 && !(widget.numeric && !'0123456789'.contains(ch))) {
            _add(ch, raw: true);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: child,
      );

  @override
  Widget build(BuildContext context) => _physical(_build(context));

  Widget _build(BuildContext context) {
    if (widget.numeric) return _pad();
    final rows = L.azerty ? _azerty : _qwerty;
    final raw = widget.obscure ? '•' * t.characters.length : t;
    final at = cur.clamp(0, raw.characters.length);
    final shown = raw.characters.take(at).toString() + '▏' + raw.characters.skip(at).toString();
    return Dialog(
      backgroundColor: kBg2,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (widget.title.isNotEmpty) Align(alignment: Alignment.centerLeft, child: Text(widget.title, style: T(14, w: 600, color: kMut))),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(12)),
              child: mat.Text(shown, maxLines: 1, overflow: TextOverflow.ellipsis, style: T(21, w: 500)),
            ),
            const SizedBox(height: 8),
            _row(_digits, r: 0),
            ...[
              _row(rows[0], first: true, r: 1),
              _row(rows[1], pad: 10 - rows[1].length, r: 2),
              _row(rows[2], pad: 10 - rows[2].length, r: 3),
              _row(_sym, pad: 0, r: 4),
            ],
            Row(children: [
              _key('', () => setState(() => shift = !shift), flex: 3, icon: shift ? CupertinoIconsFallback.shiftOn : CupertinoIconsFallback.shiftOff, fill: shift ? const Color(0x59FFFFFF) : null, r: 5, c: 0, n: 7),
              _key('', () => _move(-1), flex: 2, icon: Icons.chevron_left, r: 5, c: 1, n: 7),
              _key('', () => _move(1), flex: 2, icon: Icons.chevron_right, r: 5, c: 2, n: 7),
              _key(L.en ? 'space' : 'espace', () => _add(' '), flex: 6, r: 5, c: 3, n: 7),
              _key('', _del, flex: 3, icon: Icons.backspace_outlined, r: 5, c: 4, n: 7),
              _key(L.en ? 'Cancel' : 'Annuler', () { if (mounted) Navigator.pop(context); }, flex: 4, r: 5, c: 5, n: 7),
              _key('OK', () { if (mounted) Navigator.pop(context, t); }, flex: 4, fill: const Color(0xFF3B6FE0), r: 5, c: 6, n: 7),
            ]),
          ]),
        ),
      ),
    );
  }
}

class CupertinoIconsFallback {
  static const shiftOff = Icons.arrow_upward_rounded;
  static const shiftOn = Icons.keyboard_capslock_rounded;
}
