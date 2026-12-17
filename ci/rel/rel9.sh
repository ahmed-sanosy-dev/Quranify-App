#!/usr/bin/env bash
# v9 — عيبين أحمد على v1.0.11: سلاسة التقليب (gfxinfo) + كارت المشغّل بيغطي الصفحة (بكسل).
# كل رقم في اللوج بيتقرا من ملف أو أمر. لو ملف مش موجود، السكربت بيسجّل FAIL بدل رقم.
set +e
APP=com.tarteel.app
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
APK="${APK_PATH:-apk/app-x86_64-release.apk}"
HARNESS_SHA="$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
VLABEL="v9"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
adb_() { timeout 25 adb "$@"; }
hard() { if [ "$SECONDS" -gt "${HARD_LIMIT:-1800}" ]; then say "  HARD_STOP=elapsed_${SECONDS}s"; restore; exit 0; fi; }
restore() { adb_ shell settings put global hide_error_dialogs 0 >/dev/null 2>&1; say "  hide_error_dialogs_restored=$(adb_ shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"; }
say "== عيبين v1.0.11: التقليب + كارت المشغّل (${VLABEL}) =="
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
elif cmd == "all":
    for n in ns:
        v = (n["desc"] or n["text"] or "").strip()
        if v: print("%s | %s" % (n["box"], v[:170]))
PYEOF
ui() { python3 "$UX" "$@"; }

# كارت المشغّل: بنلاقي حده العلوي من خط الحدود (12,46,36) الطويل، وبنلاقي آخر سطر
# نص ظاهر من بكسل النص الفاتح. الاتنين من الصورة، مش من الشجرة (شجرة §19 مش بتتطلع).
cat > "$DIR/measure.py" <<'PYEOF'
import sys
from collections import deque
try:
    from PIL import Image
except Exception:
    print("MEASURE=NO_PIL"); sys.exit(0)
im = Image.open(sys.argv[1]).convert("RGB")
W, H = im.size
px = im.load()
def is_accent(x, y):
    r, g, b = px[x, y]
    return abs(r - 47) <= 26 and abs(g - 216) <= 26 and abs(b - 168) <= 26
S = 4
w, h = W // S, H // S
seen = [[False] * w for _ in range(h)]
comps = []
for y in range(h):
    for x in range(w):
        if seen[y][x] or not is_accent(x * S, y * S): continue
        q = deque([(x, y)]); seen[y][x] = True
        n = 0; minx = maxx = x; miny = maxy = y
        while q:
            cx, cy = q.popleft(); n += 1
            if cx < minx: minx = cx
            if cx > maxx: maxx = cx
            if cy < miny: miny = cy
            if cy > maxy: maxy = cy
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = cx + dx, cy + dy
                if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and is_accent(nx * S, ny * S):
                    seen[ny][nx] = True; q.append((nx, ny))
        comps.append((n, minx * S, miny * S, maxx * S, maxy * S))
