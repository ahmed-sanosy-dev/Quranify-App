#!/usr/bin/env bash
# إشعار المشغّل: أزراره مطوي/مفتوح + قنوات + ألارمات + لقطة مفتوحة (base64).
set -u
APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"; APK="${APK_PATH:-}"; DIR="$OUT/notify"; mkdir -p "$DIR"
say() { echo "$@"; echo "$@" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
ui() { local c="$1"; local f="$2"; shift 2; python3 ci/ui.py "$c" "$f" "$@"; }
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
btns() { grep -oE 'text="(Previous|Pause|Play|Next)"|content-desc="(Previous|Pause|Play|Next)"' "$1" 2>/dev/null | sort -u | tr '\n' ' '; }

say "== تحضير =="
adb wait-for-device
adb install -r -g -d "$APK" > "$DIR/install.log" 2>&1 || { tail -10 "$DIR/install.log"; exit 1; }
adb shell pm clear $APP >/dev/null 2>&1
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
sleep 12
dump s1 || true
say "  pause_btn=$(ui centerx "$DIR/s1.xml" "إيقاف مؤقت" 2>/dev/null)"

say "== قنوات الإشعارات =="
adb shell dumpsys notification --noredact 2>/dev/null > "$DIR/n1.txt"
say "  notif_bytes=$(stat -c%s "$DIR/n1.txt")"
say "  channels_in_dump:"
grep -oE "channel=\{[^}]*\}" "$DIR/n1.txt" | sort -u | head -12 | while IFS= read -r l; do say "    $l"; done
say "  notification_channels_tarteel:"
grep -E "NotificationChannel|mChannelId|mId=" "$DIR/n1.txt" | grep -i "tarteel\|myapp" | sort -u | head -15 | cut -c1-200 | while IFS= read -r l; do say "    $l"; done
say "  cmd_list_channels:"
adb shell cmd notification list_channels $APP 2>&1 | head -15 | cut -c1-200 | while IFS= read -r l; do say "    $l"; done

say "== ألارمات مجدولة =="
adb shell dumpsys alarm 2>/dev/null | grep -i -A3 "tarteel" | head -25 | cut -c1-200 | while IFS= read -r l; do say "    $l"; done

say "== الإشعار مطوي =="
adb shell cmd statusbar expand-notifications >/dev/null 2>&1
sleep 3
dump shc || true
say "  --- descs (مطوي) ---"
ui descs "$DIR/shc.xml" 2>/dev/null | head -30 | while IFS= read -r l; do say "    $l"; done
say "  compact_buttons=$(btns "$DIR/shc.xml")"
adb exec-out screencap -p > "$DIR/compact.png" 2>/dev/null
say "  compact.png=$(stat -c%s "$DIR/compact.png" 2>/dev/null)"

say "== الإشعار مفتوح =="
adb shell input swipe 540 420 540 1100 400 >/dev/null 2>&1
sleep 3
dump she || true
say "  --- descs (مفتوح) ---"
ui descs "$DIR/she.xml" 2>/dev/null | head -30 | while IFS= read -r l; do say "    $l"; done
say "  expanded_buttons=$(btns "$DIR/she.xml")"
adb exec-out screencap -p > "$DIR/expanded.png" 2>/dev/null
SZE="$(stat -c%s "$DIR/expanded.png" 2>/dev/null)"
say "  expanded.png=$SZE"
adb shell cmd statusbar collapse >/dev/null 2>&1
sleep 2
if [ "${SZE:-0}" -gt 0 ] && [ "${SZE:-0}" -lt 600000 ]; then
  say "  base64_expanded_begin"
  base64 -w0 "$DIR/expanded.png" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  echo >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  say "  base64_expanded_end"
else
  say "  base64_expanded=skip size=${SZE:-0}"
fi

say "== الويدجت =="
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 3
adb shell input swipe 540 1900 540 600 300 >/dev/null 2>&1
sleep 3
dump dr || true
ui descs "$DIR/dr.xml" 2>/dev/null | head -12 | while IFS= read -r l; do say "    $l"; done
ICON="$(ui center "$DIR/dr.xml" "Quran" 2>/dev/null)"
[ -z "$ICON" ] && ICON="$(ui center "$DIR/dr.xml" "tarteel" 2>/dev/null)"
say "  app_icon_coord=${ICON:-none}"
if [ -n "$ICON" ]; then
  set -- $ICON
  adb shell input swipe "$1" "$2" "$1" "$2" 900 >/dev/null 2>&1
  sleep 3
  dump wp || true
  ui descs "$DIR/wp.xml" 2>/dev/null | head -15 | while IFS= read -r l; do say "    $l"; done
  say "  widgets_entry=$(ui centerx "$DIR/wp.xml" "Widgets" 2>/dev/null)"
fi
say "== النتيجة =="
echo "## done" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
exit 0
