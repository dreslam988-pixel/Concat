#!/usr/bin/env bash
# Mashhad: screenshots of the home screen and the About page on the emulator.
set -u
pkg=com.eslamelbarbary.mashhad
out=${1:-smoke-android/shots}
mkdir -p "$out"
dismiss_anr() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml "$out/ui.xml" >/dev/null 2>&1
  python3 - "$out/ui.xml" > "$out/wait.txt" <<'PY'
import re,sys
x=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
m=re.search(r'text="Wait"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x)
if m:
    a,b,c,d=map(int,m.groups()); print((a+c)//2,(b+d)//2)
PY
  if read -r wx wy < "$out/wait.txt" && [ -n "${wx:-}" ]; then adb shell input tap "$wx" "$wy"; sleep 2; fi
}
adb shell am force-stop "$pkg"
# fresh state: no leftover smoke-test projects on the home screen
adb shell pm clear "$pkg" >/dev/null 2>&1
adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 15
dismiss_anr
sleep 2
dismiss_anr
sleep 1
tap_settings() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml "$out/ui.xml" >/dev/null 2>&1
  python3 - "$out/ui.xml" > "$out/setpos.txt" <<'PY'
import re,sys
x=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
i=x.find('content-desc="Settings"')
if i>=0:
    j=x.rfind('clickable="true"',0,i)
    m=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x[j:])
    if m:
        a,b,c,d=map(int,m.groups()); print((a+c)//2,(b+d)//2)
PY
  if read -r sx sy < "$out/setpos.txt" && [ -n "${sx:-}" ]; then adb shell input tap "$sx" "$sy"; fi
}
adb exec-out screencap -p > "$out/home.png"
tap_settings
sleep 4
dismiss_anr
adb exec-out screencap -p > "$out/settings-top.png"
size=$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1)
W=${size%x*}; H=${size#*x}
adb shell input swipe $((W/2)) $((H*70/100)) $((W/2)) $((H*20/100)) 400
sleep 2
dismiss_anr
sleep 1
adb exec-out screencap -p > "$out/settings-about.png"
adb shell am start -n "$pkg/app.concat.editor.MainActivity" >/dev/null 2>&1
ls -l "$out"
