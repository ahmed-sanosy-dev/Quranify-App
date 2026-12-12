#!/usr/bin/env bash
# حدود الأزرار: سورة ١ (مفيش السابق) · سورة ٢ (ضابط) · سورة ١١٤ (مفيش التالي)
set -u
APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"; APK="${APK_PATH:-}"; DIR="$OUT/bounds"; mkdir -p "$DIR"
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
ti() { adb shell dumpsys notification --noredact 2>/dev/null | grep -m1 -A40 "pkg=com.tarteel.app" | grep -E "android.title" | tr -d '\r' | cut -c1-80 | tr '\n' ' '; }
st() { adb shell dumpsys media_session 2>/dev/null | grep -m1 "state=PlaybackState" | tr -d '\r' | sed 's/.*state=PlaybackState/PlaybackState/' | cut -c1-60; }
btns() { grep -oE 'content-desc="(Previous track|Next track|Pause|Play|Stop)"' "$1" 2>/dev/null | sed 's/content-desc=//' | sort -u | tr '\n' ' '; }
shade() { adb shell cmd statusbar expand-notifications >/dev/null 2>&1; sleep 2; adb shell input swipe 540 420 540 1100 400 >/dev/null 2>&1; sleep 2; }
probe() { # $1 = tag ; يقيس الأزرار ويطبع العنوان والحالة
  shade
  dump "sh_$1" || true
  say "  [$1] title=$(ti) state=$(st)"
  say "  [$1] buttons=$(btns "$DIR/sh_$1.xml")"
}
back_list() { adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 3; }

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

say "== (١) سورة الفاتحة =="
R1="$(ui center "$DIR/h0.xml" "الفاتحة" 2>/dev/null)"; [ -z "$R1" ] && R1="585 1450"
say "  row1=$R1"
set -- $R1; adb shell input tap "$1" "$2" >/dev/null 2>&1
sleep 9
dump p1 || true
[ -z "$(ui centerx "$DIR/p1.xml" "إيقاف مؤقت" 2>/dev/null)" ] && { say "  start1=$(tapx "$DIR/p1.xml" "تشغيل")"; sleep 7; }
probe s1
T1="$(ti)"
case "$T1" in *Al-Fatihah*) say "  title_ok_surah1=yes";; *) say "  title_ok_surah1=NO — القياس باطل";; esac
P="$(ui centerx "$DIR/sh_s1.xml" "Previous track" 2>/dev/null)"
say "  prev_on_surah1=${P:-none}"
if [ -n "$P" ]; then
  set -- $P; adb shell input tap "$1" "$2" >/dev/null 2>&1
  adb shell cmd statusbar collapse >/dev/null 2>&1
  sleep 4
  say "  after_tap_prev: title=$(ti) state=$(st)"
fi
adb shell cmd statusbar collapse >/dev/null 2>&1
sleep 2

say "== (٤) سورة البقرة (ضابط) =="
back_list
dump l2 || true
R2="$(ui center "$DIR/l2.xml" "البقرة" 2>/dev/null)"
say "  row2=${R2:-none}"
if [ -n "$R2" ]; then
  set -- $R2; adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 9
  dump p2 || true
  [ -z "$(ui centerx "$DIR/p2.xml" "إيقاف مؤقت" 2>/dev/null)" ] && { say "  start2=$(tapx "$DIR/p2.xml" "تشغيل")"; sleep 6; }
  probe s2
  adb shell cmd statusbar collapse >/dev/null 2>&1
  sleep 2
  back_list
fi

say "== (٢) سورة الناس (١١٤) =="
dump l3 || true
i=0
while [ $i -lt 22 ]; do
  adb shell input swipe 540 1800 540 500 200 >/dev/null 2>&1
  sleep 1; i=$((i+1))
done
sleep 2
dump l4 || true
say "  nas_visible=$(python3 ci/ui.py has "$DIR/l4.xml" "الناس" >/dev/null 2>&1 && echo yes || echo no)"
R4="$(ui center "$DIR/l4.xml" "الناس" 2>/dev/null)"
say "  row114=${R4:-none}"
if [ -n "$R4" ]; then
  set -- $R4; adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 9
  dump p4 || true
  [ -z "$(ui centerx "$DIR/p4.xml" "إيقاف مؤقت" 2>/dev/null)" ] && { say "  start114=$(tapx "$DIR/p4.xml" "تشغيل")"; sleep 6; }
  probe s114
  T4="$(ti)"
  case "$T4" in *"An-Nas"*|*"الناس"*) say "  title_ok_114=yes";; *) say "  title_ok_114=NO — القياس باطل";; esac
  N="$(ui centerx "$DIR/sh_s114.xml" "Next track" 2>/dev/null)"
  say "  next_on_114=${N:-none}"
  if [ -n "$N" ]; then
    set -- $N; adb shell input tap "$1" "$2" >/dev/null 2>&1
    adb shell cmd statusbar collapse >/dev/null 2>&1
    sleep 4
    say "  after_tap_next: title=$(ti) state=$(st)"
  fi
fi
say "== النتيجة =="
echo "## surah1: $(btns "$DIR/sh_s1.xml") | surah2: $(btns "$DIR/sh_s2.xml") | surah114: $(btns "$DIR/sh_s114.xml")" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
exit 0
