#!/usr/bin/env bash
# «التالي» والإشعار والتشغيل موقوف: هل التشغيل يبدأ فعلًا؟
set -u
APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"; APK="${APK_PATH:-}"; DIR="$OUT/next"; mkdir -p "$DIR"
say() { echo "$@"; echo "$@" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
ui() { local c="$1"; local f="$2"; shift 2; python3 ci/ui.py "$c" "$f" "$@"; }
has() { ui has "$1" "$2" >/dev/null 2>&1 && echo yes || echo no; }
tapx() { local f="$1" n="$2" c; c="$(ui centerx "$f" "$n" 2>/dev/null)"; if [ -n "$c" ]; then set -- $c; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; else echo none; fi; }
dump() {
  local n="$1" a=0 sz
  while [ $a -lt 4 ]; do
    adb shell rm -f /sdcard/w.xml >/dev/null 2>&1
    adb shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
    sz="$(adb shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
    if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
      adb shell cat /sdcard/w.xml > "$DIR/$n.xml" 2>/dev/null; say "  dump_$n=ok bytes=$sz"; return 0
    fi
    adb shell am force-stop com.android.uiautomator >/dev/null 2>&1; sleep 3; a=$((a+1))
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$n.xml"; say "  dump_$n=FAIL"; return 1
}
ms() { adb shell dumpsys media_session 2>/dev/null | grep -m2 -E "state=PlaybackState|metadata:" | tr -d '\r' | cut -c1-260; }
title() { adb shell dumpsys notification --noredact 2>/dev/null | grep -m1 -A12 "pkg=com.tarteel.app" | grep -E "android.title|android.text" | tr -d '\r' | cut -c1-160; }

say "== تحضير =="
adb wait-for-device
adb install -r -g -d "$APK" > "$DIR/install.log" 2>&1 || { tail -10 "$DIR/install.log"; exit 1; }
adb shell pm clear $APP >/dev/null 2>&1
adb shell pm grant $APP android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
adb shell input keyevent KEYCODE_MENU >/dev/null 2>&1
sleep 2
adb shell am start -n $APP/com.ryanheise.audioservice.AudioServiceActivity >/dev/null 2>&1
sleep 18
a=0
while [ $a -lt 4 ]; do
  dump h0 || true
  if python3 ci/ui.py has "$DIR/h0.xml" "الفاتحة" >/dev/null 2>&1; then say "  app_tree_ok_attempt=$a"; break; fi
  adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1; sleep 2
  adb shell am start -n $APP/com.ryanheise.audioservice.AudioServiceActivity >/dev/null 2>&1
  sleep 10; a=$((a+1))
done

say "== تشغيل الفاتحة =="
ROW="$(ui center "$DIR/h0.xml" "الفاتحة" 2>/dev/null)"; [ -z "$ROW" ] && ROW="585 1450"
say "  row_coord=$ROW"
set -- $ROW; adb shell input tap "$1" "$2" >/dev/null 2>&1
sleep 10
dump s1 || true
P="$(ui centerx "$DIR/s1.xml" "إيقاف مؤقت" 2>/dev/null)"
if [ -z "$P" ]; then say "  start_play=$(tapx "$DIR/s1.xml" "تشغيل")"; sleep 8; fi
say "  STATE_PLAYING:"
ms | while IFS= read -r l; do say "    $l"; done
say "  TITLE_PLAYING: $(title)"

say "== إيقاف من داخل التطبيق =="
dump s2 || true
P2="$(ui centerx "$DIR/s2.xml" "إيقاف مؤقت" 2>/dev/null)"
say "  pause_coord=${P2:-none}"
[ -n "$P2" ] && { set -- $P2; adb shell input tap "$1" "$2" >/dev/null 2>&1; }
sleep 4
say "  STATE_PAUSED:"
ms | while IFS= read -r l; do say "    $l"; done
say "  TITLE_PAUSED: $(title)"
dump s3 || true
say "  play_btn_after_pause=$(ui centerx "$DIR/s3.xml" "تشغيل" 2>/dev/null)"

say "== «التالي» بأمر media_session (مش بلمسة) =="
adb shell cmd media_session dispatch next >/dev/null 2>&1
say "  dispatched=next"
sleep 2
say "  STATE_AFTER_DISPATCH_t+2:"
ms | while IFS= read -r l; do say "    $l"; done
sleep 6
say "  STATE_AFTER_DISPATCH_t+8:"
ms | while IFS= read -r l; do say "    $l"; done

say "== «التالي» من الإشعار (لمسة) =="
adb shell cmd statusbar expand-notifications >/dev/null 2>&1
sleep 3
adb shell input swipe 540 420 540 1100 400 >/dev/null 2>&1
sleep 3
dump sh2 || true
N="$(ui centerx "$DIR/sh2.xml" "Next track" 2>/dev/null)"
say "  next_coord=${N:-none}"
if [ -n "$N" ]; then
  set -- $N
  say "  notif_block_before:"
  adb shell dumpsys notification --noredact 2>/dev/null | grep -m1 -A30 "pkg=com.tarteel.app" | grep -E "android.title|android.text" | tr -d '\r' | cut -c1-140 | while IFS= read -r l; do say "    $l"; done
  adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 3
  say "  STATE_AFTER_TAP_t+3:"
  ms | while IFS= read -r l; do say "    $l"; done
  say "  notif_block_after:"
  adb shell dumpsys notification --noredact 2>/dev/null | grep -m1 -A30 "pkg=com.tarteel.app" | grep -E "android.title|android.text" | tr -d '\r' | cut -c1-140 | while IFS= read -r l; do say "    $l"; done
  sleep 6
  say "  STATE_AFTER_TAP_t+9:"
  ms | while IFS= read -r l; do say "    $l"; done
fi
adb shell cmd statusbar collapse >/dev/null 2>&1

say "== الخلاصة =="
echo "## after_next: $(ms | head -1)" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
exit 0
