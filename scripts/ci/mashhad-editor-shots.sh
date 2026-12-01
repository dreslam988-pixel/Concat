#!/usr/bin/env bash
# Mashhad: phone-sized screenshots of the editor with the noise panel, the effects
# catalogue and the export sheet open, on the project the smoke export made.
set -u
pkg=com.eslamelbarbary.mashhad
out=${1:-smoke-android/editor}
mkdir -p "$out"
project=$(adb logcat -d 2>/dev/null | sed -n 's/.*smoke: project \(.*\)$/\1/p' | tr -d '\r' | tail -1)
echo "project: $project" > "$out/project.txt"
[ -n "$project" ] || exit 0
for tool in noise effects export; do
  adb shell am force-stop "$pkg"
  adb shell am start -n "$pkg/app.concat.editor.MainActivity" --es open "$project" --es tool "$tool" >/dev/null 2>&1
  sleep 20
  adb exec-out screencap -p > "$out/editor-$tool.png"
done
ls -l "$out"
