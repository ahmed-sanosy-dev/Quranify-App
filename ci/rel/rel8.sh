#!/usr/bin/env bash
# v8 — الصوت الفعلي في التلاوة المتصلة على v1.0.12.
# السؤال: الصوت بيطلع؟ وبعدين: الإيقاف بيوقف، والتشغيل بيرجّع؟
# مش بالشكل: بقياس من النظام (dumpsys audio · media_session كامل · audio_flinger)،
# والصورة بتبقى تأكيد للشكل مش دليل على الصوت.
# دروس الرنات اللي فاتت: hide_error_dialogs=1 · topResumedActivity مش mCurrentFocus ·
# ٣ لفات دايلوج لكل نداء + سقف ٦ دوسات · كل نداء adb ليه timeout · سقف زمني كلي.
set +e
APP=com.tarteel.app
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
APK="${APK_PATH:-apk/app-x86_64-release.apk}"
HARNESS_SHA="$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
VLABEL="v8"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
adb_() { timeout 25 adb "$@"; }
hard() { if [ "$SECONDS" -gt "${HARD_LIMIT:-1500}" ]; then say "  HARD_STOP=elapsed_${SECONDS}s"; restore; exit 0; fi; }
restore() { adb_ shell settings put global hide_error_dialogs 0 >/dev/null 2>&1; say "  hide_error_dialogs_restored=$(adb_ shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"; }
say "== قياس الصوت في التلاوة المتصلة (${VLABEL}) =="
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
        if not n["box"]: continue
        ok = any((v == needle) if exact else (needle in v) for v in labels(n))
        if ok and (n["clickable"] or not only_clickable): r.append(n)
    r.sort(key=lambda n: n["box"][1]); return r
def ctr(b): return "%d %d" % ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2)
def pick(needle):
    for ex, cl in ((True, False), (True, True), (False, True)):
        h = sel(needle, ex, cl)
        if h: return ctr(h[0]["box"])
    return "NONE"
if cmd == "has":
    print("YES" if sel(sys.argv[3], False, False) else "NO")
elif cmd == "count":
    print(len(sel(sys.argv[3], False, False)))
elif cmd == "tap":
    print(pick(sys.argv[3]))
elif cmd == "nav":
    needle, ymin = sys.argv[3], int(sys.argv[4])
    h = [n for n in ns if n["box"] and n["box"][1] >= ymin and any(v.strip() == needle for v in labels(n))]
    h.sort(key=lambda n: n["box"][1]); print(ctr(h[0]["box"]) if h else "NONE")
elif cmd == "name":
    needle, ymin = sys.argv[3], int(sys.argv[4])
    h = [n for n in ns if n["box"] and n["box"][1] >= ymin and any(needle in v for v in labels(n))]
    h.sort(key=lambda n: n["box"][1]); print(ctr(h[0]["box"]) if h else "NONE")
elif cmd == "top":
    ymax = int(sys.argv[3])
    for n in ns:
        if n["box"] and n["box"][1] < ymax and n["clickable"]:
            print("%s | %s" % (n["box"], (n["desc"] or n["text"] or "")[:60]))
elif cmd == "text":
    got = False
    for n in ns:
        for v in labels(n):
            if sys.argv[3] in v:
                print("%r box=%s clickable=%s" % (v[:200], n["box"], n["clickable"])); got = True
    if not got: print("NONE")
elif cmd == "all":
    for n in ns:
        v = (n["desc"] or n["text"] or "").strip()
        if v: print("%s | %s" % (n["box"], v[:170]))
