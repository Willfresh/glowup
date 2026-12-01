#!/usr/bin/env bash
# Petits outils de capture de l'appli sur l'émulateur (Pixel 8 Pro, 1344 × 2992).
# Usage : source cap.sh ; shot accueil ; tap 600 1200 ; swipe 670 2200 670 900 400 ; rec clip 8
export MSYS_NO_PATHCONV=1
OUT="$(dirname "${BASH_SOURCE[0]}")/shots"
mkdir -p "$OUT"
fg() { adb shell dumpsys activity activities | grep -m1 "topResumedActivity" ; }
guard() { fg | grep -q com.glowup.glowup || { echo "GlowUp n'est pas au premier plan" >&2; return 1; }; }
shot() { adb exec-out screencap -p > "$OUT/$1.png" && echo "$OUT/$1.png"; }
tap() { guard && adb shell input tap "$1" "$2"; }
swipe() { guard && adb shell input swipe "$1" "$2" "$3" "$4" "${5:-350}"; }
# rec NOM SECONDES : enregistrement vidéo de l'écran (H.264), récupéré dans shots/NOM.mp4
rec() { adb shell screenrecord --size 896x1992 --time-limit "$2" --bit-rate 20000000 "/sdcard/$1.mp4"; adb pull "/sdcard/$1.mp4" "$OUT/$1.mp4" >/dev/null && adb shell rm "/sdcard/$1.mp4"; echo "$OUT/$1.mp4"; }
demo_bar() {
  adb shell settings put global sysui_demo_allowed 1
  adb shell am broadcast -a com.android.systemui.demo -e command enter >/dev/null
  adb shell am broadcast -a com.android.systemui.demo -e command clock -e hhmm 0941 >/dev/null
  adb shell am broadcast -a com.android.systemui.demo -e command battery -e level 100 -e plugged false >/dev/null
  adb shell am broadcast -a com.android.systemui.demo -e command network -e mobile show -e level 4 -e datatype none >/dev/null
  adb shell am broadcast -a com.android.systemui.demo -e command network -e wifi show -e level 4 >/dev/null
  adb shell am broadcast -a com.android.systemui.demo -e command notifications -e visible false >/dev/null
}
demo_off() { adb shell am broadcast -a com.android.systemui.demo -e command exit >/dev/null; }
