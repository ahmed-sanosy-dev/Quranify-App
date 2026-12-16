#!/usr/bin/env bash
# تحقّق النسخة المسلَّمة على الجهاز — مفيش صور هنا، تحقّق بس.
# 1) نصّب نفس الـAPK اللي في الـrelease (x86_64، بدون -g) ونسجّل بصمته على الجهاز.
# 2) نفتح التطبيق ونتأكد إن الفوكس على com.tarteel.app/MainActivity — بعد ما نقفل
#    أي دايلوج نظام (ANR بتاع اللانشر) وأي إذن إشعارات وأي جولة تعريفية («فهمت»).
#    رن 49833396790 فشل هنا: دايلوج «Pixel Launcher isn't responding» سرق الفوكس
#    والتطبيق كان مفتوح وراه — فالحل مش إعادة محاولة عمياء، الحل نقفل الدايلوج.
# 3) تبويب «المصحف» في الشريط السفلي ← دوسة على أول سورة ← لازم صفحة المصحف (§19):
#    بيل الجزء + رقم الصفحة + البسملة سطر مستقل. ونسجّل لو ظهر سطح السورة القديم.
# 4) ندوس تشغيل ونسجّل هل الصوت بدأ من عملية التطبيق فعلاً (state:started على pid التطبيق).
set +e
APP=com.tarteel.app
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
APK="${APK_PATH:-apk/app-x86_64-release.apk}"
[ -f "$APK" ] || APK="$(find . -name 'app-x86_64-release.apk' 2>/dev/null | head -1)"
HARNESS_SHA="$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
say "== تحقّق النسخة المسلَّمة v1.0.10-test20 =="
say "  harness_sha=${HARNESS_SHA:-UNKNOWN}"
say "  apk_path=${APK:-NONE}"
if [ -n "${APK:-}" ] && [ -f "$APK" ]; then
  say "  apk_file_sha256=$(sha256sum "$APK" | cut -d' ' -f1)"
  say "  apk_file_bytes=$(stat -c%s "$APK")"
fi

UX="$DIR/uix.py"
cat > "$UX" <<'PYEOF'
import re, sys
def nodes(path):
    t = open(path, encoding="utf-8", errors="replace").read()
    out = []
    for tag in re.findall(r"<node\b[^>]*>", t, re.S):
        a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
        desc = a.get("content-desc") or ""
        for k, v in (("&#10;", "\n"), ("&amp;", "&"), ("&quot;", '"'), ("&lt;", "<"),
                     ("&gt;", ">"), ("&#39;", "'"), ("&apos;", "'")):
            desc = desc.replace(k, v)
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
        out.append(dict(desc=desc, text=a.get("text") or "",
                        box=tuple(int(x) for x in m.groups()) if m else None,
                        clickable=a.get("clickable") == "true"))
    return out
cmd, path = sys.argv[1], sys.argv[2]
ns = nodes(path)
def hits(needle, match="contains"):
    r = [n for n in ns if n["box"] and (any(v == needle for v in (n["desc"], n["text"])) if match == "exact"
                                        else any(needle in v for v in (n["desc"], n["text"])))]
    r.sort(key=lambda n: n["box"][1]); return r
def ctr(b): return "%d %d" % ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2)
if cmd == "has":
    print("YES" if hits(sys.argv[3]) else "NO")
elif cmd == "count":
    print(len(hits(sys.argv[3])))
elif cmd == "tap":
    h = hits(sys.argv[3])
    print(ctr(h[0]["box"]) if h else "NONE")
elif cmd == "nav":
    needle, ymin = sys.argv[3], int(sys.argv[4])
    h = [n for n in ns if n["box"] and n["box"][1] >= ymin
         and any(v.strip() == needle for v in (n["desc"], n["text"]))]
    h.sort(key=lambda n: n["box"][1])
    print(ctr(h[0]["box"]) if h else "NONE")
elif cmd == "digit":
    for n in ns:
        for v in (n["desc"], n["text"]):
            s = (v or "").strip()
            if s and re.fullmatch(r"[\u0660-\u0669]{1,3}", s):
                print("%s | %s" % (s, n["box"]))
elif cmd == "text":
    got = False
    for n in ns:
        for v in (n["desc"], n["text"]):
            if v and sys.argv[3] in v:
                print("%r box=%s" % (v[:200], n["box"])); got = True
    if not got: print("NONE")
elif cmd == "all":
    for n in ns:
        v = (n["desc"] or n["text"] or "").strip()
        if v: print("%s | %s" % (n["box"], v[:160]))
PYEOF

