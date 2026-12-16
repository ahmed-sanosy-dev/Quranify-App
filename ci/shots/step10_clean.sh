#!/usr/bin/env bash
# ١٠ب/١٠ج — قراءة نضيفة لإذن المنبّه الدقيق بعد ci/shots/run.sh على نفس الجهاز:
#   (ب) منع الإذن ثم am force-stop ثم إعادة تشغيل ثم شاشة المواقيت (كل المنبّهات تتقرا بعد السحب)
#   (ج) pm clear + منع الإذن + أول تشغيل (حالة مستخدم جديد) ثم نفس الشاشة
set +e
APP=com.tarteel.app
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
LOG="$DIR/say.log"
UX="$DIR/uix.py"; [ -f "$UX" ] || UX="ci/shots/ui.py"
say(){ printf '%s\n' "$1" >> "$LOG"; printf '%s\n' "$1"; }
shot(){ adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png bytes=$(stat -c%s "$DIR/$1.png" 2>/dev/null)"; }
dumpx(){
  local a=0 sz
  while [ $a -lt 3 ]; do
    adb shell rm -f /sdcard/w.xml >/dev/null 2>&1
    adb shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
    sz="$(adb shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
    if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
      adb shell cat /sdcard/w.xml > "$DIR/$1.xml" 2>/dev/null; say "  dump_$1=ok bytes=$sz"; return 0
    fi
    sleep 3; a=$((a+1))
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$1.xml"; say "  dump_$1=FAIL"; return 1
}
tapx(){
  local xy
  xy="$(python3 "$UX" tap "$DIR/$1.xml" "$2" "${3:-contains}" "${4:-top}" 2>/dev/null)"
  if [ -n "$xy" ] && [ "$xy" != "NONE" ]; then set -- $xy; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; else echo NONE; fi
}
alarms(){
  adb shell dumpsys alarm > "$DIR/$1.txt" 2>/dev/null
  grep -oE "Alarm\{[^}]*com\.tarteel\.app\}" "$DIR/$1.txt" 2>/dev/null | grep -oE "(origWhen|when) [0-9]{10,}" | awk '{print $2}' | sort -n | uniq | tr '\n' ' '
}
open_times(){
  adb shell monkey -p "$APP" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  sleep 12
  local a=0 t
  while [ $a -lt 4 ]; do
    dumpx dlg
    if [ "$(python3 "$UX" has "$DIR/dlg.xml" "انتظار" contains 2>/dev/null)" = "YES" ]; then
      say "  anr_tap=$(tapx dlg "انتظار" contains top)"; sleep 3; a=$((a+1)); continue
    fi
    if [ "$(python3 "$UX" has "$DIR/dlg.xml" "السماح" contains 2>/dev/null)" = "YES" ] || [ "$(python3 "$UX" has "$DIR/dlg.xml" "Allow" exact 2>/dev/null)" = "YES" ]; then
      t="$(tapx dlg "السماح" contains top)"; [ "$t" = "NONE" ] && t="$(tapx dlg "Allow" exact top)"
      say "  perm_dialog_tap=$t"; sleep 3; a=$((a+1)); continue
    fi
    break
  done
  dumpx nav
  # شيتات (تغيير الموقع / وقت الصلاة) بتغطي شريط التنقّل — نقفلها قبل أي دوسة
  local k=0
  while [ $k -lt 4 ]; do
    if [ "$(python3 "$UX" has "$DIR/nav.xml" "تغيير الموقع" contains 2>/dev/null)" = "YES" ]; then
      adb shell input keyevent 4 >/dev/null 2>&1; say "  location_sheet_closed=1"; sleep 2
    elif [ "$(python3 "$UX" has "$DIR/nav.xml" "وقت العصر" contains 2>/dev/null)" = "YES" ] || [ "$(python3 "$UX" has "$DIR/nav.xml" "وقت الظهر" contains 2>/dev/null)" = "YES" ]; then
      adb shell input keyevent 4 >/dev/null 2>&1; say "  time_sheet_closed=1"; sleep 2
    elif [ "$(python3 "$UX" has "$DIR/nav.xml" "الإعدادات" contains 2>/dev/null)" = "YES" ]; then
      break
    else
      adb shell monkey -p "$APP" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; say "  relaunch_app=1"; sleep 8
    fi
    dumpx nav; k=$((k+1))
  done
  t="$(tapx nav "الإعدادات" exact top)"
  [ "$t" = "NONE" ] && t="$(tapx nav "الإعدادات" contains top)"
  say "  settings_tab_tap=$t"
  if [ "$t" = "NONE" ]; then adb shell input tap 900 2280 >/dev/null 2>&1; say "  settings_tab_tap=coord_900_2280"; fi
  sleep 6
  dumpx sc
  # لو فتحنا شيت بالغلط (وقت العصر/الظهر...) نقفله قبل أي قياس
  if [ "$(python3 "$UX" has "$DIR/sc.xml" "وقت" contains 2>/dev/null)" = "YES" ] && [ "$(python3 "$UX" has "$DIR/sc.xml" "مواقيت الصلاة" contains 2>/dev/null)" != "YES" ]; then
    adb shell input keyevent 4 >/dev/null 2>&1; say "  sheet_closed=1"; sleep 2; dumpx sc
  fi
  t="$(tapx sc "مواقيت الصلاة" contains top)"
  say "  times_row_tap=$t"
  sleep 8
  dumpx sc2
  if [ "$(python3 "$UX" has "$DIR/sc2.xml" "وقت العصر" contains 2>/dev/null)" = "YES" ] || [ "$(python3 "$UX" has "$DIR/sc2.xml" "وقت الظهر" contains 2>/dev/null)" = "YES" ]; then
    adb shell input keyevent 4 >/dev/null 2>&1; say "  sheet_after_times_closed=1"; sleep 2
  fi
}
report(){
  local tag="$1" w
  dumpx "p_$tag"
  shot "prayer_times_$tag"
  say "  ${tag}_page_texts:"
  python3 "$UX" all "$DIR/p_$tag.xml" 2>/dev/null | grep -iE "إذن|منبّه|منبه|دقيق|لن يرن|فعّل|تمكين|منح|السماح" | head -8 | while IFS= read -r l; do say "    $l"; done
  say "  ${tag}_grant_candidates:"
  python3 "$UX" all "$DIR/p_$tag.xml" 2>/dev/null | grep -iE "السماح|منح|تمكين|إعدادات الإذن|افتح الإعدادات" | head -5 | while IFS= read -r l; do say "    $l"; done
  w="$(alarms "a_$tag")"
  say "  ${tag}_alarm_count=$(echo $w | wc -w) ${tag}_whens=$(echo $w | cut -c1-140)"
  say "  ${tag}_alarm_lines=$(grep -cE 'Alarm\{[^}]*com\.tarteel\.app\}' "$DIR/a_$tag.txt" 2>/dev/null)"
  local lg
  lg="$(adb logcat -d 2>/dev/null | grep -i 'exact alarms allowed' | tail -2 | tr '\n' '|' | cut -c1-200)"
  say "  ${tag}_exact_log=$lg"
  say "  ${tag}_tarteel_alarm_tags:"
  grep -E "tag=.*tarteel" "$DIR/a_$tag.txt" 2>/dev/null | sed 's/^ *//' | sort | uniq -c | head -6 | while IFS= read -r l; do say "    $l"; done
  say "  ${tag}_receivers adhan_alarm=$(grep -c 'AdhanAlarmReceiver' "$DIR/a_$tag.txt" 2>/dev/null) scheduled_notif=$(grep -c 'ScheduledNotificationReceiver' "$DIR/a_$tag.txt" 2>/dev/null)"
  say "  ${tag}_adhan_cancelled=$(grep -c 'Reason=alarm_cancelled' "$DIR/a_$tag.txt" 2>/dev/null) adhan_fire_lines=$(grep -c 'tarteel.app.adhan.FIRE' "$DIR/a_$tag.txt" 2>/dev/null)"
}
say "== ١٠ب · منع الإذن ثم force-stop وإعادة تشغيل =="
adb logcat -c >/dev/null 2>&1
adb shell cmd appops set $APP SCHEDULE_EXACT_ALARM deny >/dev/null 2>&1
adb shell am force-stop $APP >/dev/null 2>&1
sleep 3
say "  relaunch_appops=$(adb shell cmd appops get $APP SCHEDULE_EXACT_ALARM 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-70)"
open_times
report denied_relaunch
say "== ١٠ج · pm clear ثم منع ثم أول تشغيل =="
adb logcat -c >/dev/null 2>&1
adb shell pm clear $APP >/dev/null 2>&1
adb shell cmd appops set $APP SCHEDULE_EXACT_ALARM deny >/dev/null 2>&1
adb shell pm grant $APP android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
sleep 2
open_times
report denied_firstlaunch
say "== ١٠د · بعد المنح: إذن مسموح وقراءة تانية =="
adb logcat -c >/dev/null 2>&1
adb shell cmd appops set $APP SCHEDULE_EXACT_ALARM allow >/dev/null 2>&1
sleep 2
say "  granted_appops=$(adb shell cmd appops get $APP SCHEDULE_EXACT_ALARM 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-70)"
open_times
report granted_after_allow
say "== نهاية ١٠ب/١٠ج/١٠د =="
