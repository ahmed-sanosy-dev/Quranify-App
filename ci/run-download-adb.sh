#!/usr/bin/env bash
# إيه اللي على الشاشة لما إذن الإشعارات مقفول؟ XML خام + descs + نص.
set -u
APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"; APK="${APK_PATH:-}"; DIR="$OUT/banner2"; mkdir -p "$DIR"
say() { echo "$@"; echo "$@" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
dump() {
  local n="$1" a=0 sz
  while [ $a -lt 4 ]; do
    adb shell rm -f /sdcard/w.xml >/dev/null 2>&1
    adb shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
    sz="$(adb shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
    if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 200 ]; then
      adb shell cat /sdcard/w.xml > "$DIR/$n.xml" 2>/dev/null; say "  dump_$n=ok bytes=$sz"; return 0
    fi
    adb shell am force-stop com.android.uiautomator >/dev/null 2>&1; sleep 3; a=$((a+1))
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$n.xml"; say "  dump_$n=FAIL"; return 1
}
scr() { # اطبع كل النصوص والـdescs
  say "    focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-140)"
  say "    resumed=$(adb shell dumpsys activity activities 2>/dev/null | grep -m1 topResumedActivity | tr -d '\r' | cut -c1-140)"
  say "    descs:"
  python3 - "$1" <<'PY' | while IFS= read -r l; do say "      $l"; done
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
for m in re.finditer(r'(content-desc|text)="([^"]{1,120})"', t):
    v=m.group(2).strip()
    if v and v not in ('',):
        print(v)
PY
  say "    xml_head=$(head -c 1200 "$1" | tr -d '\n' | cut -c1-600)"
}

say "== تثبيت من غير -g =="
adb wait-for-device
adb uninstall $APP >/dev/null 2>&1
adb install -r -d "$APK" > "$DIR/install.log" 2>&1 || { tail -5 "$DIR/install.log"; exit 1; }
adb shell pm clear $APP >/dev/null 2>&1
adb shell cmd appops set $APP POST_NOTIFICATION ignore >/dev/null 2>&1
say "  api=$(adb shell getprop ro.build.version.sdk | tr -d '\r')"
say "  appops=$(adb shell cmd appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
adb shell input keyevent KEYCODE_MENU >/dev/null 2>&1
sleep 2
adb logcat -c >/dev/null 2>&1
adb shell am start -n $APP/com.ryanheise.audioservice.AudioServiceActivity >/dev/null 2>&1
sleep 20
say "== (١) الإذن مقفول =="
dump h0 || true
scr "$DIR/h0.xml"
adb exec-out screencap -p > "$DIR/blocked.png" 2>/dev/null
say "  shot=$(stat -c%s "$DIR/blocked.png" 2>/dev/null)"
say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -3 | tr '\n' ' ' | cut -c1-200)"

say "== (٢) الإذن مفتوح =="
adb shell cmd appops set $APP POST_NOTIFICATION allow >/dev/null 2>&1
say "  appops=$(adb shell cmd appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 3
adb shell am start -n $APP/com.ryanheise.audioservice.AudioServiceActivity >/dev/null 2>&1
sleep 12
dump h1 || true
scr "$DIR/h1.xml"
adb exec-out screencap -p > "$DIR/allowed.png" 2>/dev/null
say "  shot=$(stat -c%s "$DIR/allowed.png" 2>/dev/null)"
say "== النتيجة =="
exit 0
