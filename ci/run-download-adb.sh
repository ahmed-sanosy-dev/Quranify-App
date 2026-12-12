#!/usr/bin/env bash
# هل الإشعار بيطلع فعلًا؟ صلاحيات + قناة + ألارم + تغيير ساعة الجهاز قبل الأذان.
set -u
APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"; APK="${APK_PATH:-}"; DIR="$OUT/notif2"; mkdir -p "$DIR"
say() { echo "$@"; echo "$@" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
ui() { local c="$1"; local f="$2"; shift 2; python3 ci/ui.py "$c" "$f" "$@"; }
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
L() { say "    $1"; }

say "== تثبيت من غير -g (زي المستخدم) =="
adb wait-for-device
adb uninstall $APP >/dev/null 2>&1
adb install -r -d "$APK" > "$DIR/install.log" 2>&1 || { tail -5 "$DIR/install.log"; exit 1; }
adb shell pm clear $APP >/dev/null 2>&1
say "  api=$(adb shell getprop ro.build.version.sdk | tr -d '\r')"
say "  POST_NOTIFICATION_default=$(adb shell appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
say "  perms:"
adb shell dumpsys package $APP 2>/dev/null | grep -Ei "POST_NOTIFICATION|EXACT_ALARM|BOOT_COMPLETED|WAKE_LOCK|SCHEDULE_EXACT" | tr -d '\r' | head -12 | while IFS= read -r l; do L "$l"; done

say "== (١) الإذن مقفول: البانر بيظهر؟ =="
adb shell cmd appops set $APP POST_NOTIFICATION ignore >/dev/null 2>&1
say "  appops_after_ignore=$(adb shell cmd appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"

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
say "  after_launch_post_notification=$(adb shell appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
say "  --- descs الشاشة الرئيسية (الإذن مقفول) ---"
python3 ci/ui.py descs "$DIR/h0.xml" 2>/dev/null | head -25 | while IFS= read -r l; do L "      $l"; done
say "  banner_keyword_hits=$(python3 ci/ui.py descs "$DIR/h0.xml" 2>/dev/null | grep -cE 'إشعار|الإشعارات|تنبيه')"
adb exec-out screencap -p > "$DIR/banner_blocked.png" 2>/dev/null
say "  shot_banner_blocked=$(stat -c%s "$DIR/banner_blocked.png" 2>/dev/null)"

say "== (٢) الإذن مفتوح: البانر بيختفي؟ =="
adb shell cmd appops set $APP POST_NOTIFICATION allow >/dev/null 2>&1
say "  appops_after_allow=$(adb shell cmd appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 3
adb shell am start -n $APP/com.ryanheise.audioservice.AudioServiceActivity >/dev/null 2>&1
sleep 10
dump h0b || true
say "  banner_keyword_hits_after_allow=$(python3 ci/ui.py descs "$DIR/h0b.xml" 2>/dev/null | grep -cE 'إشعار|الإشعارات|تنبيه')"
say "  --- descs (الإذن مفتوح) ---"
python3 ci/ui.py descs "$DIR/h0b.xml" 2>/dev/null | head -25 | while IFS= read -r l; do L "      $l"; done

say "== التطبيق يقدر ينشر إشعار؟ (ميديا) =="
R="$(ui center "$DIR/h0.xml" "الفاتحة" 2>/dev/null)"; [ -z "$R" ] && R="585 1450"
set -- $R; adb shell input tap "$1" "$2" >/dev/null 2>&1
sleep 10
dump s1 || true
[ -z "$(ui centerx "$DIR/s1.xml" "إيقاف مؤقت" 2>/dev/null)" ] && { say "  play=$(tapx "$DIR/s1.xml" "تشغيل")"; sleep 8; }
say "  media_rec=$(adb shell dumpsys notification --noredact 2>/dev/null | grep -c 'pkg=com.tarteel.app')"
say "  channels_after_media:"
adb shell dumpsys notification --noredact 2>/dev/null | grep -E "NotificationChannel\{mId='(tarteel|com.mycompany)" | tr -d '\r' | cut -c1-160 | sort -u | head -8 | while IFS= read -r l; do L "$l"; done

say "== تفعيل أذان الفجر =="
adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 3
dump h1 || true
say "  settings_tab=$(tapx "$DIR/h1.xml" "الإعدادات")"
sleep 7
dump st || true
n=0
while [ $n -lt 8 ]; do
  if python3 ci/ui.py has "$DIR/st.xml" "مواقيت الصلاة" >/dev/null 2>&1; then break; fi
  adb shell input swipe 540 1700 540 600 300 >/dev/null 2>&1; sleep 1; n=$((n+1))
  dump st || true
done
say "  open_prayer=$(tapn "$DIR/st.xml" "مواقيت الصلاة")"
sleep 8
dump pt || true
say "  adhan=$(tapn "$DIR/pt.xml" "أذان الفجر")"
sleep 4
say "  post_notification_after_adhan=$(adb shell appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
say "== ألارمات =="
adb shell dumpsys alarm 2>/dev/null | grep -A2 "com.tarteel.app" | grep -E "RTC_WAKEUP|origWhen" | head -8 | tr -d '\r' | cut -c1-120 | while IFS= read -r l; do L "$l"; done
NEXT_MS="$(adb shell dumpsys alarm 2>/dev/null | grep -A2 "com.tarteel.app" | grep -oE "origWhen [0-9]+" | head -1 | awk '{print $2}')"
say "  first_alarm_ms=$NEXT_MS"

say "== تقديم ساعة الجهاز دقيقة قبل أول ألارم =="
if [ -n "$NEXT_MS" ]; then
  TGT=$(( (NEXT_MS/1000) - 60 ))
  HUMAN="$(date -u -d "@$TGT" +%Y%m%d.%H%M%S)"
  say "  target_device_time=$HUMAN (UTC)"
  adb root >/dev/null 2>&1; sleep 2
  adb shell "date $HUMAN" > "$DIR/date.log" 2>&1
  say "  date_set=$(cat "$DIR/date.log" | tr -d '\r' | head -2 | tr '\n' ' ')"
  say "  now_device=$(adb shell date 2>/dev/null | tr -d '\r')"
  say "  post_notification_after_date=$(adb shell appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
  say "== استنى ١٢٠ ثانية =="
  sleep 120
  say "  rec_after_wait=$(adb shell dumpsys notification --noredact 2>/dev/null | grep -c 'pkg=com.tarteel.app')"
  say "  notif_titles_after_wait:"
  adb shell dumpsys notification --noredact 2>/dev/null | grep -E "android.title" | tr -d '\r' | cut -c1-90 | sort -u | head -8 | while IFS= read -r l; do L "$l"; done
  say "  notif_importance:"
  adb shell dumpsys notification --noredact 2>/dev/null | grep -m1 -A40 "pkg=com.tarteel.app" | grep -E "importance=|channel=|flags=" | tr -d '\r' | cut -c1-140 | head -6 | while IFS= read -r l; do L "$l"; done
  say "  logcat_tarteel_notif:"
  adb logcat -d 2>/dev/null | grep -iE "tarteel.*(notif|adhan|alarm)" | tail -12 | cut -c1-180 | while IFS= read -r l; do L "$l"; done
  say "  alarms_now=$(adb shell dumpsys alarm 2>/dev/null | grep -c 'com.tarteel.app')"
else
  say "  first_alarm_ms=missing — مفيش ألارم مجدول"
fi

say "== النتيجة =="
echo "## post_notification: $(adb shell appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
exit 0
