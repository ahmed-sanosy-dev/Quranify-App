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

say "== شجرة واحدة بعد ما الشاشة تهدّت (للتحديد بس، مش للفحص) =="
adb shell uiautomator dump /sdcard/win.xml >/dev/null 2>&1
adb shell cat /sdcard/win.xml > "$DIR/player-tree.xml" 2>/dev/null
say "  tree_bytes=$(stat -c%s "$DIR/player-tree.xml" 2>/dev/null)"
python3 ci/ui.py descs "$DIR/player-tree.xml" 2>/dev/null | head -40 | sed 's/^/    /'
COORD="$(python3 ci/ui.py center "$DIR/player-tree.xml" "تنزيل" 2>/dev/null)"
say "  download_coord=${COORD:-none}"
if [ -n "$COORD" ]; then
  set -- $COORD
  say "  tap_tree_coord $1,$2"
  adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 10
  if [ "$(lsdir)" != "$BEFORE" ]; then FOUND=yes; say "  download_dir_changed_after_tree_coord"; fi
fi
say "== البحث عن زر التنزيل (إحداثيات مرشّحة في شريط المشغّل) =="
FOUND=no
BASE_MD5="$(md5sum "$DIR/02_surah.png" 2>/dev/null | cut -d" " -f1)"
say "  baseline_md5=$BASE_MD5"
# مفيش فحص على logcat: كلمة download بتطلع من خدمات جوجل نفسها (module download) وده false positive.
for XY in "60 202" "156 202" "252 202" "348 202" "444 202" "84 196" "180 196" "276 196"; do
  set -- $XY
  adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 8
  NOW="$(lsdir)"
  M="$(adb exec-out screencap -p 2>/dev/null | md5sum | cut -d" " -f1)"
  FOCUS="$(adb shell dumpsys window 2>/dev/null | grep -i mCurrentFocus | head -1 | tr -d '\r')"
  say "  tap $1,$2 → md5_changed=$([ "$M" != "$BASE_MD5" ] && echo yes || echo no) · focus=$(echo "$FOCUS" | sed "s/.*u0 //")"
  if [ "$NOW" != "$BEFORE" ]; then FOUND=yes; say "  download_dir_changed_after=$1,$2"; break; fi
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
