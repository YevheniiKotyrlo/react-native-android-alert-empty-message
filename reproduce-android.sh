#!/usr/bin/env bash
# Builds ReproducerApp for Android, installs it on the device adb is attached to (ANDROID_SERIAL names one of several),
# starts Metro, launches the app, which calls Alert.alert('Discard changes?', undefined, buttons), and reads the dialog
# with `uiautomator dump`.
# Exits 1 while the dialog lays out an empty android:id/message view between its title and its buttons, 0 once it has
# no message view, and 2 when a step fails or the dialog never shows.
set -Eeuo pipefail
trap 'echo "failed: $BASH_COMMAND" >&2; exit 2' ERR
cd "$(dirname "$0")/ReproducerApp"
rm -rf tmp
mkdir tmp
package=com.reproducerapp
metro=
stop_metro() {
  [ -n "$metro" ] || return 0
  if [ -r "/proc/$metro/winpid" ]; then
    MSYS2_ARG_CONV_EXCL='*' taskkill /T /F /PID "$(< "/proc/$metro/winpid")" > /dev/null 2>&1 || true
  else
    pkill -P "$metro" 2> /dev/null || true
    kill "$metro" 2> /dev/null || true
  fi
  metro=
}
trap stop_metro EXIT
step() { printf '$ %s\n' "$*" >&2; }

step yarn install --frozen-lockfile
yarn install --frozen-lockfile
abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r')
step ./gradlew assembleDebug -PreactNativeArchitectures="$abi"
(cd android && ./gradlew --quiet assembleDebug "-PreactNativeArchitectures=$abi")
step adb install -r app-debug.apk
timeout 600 adb install -r android/app/build/outputs/apk/debug/app-debug.apk > /dev/null ||
  { echo 'the install failed or did not finish within 600 s' >&2; exit 2; }
adb reverse tcp:8081 tcp:8081 > /dev/null
step react-native start --port 8081

exec {output}< <(node node_modules/react-native/cli.js start --port 8081 2>&1 || true)
metro=$!
line=''
while IFS= read -r -t 300 line <&"$output"; do
  printf '%s\n' "$line" >> tmp/metro.log
  [[ $line != *'Dev server ready'* ]] || break
done
if [[ $line != *'Dev server ready'* ]]; then
  cat tmp/metro.log >&2
  echo 'Metro did not say its dev server was ready' >&2
  exit 2
fi
cat <&"$output" >> tmp/metro.log &
exec {output}<&-

adb shell am force-stop "$package"
step adb shell am start -n "$package/.MainActivity"
adb shell am start -n "$package/.MainActivity" > /dev/null
shown=
for _ in $(seq 60); do
  adb shell uiautomator dump /sdcard/dialog.xml > /dev/null
  adb exec-out cat /sdcard/dialog.xml > tmp/dialog.xml
  if grep -q 'text="Discard changes?"' tmp/dialog.xml; then
    shown=1
    break
  fi
  sleep 5
done
adb exec-out screencap -p > tmp/dialog.png
adb shell input keyevent KEYCODE_BACK
stop_metro
[ -n "$shown" ] || { echo 'the dialog did not show within 300 s' >&2; exit 2; }

versions=$(node -p "'react-native ' + require('react-native/package.json').version")
device=$(adb shell getprop ro.product.model | tr -d '\r')
android=$(adb shell getprop ro.build.version.release | tr -d '\r')
echo
echo "$versions, $device on Android $android"
verdict=0
node read-dialog.mjs tmp/dialog.xml || verdict=$?
exit "$verdict"
