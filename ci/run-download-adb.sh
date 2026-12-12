#!/usr/bin/env bash
# إشعار المشغّل: الحالة شغّال vs موقوف. dumpsys notification بالـactions في الحالتين.
set -u
APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"; APK="${APK_PATH:-}"; DIR="$OUT/notify"; mkdir -p "$DIR"
say() { echo "$@"; echo "$@" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
ui() { local c="$1"; local f="$2"; shift 2; python3 ci/ui.py "$c" "$f" "$@"; }
tapx() { local f="$1" n="$2" c; c="$(ui centerx "$f" "$n" 2>/dev/null)"; if [ -n "$c" ]; then set -- $c; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; else echo none; fi; }
dump() {
  local n="$1" a=0 sz
  while [ $a -lt 4 ]; do
    adb shell rm -f /sdcard/w.xml >/dev/null 2>&1
    adb shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
    sz="$(adb shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
    if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
      adb shell cat /sdcard/w.xml > "$DIR/$n.xml" 2>/dev/null
      say "  dump_$n=ok bytes=$sz"; return 0
    fi
    adb shell am force-stop com.android.uiautomator >/dev/null 2>&1; sleep 3; a=$((a+1))
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$n.xml"; say "  dump_$n=FAIL"; return 1
}
notif() { adb shell dumpsys notification --noredact 2>/dev/null; }
block() { notif | grep -m1 -A40 "pkg=com.tarteel.app" | cut -c1-220 | while IFS= read -r l; do say "    $l"; done; }

say "== تحضير =="
adb wait-for-device
adb install -r -g -d "$APK" > "$DIR/install.log" 2>&1 || { tail -10 "$DIR/install.log"; exit 1; }
adb shell pm clear $APP >/dev/null 2>&1
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
adb shell input keyevent KEYCODE_MENU >/dev/null 2>&1
sleep 2
adb shell am start -n $APP/com.ryanheise.audioservice.AudioServiceActivity > "$DIR/start.log" 2>&1
say "  start=$(grep -E 'Status|TotalTime' "$DIR/start.log" | tr '\n' ' ')"
sleep 18
a=0
while [ $a -lt 4 ]; do
  dump h0 || true
  if python3 ci/ui.py has "$DIR/h0.xml" "الفاتحة" >/dev/null 2>&1; then say "  app_tree_ok_attempt=$a"; break; fi
  adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1; sleep 2
  adb shell am start -n $APP/com.ryanheise.audioservice.AudioServiceActivity >/dev/null 2>&1
  sleep 10; a=$((a+1))
done

say "== فتح الفاتحة وتشغيل =="
ROW="$(ui center "$DIR/h0.xml" "الفاتحة" 2>/dev/null)"; [ -z "$ROW" ] && ROW="585 1450"
say "  row_coord=$ROW"
set -- $ROW; adb shell input tap "$1" "$2" >/dev/null 2>&1
sleep 10
dump s1 || true
say "  pause_btn_coord=$(ui centerx "$DIR/s1.xml" "إيقاف مؤقت" 2>/dev/null)"
if [ -z "$(ui centerx "$DIR/s1.xml" "إيقاف مؤقت" 2>/dev/null)" ]; then
  say "  play_btn_coord=$(tapx "$DIR/s1.xml" "تشغيل")"
  sleep 9
  dump s2 || true
  say "  after_play_pause_btn=$(ui centerx "$DIR/s2.xml" "إيقاف مؤقت" 2>/dev/null)"
  S="$DIR/s2.xml"
else
  S="$DIR/s1.xml"
fi
say "  media_session=$(adb shell dumpsys media_session 2>/dev/null | grep -m3 -iE 'tarteel|state=PlaybackState' | tr -d '\r' | cut -c1-200 | tr '\n' ' ')"

say "== (١) والحالة شغّالة =="
notif > "$DIR/n1.txt"
say "  records_tarteel=$(grep -c 'pkg=com.tarteel.app' "$DIR/n1.txt")"
say "  actions_lines=$(grep -c 'actions=' "$DIR/n1.txt")"
block | sed 's/^/    /'
say "  --- actions (شغّال) ---"
say "    $(notif | grep -m1 -A40 "pkg=com.tarteel.app" | grep -oE 'actions=\[[^]]*\]' | tr '\n' ' ' | cut -c1-900)"

say "== (٢) إيقاف مؤقت من داخل التطبيق =="
PAUSE="$(ui centerx "$S" "إيقاف مؤقت" 2>/dev/null)"
say "  pause_coord=${PAUSE:-none}"
if [ -n "$PAUSE" ]; then set -- $PAUSE; adb shell input tap "$1" "$2" >/dev/null 2>&1; fi
sleep 4
dump p1 || true
say "  after_pause_play_btn=$(ui centerx "$DIR/p1.xml" "تشغيل" 2>/dev/null)"
notif > "$DIR/n2.txt"
say "  records_tarteel=$(grep -c 'pkg=com.tarteel.app' "$DIR/n2.txt")"
say "  actions_lines=$(grep -c 'actions=' "$DIR/n2.txt")"
notif | grep -m1 -A40 "pkg=com.tarteel.app" | cut -c1-220 | while IFS= read -r l; do say "    $l"; done
say "  --- actions (موقوف) ---"
say "    $(adb shell dumpsys notification --noredact 2>/dev/null | grep -m1 -A40 "pkg=com.tarteel.app" | grep -oE 'actions=\[[^]]*\]' | tr '\n' ' ' | cut -c1-900)"
say "  media_session_paused=$(adb shell dumpsys media_session 2>/dev/null | grep -m3 -iE 'tarteel|state=PlaybackState' | tr -d '\r' | cut -c1-200 | tr '\n' ' ')"

say "== (٣) كل سطور tarteel في الـdump (أول ٦٠) =="
notif | grep -n "tarteel" | head -60 | cut -c1-200 | sed 's/^/    /'

say "== لقطة الشريط المنسدل (مصغّرة) =="
adb shell cmd statusbar expand-notifications >/dev/null 2>&1
sleep 2
adb shell wm size 540x1200 >/dev/null 2>&1
sleep 2
adb exec-out screencap -p > "$DIR/shade.png" 2>/dev/null
SZS="$(stat -c%s "$DIR/shade.png" 2>/dev/null)"
say "  shade.png=$SZS"
adb shell wm size reset >/dev/null 2>&1
adb shell cmd statusbar collapse >/dev/null 2>&1
if [ "${SZS:-0}" -gt 0 ] && [ "${SZS:-0}" -lt 300000 ]; then
  say "  base64_shade_begin"
  base64 -w0 "$DIR/shade.png" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  echo >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  say "  base64_shade_end"
else
  say "  base64_shade=skip size=${SZS:-0}"
fi

say "== النتيجة =="
say "  playing_records=$(grep -c 'pkg=com.tarteel.app' "$DIR/n1.txt") paused_records=$(grep -c 'pkg=com.tarteel.app' "$DIR/n2.txt")"
echo "## playing_records: $(grep -c 'pkg=com.tarteel.app' "$DIR/n1.txt")" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
echo "## paused_records: $(grep -c 'pkg=com.tarteel.app' "$DIR/n2.txt")" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
exit 0
