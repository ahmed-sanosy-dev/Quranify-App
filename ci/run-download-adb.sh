#!/usr/bin/env bash
# سؤال واحد: زر التنزيل في الشريط العلوي بيتحول لـ«التنزيلات» بعد ما التنزيل يخلص؟
# مفيش بحث عن نص متوقع: بنطبع كل content-desc اللي y<300 قبل الضغط وبعده.
set -u
APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"; APK="${APK_PATH:-}"; DIR="$OUT/flip"; mkdir -p "$DIR"
say() { echo "$@"; echo "$@" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
ui() { local c="$1"; local f="$2"; shift 2; python3 ci/ui.py "$c" "$f" "$@"; }
has() { ui has "$1" "$2" >/dev/null 2>&1 && echo yes || echo no; }
tapx() { local f="$1" n="$2" c; c="$(ui centerx "$f" "$n" 2>/dev/null)"; if [ -n "$c" ]; then set -- $c; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; else echo none; fi; }

dump() {
  local n="$1" a=0 sz
  while [ $a -lt 5 ]; do
    adb shell rm -f /sdcard/w.xml >/dev/null 2>&1
    adb shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
    sz="$(adb shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
    if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
      adb shell cat /sdcard/w.xml > "$DIR/$n.xml" 2>/dev/null
      say "  dump_$n=ok bytes=$sz try=$a"
      return 0
    fi
    say "  dump_$n=FAIL try=$a — إعادة تشغيل uiautomator"
    adb shell am force-stop com.android.uiautomator >/dev/null 2>&1
    adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1
    sleep 4
    a=$((a+1))
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$n.xml"
  say "  dump_$n=FAIL نهائي — مفيش شجرة"
  return 1
}
toplist() { say "  --- content-desc في الشريط العلوي (y<300) من $1 ---"; ui top "$DIR/$1.xml" 300 2>/dev/null | sed 's/^/    /'; }

say "== تحضير =="
adb wait-for-device
adb install -r -g -d "$APK" > "$DIR/install.log" 2>&1 || { tail -10 "$DIR/install.log"; exit 1; }
adb shell pm clear $APP >/dev/null 2>&1
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
adb shell input keyevent KEYCODE_MENU >/dev/null 2>&1
sleep 2
adb logcat -c >/dev/null 2>&1
adb shell am start -W -n $APP/com.ryanheise.audioservice.AudioServiceActivity > "$DIR/start.log" 2>&1
say "  start=$(grep -E 'Status|TotalTime' "$DIR/start.log" | tr '\n' ' ')"
sleep 18
say "  resumed=$(adb shell dumpsys activity activities 2>/dev/null | grep -m1 'topResumedActivity' | tr -d '\r')"

# بوابة: التطبيق لازم يرسم قايمة السور قبل أي قياس
a=0
while [ $a -lt 5 ]; do
  dump h0 || true
  if [ "$(has "$DIR/h0.xml" "الفاتحة")" = yes ]; then say "  app_tree_ok_attempt=$a"; break; fi
  say "  [env] الشجرة مش التطبيق (attempt $a) — HOME + إعادة إطلاق"
  adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
  sleep 2
  adb shell am start -n $APP/com.ryanheise.audioservice.AudioServiceActivity >/dev/null 2>&1
  sleep 10
  a=$((a+1))
done
say "  list_has_fatiha=$(has "$DIR/h0.xml" "الفاتحة")"
ROW="$(ui center "$DIR/h0.xml" "الفاتحة" 2>/dev/null)"
[ -z "$ROW" ] && ROW="585 1450"
say "  row_coord=$ROW"
set -- $ROW; adb shell input tap "$1" "$2" >/dev/null 2>&1
sleep 10
dump s1 || true
say "  surah_has_download=$(has "$DIR/s1.xml" "تنزيل السورة")"
say "  surah_has_play=$(has "$DIR/s1.xml" "تشغيل")"
if [ "$(has "$DIR/s1.xml" "تشغيل")" = yes ]; then
  say "  play_coord=$(tapx "$DIR/s1.xml" "تشغيل")"
  sleep 7
  dump s2 || true
  C="$DIR/s2.xml"
else
  C="$DIR/s1.xml"
fi

say "== قبل الضغط =="
toplist "$(basename "$C" .xml)"
BEFORE_DL="$(has "$C" "تنزيل السورة")"
BEFORE_DLS="$(has "$C" "التنزيلات")"
say "  before_has_download=$(has "$C" "تنزيل السورة")  before_has_downloads=$(has "$C" "التنزيلات")"
COORD="$(ui centerx "$C" "تنزيل السورة" 2>/dev/null)"
[ -z "$COORD" ] && COORD="$(ui center "$C" "تنزيل" 2>/dev/null)"
say "  download_coord=${COORD:-none}"
[ -z "$COORD" ] && { say "== مش لاقي زر التنزيل — وقفت =="; exit 1; }
set -- $COORD; adb shell input tap "$1" "$2" >/dev/null 2>&1

say "== بعد ٢٥ ثانية =="
sleep 25
say "  file=$(adb shell run-as $APP ls -l app_flutter/audio_v2/7/ 2>&1 | tr -d '\r' | tr '\n' ' ')"
say "  size=$(adb shell run-as $APP stat -c '%s' app_flutter/audio_v2/7/001.mp3 2>/dev/null | tr -d '\r')"
if dump a1; then toplist a1; fi
say "  after_has_download=$(has "$DIR/a1.xml" "تنزيل السورة")  after_has_downloads=$(has "$DIR/a1.xml" "التنزيلات")"

say "== بعد ٢٥ ثانية كمان =="
sleep 25
if dump a2; then toplist a2; fi
say "  later_has_download=$(has "$DIR/a2.xml" "تنزيل السورة")  later_has_downloads=$(has "$DIR/a2.xml" "التنزيلات")"
adb exec-out screencap -p > "$DIR/after.png" 2>/dev/null
say "  shot=after.png ($(stat -c%s "$DIR/after.png" 2>/dev/null) بايت)"

say "== الخلاصة =="
say "  before: download=$BEFORE_DL downloads=$BEFORE_DLS"
say "  after:  download=$(has "$DIR/a2.xml" "تنزيل السورة") downloads=$(has "$DIR/a2.xml" "التنزيلات")"
echo "## before_download_label: $BEFORE_DL / before_downloads_label: $BEFORE_DLS" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
echo "## after_download_label: $(has "$DIR/a2.xml" "تنزيل السورة") / after_downloads_label: $(has "$DIR/a2.xml" "التنزيلات")" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
exit 0
