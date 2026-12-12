#!/usr/bin/env bash
# تفعيل أذان الفجر من مواقيت الصلاة، ثم: قناة الإشعار + الألارمات المجدولة.
set -u
APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"; APK="${APK_PATH:-}"; DIR="$OUT/adhan"; mkdir -p "$DIR"
say() { echo "$@"; echo "$@" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
ui() { local c="$1"; local f="$2"; shift 2; python3 ci/ui.py "$c" "$f" "$@"; }
has() { ui has "$1" "$2" >/dev/null 2>&1 && echo yes || echo no; }
tapx() { local f="$1" n="$2" c; c="$(ui centerx "$f" "$n" 2>/dev/null)"; if [ -n "$c" ]; then set -- $c; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; else echo none; fi; }
tapn() { local f="$1" n="$2" c; c="$(ui center "$f" "$n" 2>/dev/null)"; if [ -n "$c" ]; then set -- $c; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; else echo none; fi; }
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
descs() { ui descs "$DIR/$1.xml" 2>/dev/null | head -35 | while IFS= read -r l; do say "    $l"; done; }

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

say "== تبويب الإعدادات =="
say "  settings_tab=$(tapx "$DIR/h0.xml" "الإعدادات")"
sleep 8
dump st || true
say "  settings_ok=$(has "$DIR/st.xml" "الوضع الليلي")"
n=0
while [ $n -lt 8 ]; do
  if [ "$(has "$DIR/st.xml" "مواقيت الصلاة")" = yes ]; then break; fi
  adb shell input swipe 540 1700 540 600 300 >/dev/null 2>&1
  sleep 1; n=$((n+1))
  dump st || true
done
say "  prayer_entry_visible=$(has "$DIR/st.xml" "مواقيت الصلاة") scrolls=$n"
say "  open_prayer=$(tapn "$DIR/st.xml" "مواقيت الصلاة")"
sleep 8
dump pt || true
say "  prayer_screen=$(has "$DIR/pt.xml" "مواقيت الصلاة")"
say "  --- شاشة المواقيت ---"
descs pt

say "== تفعيل أذان الفجر =="
A="$(ui center "$DIR/pt.xml" "أذان الفجر" 2>/dev/null)"
[ -z "$A" ] && A="$(ui center "$DIR/pt.xml" "أذان" 2>/dev/null)"
say "  adhan_toggle_coord=${A:-none}"
if [ -n "$A" ]; then
  set -- $A; adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 5
  dump pt2 || true
  say "  --- بعد التفعيل ---"
  descs pt2
  P="$(ui centerx "$DIR/pt2.xml" "السماح" 2>/dev/null)"
  [ -z "$P" ] && P="$(ui centerx "$DIR/pt2.xml" "Allow" 2>/dev/null)"
  say "  permission_dialog_coord=${P:-none}"
  if [ -n "$P" ]; then set -- $P; adb shell input tap "$1" "$2" >/dev/null 2>&1; sleep 3; fi
fi
sleep 4

say "== قناة الإشعار (tarteel) =="
adb shell dumpsys notification --noredact 2>/dev/null | grep -i "tarteel" | sort -u | head -15 | cut -c1-220 | while IFS= read -r l; do say "    $l"; done
say "  channels_count=$(adb shell dumpsys notification --noredact 2>/dev/null | grep -c 'NotificationChannel')"

say "== ألارمات مجدولة (tarteel) =="
adb shell dumpsys alarm 2>/dev/null | grep -i "tarteel" | head -20 | cut -c1-220 | while IFS= read -r l; do say "    $l"; done
say "  alarm_count=$(adb shell dumpsys alarm 2>/dev/null | grep -ci 'tarteel')"

say "== النتيجة =="
echo "## alarms: $(adb shell dumpsys alarm 2>/dev/null | grep -ci 'tarteel')" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
exit 0
