#!/usr/bin/env bash
# Mashhad: phone-sized screenshots of the editor with the noise panel, the effects
# catalogue and the export sheet open, on the project the smoke export made.
set -u
pkg=com.eslamelbarbary.mashhad
out=${1:-smoke-android/editor}
mkdir -p "$out"
dismiss_anr() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml "$out/ui.xml" >/dev/null 2>&1
  pos=$(python3 - "$out/ui.xml" <<'PY'
import re,sys
x=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
m=re.search(r'text="Wait"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x)
if m:
    a,b,c,d=map(int,m.groups()); print((a+c)//2,(b+d)//2)
PY
)
  if [ -n "$pos" ]; then adb shell input tap $pos; sleep 2; fi
}
project=$(adb logcat -d 2>/dev/null | sed -n 's/.*smoke: project \(.*\)$/\1/p' | tr -d '\r' | tail -1)
echo "project: $project" > "$out/project.txt"
[ -n "$project" ] || exit 0
size=$(adb shell wm size | grep -oE '[0-9]+x[0-9]+' | tail -1)
W=${size%x*}; H=${size#*x}
# Playback with the noise panel open: a burst of frames from the launch on,
# so some land while the clip plays.
adb shell am force-stop "$pkg"
adb shell am start -n "$pkg/app.concat.editor.MainActivity" --es open "$project" --es tool noise-play >/dev/null 2>&1
mkdir -p "$out/burst"
for n in $(seq -w 1 24); do
  adb exec-out screencap -p > "$out/burst/b$n.png"
  sleep 0.5
done
for tool in noise effects adjust sound export; do
  adb shell am force-stop "$pkg"
  adb shell am start -n "$pkg/app.concat.editor.MainActivity" --es open "$project" --es tool "$tool" >/dev/null 2>&1
  sleep 22
  dismiss_anr
  dismiss_anr
  sleep 2
  adb exec-out screencap -p > "$out/editor-$tool-a.png"
  sleep 4
  dismiss_anr
  adb exec-out screencap -p > "$out/editor-$tool.png"
  case "$tool" in
    sound)
      # the sheet's grid scrolls: show the row below, effect names and all
      adb shell input swipe $((W*50/100)) $((H*88/100)) $((W*50/100)) $((H*72/100)) 500
      sleep 2
      adb exec-out screencap -p > "$out/editor-sound-scrolled.png"
      ;;
    export)
      # the lower sizes sit off to one side of the row: drag it, shoot, drag again
      adb shell input swipe $((W*25/100)) $((H*81/100)) $((W*90/100)) $((H*81/100)) 400
      sleep 2
      adb exec-out screencap -p > "$out/editor-export-scrolled.png"
      adb shell input swipe $((W*25/100)) $((H*81/100)) $((W*90/100)) $((H*81/100)) 400
      sleep 2
      adb exec-out screencap -p > "$out/editor-export-scrolled2.png"
      ;;
  esac
done
# The Arabic search, typed for real: the sheet opens with «صدى» in its
# field, and the log says how many packages the filter kept.
adb shell am force-stop "$pkg"
adb shell am start -n "$pkg/app.concat.editor.MainActivity" --es open "$project" --es tool sound --es search "صدى" >/dev/null 2>&1
sleep 22
dismiss_anr
dismiss_anr
sleep 2
adb exec-out screencap -p > "$out/editor-sound-search.png"
adb shell input swipe $((W*50/100)) $((H*88/100)) $((W*50/100)) $((H*72/100)) 500
sleep 2
adb exec-out screencap -p > "$out/editor-sound-search-scrolled.png"
adb logcat -d 2>/dev/null | grep -E ' concat +: .*smoke: catalogue search' | tail -3 || true
ls -l "$out"
