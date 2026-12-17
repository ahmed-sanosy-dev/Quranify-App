#!/usr/bin/env bash
# v10 — أربعة قياسات على v1.0.11:
#  1) صفحة مليانة: سحبات لقدام (200→900) من البقرة ص2 لحد صفحة فيها نص كتير،
#     وبعدها هندسة الكارت + شريط الصفحة السفلي بالبكسل.
#  2) زمن الفريمات الحقيقي: dumpsys SurfaceFlinger --latency (gfxinfo مش شايف Flutter).
#  3) هل الصفحة ثابتة: سحب رأسي ومقارنة md5.
#  4) إشعار المشغّل: actions= / style= / compactActions من dumpsys notification --noredact،
#     ولو فيه أزرار ندوس واحد منها من الدرج ونقيس.
set +e
APP=com.tarteel.app
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
APK="${APK_PATH:-apk/app-x86_64-release.apk}"
HARNESS_SHA="$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
VLABEL="v10"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
adb_() { timeout 25 adb "$@"; }
hard() { if [ "$SECONDS" -gt "${HARD_LIMIT:-1800}" ]; then say "  HARD_STOP=elapsed_${SECONDS}s"; restore; exit 0; fi; }
restore() { adb_ shell settings put global hide_error_dialogs 0 >/dev/null 2>&1; say "  hide_error_dialogs_restored=$(adb_ shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"; }
say "== v10: صفحة مليانة + SurfaceFlinger + إشعار المشغّل (${VLABEL}) =="
say "  harness_sha=${HARNESS_SHA:-UNKNOWN}"
if [ -n "${APK:-}" ] && [ -f "$APK" ]; then
  say "  apk_file_sha256=$(sha256sum "$APK" | cut -d' ' -f1)"
  say "  apk_file_bytes=$(stat -c%s "$APK")"
fi

cat > "$DIR/measure2.py" <<'PYEOF'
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
    return abs(r - 47) <= 34 and abs(g - 216) <= 34 and abs(b - 168) <= 34
S = 4
w, h = W // S, H // S
seen = [[False] * w for _ in range(h)]
boxes = []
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
        boxes.append((n, minx * S, miny * S, maxx * S, maxy * S))
