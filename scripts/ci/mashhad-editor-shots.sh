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
for tool in noise effects export; do
  adb shell am force-stop "$pkg"
  adb shell am start -n "$pkg/app.concat.editor.MainActivity" --es open "$project" --es tool "$tool" >/dev/null 2>&1
  sleep 20
  dismiss_anr
  dismiss_anr
  sleep 2
  adb exec-out screencap -p > "$out/editor-$tool.png"
done
ls -l "$out"