ui() { python3 "$UX" "$@"; }
dump() {
  local a=0 sz
  while [ $a -lt 3 ]; do
    adb shell rm -f /sdcard/w.xml >/dev/null 2>&1
    adb shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
    sz="$(adb shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
    if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
      adb shell cat /sdcard/w.xml > "$DIR/$1.xml" 2>/dev/null
      say "  dump_$1=ok bytes=$sz"; return 0
    fi
    sleep 2; a=$((a+1))
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$1.xml"; say "  dump_$1=FAIL"; return 1
}
shot() { adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png bytes=$(stat -c%s "$DIR/$1.png" 2>/dev/null)"; }
focus() { adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-120; }
resumed() { adb shell dumpsys activity activities 2>/dev/null | grep -m1 mResumedActivity | tr -d '\r' | cut -c1-110; }
tapxy() { set -- $1; adb shell input tap "$1" "$2" >/dev/null 2>&1; }

wait_boot() {
  local i=0 b
  while [ $i -lt 60 ]; do
    b="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"
    [ "$b" = "1" ] && { say "  boot_completed_after=${i}0s"; return 0; }
    sleep 10; i=$((i+1))
  done
  say "  boot_completed=TIMEOUT"; return 1
}

# أي دايلوج نظام واقف فوق التطبيق: ANR بتاع اللانشر · إذن الإشعارات · الجولة التعريفية.
# كل واحد منها بيسرق الفوكس من التطبيق، ولازم يتقفل قبل أي قياس تنقّل.
dialogs() {
  local i=0 xy
  while [ $i -lt 10 ]; do
    dump "dg_$i" >/dev/null 2>&1
    xy="$(ui tap "$DIR/dg_$i.xml" "Wait")"
    [ "$xy" = "NONE" ] && xy="$(ui tap "$DIR/dg_$i.xml" "انتظار")"
    [ "$xy" = "NONE" ] && xy="$(ui tap "$DIR/dg_$i.xml" "Close app")"
    [ "$xy" = "NONE" ] && xy="$(ui tap "$DIR/dg_$i.xml" "السماح")"
    [ "$xy" = "NONE" ] && xy="$(ui tap "$DIR/dg_$i.xml" "Allow")"
    [ "$xy" = "NONE" ] && xy="$(ui tap "$DIR/dg_$i.xml" "فهمت")"
    [ "$xy" = "NONE" ] && xy="$(ui tap "$DIR/dg_$i.xml" "تخطي")"
    [ "$xy" = "NONE" ] && xy="$(ui tap "$DIR/dg_$i.xml" "التالي")"
    if [ "$xy" = "NONE" ]; then say "  dialogs=clear_after_${i}"; return 0; fi
    say "  dialog_${i}_tap=${xy}"
    tapxy "$xy"; sleep 3; i=$((i+1))
  done
  say "  dialogs=still_dirty"
}

start_app() {
  local k=0 f
  adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
  adb shell wm dismiss-keyguard >/dev/null 2>&1
  say "  resolve_activity=$(adb shell cmd package resolve-activity --brief $APP 2>&1 | tail -1 | tr -d '\r' | cut -c1-90)"
  while [ $k -lt 6 ]; do
    adb shell am start -W -n "$APP/com.tarteel.app.MainActivity" > "$DIR/amstart_$k.txt" 2>&1
    say "  amstart_${k}=$(tr '\n' ' ' < "$DIR/amstart_$k.txt" | cut -c1-140)"
    sleep 5
    dialogs
    sleep 2
    f="$(focus)"
    say "  amstart_${k}_focus=${f}"
    say "  amstart_${k}_resumed=$(resumed)"
    case "$f" in
      *com.tarteel.app*) say "  start_app=OK"; return 0;;
    esac
    k=$((k+1))
  done
  say "  start_app=FAILED focus=$(focus)"
  return 1
}

say "== 1) التنصيب =="
wait_boot
sleep 15
dialogs
if [ -n "${APK:-}" ] && [ -f "$APK" ]; then
  adb install -r "$APK" > "$DIR/install.txt" 2>&1
  say "  install=$(tail -1 "$DIR/install.txt" | tr -d '\r')"
fi
say "  version=$(adb shell dumpsys package $APP 2>/dev/null | grep -m1 versionName | tr -d '\r ' )"
say "  version_code=$(adb shell dumpsys package $APP 2>/dev/null | grep -m1 versionCode | tr -d '\r ' )"
PKG_PATH="$(adb shell pm path $APP 2>/dev/null | tr -d '\r' | head -1 | sed 's/^package://')"
say "  pm_path=${PKG_PATH:-NONE}"
if [ -n "${PKG_PATH:-}" ]; then
  adb pull "$PKG_PATH" /tmp/installed_base.apk >/dev/null 2>&1
  say "  device_apk_sha256=$(sha256sum /tmp/installed_base.apk 2>/dev/null | cut -d' ' -f1)"
  say "  device_apk_bytes=$(stat -c%s /tmp/installed_base.apk 2>/dev/null)"
fi

