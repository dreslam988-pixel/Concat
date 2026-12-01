#!/usr/bin/env bash
# The signed run's update check, on the emulator: install the previous
# release's build, let its export smoke save its "smoke" project, install
# this run's build over it, and require the project to survive - on disk,
# in the recents, and openable. Both APKs come signed with the repository's
# key, as the shipped pair is. Arguments: the old APK, then the new one.
#
# The clip placement mirrors smoke-android.sh: the app's own files folder
# where the shell can see it, Android/media/<app> where it cannot
# (Android 11 keeps the shell out of Android/data), as the smoke build
# looks in both.
set -euo pipefail

old=${1:?old apk}
new=${2:?new apk}
pkg=com.eslamelbarbary.mashhad
activity=$pkg/app.concat.editor.MainActivity

adb install "$old"
scripts/ci/mashhad-clip.sh smoke-export.mov

files_dir=/sdcard/Android/data/$pkg/files
media_dir=/sdcard/Android/media/$pkg
adb shell "rm -f $media_dir/smoke-export.*" < /dev/null > /dev/null 2>&1 || true
if adb shell "ls /sdcard/Android/data" < /dev/null > /dev/null 2>&1; then
  if ! adb shell "[ -d $files_dir ]" < /dev/null; then
    adb shell am start -W -n "$activity" < /dev/null > /dev/null 2>&1 || true
    for _ in $(seq 1 30); do
      adb shell "[ -d $files_dir ]" < /dev/null && break
      sleep 1
    done
    adb shell am force-stop "$pkg" < /dev/null || true
  fi
  adb shell "[ -d $files_dir ]" < /dev/null || { echo "the app never made its files folder, $files_dir"; exit 1; }
  adb shell "rm -rf $files_dir/smoke $files_dir/smoke-export.*" < /dev/null
  clip_dir=$files_dir
else
  echo "the shell may not look into /sdcard/Android/data; the clip goes into $media_dir"
  adb shell "mkdir -p $media_dir" < /dev/null || { echo "could not make $media_dir"; exit 1; }
  clip_dir=$media_dir
fi
adb push smoke-export.mov "$clip_dir/smoke-export.mov" < /dev/null
adb shell chmod 644 "$clip_dir/smoke-export.mov" < /dev/null || true
adb shell ls -l "$clip_dir/smoke-export.mov" < /dev/null

adb logcat -c || true
adb shell am force-stop $pkg < /dev/null || true
adb shell am start -W -n "$activity" > /dev/null 2>&1 || true
for i in $(seq 1 90); do
  adb logcat -d < /dev/null | grep -q "smoke: export finished" && break || sleep 5
done
adb logcat -d < /dev/null | grep "smoke: export finished"

adb install -r "$new"
adb logcat -c || true
adb shell am start -W -n "$activity" --es update verify > /dev/null 2>&1 || true
for i in $(seq 1 30); do
  adb logcat -d < /dev/null | grep -q "smoke: update check" && break || sleep 2
done
adb logcat -d < /dev/null | grep "smoke: update check"
adb logcat -d < /dev/null | grep -q "smoke: update check passed"
