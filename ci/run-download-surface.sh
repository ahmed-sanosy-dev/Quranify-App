#!/usr/bin/env bash
# سطح التنزيل: ٩ سيناريوهات (D1–D9) من ملف R6، كل شرط نجاح ثنائي.
# بيحتاج debug APK عشان run-as (D3, D6-ج, D9).
set -u

APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"
APK="${APK_PATH:-}"
AUDIO_DIR="app_flutter/audio/7"
mkdir -p "$OUT/screens" "$OUT/dumps" "$OUT/logs"
RESULT="$OUT/report.jsonl"
: > "$RESULT"
FAILED=0
PASSED=0

say() { echo "$@"; }

dump_to() {
  local f="$OUT/dumps/$1.xml"
  rm -f "$f"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml "$f" >/dev/null 2>&1
  # uiautomator بيرفض يعمل dump وقت الأنيميشن؛ من غير الملف ده كل الفحوص بتقع بـtraceback
  [ -s "$f" ] || echo '<hierarchy></hierarchy>' > "$f"
  echo "$f"
}
CUR=""
snap() { CUR="$(dump_to "$1")"; }
ui() { local cmd="$1"; shift; python3 ci/ui.py "$cmd" "$CUR" "$@"; }
has() { ui has "$1"; }
tapdesc() {
  local c
  c="$(ui center "$1")" || return 1
  adb shell input tap $c >/dev/null 2>&1
  return 0
}
shot() { adb exec-out screencap -p > "$OUT/screens/$1.png" 2>/dev/null; }
wait_for() {  # $1 = needle, $2 = seconds
  local i=0
  while [ $i -lt "$2" ]; do
    snap "wait"
    if has "$1"; then return 0; fi
    sleep 2; i=$((i+2))
  done
  return 1
}
launch_app() {
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  sleep 3
  wait_for "الفاتحة" 60 || { say "  [env] الرئيسية مش ظاهرة: $(ui descs | tr '\n' ' ' | cut -c1-500)"; return 1; }
}
scroll_to() {
  local i=0
  while [ $i -lt 6 ]; do
    snap "scroll_$i"
    if has "$1"; then return 0; fi
    adb shell input swipe 540 1900 540 900 350 >/dev/null 2>&1
    sleep 2
    i=$((i+1))
  done
  return 1
}
open_downloads_screen() {
  snap "nav_dl_0"
  if has "التنزيلات" && tapdesc "التنزيلات"; then sleep 4; return 0; fi
  adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 3
  tapdesc "الإعدادات" || return 1
  sleep 4
  scroll_to "التنزيلات" || return 1
  tapdesc "التنزيلات" || return 1
  sleep 4
  return 0
}
open_player() {
  launch_app || return 1
  snap "home"
  say "  home_row_count=$(ui count "$1")"
  tapdesc "$1" || { say "  [ui] صف «$1» مش موجود: $(ui descs | tr '\n' ' ' | cut -c1-400)"; return 1; }
  if wait_for "قائمة التشغيل" 30; then return 0; fi
  say "  [ui] المشغّل مفتحش بعد الضغط على «$1»: $(ui descs | tr '\n' ' ' | cut -c1-400)"
  return 1
}
row() {
  local id="$1" st="$2" note="$3"
  if [ "$st" = "PASS" ]; then PASSED=$((PASSED+1)); else FAILED=$((FAILED+1)); fi
  say "[$id] $st — $note"
  python3 -c '
import json,sys
print(json.dumps({"scenario":sys.argv[1],"status":sys.argv[2],"note":sys.argv[3]},ensure_ascii=False))
' "$id" "$st" "$note" >> "$RESULT"
}
disk_list() { adb shell run-as $APP ls -l "$AUDIO_DIR/" 2>&1 | tr -d '\r'; }
disk_size() { adb shell run-as $APP stat -c '%s' "$AUDIO_DIR/$1" 2>/dev/null | tr -d '\r'; }

say "== تحضير =="
adb wait-for-device
say "  apk=$APK"
adb install -r -g -d "$APK" > "$OUT/logs/install.log" 2>&1 || { tail -20 "$OUT/logs/install.log"; exit 1; }
adb shell pm clear $APP >/dev/null 2>&1
adb shell settings put global airplane_mode_on 0 >/dev/null 2>&1
adb shell svc wifi enable >/dev/null 2>&1
adb shell svc data enable >/dev/null 2>&1
adb logcat -c >/dev/null 2>&1
launch_app
snap "boot"
shot "boot"
say "  reciter_dir_before=$(disk_list | tr '\n' ' ')"