say "== 2) الفتح =="
start_app
dump shell0; shot rel_shell0
say "  shell0_focus=$(focus)"
say "  shell0_texts=$(ui all "$DIR/shell0.xml" | wc -l)"
ui all "$DIR/shell0.xml" > "$DIR/shell0_texts.txt" 2>/dev/null

say "== 3) تبويب المصحف في الشريط السفلي =="
NAVXY="$(ui nav "$DIR/shell0.xml" "المصحف" 2100)"
say "  rel_nav_mushaf_xy=${NAVXY}"
if [ "$NAVXY" != "NONE" ]; then
  tapxy "$NAVXY"; sleep 4
  dialogs
  dump afternav; shot rel_afternav
  say "  afternav_focus=$(focus)"
  say "  afternav_texts=$(ui all "$DIR/afternav.xml" | wc -l)"
  ui all "$DIR/afternav.xml" > "$DIR/afternav_texts.txt" 2>/dev/null
  say "  afternav_old_surface_icons=$(ui count "$DIR/afternav.xml" "خيارات السورة")"
  say "  afternav_has_surat_tabs=$(ui has "$DIR/afternav.xml" "السور")"
else
  say "  rel_path=NAV_TAB_NOT_FOUND"
fi

say "== 4) دوسة على أول سورة =="
SURAHXY="$(ui tap "$DIR/afternav.xml" "آيات")"
say "  rel_surah_row=${SURAHXY}"
if [ "$SURAHXY" != "NONE" ]; then
  tapxy "$SURAHXY"; sleep 5
  dialogs
  dump page; shot rel_page
  say "  page_focus=$(focus)"
  ui all "$DIR/page.xml" > "$DIR/page_texts.txt" 2>/dev/null
  say "  page_texts=$(wc -l < "$DIR/page_texts.txt")"
  say "  page_basmala=$(ui has "$DIR/page.xml" "بِسْمِ")"
  ui text "$DIR/page.xml" "بِسْمِ" | head -3 | while read -r l; do say "    basmala_node=$l"; done
  say "  page_juz_band=$(ui has "$DIR/page.xml" "الجزء")"
  ui text "$DIR/page.xml" "الجزء" | head -3 | while read -r l; do say "    juz_node=$l"; done
  say "  page_pageno_digits:"; ui digit "$DIR/page.xml" | head -6 | while read -r l; do say "    digit_node=$l"; done
  say "  page_old_surface_icons=$(ui count "$DIR/page.xml" "خيارات السورة")"
  say "  page_old_surface_meta=$(ui count "$DIR/page.xml" "آيات")"
else
  say "  rel_surah_row=NONE"
fi

say "== 5) التشغيل =="
PLAY_NEEDLE=""
for nd in "تشغيل" "استمع" "استماع" "شغّل" "play"; do
  xy="$(ui tap "$DIR/page.xml" "$nd")"
  if [ "$xy" != "NONE" ]; then PLAY_NEEDLE="$nd"; PLAY_XY="$xy"; break; fi
done
say "  rel_play_needle=${PLAY_NEEDLE:-NONE} xy=${PLAY_XY:-NONE}"
if [ -n "${PLAY_NEEDLE:-}" ]; then
  tapxy "$PLAY_XY"; sleep 9
  PID="$(adb shell pidof $APP 2>/dev/null | tr -d '\r' | awk '{print $1}')"
  say "  rel_app_pid=${PID:-NONE}"
  adb shell dumpsys audio > "$DIR/audio.txt" 2>/dev/null
  adb shell dumpsys media_session > "$DIR/media_session.txt" 2>/dev/null
  say "  audio_bytes=$(stat -c%s "$DIR/audio.txt" 2>/dev/null)"
  if [ -n "${PID:-}" ]; then
    LINE="$(grep -E "u/pid:[0-9]+/$PID" "$DIR/audio.txt" | head -1 | sed 's/^ *//' | cut -c1-160)"
    say "  rel_audio_line=${LINE:-NONE}"
    case "$LINE" in *state:started*) say "  rel_audio_started=1";; *) say "  rel_audio_started=0";; esac
    say "  rel_media_session=$(grep -i -m1 'com.tarteel.app' "$DIR/media_session.txt" | sed 's/^ *//' | cut -c1-140)"
    grep -n "state=PlaybackState" "$DIR/media_session.txt" | head -2 | while read -r l; do say "    session=$l"; done
  else
    say "  rel_audio_started=UNMEASURED_NO_PID"
  fi
  dump pageplay >/dev/null 2>&1
  say "  pageplay_playback_ui=$(ui count "$DIR/pageplay.xml" "إيقاف")"
  shot rel_pageplay
else
  say "  rel_audio_started=UNMEASURED_NO_PLAY_CONTROL"
fi

say "== نهاية تحقّق النسخة =="
