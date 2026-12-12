#!/usr/bin/env bash
# سطح التنزيل — نسخة adb صافية: مفيش Maestro.
# الحقيقة الأرضية = الملف على القرص (run-as) + logcat. الصور دليل بصري.
#
# قاعدة الدليل (R7): كل dump بيتمسح قبل الكتابة، وبنقرا mtime/bytes بعدها.
# لو الملف مش اتكتب دلوقتي → الشجرة مرفوضة، ومش بنستخدم أي شجرة قديمة.
set -u
APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"
APK="${APK_PATH:-}"
DIR="$OUT/dl"
mkdir -p "$DIR"
say() { echo "$@"; echo "$@" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
shot() { adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png ($(stat -c%s "$DIR/$1.png" 2>/dev/null) بايت)"; }
lsdir() { adb shell run-as $APP ls -l app_flutter/audio_v2/7/ 2>&1 | tr -d '\r'; }
dl_log() { adb logcat -d 2>/dev/null | grep -iE 'download|http|403|404|timeout|mp3quran' | tail -25 | tr -d '\r'; }
ui() { local c="$1"; local f="$2"; shift 2; python3 ci/ui.py "$c" "$f" "$@"; }
has() { ui has "$1" "$2" >/dev/null 2>&1 && echo yes || echo no; }
tapx() { local f="$1" n="$2" c; c="$(ui centerx "$f" "$n" 2>/dev/null)"; if [ -n "$c" ]; then set -- $c; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; else echo none; fi; }
tapn() { local f="$1" n="$2" c; c="$(ui center "$f" "$n" 2>/dev/null)"; if [ -n "$c" ]; then set -- $c; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; else echo none; fi; }

# dump نضيف: امسح، اكتب، واتأكد إن الملف اتولد دلوقتي (mtime جديد + حجم معقول)
dump() {
  local n="$1" a=0 st sz mt
  while [ $a -lt 4 ]; do
    adb shell rm -f /sdcard/w.xml >/dev/null 2>&1
    adb shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
    st="$(adb shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
    sz="$st"
    mt="$(adb shell ls -l /sdcard/w.xml 2>/dev/null | awk '{print $6" "$7" "$8}' | tr -d '\r')"
    if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
      adb shell cat /sdcard/w.xml > "$DIR/$n.xml" 2>/dev/null
      say "  dump_$n=ok bytes=$sz mtime=$mt try=$a"
      return 0
    fi
    a=$((a+1)); sleep 2
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$n.xml"
  say "  dump_$n=FAIL bytes=${sz:-none} (الشجرة مش اتكتبت — مرفوضة، مش بنقرا شجرة قديمة)"
  return 1
}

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
# على المحاكي ده mCurrentFocus بيفضل على الـlauncher والتطبيق فعليًا في المقدمة.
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
say "  zero_width=$(adb logcat -d 2>/dev/null | grep -c 'Width is zero')"

say "== قبل =="
BEFORE="$(lsdir)"
say "  ls_before=$(echo "$BEFORE" | tr '\n' ' ')"

ensure_app_tree() {
  local a=0
  while [ $a -lt 3 ]; do
    if dump probe && [ "$(has "$DIR/probe.xml" "الفاتحة")" = yes ]; then
      say "  app_tree_ok_attempt=$a"; return 0
    fi
    say "  [env] شجرة التطبيق مش ظاهرة (attempt $a) — HOME + إعادة إطلاق"
    adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
    sleep 2
    adb shell am start -n $APP/com.ryanheise.audioservice.AudioServiceActivity >/dev/null 2>&1
    sleep 8
    a=$((a+1))
  done
  return 1
}
say "== بوابة: التطبيق بيرسم قايمة السور؟ =="
ensure_app_tree || say "  [env] التطبيق مش بيرسم بعد 3 محاولات"
dump t1
say "  list_has_fatiha=$(has "$DIR/t1.xml" "الفاتحة")"
say "== فتح سورة الفاتحة =="
ROW="$(ui center "$DIR/t1.xml" "الفاتحة" 2>/dev/null)"
[ -z "$ROW" ] && ROW="585 1450"
say "  row_coord=$ROW"
set -- $ROW; adb shell input tap "$1" "$2" >/dev/null 2>&1
sleep 9
shot 02_surah
dump t2
say "  surah_has_download=$(has "$DIR/t2.xml" "تنزيل السورة")"
say "  surah_has_play=$(has "$DIR/t2.xml" "تشغيل")"
CURF="$DIR/t2.xml"
if [ "$(has "$CURF" "تشغيل")" = yes ]; then
  say "  play_coord=$(tapx "$CURF" "تشغيل")"
  sleep 6
  dump t3
  CURF="$DIR/t3.xml"
  say "  after_play_has_download=$(has "$CURF" "تنزيل السورة")"
fi
say "== الضغط على زر التنزيل =="
COORD="$(ui centerx "$CURF" "تنزيل السورة" 2>/dev/null)"
[ -z "$COORD" ] && COORD="$(ui center "$CURF" "تنزيل" 2>/dev/null)"
say "  download_coord=${COORD:-none}"
if [ -n "$COORD" ]; then
  set -- $COORD
  adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 10
fi
BASE_MD5="$(md5sum "$DIR/02_surah.png" 2>/dev/null | cut -d" " -f1)"
if [ "$(lsdir)" = "$BEFORE" ]; then
  say "== إحداثيات مرشّحة (الشجرة مالقيتش الزر) =="
  for XY in "441 202" "348 202" "252 202" "156 202" "60 202"; do
    set -- $XY
    adb shell input tap "$1" "$2" >/dev/null 2>&1
    sleep 8
    NOW="$(lsdir)"
    M="$(adb exec-out screencap -p 2>/dev/null | md5sum | cut -d" " -f1)"
    say "  tap $1,$2 → md5_changed=$([ "$M" != "$BASE_MD5" ] && echo yes || echo no)"
    [ "$NOW" != "$BEFORE" ] && { say "  download_dir_changed_after=$1,$2"; break; }
  done
fi

say "== متابعة الملف لحد 150 ثانية =="
t=0
SZ=""
while [ $t -lt 150 ]; do
  sleep 15; t=$((t+15))
  CUR="$(lsdir)"
  [ "$CUR" != "$BEFORE" ] && say "  t=${t}s ls=$(echo "$CUR" | tr '\n' ' ')"
  SZ="$(adb shell run-as $APP stat -c '%s' app_flutter/audio_v2/7/001.mp3 2>/dev/null | tr -d '\r')"
  if [ -n "${SZ:-}" ] && [ "${SZ:-0}" -ge 793327 ]; then say "  complete_at=${t}s size=$SZ"; break; fi
done
shot 03_after

say "== (٢) الزر بيتحول لـ«التنزيلات»؟ وصفحة التنزيلات فيها الفاتحة؟ =="
# نرجع لصفحة السورة: نضغط BACK لحد ما نشوف «تنزيل السورة» أو «التنزيلات»
n=0; SUR=""
while [ $n -lt 4 ]; do
  dump "s$n" || true
  if [ "$(has "$DIR/s$n.xml" "تنزيل السورة")" = yes ] || [ "$(has "$DIR/s$n.xml" "التنزيلات")" = yes ]; then SUR="$n"; break; fi
  say "  [env] مش صفحة السورة — BACK"
  adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
  sleep 3; n=$((n+1))
done
say "  surah_page_dump=${SUR:-none}"
FLIP=none
for k in 1 2 3 4 5 6 7 8 9 10 11 12; do
  dump flip || true
  L_OLD="$(has "$DIR/flip.xml" "تنزيل السورة")"
  L_NEW="$(has "$DIR/flip.xml" "التنزيلات")"
  say "  t=$((k*5))s label_download=$(has "$DIR/flip.xml" "تنزيل السورة") label_downloads=$L_NEW"
  if [ "$L_NEW" = yes ] && [ "$L_OLD" = no ]; then FLIP=yes; cp "$DIR/flip.xml" "$DIR/btn.xml"; break; fi
  sleep 5
done
say "  button_flipped_to_downloads=${FLIP}"
if [ "$FLIP" = yes ]; then
  shot 04_button_flipped
  say "  downloads_btn_coord=$(tapx "$DIR/btn.xml" "التنزيلات")"
  sleep 7
  dump page || true
  ui descs "$DIR/page.xml" 2>/dev/null | head -30 | sed 's/^/    /'
  say "  page_title_downloads=$(has "$DIR/page.xml" "التنزيلات")"
  say "  page_has_fatiha=$(has "$DIR/page.xml" "الفاتحة")"
  say "  page_count_one=$(has "$DIR/page.xml" "سورة واحدة في القائمة")"
  say "  page_has_delete_all=$(has "$DIR/page.xml" "حذف كل التنزيلات")"
  say "  page_empty=$(has "$DIR/page.xml" "لا تنزيلات بعد")"
  shot 05_downloads_page
else
  say "  [!!] الزر ما اتحولش لـ«التنزيلات» خلال 60 ثانية — الصفحة مش هتتفتح"
fi

say "== (٣) الشريط العائم: آخر صف فوقه؟ و«حذف الكل» بيخفّيه؟ =="
n=0; MP=""
while [ $n -lt 5 ]; do
  dump "m$n" || true
  if [ "$(has "$DIR/m$n.xml" "السور")" = yes ]; then MP="$n"; break; fi
  adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
  sleep 3; n=$((n+1))
done
say "  mushaf_page_dump=${MP:-none}"
if [ -z "$MP" ]; then
  # من أي مكان: تبويب المصحف
  dump nav || true
  say "  tab_mushaf_coord=$(tapx "$DIR/nav.xml" "المصحف")"
  sleep 6
  dump m9 || true
  MP=9
fi
CURF="$DIR/m$MP.xml"
say "  bar_visible=$(has "$CURF" "العفاسي")"
if [ "$(has "$CURF" "العفاسي")" = no ]; then
  say "  [env] مفيش شريط — نشغّل سورة من القايمة"
  say "  row_coord=$(tapn "$CURF" "الفاتحة")"
  sleep 9
  adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
  sleep 4
  dump m10 || true
  CURF="$DIR/m10.xml"
  say "  bar_visible_after_play=$(has "$CURF" "العفاسي")"
fi
say "  == عقد الشريط =="
ui list "$CURF" "العفاسي" 2>/dev/null | sed 's/^/    /'

say "  == تمرير لآخر القايمة =="
i=0
while [ $i -lt 22 ]; do
  adb shell input swipe 540 1800 540 500 200 >/dev/null 2>&1
  sleep 1
  i=$((i+1))
done
sleep 2
dump end1 || true
say "  last_row_present=$(has "$DIR/end1.xml" "الناس")"
ui list "$DIR/end1.xml" "الناس" 2>/dev/null | sed 's/^/    /'
# نتأكد إننا فعلاً في الآخر: تمريرة زيادة والبounds ما بتتغيرش
RB1="$(ui bounds "$DIR/end1.xml" "الناس" 2>/dev/null)"
adb shell input swipe 540 1800 540 500 200 >/dev/null 2>&1
sleep 2
dump end2 || true
RB2="$(ui bounds "$DIR/end2.xml" "الناس" 2>/dev/null)"
say "  at_end=$([ "$RB1" = "$RB2" ] && [ -n "$RB1" ] && echo yes || echo no)"
say "  geometry=$(ui above "$DIR/end2.xml" "العفاسي" "الناس" 2>/dev/null)"
shot 06_last_row

say "  == «حذف الكل» من المشغّل =="
say "  open_player_coord=$(tapn "$DIR/end2.xml" "فتح المشغّل")"
sleep 8
dump c1 || true
say "  player_has_playlist=$(has "$DIR/c1.xml" "قائمة التشغيل")"
if [ "$(has "$DIR/c1.xml" "حذف الكل")" = no ]; then
  say "  playlist_coord=$(tapx "$DIR/c1.xml" "قائمة التشغيل")"
  sleep 6
  dump c2 || true
  CPL="$DIR/c2.xml"
else
  CPL="$DIR/c1.xml"
fi
say "  delete_all_coord=$(tapx "$CPL" "حذف الكل")"
sleep 5
dump c3 || true
if [ "$(has "$DIR/c3.xml" "حذف")" = yes ] && [ "$(has "$DIR/c3.xml" "حذف الكل")" = no ]; then
  say "  confirm_coord=$(tapx "$DIR/c3.xml" "حذف")"
  sleep 4
fi
n=0; FINAL="$DIR/c9.xml"; MP2=none
while [ $n -lt 4 ]; do
  adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
  sleep 3
  k=$((n+4))
  dump "c$k" || true
  if [ "$(has "$DIR/c$k.xml" "السور")" = yes ]; then FINAL="$DIR/c$k.xml"; MP2=$k; break; fi
  n=$((n+1))
done
say "  back_to_mushaf_dump=${MP2}"
say "  bar_after_clear_visible=$(has "$FINAL" "العفاسي")"
say "  clear_hid_bar=$([ "$(has "$FINAL" "العفاسي")" = no ] && echo yes || echo no)"
shot 07_after_clear

say "== بعد =="
say "  ls_after=$(lsdir | tr '\n' ' ')"
say "== logcat (download/http) =="
dl_log | sed 's/^/    /'

SZ="$(adb shell run-as $APP stat -c '%s' app_flutter/audio_v2/7/001.mp3 2>/dev/null | tr -d '\r')"
if [ -n "${SZ:-}" ] && [ "${SZ:-0}" -gt 0 ]; then
  say "== النتيجة: download — 001.mp3 = $SZ بايت (المتوقع 793327) =="
  echo "## download: 001.mp3 = $SZ bytes (expected 793327)" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  echo "## button_flipped_to_downloads: ${FLIP}" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  echo "## bar_geometry: $(ui above "$DIR/end2.xml" "العفاسي" "الناس" 2>/dev/null)" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  echo "## clear_hid_bar: $([ "$(has "$FINAL" "العفاسي")" = no ] && echo yes || echo no)" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  exit 0
fi
say "== النتيجة: download — مفيش 001.mp3 على القرص =="
exit 1
