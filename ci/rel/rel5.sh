#!/usr/bin/env bash
# تحقّق النسخة المسلَّمة على الجهاز — v5.
# v1 فشل: دايلوج ANR بتاع اللانشر سرق الفوكس. v2 فشل: الدوس بمطابقة «يحتوي على»
# ضرب عنوان دايلوج الإذن («Allow ترتيل to send you notifications?») بدل زرار Allow،
# فالإذن مااتمنحش والدايلوج فضل مودال وANR رجع يطفو فوقه في لفة مابتنتهيش.
# v3: مطابقة exact · الزرار القابل للدوس قبل أي نود · الإذن قبل ANR · وtopResumedActivity.
set +e
APP=com.tarteel.app
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
APK="${APK_PATH:-apk/app-x86_64-release.apk}"
[ -f "$APK" ] || APK="$(find . -name 'app-x86_64-release.apk' 2>/dev/null | head -1)"
HARNESS_SHA="$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
say "== تحقّق النسخة المسلَّمة v1.0.10-test20 (v5) =="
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
def labels(n): return [v for v in (n["desc"], n["text"]) if v]
def sel(needle, exact, only_clickable):
    r = []
    for n in ns:
        if not n["box"]:
            continue
        ok = any((v == needle) if exact else (needle in v) for v in labels(n))
        if ok and (n["clickable"] or not only_clickable):
            r.append(n)
    r.sort(key=lambda n: n["box"][1])
    return r
def ctr(b): return "%d %d" % ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2)
def pick(needle):
    # exact → exact+clickable → clickable-contains. العنوان مش قابل للدوس، فبيسقط.
    for ex, cl in ((True, False), (True, True), (False, True)):
        h = sel(needle, ex, cl)
        if h:
            return ctr(h[0]["box"])
    return "NONE"
if cmd == "has":
    print("YES" if sel(sys.argv[3], False, False) else "NO")
elif cmd == "count":
    print(len(sel(sys.argv[3], False, False)))
elif cmd == "tap":
    print(pick(sys.argv[3]))
elif cmd == "tapon":
    print(pick(sys.argv[3]))
elif cmd == "nav":
    needle, ymin = sys.argv[3], int(sys.argv[4])
    h = [n for n in ns if n["box"] and n["box"][1] >= ymin
         and any(v.strip() == needle for v in labels(n))]
    h.sort(key=lambda n: n["box"][1])
    print(ctr(h[0]["box"]) if h else "NONE")
elif cmd == "name":
    needle, ymin = sys.argv[3], int(sys.argv[4])
    h = [n for n in ns if n["box"] and n["box"][1] >= ymin and any(needle in v for v in labels(n))]
    h.sort(key=lambda n: n["box"][1])
    print(ctr(h[0]["box"]) if h else "NONE")
elif cmd == "plays":
    pat = re.compile(r"(تشغيل|استمع|استماع|شغّل|play|آية-آية)", re.I)
    for n in ns:
        if n["box"] and n["clickable"] and any(pat.search(v) for v in labels(n)):
            print("%s | %s" % (n["box"], (n["desc"] or n["text"])[:60]))
elif cmd == "row":
    # أول صف سورة: نود فيه «آيات» أو «آية» وبيبدأ تحت ٤٠٠px
    h = [n for n in ns if n["box"] and n["box"][1] >= 400
         and any(("آيات" in v or "آية" in v) for v in labels(n))]
    h.sort(key=lambda n: n["box"][1])
    print(ctr(h[0]["box"]) if h else "NONE")
elif cmd == "digit":
    for n in ns:
        for v in labels(n):
            s = (v or "").strip()
            if s and re.fullmatch(r"[\u0660-\u0669]{1,3}", s):
                print("%s | %s" % (s, n["box"]))
elif cmd == "text":
    got = False
    for n in ns:
        for v in labels(n):
            if sys.argv[3] in v:
                print("%r box=%s" % (v[:200], n["box"])); got = True
    if not got: print("NONE")
elif cmd == "all":
    for n in ns:
        v = (n["desc"] or n["text"] or "").strip()
        if v: print("%s | %s" % (n["box"], v[:160]))
PYEOF