# ---------- D1 ----------
if open_player "الفاتحة"; then
  snap "d1_player"
  shot "d1_player"
  if has "تنزيل السورة"; then row D1_button_present PASS "زر «تنزيل السورة» موجود في actions المشغّل"
  else row D1_button_present FAIL "مفيش content-desc=«تنزيل السورة»: $(ui descs | tr '\n' ' ' | cut -c1-400)"; fi
else
  row D1_button_present FAIL "المشغّل مفتحش من صف الفاتحة"
fi

# ---------- D2 ----------
D2_OK=no
if has "تنزيل السورة" && tapdesc "تنزيل السورة"; then
  sleep 3; snap "d2_after_tap"
  say "  d2_snackbar=$(ui descs | grep -c 'بدأ تنزيل')"
  t=0
  while [ $t -lt 120 ]; do
    sleep 10; t=$((t+10))
    snap "d2_poll_$t"
    if has "التنزيلات" && ! has "تنزيل السورة"; then D2_OK=yes; break; fi
    if has "فشل التنزيل"; then break; fi
  done
  if [ "$D2_OK" = yes ]; then row D2_small_download_completes PASS "الزر بقى «التنزيلات» بعد ${t}ث"
  else row D2_small_download_completes FAIL "بعد 120ث الزر لسه: $(ui descs | tr '\n' ' ' | cut -c1-300)"; fi
else
  row D2_small_download_completes FAIL "زر التنزيل مش موجود أو مش قابل للضغط"
fi

# ---------- D3 ----------
LS="$(disk_list)"
say "  disk=$LS"
SZ="$(disk_size 001.mp3)"
if [ "$SZ" = "837734" ]; then row D3_file_on_disk_right_size PASS "001.mp3 = 837734 بايت"
else row D3_file_on_disk_right_size FAIL "stat=«${SZ:-فاضي}» · ls=«$(echo "$LS" | tr '\n' ' ' | cut -c1-300)»"; fi

# ---------- D4 ----------
if open_downloads_screen; then
  snap "d4_downloads"
  shot "d4_downloads"
  if has "تم التنزيل" && has "حذف التنزيل" && has "الفاتحة"; then
    row D4_downloads_screen_matches PASS "«تم التنزيل» + «حذف التنزيل» + «الفاتحة» مع بعض"
  else
    row D4_downloads_screen_matches FAIL "$(ui descs | tr '\n' ' ' | cut -c1-400)"
  fi
else
  row D4_downloads_screen_matches FAIL "شاشة التنزيلات مفتحتش"
fi

# ---------- D5 ----------
adb shell settings put global airplane_mode_on 1 >/dev/null 2>&1
adb shell am broadcast -a android.intent.action.AIRPLANE_MODE --ez state true >/dev/null 2>&1
adb shell svc wifi disable >/dev/null 2>&1
adb shell svc data disable >/dev/null 2>&1
sleep 3
if open_player "الفاتحة"; then
  snap "d5_player"
  if has "تشغيل"; then tapdesc "تشغيل"; sleep 3; snap "d5_playing"; fi
  P1="$(ui timepos)"; sleep 5; snap "d5_after5"; P2="$(ui timepos)"
  shot "d5_airplane"
  if [ -n "$P1" ] && [ -n "$P2" ] && [ "$P2" -ge $((P1+3)) ]; then
    row D5_airplane_playback PASS "الموضع $P1 → $P2 ثانية في وضع الطيران"
  else
    row D5_airplane_playback FAIL "الموضع «${P1:-?}» → «${P2:-?}» · $(ui descs | tr '\n' ' ' | cut -c1-300)"
  fi
else
  row D5_airplane_playback FAIL "المشغّل مفتحش بعد ما الشبكة اتقفلت"
fi
adb shell svc wifi enable >/dev/null 2>&1
adb shell svc data enable >/dev/null 2>&1
adb shell settings put global airplane_mode_on 0 >/dev/null 2>&1
adb shell am broadcast -a android.intent.action.AIRPLANE_MODE --ez state false >/dev/null 2>&1
sleep 3