PYEOF
ui() { python3 "$UX" "$@"; }
dump() {
  adb_ shell rm -f /sdcard/w.xml >/dev/null 2>&1
  timeout 40 adb shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
  local sz
  sz="$(adb_ shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
  if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
    adb_ shell cat /sdcard/w.xml > "$DIR/$1.xml" 2>/dev/null
    say "  dump_$1=ok bytes=$sz"; return 0
  fi
  printf '<hierarchy></hierarchy>' > "$DIR/$1.xml"; say "  dump_$1=FAIL"; return 1
}
shot() { timeout 40 adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png bytes=$(stat -c%s "$DIR/$1.png" 2>/dev/null)"; }
focus() { adb_ shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-110; }
resumed() { adb_ shell dumpsys activity activities 2>/dev/null | grep -m1 -E "topResumedActivity|mResumedActivity" | tr -d '\r' | cut -c1-110; }
tapxy() { set -- $1; adb_ shell input tap "$1" "$2" >/dev/null 2>&1; }

# قياس الصوت: كل مصادر النظام، والتطبيق منسوب لـpid بتاعه.
audio_probe() {
  local tag="$1" PID LINE
  PID="$(adb_ shell pidof $APP 2>/dev/null | tr -d '\r' | awk '{print $1}')"
  say "  ${tag}_pid=${PID:-NONE}"
  adb_ shell dumpsys audio > "$DIR/audio_$tag.txt" 2>/dev/null
  adb_ shell dumpsys media_session > "$DIR/ms_$tag.txt" 2>/dev/null
  adb_ shell dumpsys audio_flinger > "$DIR/af_$tag.txt" 2>/dev/null
  say "  ${tag}_audio_bytes=$(stat -c%s "$DIR/audio_$tag.txt" 2>/dev/null)"
  say "  ${tag}_started_lines=$(grep -c 'state:started' "$DIR/audio_$tag.txt" 2>/dev/null)"
  say "  ${tag}_paused_lines=$(grep -c 'state:paused' "$DIR/audio_$tag.txt" 2>/dev/null)"
  if [ -n "${PID:-}" ]; then
    LINE="$(grep -E "u/pid:[0-9]+/$PID" "$DIR/audio_$tag.txt" | head -1 | sed 's/^ *//' | cut -c1-200)"
    say "  ${tag}_app_audio_line=${LINE:-NONE}"
    case "$LINE" in
      *state:started*) say "  ${tag}_app_state=started";;
      *state:paused*)  say "  ${tag}_app_state=paused";;
      *)               say "  ${tag}_app_state=no_player_line";;
    esac
  else
    say "  ${tag}_app_state=NO_PID"
  fi
  say "  ${tag}_ms_states=$(grep -o 'state=[A-Za-z]*' "$DIR/ms_$tag.txt" 2>/dev/null | sort | uniq -c | tr '\n' ' ' | tr -s ' ')"
  say "  ${tag}_ms_active_true=$(grep -c 'active=true' "$DIR/ms_$tag.txt" 2>/dev/null)"
  say "  ${tag}_ms_tarteel_lines=$(grep -c -i 'com.tarteel.app' "$DIR/ms_$tag.txt" 2>/dev/null)"
  grep -i -B1 -A4 'com.tarteel.app' "$DIR/ms_$tag.txt" 2>/dev/null | head -24 | sed 's/^/    ms| /' >> "$DIR/say.log"
  say "  ${tag}_af_active_tracks=$(grep -c -i 'active track' "$DIR/af_$tag.txt" 2>/dev/null)"
  grep -i -E 'Standby:|sample rate|active track' "$DIR/af_$tag.txt" 2>/dev/null | head -6 | sed 's/^/    af| /' >> "$DIR/say.log"
}

DSEQ=0
GTAPS=0
clear_dialogs() {
  local i=0 xy name
  while [ $i -lt 3 ]; do
    i=$((i+1)); hard
    DSEQ=$((DSEQ+1)); name="d$DSEQ"
    dump "$name" >/dev/null 2>&1
    xy="NONE"
    for nd in "Allow" "السماح" "فهمت" "Wait" "Close app"; do
      xy="$(ui tap "$DIR/$name.xml" "$nd")"
      [ "$xy" != "NONE" ] && { say "  dialog_${DSEQ}_tap=${nd}@${xy}"; break; }
    done
    if [ "$xy" = "NONE" ]; then say "  dialogs=clear_at_$DSEQ"; return 0; fi
    if [ "$GTAPS" -ge 6 ]; then say "  dialogs=GLOBAL_CAP taps=$GTAPS"; return 1; fi
    GTAPS=$((GTAPS+1)); tapxy "$xy"; sleep 3
  done
  say "  dialogs=BLOCKED_after_call_$DSEQ taps=$GTAPS"; return 1
}

start_app() {
  local k=0 f r
  adb_ shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
  adb_ shell wm dismiss-keyguard >/dev/null 2>&1
  while [ $k -lt 3 ]; do
    k=$((k+1)); hard
    adb_ shell am start -W -n "$APP/com.tarteel.app.MainActivity" > "$DIR/amstart_$k.txt" 2>&1
    say "  amstart_${k}=$(tr '\n' ' ' < "$DIR/amstart_$k.txt" | cut -c1-120)"
    sleep 6
    clear_dialogs
    f="$(focus)"; r="$(resumed)"
    say "  amstart_${k}_focus=${f}"; say "  amstart_${k}_resumed=${r}"
    case "${f}${r}" in *com.tarteel.app*) say "  start_app=OK"; return 0;; esac
  done
  say "  start_app=BLOCKED"; return 1
}

say "== 1) إخفاء دايلوجات النظام =="
i=0
while [ $i -lt 40 ]; do
  b="$(adb_ shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"
  [ "$b" = "1" ] && { say "  boot_completed_after=${i}0s"; break; }
  sleep 10; i=$((i+1)); hard
done
adb_ shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
say "  hide_error_dialogs=$(adb_ shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"
sleep 10

say "== 2) التنصيب =="
if [ -n "${APK:-}" ] && [ -f "$APK" ]; then
  timeout 180 adb install -r "$APK" > "$DIR/install.txt" 2>&1
  say "  install=$(tail -1 "$DIR/install.txt" | tr -d '\r')"
