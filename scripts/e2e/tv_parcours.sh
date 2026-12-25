#!/usr/bin/env bash
# Pilote l'appli sur l'émulateur Android TV avec les touches de la télécommande et prend des captures.
# Usage : tv_parcours.sh "wait:12 shot:accueil down ok wait:2 shot:suite back text:abc"
# Jetons : enter (Entrée du clavier) · wait:N (secondes) · shot:nom · up down left right ok back home menu · text:xxx (clavier) · ret (OK = DPAD_CENTER)
set -u
ADB=$(command -v adb)
adb() { timeout 30 "$ADB" "$@"; }      # aucune commande adb ne doit bloquer le parcours
OUT=${OUT:-shots}; mkdir -p "$OUT"
exec 2>"$OUT/debug.txt"; set -x      # trace de diagnostic jointe aux captures
n=0
adb shell am force-stop fr.app.minouflix >/dev/null 2>&1
cat=LEANBACK_LAUNCHER; adb shell getprop ro.build.characteristics | grep -q tv || cat=LAUNCHER
adb shell monkey -p fr.app.minouflix -c android.intent.category.$cat 1 >/dev/null 2>&1
for t in $1; do
  case "$t" in
    wait:*) sleep "${t#wait:}";;
    shot:*) n=$((n+1)); adb exec-out screencap -p > "$OUT/$(printf %02d $n)_${t#shot:}.png";;
    up) adb shell input keyevent KEYCODE_DPAD_UP; sleep 0.6;;
    down) adb shell input keyevent KEYCODE_DPAD_DOWN; sleep 0.6;;
    left) adb shell input keyevent KEYCODE_DPAD_LEFT; sleep 0.6;;
    right) adb shell input keyevent KEYCODE_DPAD_RIGHT; sleep 0.6;;
    ok) adb shell input keyevent KEYCODE_DPAD_CENTER; sleep 1;;
    enter) adb shell input keyevent KEYCODE_ENTER; sleep 1;;
    key:*) adb shell input keyevent "KEYCODE_${t#key:}"; sleep 1;;
    back) adb shell input keyevent KEYCODE_BACK; sleep 1;;
    home) adb shell input keyevent KEYCODE_HOME; sleep 1;;
    menu) adb shell input keyevent KEYCODE_MENU; sleep 1;;
    tap:*) xy="${t#tap:}"; adb shell input tap ${xy//,/ }; sleep 1;;
    swipe:*) xy="${t#swipe:}"; adb shell input swipe ${xy//,/ } 250; sleep 1;;
    burst:*) for i in 1 2 3 4; do n=$((n+1)); adb exec-out screencap -p > "$OUT/$(printf %02d $n)_${t#burst:}$i.png"; done;;
    text:*) adb shell input text "${t#text:}"; sleep 0.5;;
    env:*) vn="${t#env:}"; { set +x; } 2>/dev/null; adb shell input text "${!vn}" >/dev/null 2>&1; set -x; sleep 0.5;;      # saisit une variable secrète (jamais écrite dans la trace)
  esac
done
adb logcat -d -s flutter:I MinouEngine:I '*:E' 2>/dev/null | tail -400 > "$OUT/logcat.txt"
# les captures et journaux sont publics : on retire toute valeur secrète des textes
for v in IPTV_HOST IPTV_USER IPTV_PASS; do val="${!v:-}"; [ -n "$val" ] && sed -i "s|$val|***|g" "$OUT/logcat.txt" "$OUT/debug.txt" 2>/dev/null; done