# الزرار ممكن يبقى دايرة مليانة أو إطار مفرّغ: بنقبل أي كتلة >= 40x40 في نطاق الكارت.
btn = [b for b in boxes if (b[3] - b[1]) >= 40 and (b[4] - b[2]) >= 40 and b[2] >= int(H * 0.5)]
btn.sort(key=lambda b: -b[0])
if btn:
    n, ax1, ay1, ax2, ay2 = btn[0]
    print("button_box=%d,%d,%d,%d" % (ax1, ay1, ax2, ay2))
    print("button_center=%d %d" % ((ax1 + ax2) // 2, (ay1 + ay2) // 2))
else:
    print("button_box=NONE")
def border(y):
    n = 0
    for x in range(40, W - 40, 2):
        r, g, b = px[x, y]
        if abs(r - 12) <= 14 and abs(g - 46) <= 14 and abs(b - 36) <= 14: n += 1
    return n
long_rows = [y for y in range(int(H * 0.45), H) if border(y) > 200]
card_top = card_bottom = bar_top = None
if long_rows:
    groups = []
    cur = [long_rows[0]]
    for y in long_rows[1:]:
        if y - cur[-1] <= 4: cur.append(y)
        else: groups.append(cur); cur = [y]
    groups.append(cur)
    # كل حد = مجموعة صفوف متلاصقة. الكارت = أول مجموعتين (حد علوي وحد سفلي)،
    # والمجموعة اللي بعدها = حد شريط الصفحة السفلي.
    if len(groups) >= 3:
        card_top = groups[0][0]; card_bottom = groups[1][-1]; bar_top = groups[2][0]
    elif len(groups) == 2:
        card_top = groups[0][0]; card_bottom = groups[1][-1]; bar_top = None
    elif len(groups) == 1:
        card_top = None; card_bottom = None; bar_top = groups[0][0]
print("card_top=%s" % (card_top if card_top is not None else "NONE"))
print("card_bottom=%s" % (card_bottom if card_bottom is not None else "NONE"))
print("card_height_px=%s" % ((card_bottom - card_top) if (card_top is not None and card_bottom is not None) else "NONE"))
print("bar_top=%s" % (bar_top if bar_top is not None else "NONE"))
print("gap_card_to_bar=%s" % ((bar_top - card_bottom) if (bar_top is not None and card_bottom is not None) else "NONE"))
def ink(y):
    n = 0
    for x in range(40, W - 40, 2):
        r, g, b = px[x, y]
        if r > 150 and g > 140 and b > 120: n += 1
    return n
limit = card_top if card_top is not None else int(H * 0.90)
ink_rows = [y for y in range(200, limit) if ink(y) >= 8]
if ink_rows:
    last = max(ink_rows)
    print("last_ink_y=%d" % last)
    print("gap_px=%s" % ((card_top - last) if card_top is not None else "NONE"))
    print("overlap_px=%s" % (max(0, last - card_top) if card_top is not None else "NONE"))
else:
    print("last_ink_y=NONE"); print("gap_px=NONE"); print("overlap_px=NONE")
print("card_present=%s" % ("YES" if card_top is not None else "NO"))
# إطار الصفحة: أول خط حدود في النص العلوي، وآخر خط قبل الشريط السفلي
upper = [y for y in range(100, int(H * 0.35)) if border(y) > 200]
print("page_frame_top=%s" % (min(upper) if upper else "NONE"))
frame_bottom = bar_top
print("page_frame_bottom=%s" % (frame_bottom if frame_bottom is not None else "NONE"))
if card_top is not None and frame_bottom is not None and upper:
    ph = frame_bottom - min(upper)
    ch = card_bottom - card_top
    print("page_band_height=%d" % ph)
    print("card_of_page_pct=%.1f" % (100.0 * ch / ph))
# ظل تحت الكارت؟ صفوف أغمق من خلفية الصفحة (6,18,15) بين آخر الكارت والشريط
if card_top is not None and frame_bottom is not None:
    shadow_rows = []
    for y in range(card_bottom + 1, frame_bottom):
        n = 0
        for x in range(60, W - 60, 2):
            r, g, b = px[x, y]
            if r <= 3 and g <= 10 and b <= 8: n += 1
        if n > 300: shadow_rows.append(y)
    print("shadow_rows=%d" % len(shadow_rows))
    print("shadow_width_px=%s" % ((max(shadow_rows) - min(shadow_rows)) if shadow_rows else 0))
else:
    print("shadow_rows=NONE"); print("shadow_width_px=NONE")
print("screen=%dx%d" % (W, H))
PYEOF

# زمن الفريمات من SurfaceFlinger: أول سطر = فترة التحديث، وبعده صفوف
# "desired actual ready". بنحسب الفرق بين actual المتتالية.
cat > "$DIR/sf.py" <<'PYEOF'
import sys
lines = [l.strip() for l in open(sys.argv[1], encoding="utf-8", errors="replace").read().splitlines() if l.strip()]
if not lines or not lines[0].isdigit():
    print("sf_refresh_ns=NONE"); print("sf_frames=0"); sys.exit(0)
refresh = int(lines[0])
print("sf_refresh_ns=%d" % refresh)
print("sf_refresh_ms=%.2f" % (refresh / 1e6))
ts = []
for l in lines[1:]:
    p = l.split()
    if len(p) < 3: continue
    try:
        d, a, r = int(p[0]), int(p[1]), int(p[2])
    except Exception:
        continue
    t = a if a > 0 else (r if r > 0 else 0)
    if t > 0: ts.append(t)
ts.sort()
print("sf_frames=%d" % len(ts))
if len(ts) >= 3:
    d = [(ts[i + 1] - ts[i]) / 1e6 for i in range(len(ts) - 1)]
    d.sort()
    def pct(q):
        i = min(len(d) - 1, int(q * len(d)))
        return d[i]
    print("sf_p50_ms=%.1f" % pct(0.50))
    print("sf_p90_ms=%.1f" % pct(0.90))
    print("sf_p95_ms=%.1f" % pct(0.95))
    print("sf_p99_ms=%.1f" % pct(0.99))
    print("sf_max_ms=%.1f" % d[-1])
    print("sf_over_16ms=%d" % sum(1 for x in d if x > 16.67))
    print("sf_over_33ms=%d" % sum(1 for x in d if x > 33.33))
    print("sf_janky_over_1_5x=%d" % sum(1 for x in d if x > 1.5 * refresh / 1e6))
PYEOF

# أزرار إشعار المشغّل من dumpsys notification --noredact
cat > "$DIR/notif.py" <<'PYEOF'
import sys, re
t = open(sys.argv[1], encoding="utf-8", errors="replace").read()
blocks = re.split(r"\n\s*NotificationRecord\(", t)
hit = [b for b in blocks if "com.tarteel.app" in b]
print("notif_tarteel_blocks=%d" % len(hit))
if not hit:
    sys.exit(0)
b = hit[0]
def g(pat, label):
    m = re.search(pat, b)
    print("%s=%s" % (label, m.group(1).strip() if m else "NONE"))
g(r"android\.title=String \(([^)]*)\)", "title")
g(r"android\.text=String \(([^)]*)\)", "text")
g(r"channel=([A-Za-z0-9_]+)", "channel")
acts = re.findall(r"\[(\d+)\]\s*\"([^\"]*)\"", b)
print("actions_count=%d" % len(acts))
for i, name in acts:
    print("action_%s=%s" % (i, name))
m = re.search(r"actions=(\d+)", b)
print("actions_field=%s" % (m.group(1) if m else "NONE"))
m = re.search(r"style=([A-Za-z.]+)", b)
print("style=%s" % (m.group(1) if m else "NONE"))
m = re.search(r"android\.compactActions=\[[^\]]*\]", b)
print("compactActions=%s" % (m.group(0) if m else "NONE"))
m = re.search(r"android\.mediaSession=[^,]*", b)
print("mediaSession=%s" % (m.group(0) if m else "NONE"))
PYEOF

python3 -m pip install --quiet pillow >/dev/null 2>&1 || pip install --quiet pillow >/dev/null 2>&1
say "  pillow=$(python3 -c 'import PIL;print(PIL.__version__)' 2>/dev/null || echo MISSING)"
measure() { python3 "$DIR/measure2.py" "$1" 2>/dev/null; }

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
shot() { timeout 40 adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png md5=$(md5sum "$DIR/$1.png" 2>/dev/null | cut -c1-8)"; }
focus() { adb_ shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-100; }
resumed() { adb_ shell dumpsys activity activities 2>/dev/null | grep -m1 -E "topResumedActivity|mResumedActivity" | tr -d '\r' | cut -c1-100; }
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
      xy="$(python3 "$DIR/uix.py" tap "$DIR/$name.xml" "$nd")"
      [ "$xy" != "NONE" ] && { say "  dialog_${DSEQ}_tap=${nd}@${xy}"; break; }
    done
    if [ "$xy" = "NONE" ]; then say "  dialogs=clear_at_$DSEQ"; return 0; fi
    if [ "$GTAPS" -ge 6 ]; then say "  dialogs=GLOBAL_CAP"; return 1; fi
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
audio_state() {
  local tag="$1" PID LINE
  PID="$(adb_ shell pidof $APP 2>/dev/null | tr -d '\r' | awk '{print $1}')"
  adb_ shell dumpsys audio > "$DIR/audio_$tag.txt" 2>/dev/null
  LINE="$(grep -E "u/pid:[0-9]+/${PID:-0}" "$DIR/audio_$tag.txt" 2>/dev/null | head -1 | sed 's/^ *//' | cut -c1-170)"
  say "  ${tag}_pid=${PID:-NONE}"
  say "  ${tag}_app_line=${LINE:-NONE}"
  say "  ${tag}_started=$(grep -c 'state:started' "$DIR/audio_$tag.txt" 2>/dev/null) paused=$(grep -c 'state:paused' "$DIR/audio_$tag.txt" 2>/dev/null)"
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

say "== 2) التنصيب والفتح =="
[ -n "${APK:-}" ] && [ -f "$APK" ] && { timeout 180 adb install -r "$APK" > "$DIR/install.txt" 2>&1; say "  install=$(tail -1 "$DIR/install.txt" | tr -d '\r')"; }
say "  version=$(adb_ shell dumpsys package $APP 2>/dev/null | grep -m1 versionName | tr -d '\r ' )"
say "  version_code=$(adb_ shell dumpsys package $APP 2>/dev/null | grep -m1 versionCode | tr -d '\r ' )"
if ! start_app; then say "  RESULT=BLOCKED start_app"; shot rel10_blocked; restore; exit 0; fi
dump shell0
NAVXY="$(python3 "$DIR/uix.py" nav "$DIR/shell0.xml" "المصحف" 2100)"
say "  rel_nav_mushaf_xy=${NAVXY}"
[ "$NAVXY" = "NONE" ] && { say "  RESULT=BLOCKED nav"; restore; exit 0; }
tapxy "$NAVXY"; sleep 5; clear_dialogs
dump afternav
SURAHXY="$(python3 "$DIR/uix.py" name "$DIR/afternav.xml" "البقرة" 400)"
say "  rel_surah_row=${SURAHXY}"
[ "$SURAHXY" = "NONE" ] && { say "  RESULT=BLOCKED surah"; restore; exit 0; }
tapxy "$SURAHXY"; sleep 10; clear_dialogs

say "== 3) سحبات لقدام للوصول لصفحة مليانة =="
shot page_start
i=0
while [ $i -lt 12 ]; do
  adb_ shell input swipe 200 1200 900 1200 140 >/dev/null 2>&1
  sleep 0.5; i=$((i+1)); hard
done
say "  forward_swipes=12 dir=x200->900"
shot page_dense
say "  dense_changed=$([ "$(md5sum "$DIR/page_start.png" | cut -c1-8)" = "$(md5sum "$DIR/page_dense.png" | cut -c1-8)" ] && echo NO || echo YES)"
measure "$DIR/page_dense.png" | while read -r l; do say "  DENSE_$l"; done

say "== 4) زمن الفريمات: SurfaceFlinger =="
adb_ shell dumpsys SurfaceFlinger --list > "$DIR/sf_list.txt" 2>/dev/null
say "  sf_list_bytes=$(stat -c%s "$DIR/sf_list.txt" 2>/dev/null)"
LAYER="$(grep -i -m1 'tarteel' "$DIR/sf_list.txt" | tr -d '\r')"
say "  sf_layer=${LAYER:-NONE}"
if [ -n "${LAYER:-}" ]; then
  adb_ shell dumpsys SurfaceFlinger --latency-clear "'$LAYER'" > "$DIR/sf_clear.txt" 2>&1
  say "  sf_latency_clear=$(tr '\n' ' ' < "$DIR/sf_clear.txt" | cut -c1-60)"
  adb_ shell dumpsys SurfaceFlinger --latency "'$LAYER'" > "$DIR/sf_before.txt" 2>/dev/null
  say "  sf_before_bytes=$(stat -c%s "$DIR/sf_before.txt" 2>/dev/null)"
  i=0
  while [ $i -lt 20 ]; do
    adb_ shell input swipe 200 1200 900 1200 140 >/dev/null 2>&1
    sleep 0.35; i=$((i+1)); hard
  done
  adb_ shell dumpsys SurfaceFlinger --latency "'$LAYER'" > "$DIR/sf_after.txt" 2>/dev/null
  say "  sf_after_bytes=$(stat -c%s "$DIR/sf_after.txt" 2>/dev/null)"
  python3 "$DIR/sf.py" "$DIR/sf_after.txt" 2>/dev/null | while read -r l; do say "  $l"; done
  shot page_after_turns
  measure "$DIR/page_after_turns.png" | while read -r l; do say "  AFTER_$l"; done
else
  say "  RESULT=SF_LAYER_NOT_FOUND"
fi

say "== 5) الصفحة ثابتة ولا بتتسكرول =="
adb_ shell input swipe 540 1500 540 700 200 >/dev/null 2>&1
sleep 2
shot page_scroll
say "  scroll_changed=$([ "$(md5sum "$DIR/page_after_turns.png" | cut -c1-8)" = "$(md5sum "$DIR/page_scroll.png" | cut -c1-8)" ] && echo NO || echo YES)"

say "== 5ب) محاولة إزالة الكارت (عشان نقارن صفحة بدون كارت) =="
CARDY="$(measure "$DIR/page_scroll.png" | awk -F= '$1=="button_center"{print $2}')"
say "  card_tap_xy=${CARDY:-NOT_FOUND}"
if [ -n "${CARDY:-}" ]; then
  set -- $CARDY
  adb_ shell input swipe "$1" "$2" 1050 "$2" 250 >/dev/null 2>&1
  sleep 2
  shot page_nocard_try
  measure "$DIR/page_nocard_try.png" | while read -r l; do say "  NOCARD_$l"; done
else
  say "  NOCARD=NOT_ATTEMPTED"
fi

say "== 6) إشعار المشغّل: actions/style/compact =="
audio_state N1
adb_ shell dumpsys notification --noredact > "$DIR/notif.txt" 2>/dev/null
say "  notif_bytes=$(stat -c%s "$DIR/notif.txt" 2>/dev/null)"
python3 "$DIR/notif.py" "$DIR/notif.txt" 2>/dev/null | while read -r l; do say "  notif_$l"; done

say "== 7) الدرج: ندوس زرار من الإشعار لو موجود =="
adb_ shell cmd statusbar expand-notifications >/dev/null 2>&1
sleep 3
if dump shade; then
  say "  shade_tree=OK"
  python3 "$DIR/uix.py" all "$DIR/shade.xml" > "$DIR/shade_texts.txt" 2>/dev/null
  say "  shade_texts=$(wc -l < "$DIR/shade_texts.txt")"
  grep -i -E "tarteel|ترتيل|إيقاف|تشغيل|تالي|سابق" "$DIR/shade_texts.txt" | head -12 | while read -r l; do say "    shade_node=$l"; done
else
  say "  shade_tree=FAIL"
fi
shot shade
adb_ shell cmd statusbar collapse >/dev/null 2>&1
restore
say "== نهاية ${VLABEL} =="
