#!/usr/bin/env bash
# Mashhad: screenshots of the home screen and the About page on the emulator.
set -u
pkg=com.eslamelbarbary.mashhad
out=${1:-smoke-android/shots}
mkdir -p "$out"
adb shell am force-stop "$pkg"
adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 12
adb exec-out screencap -p > "$out/home.png"
adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
adb pull /sdcard/ui.xml "$out/home.xml" >/dev/null 2>&1
python3 - "$out/home.xml" > "$out/tap.txt" <<'PY'
import re,sys
x=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
m=re.search(r'content-desc="Settings"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x) or re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"[^>]*content-desc="Settings"',x)
if m:
    a,b,c,d=map(int,m.groups()); print((a+c)//2,(b+d)//2)
PY
read -r tx ty < "$out/tap.txt" || true
if [ -n "${tx:-}" ]; then
  adb shell input tap "$tx" "$ty"
  sleep 3
  adb exec-out screencap -p > "$out/settings-top.png"
  adb shell input swipe 540 1800 540 600 300
  sleep 2
  adb exec-out screencap -p > "$out/settings-about.png"
fi
adb shell am start -n "$pkg/app.concat.editor.MainActivity" >/dev/null 2>&1
ls -l "$out"