ui() { python3 "$UX" "$@"; }
# v3 فشل في dump صفحة المصحف (3 محاولات عادية). v4 بيجرّب --compressed كمان
# وبيستنى 4 ثواني بين المحاولات؛ ولو فشل برضه بيسجّل الفشل وخلاص — مفيش طريقة تالتة.
dump() {
  local a=0 sz mode
  while [ $a -lt 3 ]; do
    for mode in "" "--compressed"; do
      adb shell rm -f /sdcard/w.xml >/dev/null 2>&1
      adb shell uiautomator dump $mode /sdcard/w.xml >/dev/null 2>&1
      sz="$(adb shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
      if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
        adb shell cat /sdcard/w.xml > "$DIR/$1.xml" 2>/dev/null
        say "  dump_$1=ok bytes=$sz mode=${mode:-plain}"; return 0
      fi
    done
    sleep 4; a=$((a+1))
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$1.xml"; say "  dump_$1=FAIL"; return 1
}
shot() { adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png bytes=$(stat -c%s "$DIR/$1.png" 2>/dev/null)"; }
focus() { adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-120; }
resumed() { adb shell dumpsys activity activities 2>/dev/null | grep -m1 -E "topResumedActivity|mResumedActivity" | tr -d '\r' | cut -c1-120; }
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

# دايلوجات فوق التطبيق: الإذن أولًا (هو المودال)، بعدين ANR بتاع اللانشر، بعدين الجولة.
# كل دوسة بمطابقة exact على الزرار، ومفيش دوس على نود مش قابل للدوس.
# لو الشجرة مابتتغيّرش ٣ لفات ورا بعض، بنخرج بـdialogs=no_progress بدل لفة مفتوحة.
dialogs() {
  local i=0 xy prev="" cur stall=0
  while [ $i -lt 12 ]; do
    dump "dg_$i" >/dev/null 2>&1
    cur="$(md5sum "$DIR/dg_$i.xml" 2>/dev/null | cut -d' ' -f1)"
    if [ "$cur" = "$prev" ]; then stall=$((stall+1)); else stall=0; fi
    prev="$cur"
    if [ $stall -ge 3 ]; then say "  dialogs=no_progress_after_${i}"; return 0; fi
    xy="NONE"
    for nd in "Allow" "السماح" "Wait" "انتظار" "Close app" "فهمت" "تخطي" "التالي" "إغلاق التطبيق"; do
      xy="$(ui tap "$DIR/dg_$i.xml" "$nd")"
      [ "$xy" != "NONE" ] && { say "  dialog_${i}_tap=${nd}@${xy}"; break; }
    done
    if [ "$xy" = "NONE" ]; then say "  dialogs=clear_after_${i}"; return 0; fi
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
say "  shell0_tour_fahmt=$(ui count "$DIR/shell0.xml" "فهمت")"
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
# v3 داس أول صف فطلع على الفاتحة، وفيها البسملة هي الآية ١ نفسها فشرط
# «البسملة سطر مستقل» مش قابل للقياس. البقرة هي الحالة اللي تفرّق.
SURAHXY="$(ui name "$DIR/afternav.xml" "البقرة" 400)"
say "  rel_surah_row=${SURAHXY} name=البقرة"
if [ "$SURAHXY" != "NONE" ]; then
  tapxy "$SURAHXY"; sleep 8
  dialogs
  if dump page; then PAGE_TREE=OK; say "  page_tree=OK"; else PAGE_TREE=FAIL; say "  page_tree=FAIL"; fi
  shot rel_page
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

# قياس الصوت من غير شجرة: dumpsys audio + media_session، ومنسوبه لـpid التطبيق.
audio_probe() {
  local PID LINE MS
  PID="$(adb shell pidof $APP 2>/dev/null | tr -d '\r' | awk '{print $1}')"
  say "  ${1}_app_pid=${PID:-NONE}"
  adb shell dumpsys audio > "$DIR/audio_$1.txt" 2>/dev/null
  adb shell dumpsys media_session > "$DIR/ms_$1.txt" 2>/dev/null
  say "  ${1}_audio_bytes=$(stat -c%s "$DIR/audio_$1.txt" 2>/dev/null)"
  say "  ${1}_started_lines=$(grep -c 'state:started' "$DIR/audio_$1.txt" 2>/dev/null)"
  if [ -n "${PID:-}" ]; then
    LINE="$(grep -E "u/pid:[0-9]+/$PID" "$DIR/audio_$1.txt" | head -1 | sed 's/^ *//' | cut -c1-170)"
    say "  ${1}_audio_line=${LINE:-NONE}"
    case "$LINE" in *state:started*) say "  ${1}_audio_started=1";; *) say "  ${1}_audio_started=0";; esac
  else
    say "  ${1}_audio_started=UNMEASURED_NO_PID"
  fi
  MS="$(grep -i -m1 'com.tarteel.app' "$DIR/ms_$1.txt" | sed 's/^ *//' | cut -c1-150)"
  say "  ${1}_media_session=${MS:-NONE}"
  grep -o "state=[A-Za-z]*" "$DIR/ms_$1.txt" | head -3 | while read -r l; do say "    ${1}_session_${l}"; done
}

# (أ) السؤال اللي بيتقاس هنا: بعد فتح السورة من التبويب، هل التشغيل بدأ لوحده؟
say "== 5) (أ) بعد فتح السورة مباشرة — من غير أي دوسة زيادة =="
sleep 3
audio_probe A
say "  A_page_tree=${PAGE_TREE:-UNKNOWN}"
say "  A_play_candidates=$(ui plays "$DIR/page.xml" | wc -l)"
shot rel_A_page

# (ب) مسار الآية: دوسة على آية → «تشغيل الآية» في سطح الخيارات.
# الشجرة على صفحة §19 مش بتتطلع، فالدوسة على سطر آية ظاهر في الصورة (540,900).
say "== 6) (ب) مسار الآية =="
adb shell input tap 540 900 >/dev/null 2>&1
sleep 4
if dump sheet; then say "  sheet_tree=OK"; else say "  sheet_tree=FAIL"; fi
shot rel_B_sheet
ui all "$DIR/sheet.xml" > "$DIR/sheet_texts.txt" 2>/dev/null
say "  sheet_texts=$(wc -l < "$DIR/sheet_texts.txt")"
say "  sheet_has_tashgheel=$(ui has "$DIR/sheet.xml" "تشغيل")"
BXY="$(ui tap "$DIR/sheet.xml" "تشغيل الآية")"
[ "$BXY" = "NONE" ] && BXY="$(ui tap "$DIR/sheet.xml" "تشغيل")"
say "  B_play_xy=${BXY}"
if [ "$BXY" != "NONE" ]; then
  tapxy "$BXY"; sleep 12
  audio_probe B
  dump bplayer >/dev/null 2>&1
  say "  B_player_nodes=$(ui count "$DIR/bplayer.xml" "إيقاف")"
  say "  B_play_candidates=$(ui plays "$DIR/bplayer.xml" | wc -l)"
  shot rel_B_player
else
  say "  B_play=NOT_FOUND"
fi

say "== نهاية تحقّق النسخة =="