fi
say "  version=$(adb_ shell dumpsys package $APP 2>/dev/null | grep -m1 versionName | tr -d '\r ' )"
say "  version_code=$(adb_ shell dumpsys package $APP 2>/dev/null | grep -m1 versionCode | tr -d '\r ' )"
PKG_PATH="$(adb_ shell pm path $APP 2>/dev/null | tr -d '\r' | head -1 | sed 's/^package://')"
say "  pm_path=${PKG_PATH:-NONE}"
if [ -n "${PKG_PATH:-}" ]; then
  adb_ pull "$PKG_PATH" /tmp/installed_base.apk >/dev/null 2>&1
  say "  device_apk_sha256=$(sha256sum /tmp/installed_base.apk 2>/dev/null | cut -d' ' -f1)"
  say "  device_apk_bytes=$(stat -c%s /tmp/installed_base.apk 2>/dev/null)"
fi
say "== 2ب) خط الأساس: الصوت قبل أي تشغيل =="
audio_probe BOOT

say "== 3) الفتح =="
if ! start_app; then
  say "  RESULT=BLOCKED start_app"
  shot rel8_blocked
  restore
  say "== نهاية ${VLABEL} =="
  exit 0
fi
dump shell0; shot rel8_shell0
say "  shell0_texts=$(ui all "$DIR/shell0.xml" | wc -l)"

say "== 4) التبويب ← البقرة =="
NAVXY="$(ui nav "$DIR/shell0.xml" "المصحف" 2100)"
say "  rel_nav_mushaf_xy=${NAVXY}"
if [ "$NAVXY" = "NONE" ]; then say "  RESULT=BLOCKED nav_tab_not_found"; shot rel8_blocked; restore; exit 0; fi
tapxy "$NAVXY"; sleep 5; hard
if ! clear_dialogs; then say "  RESULT=BLOCKED dialogs_after_nav"; restore; exit 0; fi
dump afternav; shot rel8_afternav
say "  afternav_texts=$(ui all "$DIR/afternav.xml" | wc -l)"
SURAHXY="$(ui name "$DIR/afternav.xml" "البقرة" 400)"
say "  rel_surah_row=${SURAHXY} name=البقرة"
if [ "$SURAHXY" = "NONE" ]; then say "  RESULT=BLOCKED surah_row_not_found"; restore; exit 0; fi
tapxy "$SURAHXY"; sleep 10; hard
clear_dialogs
if dump page; then say "  page_tree=OK"; else say "  page_tree=FAIL"; fi
shot rel8_page
say "  page_texts=$(ui all "$DIR/page.xml" | wc -l)"

say "== 5) الصوت بعد فتح السورة (قبل أي دوسة) =="
audio_probe P0
say "  P0_has_mottasela=$(ui has "$DIR/page.xml" "متصلة")"
ui text "$DIR/page.xml" "متصلة" | head -3 | while read -r l; do say "    P0_mottasela_node=$l"; done

# زر الإيقاف المؤقت في الكارت. الشجرة على صفحة §19 مش بتتطلع، فالإحداثي من
# صورة الرن السابق (1080x2400): مركز الزرار (835,1950). لو الشجرة طلعت، بنستخدمها.
PAUSE_XY="$(ui tap "$DIR/page.xml" "إيقاف مؤقت")"
PAUSE_SRC="tree"
[ "$PAUSE_XY" = "NONE" ] && { PAUSE_XY="$(ui tap "$DIR/page.xml" "إيقاف")"; }
if [ "$PAUSE_XY" = "NONE" ]; then PAUSE_XY="835 1950"; PAUSE_SRC="pixel_from_prev_run"; fi
say "  pause_xy=${PAUSE_XY} src=${PAUSE_SRC}"
say "== 6) دوسة إيقاف ⇒ الحالة تتغيّر؟ =="
tapxy "$PAUSE_XY"; sleep 6
audio_probe PAUSE
shot rel8_pause
say "== 7) دوسة تشغيل ⇒ ترجع؟ =="
tapxy "$PAUSE_XY"; sleep 8
audio_probe PLAY
shot rel8_play

say "== 8) أيقونة التشغيل في الرأس =="
if dump head; then
  say "  head_tree=OK"
  ui top "$DIR/head.xml" 400 | head -10 | while read -r l; do say "    head_clickable=$l"; done
  HXY="$(ui tap "$DIR/head.xml" "تشغيل")"
  say "  header_play_xy=${HXY}"
  if [ "$HXY" != "NONE" ]; then
    audio_probe HEAD_BEFORE
    tapxy "$HXY"; sleep 8
    audio_probe HEAD_AFTER
    shot rel8_header
  fi
else
  say "  head_tree=FAIL"
fi
restore
say "== نهاية ${VLABEL} =="