# ---------- D6 ----------
D6_A=fail; D6_B=fail; D6_C=fail
if open_player "مدنية · ٢٨٦ آية"; then
  snap "d6_player"
  if has "تنزيل السورة"; then
    tapdesc "تنزيل السورة"; sleep 6
    if open_downloads_screen; then
      snap "d6_running"
      if has "جارٍ التنزيل" && has "إيقاف مؤقت"; then
        tapdesc "إيقاف مؤقت"; sleep 4; snap "d6_paused"
        if has "موقوف" && has "استئناف" && ! has "إيقاف مؤقت"; then
          PR1="$(disk_size 002.mp3)"; sleep 6; snap "d6_paused2"; PR2="$(disk_size 002.mp3)"
          if [ -n "$PR1" ] && [ "$PR1" = "$PR2" ]; then D6_A=pass; fi
          tapdesc "استئناف"; sleep 5; snap "d6_resumed"
          PR3="$(disk_size 002.mp3)"
          if has "جارٍ التنزيل" && [ -n "$PR3" ] && [ "${PR2:-0}" -lt "$PR3" ]; then D6_B=pass; fi
          tapdesc "إلغاء التنزيل"; sleep 4; snap "d6_cancelled"
          LEFT="$(disk_size 002.mp3)"
          if [ -z "$LEFT" ] || [ "$LEFT" = "0" ]; then
            if ! has "جارٍ التنزيل" && ! has "إيقاف مؤقت"; then D6_C=pass; fi
          fi
        fi
      fi
    fi
  fi
fi
if [ "$D6_A$D6_B$D6_C" = "passpasspass" ]; then
  row D6_pause_resume_cancel PASS "إيقاف مؤقت (حجم ثابت) + استئناف (الحجم زاد) + إلغاء (مفيش 002.mp3)"
else
  row D6_pause_resume_cancel FAIL "أ= $D6_A · ب= $D6_B · ج= $D6_C · disk=$(disk_list | tr '\n' ' ' | cut -c1-300)"
fi

# ---------- D7 ----------
adb shell am force-stop $APP >/dev/null 2>&1
sleep 2
launch_app
tapdesc "الإعدادات"; sleep 4
if scroll_to "التنزيلات"; then
  tapdesc "التنزيلات"; sleep 5; snap "d7_after_restart"
  SZ7="$(disk_size 001.mp3)"
  if has "الفاتحة" && has "تم التنزيل" && [ "$SZ7" = "837734" ]; then
    row D7_survives_restart PASS "بعد force-stop: صف الفاتحة «تم التنزيل» والملف 837734 لسه"
  else
    row D7_survives_restart FAIL "$(ui descs | tr '\n' ' ' | cut -c1-300) · disk=$(disk_list | tr '\n' ' ' | cut -c1-200)"
  fi
else
  row D7_survives_restart FAIL "شاشة التنزيلات مفتحتش بعد إعادة التشغيل"
fi

# ---------- D8 ----------
D8=pass
SEEN=0
if open_player "مدنية · ٢٨٦ آية"; then
  has "تنزيل السورة" && tapdesc "تنزيل السورة"; sleep 4
fi
if open_player "الفاتحة"; then
  has "تنزيل السورة" && tapdesc "تنزيل السورة"; sleep 4
fi
if open_downloads_screen; then
  i=0
  while [ $i -lt 3 ]; do
    snap "d8_$i"
    N="$(ui rows)"
    say "  d8_$i: جارٍ التنزيل = $N"
    [ "${N:-0}" -gt 0 ] && SEEN=1
    [ "${N:-0}" -gt 1 ] && D8=fail
    sleep 3
    i=$((i+1))
  done
fi
if [ "$SEEN" = 0 ]; then row D8_queue_is_serial FAIL "مفيش أي صف «جارٍ التنزيل» — التنزيل مابدأش"
elif [ "$D8" = pass ]; then row D8_queue_is_serial PASS "مفيش لقطة فيها أكتر من صف «جارٍ التنزيل»"
else row D8_queue_is_serial FAIL "لقطة فيها صفين «جارٍ التنزيل» = الطابور مش متسلسل"; fi

# ---------- D9 ----------
if has "حذف كل التنزيلات" || scroll_to "حذف كل التنزيلات"; then
  tapdesc "حذف كل التنزيلات"; sleep 5; snap "d9_after_delete"
  EMPTY_UI=no; has "لا تنزيلات بعد" && EMPTY_UI=yes
  LEFT="$(disk_list | grep -c 'mp3')"
  shot "d9_after_delete"
  if [ "$EMPTY_UI" = yes ] && [ "$LEFT" = "0" ]; then
    row D9_delete_all PASS "الواجهة «لا تنزيلات بعد» والمجلد فاضي"
  else
    row D9_delete_all FAIL "ui_empty=$EMPTY_UI · mp3_left=$LEFT · $(ui descs | tr '\n' ' ' | cut -c1-300)"
  fi
else
  row D9_delete_all FAIL "زر «حذف كل التنزيلات» مش موجود"
fi

say "== النتيجة: download — $PASSED نجاح، $FAILED فشل =="
python3 -c '
import json,sys
print(json.dumps({"surface":"download","passed":int(sys.argv[1]),"failed":int(sys.argv[2])},ensure_ascii=False))
' "$PASSED" "$FAILED" > "$OUT/report.json"
if [ "$FAILED" -gt 0 ]; then exit 1; fi
exit 0
