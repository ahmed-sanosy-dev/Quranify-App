#!/usr/bin/env bash
# الإشعارات والويدجت: dumpsys notification كامل (بالـactions) + قنوات + ألارمات + لقطات.
set -u
APP=com.tarteel.app
OUT="${EVIDENCE:-artifacts}"; APK="${APK_PATH:-}"; DIR="$OUT/notify"; mkdir -p "$DIR"
say() { echo "$@"; echo "$@" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
ui() { local c="$1"; local f="$2"; shift 2; python3 ci/ui.py "$c" "$f" "$@"; }
has() { ui has "$1" "$2" >/dev/null 2>&1 && echo yes || echo no; }
tapx() { local f="$1" n="$2" c; c="$(ui centerx "$f" "$n" 2>/dev/null)"; if [ -n "$c" ]; then set -- $c; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; else echo none; fi; }
shot() { adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png ($(stat -c%s "$DIR/$1.png" 2>/dev/null) بايت)"; }
b64() { local f="$DIR/$1.png" s; s="$(stat -c%s "$f" 2>/dev/null)"; if [ "${s:-0}" -gt 0 ] && [ "${s:-0}" -lt 400000 ]; then say "  base64_$1_begin"; base64 -w0 "$f" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; echo >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; say "  base64_$1_end"; else say "  base64_$1=skip size=${s:-0}"; fi; }
dump() {
  local n="$1" a=0 sz
  while [ $a -lt 4 ]; do
    adb shell rm -f /sdcard/w.xml >/dev/null 2>&1
    adb shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
    sz="$(adb shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
    if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
      adb shell cat /sdcard/w.xml > "$DIR/$n.xml" 2>/dev/null
      say "  dump_$n=ok bytes=$sz try=$a"; return 0
    fi
    adb shell am force-stop com.android.uiautomator >/dev/null 2>&1; sleep 3; a=$((a+1))
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$n.xml"; say "  dump_$n=FAIL"; return 1
}

say "== تحضير =="
adb wait-for-device
adb install -r -g -d "$APK" > "$DIR/install.log" 2>&1 || { tail -10 "$DIR/install.log"; exit 1; }
adb shell pm clear $APP >/dev/null 2>&1
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
adb shell input keyevent KEYCODE_MENU >/dev/null 2>&1
sleep 2
adb shell am start -W -n $APP/com.ryanheise.audioservice.AudioServiceActivity > "$DIR/start.log" 2>&1
say "  start=$(grep -E 'Status|TotalTime' "$DIR/start.log" | tr '\n' ' ')"
sleep 18
a=0
while [ $a -lt 4 ]; do
  dump h0 || true
  [ "$(has "$DIR/h0.xml" "الفاتحة")" = yes ] && { say "  app_tree_ok_attempt=$a"; break; }
  adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1; sleep 2
  adb shell am start -n $APP/com.ryanheise.audioservice.AudioServiceActivity >/dev/null 2>&1
  sleep 10; a=$((a+1))
done

say "== تشغيل تلاوة عشان إشعار المشغّل =="
ROW="$(ui center "$DIR/h0.xml" "الفاتحة" 2>/dev/null)"; [ -z "$ROW" ] && ROW="585 1450"
say "  row_coord=$ROW"
set -- $ROW; adb shell input tap "$1" "$2" >/dev/null 2>&1
sleep 10
dump s1 || true
say "  surah_has_play=$(has "$DIR/s1.xml" "تشغيل")"
if [ "$(has "$DIR/s1.xml" "تشغيل")" = yes ]; then say "  play_coord=$(tapx "$DIR/s1.xml" "تشغيل")"; sleep 10; fi
say "  file=$(adb shell run-as $APP ls app_flutter/audio_v2/7/ 2>&1 | tr -d '\r' | tr '\n' ' ')"

say "== قنوات الإشعارات =="
adb shell dumpsys notification --noredact 2>/dev/null > "$DIR/notif.txt"
say "  notif_dump_bytes=$(stat -c%s "$DIR/notif.txt")"
grep -nE "com\.tarteel\.app" "$DIR/notif.txt" | head -20 | sed 's/^/    /'
say "  --- mChannel/channel lines ---"
grep -nE "mChannel=|channel=|Channel\{" "$DIR/notif.txt" | grep -i -E "tarteel|tarteel" | head -20 | sed 's/^/    /'
say "  --- كل القنوات المذكورة ---"
grep -oE "channel=\{[^}]*\}" "$DIR/notif.txt" | sort -u | head -20 | sed 's/^/    /'

say "== الإشعارات المنشورة من التطبيق (NotificationRecord) =="
python3 - "$DIR/notif.txt" <<'PY' | sed 's/^/    /'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
blocks=re.split(r'\n\s*NotificationRecord\(', t)
n=0
for b in blocks[1:]:
    if 'com.tarteel.app' not in b[:400]: continue
    n+=1
    head=b[:200].replace('\n',' ')
    print("---- record %d: %s" % (n, head[:120]))
    for line in b.splitlines():
        s=line.strip()
        if any(k in s for k in ('pkg=','id=','channel=','actions=','android.title','android.text','flags=','icon=','tickerText','template=')):
            print("   ", s[:400])
    m=re.search(r'actions=\[(.*?)\]\s*$', b, re.S|re.M)
    if m: print("    ACTIONS_RAW:", m.group(1)[:800].replace('\n',' '))
print("total_records", n)
PY
say "  --- كل سطور actions في الملف ---"
grep -n "actions=" "$DIR/notif.txt" | head -10 | cut -c1-600 | sed 's/^/    /'

say "== ألارمات مجدولة للتطبيق (تذكيرات/أذان) =="
adb shell dumpsys alarm 2>/dev/null | grep -i -B1 -A3 "tarteel" | head -40 | sed 's/^/    /'

say "== الويدجت =="
say "  appwidget_dump:"
adb shell dumpsys appwidget 2>/dev/null | grep -i -B2 -A6 "tarteel" | head -40 | sed 's/^/    /'
say "  providers=$(adb shell dumpsys appwidget 2>/dev/null | grep -c 'com.tarteel.app')"

say "== لقطة الشريط المنسدل =="
adb shell cmd statusbar expand-notifications >/dev/null 2>&1
sleep 3
shot shade
b64 shade
adb shell cmd statusbar collapse >/dev/null 2>&1
sleep 2

say "== محاولة إضافة الويدجت للشاشة الرئيسية =="
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 4
adb shell input swipe 540 1400 540 1400 900 >/dev/null 2>&1
sleep 3
shot launcher_menu
dump lm || true
say "  launcher_menu_bytes=$(stat -c%s "$DIR/lm.xml" 2>/dev/null)"
ui descs "$DIR/lm.xml" 2>/dev/null | head -25 | sed 's/^/    /'
WID="$(ui centerx "$DIR/lm.xml" "Widgets" 2>/dev/null)"
[ -z "$WID" ] && WID="$(ui center "$DIR/lm.xml" "Widget" 2>/dev/null)"
say "  widgets_coord=${WID:-none}"
if [ -n "$WID" ]; then
  set -- $WID; adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 5
  shot widget_picker
  dump wp || true
  ui descs "$DIR/wp.xml" 2>/dev/null | grep -iE "tarteel|quran|ترتيل" | head -10 | sed 's/^/    /'
  say "  picker_has_app=$(ui has "$DIR/wp.xml" "tarteel" >/dev/null 2>&1 && echo yes || echo no)"
fi
say "== النتيجة =="
say "  notif_dump=notify/notif.txt ($(stat -c%s "$DIR/notif.txt" 2>/dev/null) بايت)"
echo "## notif_dump_bytes: $(stat -c%s "$DIR/notif.txt" 2>/dev/null)" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
exit 0
