#!/usr/bin/env bash
# سطح التنزيل — نسخة adb صافية: مفيش Maestro ومفيش uiautomator dump.
# الحقيقة الأرضية = الملف على القرص (run-as) + logcat. الصور دليل بصري.
set -u
APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"
APK="${APK_PATH:-}"
DIR="$OUT/dl"
mkdir -p "$DIR"
say() { echo "$@"; }
shot() { adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png ($(stat -c%s "$DIR/$1.png" 2>/dev/null) بايت)"; }
lsdir() { adb shell run-as $APP ls -l app_flutter/audio/7/ 2>&1 | tr -d '\r'; }
sizes() { adb shell run-as $APP stat -c '%s %n' app_flutter/audio/7/*.mp3 2>&1 | tr -d '\r'; }
dl_log() { adb logcat -d 2>/dev/null | grep -iE 'download|http|403|404|timeout|mp3quran' | tail -25 | tr -d '\r'; }

say "== تحضير =="
adb wait-for-device
adb install -r -g -d "$APK" > "$DIR/install.log" 2>&1 || { tail -10 "$DIR/install.log"; exit 1; }
adb shell pm clear $APP >/dev/null 2>&1
adb logcat -c >/dev/null 2>&1
adb shell am start -W -n $APP/com.ryanheise.audioservice.AudioServiceActivity > "$DIR/start.log" 2>&1
say "  start=$(grep -E 'Status|TotalTime' "$DIR/start.log" | tr '\n' ' ')"
sleep 12
shot 01_home
say "  focus=$(adb shell dumpsys window 2>/dev/null | grep -i mCurrentFocus | head -1 | tr -d '\r')"

say "== قبل =="
BEFORE="$(lsdir)"
say "  ls_before=$(echo "$BEFORE" | tr '\n' ' ')"

say "== فتح سورة الفاتحة (إحداثي مقيس من R6: 585,1450) =="
adb shell input tap 585 1450 >/dev/null 2>&1
sleep 6
shot 02_surah
say "  focus=$(adb shell dumpsys window 2>/dev/null | grep -i mCurrentFocus | head -1 | tr -d '\r')"

say "== البحث عن زر التنزيل (إحداثيات مرشّحة في شريط المشغّل) =="
FOUND=no
for XY in "60 202" "156 202" "252 202" "348 202" "84 196" "180 196"; do
  set -- $XY
  say "  try tap $1,$2"
  adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 6
  NOW="$(lsdir)"
  if [ "$NOW" != "$BEFORE" ]; then FOUND=yes; say "  download_dir_changed_after=$1,$2"; break; fi
  if adb logcat -d 2>/dev/null | grep -qiE 'download.*(start|enqueue)|بدء التنزيل'; then FOUND=yes; say "  logcat_download_after=$1,$2"; break; fi
done
say "  tap_found=$FOUND"

say "== متابعة الملف لحد 150 ثانية =="
t=0
while [ $t -lt 150 ]; do
  sleep 15; t=$((t+15))
  CUR="$(lsdir)"
  if [ "$CUR" != "$BEFORE" ]; then say "  t=${t}s ls=$(echo "$CUR" | tr '\n' ' ')"; fi
  if adb shell run-as $APP stat -c '%s' app_flutter/audio/7/001.mp3 2>/dev/null | grep -q '^[0-9]'; then
    SZ="$(adb shell run-as $APP stat -c '%s' app_flutter/audio/7/001.mp3 2>/dev/null | tr -d '\r')"
    if [ "${SZ:-0}" -ge 837734 ]; then say "  complete_at=${t}s size=$SZ"; break; fi
  fi
done
shot 03_after
say "== بعد =="
AFTER="$(lsdir)"
say "  ls_after=$(echo "$AFTER" | tr '\n' ' ')"
say "  stat=$(sizes | tr '\n' ' ')"
say "== logcat (download/http) =="
dl_log | sed 's/^/    /'

SZ="$(adb shell run-as $APP stat -c '%s' app_flutter/audio/7/001.mp3 2>/dev/null | tr -d '\r')"
if [ -n "${SZ:-}" ] && [ "${SZ:-0}" -gt 0 ]; then
  say "== النتيجة: download — 001.mp3 موجود بحجم $SZ بايت (المتوقع 837734) =="
  exit 0
fi
say "== النتيجة: download — مفيش 001.mp3 على القرص =="
exit 1
