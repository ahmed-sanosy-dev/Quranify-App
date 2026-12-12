#!/usr/bin/env bash
# سطح التنزيل — نسخة adb صافية: مفيش Maestro ومفيش uiautomator dump.
# الحقيقة الأرضية = الملف على القرص (run-as) + logcat. الصور دليل بصري.
set -u
APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"
APK="${APK_PATH:-}"
DIR="$OUT/dl"
mkdir -p "$DIR"
say() { echo "$@"; echo "$@" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
shot() { adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png ($(stat -c%s "$DIR/$1.png" 2>/dev/null) بايت)"; }
lsdir() { adb shell run-as $APP ls -l app_flutter/audio_v2/7/ 2>&1 | tr -d '\r'; }
sizes() { adb shell run-as $APP stat -c '%s %n' app_flutter/audio_v2/7/*.mp3 2>&1 | tr -d '\r'; }
dl_log() { adb logcat -d 2>/dev/null | grep -iE 'download|http|403|404|timeout|mp3quran' | tail -25 | tr -d '\r'; }

say "== تحضير =="
adb wait-for-device
adb install -r -g -d "$APK" > "$DIR/install.log" 2>&1 || { tail -10 "$DIR/install.log"; exit 1; }
adb shell pm clear $APP >/dev/null 2>&1
# الشاشة لازم تبقى صاحية ومفتوحة: من غير كده Flutter بياخد عرض صفر (Width is zero. 0,0)
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
adb shell input keyevent KEYCODE_MENU >/dev/null 2>&1
sleep 2
say "  wakefulness=$(adb shell dumpsys power 2>/dev/null | grep -m1 -o 'mWakefulness=[A-Za-z]*' | tr -d '\r')"
say "  keyguard=$(adb shell dumpsys window 2>/dev/null | grep -m1 -o 'mDreamingLockscreen=[a-z]*' | tr -d '\r')"
adb logcat -c >/dev/null 2>&1
adb shell am start -W -n $APP/com.ryanheise.audioservice.AudioServiceActivity > "$DIR/start.log" 2>&1
say "  start=$(grep -E 'Status|TotalTime' "$DIR/start.log" | tr '\n' ' ')"
sleep 12
shot 01_home
say "  focus=$(adb shell dumpsys window 2>/dev/null | grep -i mCurrentFocus | head -1 | tr -d '\r')"
# على المحاكي ده mCurrentFocus بيفضل على الـlauncher والتطبيق فعليًا في المقدمة.
# الحكم الصح: topResumedActivity.
resumed() { adb shell dumpsys activity activities 2>/dev/null | grep -m1 'topResumedActivity' | tr -d '\r'; }
R="$(resumed)"; say "  resumed=$R"
i=0
while [ $i -lt 40 ]; do
  case "$R" in *$APP*) break;; esac
  say "  [env] topResumedActivity مش التطبيق ($R) — إعادة تشغيل ($i)"
  adb shell am start -n $APP/com.ryanheise.audioservice.AudioServiceActivity >/dev/null 2>&1
  sleep 5; i=$((i+10))
  R="$(resumed)"
done
say "  resumed_final=$R"
say "  crash_log=$(adb logcat -d -b crash 2>/dev/null | tail -8 | tr '\n' ' ' | cut -c1-500)"
say "  fatal_log=$(adb logcat -d 2>/dev/null | grep -E 'FATAL|AndroidRuntime' | tail -5 | tr '\n' ' ' | cut -c1-500)"
say "  dumpsys_activity=$(adb shell dumpsys activity activities 2>/dev/null | grep -iE 'tarteel|mResumedActivity' | head -20 | tr '\n' ' ' | cut -c1-900)"
say "  ps_tarteel=$(adb shell ps -A 2>/dev/null | grep tarteel | tr '\n' ' ' | cut -c1-300)"
say "  zero_width=$(adb logcat -d 2>/dev/null | grep -c 'Width is zero')"
say "  app_log=$(adb logcat -d 2>/dev/null | grep -iE 'tarteel|flutter|libflutter' | tail -40 | tr '\n' ' ' | cut -c1-1500)"

say "== قبل =="
BEFORE="$(lsdir)"
say "  ls_before=$(echo "$BEFORE" | tr '\n' ' ')"

say "== فتح سورة الفاتحة (إحداثي مقيس من R6: 585,1450) =="
adb shell input tap 585 1450 >/dev/null 2>&1
sleep 6
shot 02_surah
say "  focus=$(adb shell dumpsys window 2>/dev/null | grep -i mCurrentFocus | head -1 | tr -d '\r')"

FOUND=no
say "== شجرة بعد ما الشاشة تهدّت (لتحديد الأزرار بس) =="
dump1() {
  adb shell uiautomator dump /sdcard/win.xml >/dev/null 2>&1
  adb shell cat /sdcard/win.xml > "$DIR/$1.xml" 2>/dev/null
  say "  tree_$1_bytes=$(stat -c%s "$DIR/$1.xml" 2>/dev/null)"
  python3 ci/ui.py descs "$DIR/$1.xml" 2>/dev/null | head -30 | sed 's/^/    /'
}
ensure_app_tree() {
  local a=0
  while [ $a -lt 3 ]; do
    adb shell uiautomator dump /sdcard/win.xml >/dev/null 2>&1
    adb shell cat /sdcard/win.xml > "$DIR/probe.xml" 2>/dev/null
    if python3 ci/ui.py has "$DIR/probe.xml" "الفاتحة" >/dev/null 2>&1; then
      say "  app_tree_ok_attempt=$a"; return 0
    fi
    say "  [env] شجرة التطبيق مش ظاهرة (attempt $a, bytes=$(stat -c%s "$DIR/probe.xml" 2>/dev/null)) — HOME + إعادة إطلاق"
    adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
    sleep 2
    adb shell am start -n $APP/com.ryanheise.audioservice.AudioServiceActivity >/dev/null 2>&1
    sleep 8
    a=$((a+1))
  done
  return 1
}
ensure_app_tree || say "  [env] التطبيق مش بيرسم بعد 3 محاولات"
dump1 t1
# لو المشغّل موقوف: نشغّله الأول — الزر مش بيترسم قبل ما تبقى فيه سورة حالية
PLAY="$(python3 ci/ui.py centerx "$DIR/t1.xml" "تشغيل" 2>/dev/null)"
say "  play_coord=${PLAY:-none}"
if [ -n "$PLAY" ]; then
  set -- $PLAY
  adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 6
  dump1 t2
else
  cp "$DIR/t1.xml" "$DIR/t2.xml" 2>/dev/null
fi
say "== عقد «الفاتحة» بالـbounds (من الشاشة ولا من الـnotifier؟) =="
python3 ci/ui.py list "$DIR/t1.xml" "الفاتحة" 2>/dev/null | sed 's/^/    /'
say "== لوج التطبيق عن زر التنزيل =="
adb logcat -d 2>/dev/null | grep -F '[download]' | tail -10 | sed 's/^/    /'
say "== الضغط على زر التنزيل من الشجرة =="
COORD="$(python3 ci/ui.py centerx "$DIR/t2.xml" "تنزيل السورة" 2>/dev/null)"
[ -z "$COORD" ] && COORD="$(python3 ci/ui.py center "$DIR/t2.xml" "تنزيل" 2>/dev/null)"
say "  download_coord=${COORD:-none}"
if [ -n "$COORD" ]; then
  set -- $COORD
  adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 12
  if [ "$(lsdir)" != "$BEFORE" ]; then FOUND=yes; say "  download_dir_changed_after_tree_coord"; fi
fi
say "== إحداثيات مرشّحة لو الشجرة مالقيتش الزر =="
BASE_MD5="$(md5sum "$DIR/02_surah.png" 2>/dev/null | cut -d" " -f1)"
for XY in "441 202" "348 202" "252 202" "156 202" "60 202"; do
  [ "$FOUND" = yes ] && break
  set -- $XY
  adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 8
  NOW="$(lsdir)"
  M="$(adb exec-out screencap -p 2>/dev/null | md5sum | cut -d" " -f1)"
  say "  tap $1,$2 → md5_changed=$([ "$M" != "$BASE_MD5" ] && echo yes || echo no)"
  if [ "$NOW" != "$BEFORE" ]; then FOUND=yes; say "  download_dir_changed_after=$1,$2"; fi
done
say "  tap_found=$FOUND"
say "== مدخل بديل؟ نفتح «قائمة التشغيل» ونشوف الشجرة =="
PLAYLIST="$(python3 ci/ui.py centerx "$DIR/t2.xml" "قائمة التشغيل" 2>/dev/null)"
if [ -n "$PLAYLIST" ]; then
  set -- $PLAYLIST
  adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 4
  adb shell uiautomator dump /sdcard/win.xml >/dev/null 2>&1
  adb shell cat /sdcard/win.xml > "$DIR/playlist.xml" 2>/dev/null
  say "  playlist_tree_bytes=$(stat -c%s "$DIR/playlist.xml" 2>/dev/null)"
  python3 ci/ui.py descs "$DIR/playlist.xml" 2>/dev/null | head -25 | sed 's/^/    /'
  say "  playlist_has_download=$(python3 ci/ui.py has "$DIR/playlist.xml" "تنزيل" >/dev/null 2>&1 && echo yes || echo no)"
else
  say "  playlist_coord=none"
fi
say "== سطور التشخيص من التطبيق =="
adb logcat -d 2>/dev/null | grep -E 'dl-diag|\[download\]' | tail -25 | sed 's/^/    /' 

say "== متابعة الملف لحد 150 ثانية =="
t=0
while [ $t -lt 150 ]; do
  sleep 15; t=$((t+15))
  CUR="$(lsdir)"
  if [ "$CUR" != "$BEFORE" ]; then say "  t=${t}s ls=$(echo "$CUR" | tr '\n' ' ')"; fi
  if adb shell run-as $APP stat -c '%s' app_flutter/audio_v2/7/001.mp3 2>/dev/null | grep -q '^[0-9]'; then
    SZ="$(adb shell run-as $APP stat -c '%s' app_flutter/audio_v2/7/001.mp3 2>/dev/null | tr -d '\r')"
    if [ "${SZ:-0}" -ge 793327 ]; then say "  complete_at=${t}s size=$SZ"; break; fi
  fi
done
shot 03_after
say "== الوركفلو الكامل: الزر بيتحول لـ«التنزيلات»؟ وصفحة التنزيلات فيها السورة؟ =="
adb shell uiautomator dump /sdcard/win.xml >/dev/null 2>&1
adb shell cat /sdcard/win.xml > "$DIR/t3.xml" 2>/dev/null
say "  tree_t3_bytes=$(stat -c%s "$DIR/t3.xml" 2>/dev/null)"
python3 ci/ui.py descs "$DIR/t3.xml" 2>/dev/null | head -25 | sed 's/^/    /'
DLBTN="$(python3 ci/ui.py centerx "$DIR/t3.xml" "التنزيلات" 2>/dev/null)"
say "  downloads_button_coord=${DLBTN:-none}"
if [ -n "$DLBTN" ]; then
  set -- $DLBTN
  adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 5
  adb shell uiautomator dump /sdcard/win.xml >/dev/null 2>&1
  adb shell cat /sdcard/win.xml > "$DIR/t4.xml" 2>/dev/null
  say "  tree_t4_bytes=$(stat -c%s "$DIR/t4.xml" 2>/dev/null)"
  python3 ci/ui.py descs "$DIR/t4.xml" 2>/dev/null | head -25 | sed 's/^/    /'
  say "  page_has_surah=$(python3 ci/ui.py has "$DIR/t4.xml" "الفاتحة" >/dev/null 2>&1 && echo yes || echo no)"
  say "  page_has_done=$(python3 ci/ui.py has "$DIR/t4.xml" "تم التنزيل" >/dev/null 2>&1 && echo yes || echo no)"
fi
say "== بعد =="
AFTER="$(lsdir)"
say "  ls_after=$(echo "$AFTER" | tr '\n' ' ')"
say "  stat=$(sizes | tr '\n' ' ')"
say "== logcat (download/http) =="
dl_log | sed 's/^/    /'

SZ="$(adb shell run-as $APP stat -c '%s' app_flutter/audio_v2/7/001.mp3 2>/dev/null | tr -d '\r')"
if [ -n "${SZ:-}" ] && [ "${SZ:-0}" -gt 0 ]; then
  say "== النتيجة: download — 001.mp3 موجود بحجم $SZ بايت (المتوقع 793327) =="
  echo "## download: 001.mp3 = $SZ bytes (expected 793327)" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  exit 0
fi
say "== النتيجة: download — مفيش 001.mp3 على القرص =="
exit 1
