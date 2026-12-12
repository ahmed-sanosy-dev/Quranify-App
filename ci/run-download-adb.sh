#!/usr/bin/env bash
# test5: كل زر في الإشعار وهو واقف — حالة media_session قبل/بعد بأرقام.
set -u
APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"; APK="${APK_PATH:-}"; DIR="$OUT/next5"; mkdir -p "$DIR"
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
      adb shell cat /sdcard/w.xml > "$DIR/$n.xml" 2>/dev/null; say "  dump_$n=ok bytes=$sz"; return 0
    fi
    adb shell am force-stop com.android.uiautomator >/dev/null 2>&1; sleep 3; a=$((a+1))
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$n.xml"; say "  dump_$n=FAIL"; return 1
}
st() { adb shell dumpsys media_session 2>/dev/null | grep -m1 "state=PlaybackState" | tr -d '\r' | sed 's/.*state=PlaybackState/PlaybackState/' | cut -c1-120; }
ti() { adb shell dumpsys notification --noredact 2>/dev/null | grep -m1 -A40 "pkg=com.tarteel.app" | grep -E "android.title|android.text" | tr -d '\r' | cut -c1-120 | tr '\n' ' '; }
rec() { adb shell dumpsys notification --noredact 2>/dev/null | grep -c "pkg=com.tarteel.app"; }
show() { say "    $1 | $(st) | $(ti) | rec=$(rec)"; }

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
ROW="$(ui center "$DIR/h0.xml" "الفاتحة" 2>/dev/null)"; [ -z "$ROW" ] && ROW="585 1450"
say "  row_coord=$ROW"
set -- $ROW; adb shell input tap "$1" "$2" >/dev/null 2>&1
sleep 10
dump s1 || true
[ -z "$(ui centerx "$DIR/s1.xml" "إيقاف مؤقت" 2>/dev/null)" ] && { say "  start=$(tapx "$DIR/s1.xml" "تشغيل")"; sleep 8; }
show "PLAYING"
say "== طابور الجلسة =="
adb shell dumpsys media_session 2>/dev/null | sed -n '/com.tarteel.app\/media-session/,/^ *$/p' | head -45 | tr -d '\r' | cut -c1-200 | while IFS= read -r l; do say "    $l"; done
say "  queue_items=$(adb shell dumpsys media_session 2>/dev/null | grep -c 'QueueItem')"

say "== (٣) التالي وهو شغّال (dispatch next) =="
adb shell cmd media_session dispatch next >/dev/null 2>&1
sleep 3; show "NEXT_WHILE_PLAYING_t+3"
sleep 5; show "NEXT_WHILE_PLAYING_t+8"
say "  back_prev=$(adb shell cmd media_session dispatch previous >/dev/null 2>&1; sleep 3; st)"
sleep 2; show "AFTER_PREV"

say "== إيقاف من جوه التطبيق =="
dump s2 || true
P2="$(ui centerx "$DIR/s2.xml" "إيقاف مؤقت" 2>/dev/null)"
say "  pause_coord=${P2:-none}"
[ -n "$P2" ] && { set -- $P2; adb shell input tap "$1" "$2" >/dev/null 2>&1; }
sleep 4
show "PAUSED"
say "  notif_records_after_pause=$(rec)   (0 = الإشعار اختفى)"

say "== dispatch next =="
adb shell cmd media_session dispatch next >/dev/null 2>&1
sleep 2; show "NEXT_t+2"
sleep 6; show "NEXT_t+8"

say "== dispatch previous =="
adb shell cmd media_session dispatch previous >/dev/null 2>&1
sleep 2; show "PREV_t+2"
sleep 6; show "PREV_t+8"

say "== dispatch play_pause (وهو واقف) =="
adb shell cmd media_session dispatch play_pause >/dev/null 2>&1
sleep 3; show "PLAYPAUSE_t+3"
sleep 5; show "PLAYPAUSE_t+8"
say "== dispatch play =="
adb shell cmd media_session dispatch play >/dev/null 2>&1
sleep 3; show "PLAY_t+3"
sleep 5; show "PLAY_t+8"

say "== أزرار الإشعار (لمس) =="
adb shell cmd statusbar expand-notifications >/dev/null 2>&1
sleep 3
adb shell input swipe 540 420 540 1100 400 >/dev/null 2>&1
sleep 3
dump sh || true
say "  shade_bytes=$(stat -c%s "$DIR/sh.xml" 2>/dev/null)"
say "  buttons_in_shade=$(grep -oE 'content-desc="(Previous track|Next track|Pause|Play|Stop)"' "$DIR/sh.xml" 2>/dev/null | sort -u | tr '\n' ' ')"
# لو شغّال دلوقتي: نوقف الأول عشان نختبر الأزرار وهو واقف
PB="$(ui centerx "$DIR/sh.xml" "Pause" 2>/dev/null)"
if [ -n "$PB" ]; then set -- $PB; adb shell input tap "$1" "$2" >/dev/null 2>&1; sleep 3; show "PAUSED_again_by_shade"; fi
for B in "Previous track" "Next track"; do
  adb shell cmd statusbar expand-notifications >/dev/null 2>&1
  sleep 2
  dump "b_$(echo $B | tr ' ' '_')" || true
  C="$(ui centerx "$DIR/b_$(echo $B | tr ' ' '_').xml" "$B" 2>/dev/null)"
  say "  coord_$B=${C:-none}"
  if [ -n "$C" ]; then
    set -- $C; adb shell input tap "$1" "$2" >/dev/null 2>&1
    sleep 3; show "TAP_$B"
    adb shell cmd statusbar collapse >/dev/null 2>&1
    sleep 1
  fi
done
say "== النتيجة =="
echo "## final: $(st)" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
exit 0
