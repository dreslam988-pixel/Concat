#!/usr/bin/env bash
# The signed run's update check, on the emulator: install the previous
# release's build, let its export smoke save its "smoke" project, install
# this run's build over it, and require the project to survive - on disk,
# in the recents, and openable. Both APKs come signed with the repository's
# key, as the shipped pair is. Arguments: the old APK, then the new one.
set -euo pipefail

old=${1:?old apk}
new=${2:?new apk}
pkg=com.eslamelbarbary.mashhad

adb install "$old"
adb logcat -c || true
scripts/ci/mashhad-clip.sh smoke-export.mov
files_dir=/sdcard/Android/data/$pkg/files
adb shell am start -W -n $pkg/app.concat.editor.MainActivity > /dev/null 2>&1 || true
for i in $(seq 1 30); do
  adb shell "[ -d $files_dir ]" < /dev/null && break || sleep 2
done
adb push smoke-export.mov $files_dir/smoke-export.mov < /dev/null
adb shell chmod 644 $files_dir/smoke-export.mov < /dev/null || true
adb shell am force-stop $pkg < /dev/null
adb shell am start -W -n $pkg/app.concat.editor.MainActivity > /dev/null 2>&1 || true
for i in $(seq 1 90); do
  adb logcat -d < /dev/null | grep -q "smoke: export finished" && break || sleep 5
done
adb logcat -d < /dev/null | grep "smoke: export finished"
adb install -r "$new"
adb shell am start -W -n $pkg/app.concat.editor.MainActivity --es update verify > /dev/null 2>&1 || true
for i in $(seq 1 30); do
  adb logcat -d < /dev/null | grep -q "smoke: update check" && break || sleep 2
done
adb logcat -d < /dev/null | grep "smoke: update check"
adb logcat -d < /dev/null | grep -q "smoke: update check passed"