# الزرار لازم يبقى دايرة كبيرة (>=60x60 بكسل) — أيقونة التبويب النشط 24x28 فمش بتتحسب.
big = [c for c in comps if (c[3] - c[1]) >= 60 and (c[4] - c[2]) >= 60 and c[2] >= int(H * 0.5)]
big.sort(key=lambda c: -c[0])
if big:
    n, ax1, ay1, ax2, ay2 = big[0]
    print("accent_card_box=%d,%d,%d,%d" % (ax1, ay1, ax2, ay2))
    print("accent_card_center=%d %d" % ((ax1 + ax2) // 2, (ay1 + ay2) // 2))
else:
    print("accent_card_box=NONE"); ax1 = ax2 = ay1 = ay2 = None
def border_run(y):
    n = 0
    for x in range(40, W - 40, 2):
        r, g, b = px[x, y]
        if abs(r - 12) <= 14 and abs(g - 46) <= 14 and abs(b - 36) <= 14: n += 1
    return n
long_rows = [y for y in range(int(H * 0.5), H) if border_run(y) > 200]
if big and long_rows:
    above = [y for y in long_rows if y < ay1]
    below = [y for y in long_rows if y > ay2]
    top = max(above) if above else None
    bot = min(below) if below else None
    print("card_top=%s" % (top if top is not None else "NONE"))
    print("card_bottom=%s" % (bot if bot is not None else "NONE"))
    print("card_height_px=%s" % ((bot - top) if (top is not None and bot is not None) else "NONE"))
else:
    print("card_top=NONE"); print("card_bottom=NONE"); print("card_height_px=NONE"); top = None
def ink(y):
    n = 0
    for x in range(40, W - 40, 2):
        r, g, b = px[x, y]
        if r > 150 and g > 140 and b > 120: n += 1
    return n
limit = top if top is not None else int(H * 0.90)
ink_rows = [y for y in range(200, limit) if ink(y) >= 8]
if ink_rows:
    last = max(ink_rows)
    print("last_ink_y=%d" % last)
    print("gap_px=%s" % ((top - last) if top is not None else "NONE"))
    print("overlap_px=%s" % (max(0, last - top) if top is not None else "NONE"))
else:
    print("last_ink_y=NONE"); print("gap_px=NONE"); print("overlap_px=NONE")
print("card_present=%s" % ("YES" if big else "NO"))
print("screen=%dx%d" % (W, H))
PYEOF

# قراءة gfxinfo: الملخص الرسمي من النظام + حساب من framestats.
cat > "$DIR/gfx.py" <<'PYEOF'
import sys, re
summ = open(sys.argv[1], encoding="utf-8", errors="replace").read()
frames = open(sys.argv[2], encoding="utf-8", errors="replace").read()
def grab(pat, label):
    m = re.search(pat, summ)
    print("%s=%s" % (label, m.group(1).strip() if m else "NONE"))
grab(r"Total frames rendered:\s*(\d+)", "total_frames")
grab(r"Janky frames:\s*(\d+)\s*\(([\d.]+)%\)", "janky_frames")
m = re.search(r"Janky frames:\s*(\d+)\s*\(([\d.]+)%\)", summ)
print("janky_pct=%s" % (m.group(2) if m else "NONE"))
for p in (50, 90, 95, 99):
    grab(r"%dth percentile:\s*(\d+)ms" % p, "p%d_ms" % p)
grab(r"Number Slow frames:\s*(\d+)", "slow_frames")
grab(r"Number Frozen frames:\s*(\d+)", "frozen_frames")
grab(r"Number Slow UI thread:\s*(\d+)", "slow_ui_thread")
grab(r"Number Frame deadline missed:\s*(\d+)", "deadline_missed")
rows = []
if "---PROFILEDATA---" in frames:
    body = frames.split("---PROFILEDATA---")[1]
    lines = [l.strip() for l in body.splitlines() if l.strip() and not l.startswith("---")]
    hdr = None
    for l in lines:
        if l.startswith("Flags,"):
            hdr = l.split(","); continue
        if hdr is None: continue
        parts = l.split(",")
        if len(parts) < len(hdr): continue
        d = dict(zip(hdr, parts))
        try:
            dur = (int(d["FrameCompleted"]) - int(d["IntendedVsync"])) / 1e6
        except Exception:
            continue
        if dur > 0: rows.append(dur)
print("framestats_frames=%d" % len(rows))
if rows:
    rows.sort()
    def pct(q):
        i = min(len(rows) - 1, int(q * len(rows)))
        return rows[i]
    print("fs_p50_ms=%.1f" % pct(0.50))
    print("fs_p90_ms=%.1f" % pct(0.90))
    print("fs_p95_ms=%.1f" % pct(0.95))
    print("fs_p99_ms=%.1f" % pct(0.99))
    print("fs_over_16ms=%d" % sum(1 for r in rows if r > 16.67))
    print("fs_over_33ms=%d" % sum(1 for r in rows if r > 33.33))
    print("fs_max_ms=%.1f" % rows[-1])
PYEOF
python3 -m pip install --quiet pillow >/dev/null 2>&1 || pip install --quiet pillow >/dev/null 2>&1
say "  pillow=$(python3 -c 'import PIL;print(PIL.__version__)' 2>/dev/null || echo MISSING)"
measure() { python3 "$DIR/measure.py" "$1" 2>/dev/null; }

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
shot() { timeout 40 adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png bytes=$(stat -c%s "$DIR/$1.png" 2>/dev/null) md5=$(md5sum "$DIR/$1.png" 2>/dev/null | cut -c1-8)"; }
focus() { adb_ shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-110; }
resumed() { adb_ shell dumpsys activity activities 2>/dev/null | grep -m1 -E "topResumedActivity|mResumedActivity" | tr -d '\r' | cut -c1-110; }
tapxy() { set -- $1; adb_ shell input tap "$1" "$2" >/dev/null 2>&1; }

DSEQ=0; GTAPS=0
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
  say "  dialogs=BLOCKED_after_call_$DSEQ"; return 1
}
start_app() {
  local k=0 f r
  adb_ shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
  adb_ shell wm dismiss-keyguard >/dev/null 2>&1
  while [ $k -lt 3 ]; do
    k=$((k+1)); hard
    adb_ shell am start -W -n "$APP/com.tarteel.app.MainActivity" > "$DIR/amstart_$k.txt" 2>&1
    say "  amstart_${k}=$(tr '\n' ' ' < "$DIR/amstart_$k.txt" | cut -c1-110)"
    sleep 6; clear_dialogs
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

say "== 3) الفتح =="
if ! start_app; then say "  RESULT=BLOCKED start_app"; shot rel9_blocked; restore; exit 0; fi
dump shell0
say "  shell0_texts=$(ui all "$DIR/shell0.xml" | wc -l)"

say "== 4) التبويب ← البقرة =="
NAVXY="$(ui nav "$DIR/shell0.xml" "المصحف" 2100)"
say "  rel_nav_mushaf_xy=${NAVXY}"
if [ "$NAVXY" = "NONE" ]; then say "  RESULT=BLOCKED nav_tab_not_found"; shot rel9_blocked; restore; exit 0; fi
tapxy "$NAVXY"; sleep 5; hard
clear_dialogs
dump afternav
SURAHXY="$(ui name "$DIR/afternav.xml" "البقرة" 400)"
say "  rel_surah_row=${SURAHXY}"
if [ "$SURAHXY" = "NONE" ]; then say "  RESULT=BLOCKED surah_row_not_found"; shot rel9_blocked; restore; exit 0; fi
tapxy "$SURAHXY"; sleep 10; hard
clear_dialogs
say "  page_dump=$(dump page && echo OK || echo FAIL)"

say "== 5) كارت المشغّل: قياس على الصفحة اللي فتحت =="
shot card_A
measure "$DIR/card_A.png" | while read -r l; do say "  A_$l"; done

say "== 6) سلاسة التقليب: gfxinfo =="
adb_ shell dumpsys gfxinfo $APP reset > "$DIR/gfx_reset.txt" 2>&1
say "  gfx_reset=$(tr '\n' ' ' < "$DIR/gfx_reset.txt" | cut -c1-80)"
shot turn_before
i=0
while [ $i -lt 20 ]; do
  adb_ shell input swipe 900 1200 200 1200 140 >/dev/null 2>&1
  sleep 0.35; i=$((i+1)); hard
done
say "  swipes=20 dir=x900->200 y=1200 dur=140ms"
adb_ shell dumpsys gfxinfo $APP > "$DIR/gfx_summary.txt" 2>/dev/null
adb_ shell dumpsys gfxinfo $APP framestats > "$DIR/gfx_framestats.txt" 2>/dev/null
say "  gfx_summary_bytes=$(stat -c%s "$DIR/gfx_summary.txt" 2>/dev/null) framestats_bytes=$(stat -c%s "$DIR/gfx_framestats.txt" 2>/dev/null)"
python3 "$DIR/gfx.py" "$DIR/gfx_summary.txt" "$DIR/gfx_framestats.txt" 2>/dev/null | while read -r l; do say "  gfx_$l"; done
shot turn_after
say "  turn_changed=$([ "$(md5sum "$DIR/turn_before.png" | cut -c1-8)" = "$(md5sum "$DIR/turn_after.png" | cut -c1-8)" ] && echo NO || echo YES)"

say "== 7) كارت المشغّل بعد ٢٠ تقليبة (صفحة مليانة) =="
shot card_B
measure "$DIR/card_B.png" | while read -r l; do say "  B_$l"; done

say "== 8) النص بينزل تحت الكارت؟ (سحب لتحت = سكرول) =="
adb_ shell input swipe 540 1500 540 700 200 >/dev/null 2>&1
sleep 2
shot card_C
measure "$DIR/card_C.png" | while read -r l; do say "  C_$l"; done

say "== 9) إيقاف من زرار الأكسنت: الحالة تتغير والكارت يفضل؟ =="
ACC="$(measure "$DIR/card_B.png" | awk -F= '$1=="accent_card_center"{print $2}')"
say "  pause_xy=${ACC:-NOT_FOUND} src=accent_card_band"
if [ -n "${ACC:-}" ]; then
  tapxy "$ACC"; sleep 5
  adb_ shell dumpsys audio > "$DIR/audio_pause.txt" 2>/dev/null
  PID="$(adb_ shell pidof $APP 2>/dev/null | tr -d '\r' | awk '{print $1}')"
  say "  pause_pid=${PID:-NONE}"
  say "  pause_app_line=$(grep -E "u/pid:[0-9]+/${PID:-0}" "$DIR/audio_pause.txt" 2>/dev/null | head -1 | sed 's/^ *//' | cut -c1-160)"
  say "  pause_started_lines=$(grep -c 'state:started' "$DIR/audio_pause.txt" 2>/dev/null)"
  say "  pause_paused_lines=$(grep -c 'state:paused' "$DIR/audio_pause.txt" 2>/dev/null)"
  shot card_D
  measure "$DIR/card_D.png" | while read -r l; do say "  D_$l"; done
fi
restore
say "== نهاية ${VLABEL} =="
