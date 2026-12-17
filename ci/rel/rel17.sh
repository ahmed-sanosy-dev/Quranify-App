#!/usr/bin/env bash
# v13 = rel12 + بوابتين على معيار القبول اللي أحمد بيشوفه (قرار الـmain):
#   (١) card_strip_stddev > 0.30 ⇒ RESULT=CARD_BLEED + كروب ٢× للكارت.
#       (card_bleed_px القديم كان بيقيس حد الكارت نفسه — اتشال. الجديد تباين شريط جوه
#        الكارت: v1.0.11 = 0.93/1.10 (نص شبح) · v1.0.12 = 0.00 (جدار مصمت).
#        ولو gap_px >= 60 (النص مش واصل للكارت) ⇒ card_strip_stddev=N/A مش PASS.)
#   (٢) البوابة الهندسية: card_top − last_ink ≥ 8px ⇒ وإلا RESULT=LINE_CLIPPED.
#       (وسيط ارتفاع السطور ونسبته بيتسجلوا كـline_band_ratio للتشخيص بس — مش بيحكموا،
#        لأن ارتفاع السطر بيتغير بالتشكيل مش بطوله.)
#   (٣) بلاش A/B خالص (قرار الـmain): «الكارت بيطفو» مرجّح، والبوابة الهندسية هي الحكم.
# v12 = rel11 + اللي اتكشف من run 49979097749 (v1.0.11/4015):
#   (أ) بوابة نسخة: أي versionCode < 4016 ⇒ RESULT=BLOCKED wrong_version (1.0.12+19 = 4019).
#   (ب) سلسلة سبب الإشعار: media_session → activity services → manifest → logcat من لحظة الدوسة.
#   (ج) A/B بالصوت: لقطة واقف/شغال لنفس الصفحة + رقم الصفحة من الشجرة (هل الصفحة بتتقلّص؟).
#   (د) الفريمات: الطبقة بالاسم (SurfaceView) + فشل بصوت عالي لو InputSink أو sf_frames=0.
#   (هـ) card_bleed_px: بكسل جوه الكارت في هامشه الفاضي أفتح من الخلفية = نص بيبان من وره الكارت.
# v11 = نفس rel10.sh بالحرف + إصلاح باگ الهارنس اللي وقّف run 49976648919:
#   rel10.sh بينادي $DIR/uix.py ومكانش بيكتبه أصلاً ⇒ كل نداء بيرجع فاضي ⇒
#   tapxy "" كان بيدوس في الفراغ و7 dumps طلعوا متطابقين و RESULT=BLOCKED start_app.
#   التصحيح: بلوك uix.py رجع زي rel9 + أي خرج فاضي بيتعامل كـ NONE + تحقق إن
#   الدايلوج اختفى فعلاً بعد الدوسة + fallback مسجّل (pm grant) لو الدايلوج عاند.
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
VLABEL="v17"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
adb_() { timeout 25 adb "$@"; }
hard() { if [ "$SECONDS" -gt "${HARD_LIMIT:-1800}" ]; then say "  HARD_STOP=elapsed_${SECONDS}s"; restore; exit 0; fi; }
restore() { adb_ shell settings put global hide_error_dialogs 0 >/dev/null 2>&1; say "  hide_error_dialogs_restored=$(adb_ shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"; }
say "== v17: صفحة مليانة + SurfaceFlinger + إشعار المشغّل (${VLABEL}) =="
say "  harness_sha=${HARNESS_SHA:-UNKNOWN}"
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
say "  uix_selfcheck=$(python3 -c 'import py_compile,sys;py_compile.compile(sys.argv[1],doraise=True);print("OK")' "$UX" 2>/dev/null || echo FAIL)"
[ ! -s "$UX" ] && { say "  RESULT=BLOCKED uix_missing"; restore; exit 0; }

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
# إطار الصفحة بلونه (42,56,52) — لون مختلف عن لون الكارت (12,46,36)
def frame_px(y):
    n = 0
    for x in range(0, W, 2):
        r, g, b = px[x, y]
        if abs(r - 42) <= 12 and abs(g - 56) <= 12 and abs(b - 52) <= 12: n += 1
    return n
frows = [y for y in range(100, H) if frame_px(y) > 200]
frame_top = frame_bottom = None
fgroups = []
if frows:
    cur = [frows[0]]
    for y in frows[1:]:
        if y - cur[-1] <= 4: cur.append(y)
        else: fgroups.append(cur); cur = [y]
    fgroups.append(cur)
    print("frame_row_groups=%s" % ",".join("%d-%d" % (g[0], g[-1]) for g in fgroups[:6]))
    frame_top = fgroups[0][0]; frame_bottom = fgroups[-1][-1]
print("frame_top=%s" % (frame_top if frame_top is not None else "NONE"))
print("frame_bottom=%s" % (frame_bottom if frame_bottom is not None else "NONE"))
if frame_top is not None and frame_bottom is not None and card_top is not None and frame_bottom > frame_top:
    fband = frame_bottom - frame_top
    print("frame_band_px=%d" % fband)
    print("card_of_frame_pct=%.1f" % (100.0 * (card_bottom - card_top) / fband))
else:
    print("frame_band_px=NONE"); print("card_of_frame_pct=NONE")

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
# آخر سطر مقطوع؟ كتل النص فوق الكارت ومقارنة آخر كتلة بوسيط السطور
def ink_row(y):
    n = 0
    for x in range(40, W - 40, 2):
        r, g, b = px[x, y]
        if r > 150 and g > 140 and b > 120: n += 1
    return n
limit_y = card_top if card_top is not None else int(H * 0.90)
lbands = []
lcur = []
for y in range(200, limit_y):
    if ink_row(y) >= 8: lcur.append(y)
    else:
        if lcur: lbands.append((lcur[0], lcur[-1])); lcur = []
if lcur: lbands.append((lcur[0], lcur[-1]))
lheights = [b[1] - b[0] + 1 for b in lbands]
print("line_bands=%d" % len(lbands))
if len(lbands) >= 3:
    lmed = sorted(lheights[:-1])[len(lheights[:-1]) // 2]
    llast = lheights[-1]
    print("line_band_median_px=%d" % lmed)
    print("last_line_band_px=%d" % llast)
    print("line_band_ratio=%.2f" % (float(llast) / lmed if lmed else 0.0))
else:
    print("line_band_median_px=NONE"); print("last_line_band_px=NONE"); print("line_band_ratio=NONE")

# نص الصفحة بيبان جوه الكارت؟ مش لون — تباين. شريط جوه الكارت بره اللافتات والزرار:
# جدار مصمت = انحراف معياري ~0، ونص شبح = تباين. (v1.0.11: 0.93/1.10 · v1.0.12: 0.00)
gap_for_strip = (card_top - last) if (card_top is not None and 'last' in dir()) else None
if card_top is not None and card_bottom is not None and gap_for_strip is not None and gap_for_strip < 60:
    svals = []
    y_end = min(card_bottom - 39, 2045)
    for y in range(card_top + 12, y_end):
        for x in range(95, 360):
            r, g, b = px[x, y]
            svals.append(max(r, g, b))
    if len(svals) > 100:
        mean = sum(svals) / float(len(svals))
        var = sum((v - mean) ** 2 for v in svals) / float(len(svals))
        print("card_strip_n=%d" % len(svals))
        print("card_strip_mean=%.2f" % mean)
        print("card_strip_stddev=%.2f" % (var ** 0.5))
        print("card_strip_max=%d" % max(svals))
        print("card_strip_applicable=YES")
    else:
        print("card_strip_n=0"); print("card_strip_mean=NONE"); print("card_strip_stddev=NONE"); print("card_strip_max=NONE")
else:
    print("card_strip_applicable=NO")
    print("card_strip_n=0"); print("card_strip_mean=N/A"); print("card_strip_stddev=N/A"); print("card_strip_max=N/A")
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
cat > "$DIR/gfx.py" <<'PYEOF'
import sys
rows = []
started = False
for l in open(sys.argv[1], encoding="utf-8", errors="replace"):
    l = l.strip()
    if l.startswith("---PROFILEDATA---"):
        started = not started
        continue
    if not started or not l or l.startswith("Flags") or l.startswith("IntendedVsync"):
        continue
    p = l.split(",")
    if len(p) < 3:
        continue
    try:
        rows.append(int(p[1]))
    except Exception:
        pass
print("gfx_frames=%d" % len(rows))
if len(rows) >= 3:
    rows.sort()
    def pct(q):
        return rows[min(len(rows) - 1, int(q * len(rows)))]
    print("gfx_p50_ns=%d" % pct(0.50))
    print("gfx_p99_ns=%d" % pct(0.99))
PYEOF

cat > "$DIR/e2e.py" <<'PYEOF'
import sys
vals = []
for l in open(sys.argv[1], encoding="utf-8", errors="replace"):
    l = l.strip()
    if l.isdigit():
        vals.append(int(l))
print("e2e_n=%d" % len(vals))
if vals:
    vals.sort()
    def pct(q):
        return vals[min(len(vals) - 1, int(q * len(vals)))]
    print("e2e_median_ms=%d" % pct(0.50))
    print("e2e_p90_ms=%d" % pct(0.90))
    print("e2e_max_ms=%d" % vals[-1])
PYEOF

cat > "$DIR/head.py" <<'PYEOF'
import sys, hashlib
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
c = im.crop((int(im.width * 0.17), int(im.height * 0.055), int(im.width * 0.83), int(im.height * 0.125)))
print("header_md5=%s" % hashlib.md5(c.tobytes()).hexdigest()[:8])
if len(sys.argv) > 2:
    c.save(sys.argv[2])
PYEOF

cat > "$DIR/ms.py" <<'PYEOF'
import sys, re
t = open(sys.argv[1], encoding="utf-8", errors="replace").read()
m = re.search(r"Sessions Stack - have (\d+) sessions", t)
print("ms_sessions_total=%s" % (m.group(1) if m else "NONE"))
lines = t.splitlines()
start = None
for i, l in enumerate(lines):
    if "media-session com.tarteel.app" in l:
        start = i; break
if start is None:
    print("ms_tarteel_session=NO")
    sys.exit(0)
print("ms_tarteel_session=YES")
blk = lines[start:start + 16]
def g(pat, label):
    for l in blk:
        mm = re.search(pat, l)
        if mm:
            print("%s=%s" % (label, mm.group(1).strip())); return
    print("%s=NONE" % label)
g(r"ownerPid=(\d+)", "ms_owner_pid")
g(r"active=(\w+)", "ms_active")
g(r"flags=(\d+)", "ms_flags")
g(r"controllers: (\d+)", "ms_controllers")
g(r"state=PlaybackState \{state=([A-Z]+)\((\d+)\)", "ms_state")
g(r"actions=(\d+)", "ms_actions")
g(r"metadata: (\S+)", "ms_metadata")
PYEOF

cat > "$DIR/notif.py" <<'PYEOF'
import sys, re
t = open(sys.argv[1], encoding="utf-8", errors="replace").read()
blocks = re.split(r"\n\s*NotificationRecord\(", t)
hit = [b for b in blocks if "pkg=com.tarteel.app" in b]
print("notif_tarteel_blocks=%d" % len(hit))
def field(b, pat):
    for line in b.splitlines():
        m = re.search(pat, line)
        if m:
            return m.group(1).strip()
    return "NONE"
def actions(b):
    return re.findall(r"\[(\d+)\]\s*\"([^\"]*)\"", b)
def media_score(b):
    s = 0
    if "android.mediaSession=" in b: s += 4
    if "MediaStyle" in b: s += 3
    if re.search(r"channel=([A-Za-z0-9_]*media[A-Za-z0-9_]*|[A-Za-z0-9_]*playback[A-Za-z0-9_]*)", b): s += 2
    if re.search(r"actions=[1-9]", b): s += 1
    return s
info = []
for i, b in enumerate(hit):
    info.append(dict(i=i, b=b,
                     id=field(b, r"\bid=(-?\d+)"),
                     ch=field(b, r"Notification\(channel=([A-Za-z0-9_]+)"),
                     n=len(actions(b)),
                     style=field(b, r"style=([A-Za-z.$]+)"),
                     media=("YES" if "android.mediaSession=" in b else "NO"),
                     score=media_score(b)))
for d in info:
    print("notif_block_%d=id=%s channel=%s actions=%d style=%s mediaSession=%s score=%d" % (
        d["i"], d["id"], d["ch"], d["n"], d["style"], d["media"], d["score"]))
best = max(info, key=lambda d: d["score"]) if info else None
if not best or best["score"] == 0:
    print("notif_media_block=NONE")
    sys.exit(0)
print("notif_media_block=%d" % best["i"])
b = best["b"]
print("title=%s" % field(b, r"android\.title=String \((.*)\)\s*$"))
print("text=%s" % field(b, r"android\.text=String \((.*)\)\s*$"))
print("channel=%s" % best["ch"])
acts = actions(b)
print("actions_count=%d" % len(acts))
for i, name in acts:
    print("action_%s=%s" % (i, name))
print("actions_field=%s" % (re.search(r"actions=(\d+)", b).group(1) if re.search(r"actions=(\d+)", b) else "NONE"))
print("style=%s" % (re.search(r"style=([A-Za-z.$]+)", b).group(1) if re.search(r"style=([A-Za-z.$]+)", b) else "NONE"))
print("compactActions=%s" % (re.search(r"android\.compactActions=\[[0-9, ]*\]", b).group(0) if re.search(r"android\.compactActions=\[[0-9, ]*\]", b) else "NONE"))
print("mediaSession=%s" % (re.search(r"android\.mediaSession=[^,\n]*", b).group(0) if re.search(r"android\.mediaSession=[^,\n]*", b) else "NONE"))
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
  sleep 1
  adb_ shell rm -f /sdcard/w.xml >/dev/null 2>&1
  timeout 40 adb shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
  sz="$(adb_ shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
  if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
    adb_ shell cat /sdcard/w.xml > "$DIR/$1.xml" 2>/dev/null
    say "  dump_$1=ok_retry bytes=$sz"; return 0
  fi
  printf '<hierarchy></hierarchy>' > "$DIR/$1.xml"; say "  dump_$1=FAIL"; return 1
}
shot() { timeout 40 adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png md5=$(md5sum "$DIR/$1.png" 2>/dev/null | cut -c1-8)"; }
focus() { adb_ shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-100; }
resumed() { adb_ shell dumpsys activity activities 2>/dev/null | grep -m1 -E "topResumedActivity|mResumedActivity" | tr -d '\r' | cut -c1-100; }
tapxy() { set -- $1; adb_ shell input tap "$1" "$2" >/dev/null 2>&1; }

DSEQ=0; GTAPS=0
clear_dialogs() {
  local i=0 xy name before after nleft
  while [ $i -lt 3 ]; do
    i=$((i+1)); hard
    DSEQ=$((DSEQ+1)); name="d$DSEQ"
    dump "$name" >/dev/null 2>&1
    before="$(md5sum "$DIR/$name.xml" 2>/dev/null | cut -c1-8)"
    xy="NONE"
    for nd in "Allow" "السماح" "فهمت" "Wait" "Close app"; do
      xy="$(python3 "$UX" tap "$DIR/$name.xml" "$nd" 2>/dev/null)"
      case "${xy:-}" in ""|NONE) xy="NONE";; *) say "  dialog_${DSEQ}_tap=${nd}@${xy}"; break;; esac
    done
    if [ "$xy" = "NONE" ]; then say "  dialogs=clear_at_$DSEQ"; return 0; fi
    if [ "$GTAPS" -ge 6 ]; then say "  dialogs=GLOBAL_CAP"; return 1; fi
    GTAPS=$((GTAPS+1)); tapxy "$xy"; sleep 3
    DSEQ=$((DSEQ+1)); name="d$DSEQ"; dump "$name" >/dev/null 2>&1
    after="$(md5sum "$DIR/$name.xml" 2>/dev/null | cut -c1-8)"
    [ "$before" = "$after" ] && say "  dialog_${DSEQ}_noeffect=1 before=${before} after=${after}"
    nleft="$(python3 "$UX" count "$DIR/$name.xml" "$nd" 2>/dev/null)"
    if [ "${nleft:-x}" = "0" ]; then say "  dialogs=cleared_after_tap_${DSEQ}"; return 0; fi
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
    if [ "$k" -ge 2 ]; then
      adb_ shell pm grant "$APP" android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
      say "  notif_grant=pm_grant_fallback granted=$(adb_ shell dumpsys package "$APP" 2>/dev/null | grep -c 'POST_NOTIFICATIONS: granted=true')"
      adb_ shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 3
    fi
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
  case "$LINE" in *state:started*) say "  ${tag}_app_state=started";; *state:paused*) say "  ${tag}_app_state=paused";; *) say "  ${tag}_app_state=NONE";; esac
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
VC="$(adb_ shell dumpsys package $APP 2>/dev/null | grep -m1 versionCode | tr -d '\r ' | sed 's/.*versionCode=//;s/[^0-9].*//')"
MIN_VC="${MIN_VC:-4016}"
say "  installed_versionCode=${VC:-NONE} required_min=${MIN_VC} expected=${EXPECT_VC:-ANY}"
if [ -z "${VC:-}" ] || [ "${VC:-0}" -lt "$MIN_VC" ]; then
  say "  RESULT=BLOCKED wrong_version installed=${VC:-NONE} required_min=${MIN_VC}"
  shot rel17_wrongversion; restore; exit 0
fi
if [ -n "${EXPECT_VC:-}" ] && [ "${VC:-0}" != "${EXPECT_VC}" ]; then
  say "  RESULT=BLOCKED wrong_exact_version installed=${VC:-NONE} expected=${EXPECT_VC}"
  shot rel17_wrongversion; restore; exit 0
fi
ICON_NAMES="$(unzip -p "$APK" resources.arsc 2>/dev/null | grep -a -o 'audio_service_[a-z_]*' | sort -u | tr '\n' ' ')"
say "  apk_icon_strings_count=$(echo ${ICON_NAMES:-} | wc -w)"
say "  apk_icon_strings=${ICON_NAMES:-NONE}"
if [ "$(echo ${ICON_NAMES:-} | wc -w)" = "0" ]; then
  say "  RESULT=APK_ICONS_MISSING (resources.arsc فيه صفر أسماء audio_service — الإشعار مش هيتعمل)"
  if [ "${MIN_VC:-4016}" -ge 4026 ]; then shot rel17_noicons; restore; exit 0; fi
fi
if ! start_app; then say "  RESULT=BLOCKED start_app"; shot rel12_blocked; restore; exit 0; fi
dump shell0
pagelabel() { python3 "$DIR/head.py" "$1" "$2" 2>/dev/null | head -1; }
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
say "  dense_$(pagelabel "$DIR/page_dense.png" "$DIR/page_dense_head.png")"
say "  dense_changed=$([ "$(md5sum "$DIR/page_start.png" | cut -c1-8)" = "$(md5sum "$DIR/page_dense.png" | cut -c1-8)" ] && echo NO || echo YES)"
DENSE_OUT="$(measure "$DIR/page_dense.png")"
echo "$DENSE_OUT" | while read -r l; do say "  DENSE_$l"; done
D_BLEED="$(echo "$DENSE_OUT" | sed -n 's/^card_strip_stddev=//p')"
D_GAP="$(echo "$DENSE_OUT" | awk -F= '$1=="gap_px"{print $2}')"
D_RATIO="$(echo "$DENSE_OUT" | awk -F= '$1=="line_band_ratio"{print $2}')"
D_LAST="$(echo "$DENSE_OUT" | awk -F= '$1=="last_line_band_px"{print $2}')"
D_MED="$(echo "$DENSE_OUT" | awk -F= '$1=="line_band_median_px"{print $2}')"
say "  gate_dense_bleed=${D_BLEED:-NONE} gate_dense_gap_px=${D_GAP:-NONE} (card_top-last_ink) line_band_ratio=${D_RATIO:-NONE} last_band=${D_LAST:-NONE} median=${D_MED:-NONE}"
if [ -z "${D_BLEED:-}" ]; then
  say "  RESULT=CARD_BLEED_UNMEASURED page=dense"
elif [ "${D_BLEED}" = "N/A" ]; then
  say "  gate_dense_bleed=N/A_no_text_under_card (القياس مش ممكن على الصفحة دي)"
elif python3 -c "import sys; sys.exit(0 if float('${D_BLEED}') <= 0.30 else 1)"; then
  say "  gate_dense_bleed=PASS card_strip_stddev=${D_BLEED}"
else
  say "  RESULT=CARD_BLEED card_strip_stddev=${D_BLEED} page=dense (نص بيبان جوه الكارت)"; shot card_bleed_dense
fi
case "${D_GAP:-NONE}" in
  NONE) say "  RESULT=LINE_CLIP_UNMEASURED page=dense";;
  *) if [ "$D_GAP" -ge 8 ]; then say "  gate_dense_gap=PASS gap_px=${D_GAP}"; else say "  RESULT=LINE_CLIPPED gap_px=${D_GAP} card_top_minus_last_ink page=dense"; fi;;
esac

say "== 4) الصفحة ثابتة ولا بتتسكرول =="
adb_ shell input swipe 540 1500 540 700 200 >/dev/null 2>&1
sleep 2
shot page_scroll
say "  scroll_$(pagelabel "$DIR/page_scroll.png" "$DIR/page_scroll_head.png")"
say "  scroll_changed=$([ "$(md5sum "$DIR/page_after_turns.png" 2>/dev/null | cut -c1-8)" = "$(md5sum "$DIR/page_scroll.png" | cut -c1-8)" ] && echo NO || echo YES)"

say "== 5) محاولة إزالة الكارت =="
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

say "== 6) إشعار المشغّل: سلسلة السبب (session → service → manifest) =="
audio_state N0
N0STATE="$(awk -F= '/N0_app_state=/{print $2}' "$DIR/say.log" 2>/dev/null | tail -1)"
say "  notif_playback_before=${N0STATE:-NONE}"
if [ "${N0STATE:-NONE}" != "started" ]; then
  BTN="$(measure "$DIR/page_scroll.png" | awk -F= '$1=="button_center"{print $2}')"
  say "  notif_play_tap_xy=${BTN:-NOT_FOUND}"
  if [ -n "${BTN:-}" ]; then
    set -- $BTN; adb_ shell input tap "$1" "$2" >/dev/null 2>&1; sleep 5
    audio_state N1
  else
    say "  notif_playback=NOT_STARTED_no_button"
  fi
fi
adb_ shell dumpsys notification --noredact > "$DIR/notif.txt" 2>/dev/null
say "  notif_bytes=$(stat -c%s "$DIR/notif.txt" 2>/dev/null)"
python3 "$DIR/notif.py" "$DIR/notif.txt" 2>/dev/null | while read -r l; do say "  $l"; done
adb_ shell dumpsys media_session > "$DIR/media_session.txt" 2>/dev/null
say "  media_session_bytes=$(stat -c%s "$DIR/media_session.txt" 2>/dev/null)"
python3 "$DIR/ms.py" "$DIR/media_session.txt" 2>/dev/null | while read -r l; do say "  $l"; done
adb_ shell dumpsys activity services $APP > "$DIR/services.txt" 2>/dev/null
say "  services_bytes=$(stat -c%s "$DIR/services.txt" 2>/dev/null)"
say "  services_records=$(grep -c 'ServiceRecord' "$DIR/services.txt" 2>/dev/null)"
grep -o 'ServiceRecord{[^}]*}' "$DIR/services.txt" 2>/dev/null | head -3 | while read -r l; do say "    service=$l"; done
say "  services_foreground=$(grep -c 'isForeground=true' "$DIR/services.txt" 2>/dev/null)"
adb_ shell dumpsys package $APP > "$DIR/pkg.txt" 2>/dev/null
say "  pkg_bytes=$(stat -c%s "$DIR/pkg.txt" 2>/dev/null)"
say "  pkg_fgs_perm=$(grep -c 'FOREGROUND_SERVICE' "$DIR/pkg.txt" 2>/dev/null)"
grep -i -A3 'foregroundServiceType\|FOREGROUND_SERVICE' "$DIR/pkg.txt" 2>/dev/null | head -12 | while read -r l; do say "    pkg=$l"; done
say "  pkg_audioservice=$(grep -c -i 'ryanheise\|audioservice' "$DIR/pkg.txt" 2>/dev/null)"

say "== 6ج) السلسلة: session → state → channel → notification → actions =="
CH_SESS="$(python3 "$DIR/ms.py" "$DIR/media_session.txt" 2>/dev/null | awk -F= '$1=="ms_tarteel_session"{print $2}')"
CH_STATE="$(python3 "$DIR/ms.py" "$DIR/media_session.txt" 2>/dev/null | awk -F= '$1=="ms_state"{print $2}')"
CH_NOTIF="$(python3 "$DIR/notif.py" "$DIR/notif.txt" 2>/dev/null | awk -F= '$1=="notif_tarteel_blocks"{print $2}')"
CH_ACT="$(python3 "$DIR/notif.py" "$DIR/notif.txt" 2>/dev/null | awk -F= '$1=="actions_count"{print $2}')"
CH_CHAN="$(grep -c "mId='com.tarteel.app.audio'" "$DIR/notif.txt" 2>/dev/null)"
say "  chain_1_session=${CH_SESS:-NONE}"
say "  chain_2_state=${CH_STATE:-NONE}"
say "  chain_3_channel_tarteel_audio=${CH_CHAN:-NONE}"
say "  chain_4_notifications=${CH_NOTIF:-NONE}"
say "  chain_5_actions=${CH_ACT:-NONE}"
CH_FAIL=NONE
if [ "${CH_SESS:-NONE}" != "YES" ]; then CH_FAIL=1_session
elif [ "${CH_STATE:-NONE}" != "PLAYING" ]; then CH_FAIL=2_state
elif [ "${CH_CHAN:-0}" = "0" ]; then CH_FAIL=3_channel
elif [ "${CH_NOTIF:-0}" = "0" ]; then CH_FAIL=4_notification
elif [ "${CH_ACT:-0}" = "0" ]; then CH_FAIL=5_actions
fi
say "  chain_first_fail=${CH_FAIL}"

say "== 6ب) الدرج =="
adb_ shell cmd statusbar expand-notifications >/dev/null 2>&1
sleep 3
if dump shade; then
  say "  shade_tree=OK"
  python3 "$DIR/uix.py" all "$DIR/shade.xml" > "$DIR/shade_texts.txt" 2>/dev/null
  say "  shade_texts=$(wc -l < "$DIR/shade_texts.txt")"
  grep -i -E "tarteel|ترتيل|إيقاف|تشغيل|تالي|سابق|Playback" "$DIR/shade_texts.txt" | head -12 | while read -r l; do say "    shade_node=$l"; done
else
  say "  shade_tree=FAIL"
fi
shot shade
adb_ shell cmd statusbar collapse >/dev/null 2>&1
sleep 2

say "== 7) تشغيل نظيف: logcat من لحظة الدوسة على تشغيل =="
adb_ shell logcat -c >/dev/null 2>&1
say "  diag_logcat_cleared_at=$(adb_ shell date 2>/dev/null | tr -d '\r')"
adb_ shell am force-stop $APP >/dev/null 2>&1
sleep 3
say "  diag_pid_after_force_stop=$(adb_ shell pidof $APP 2>/dev/null | tr -d '\r')"
adb_ shell am start -W -n "$APP/com.tarteel.app.MainActivity" > "$DIR/amstart_diag.txt" 2>&1
say "  diag_amstart=$(tr '\n' ' ' < "$DIR/amstart_diag.txt" | cut -c1-110)"
sleep 8; clear_dialogs
dump d_shell0
DNAV="$(python3 "$DIR/uix.py" nav "$DIR/d_shell0.xml" "المصحف" 2100)"
say "  diag_nav=${DNAV}"
if [ "${DNAV:-NONE}" != "NONE" ]; then
  tapxy "$DNAV"; sleep 5; clear_dialogs; dump d_afternav
  DSURAH="$(python3 "$DIR/uix.py" name "$DIR/d_afternav.xml" "البقرة" 400)"
  say "  diag_surah=${DSURAH}"
  [ "${DSURAH:-NONE}" != "NONE" ] && { tapxy "$DSURAH"; sleep 6; clear_dialogs; }
fi
shot diag_before_play
DBTN="$(measure "$DIR/diag_before_play.png" | awk -F= '$1=="button_center"{print $2}')"
say "  diag_play_tap_xy=${DBTN:-NOT_FOUND}"
if [ -n "${DBTN:-}" ]; then
  set -- $DBTN; adb_ shell input tap "$1" "$2" >/dev/null 2>&1
fi
say "  diag_play_tap_at=$(adb_ shell date 2>/dev/null | tr -d '\r')"
sleep 5
adb_ shell "logcat -d -s 'tarteel.audio:*' 'tarteel.startup:*'" > "$DIR/logcat_tags.txt" 2>/dev/null
say "  logcat_tags_lines=$(wc -l < "$DIR/logcat_tags.txt" 2>/dev/null)"
adb_ shell logcat -d > "$DIR/logcat_full2.txt" 2>/dev/null
say "  logcat_full_lines=$(wc -l < "$DIR/logcat_full2.txt" 2>/dev/null)"
say "  logcat_first_line=$(head -2 "$DIR/logcat_full2.txt" 2>/dev/null | tail -1 | cut -c1-40)"
say "  boot_start_lines=$(grep -c -i 'audio boot: start' "$DIR/logcat_full2.txt" 2>/dev/null)"
say "  boot_ready_lines=$(grep -c -i 'audio boot: ready' "$DIR/logcat_full2.txt" 2>/dev/null)"
say "  boot_failed_lines=$(grep -c -i 'audio boot: failed' "$DIR/logcat_full2.txt" 2>/dev/null)"
grep -n -i 'audio boot' "$DIR/logcat_full2.txt" 2>/dev/null | head -6 | while read -r l; do say "    boot=$l"; done
grep -n -i -A18 'audio boot: failed' "$DIR/logcat_full2.txt" 2>/dev/null | head -24 | while read -r l; do say "    fail=$l"; done
say "  audioservice_lines=$(grep -c -i 'audioservice' "$DIR/logcat_full2.txt" 2>/dev/null)"
ICONX="$(grep -c 'You must specify an icon resource id' "$DIR/logcat_full2.txt" 2>/dev/null || true)"
say "  icon_exception_lines=${ICONX:-0}"
if [ "${ICONX:-0}" != "0" ]; then
  say "  RESULT=ICON_EXCEPTION_STILL_PRESENT count=${ICONX}"
  grep -n 'You must specify an icon resource id' "$DIR/logcat_full2.txt" 2>/dev/null | head -3 | while read -r l; do say "    iconexc=$l"; done
fi
grep -i 'audioservice' "$DIR/logcat_full2.txt" 2>/dev/null | head -8 | while read -r l; do say "    audiosvc=$l"; done
audio_state D1
adb_ shell dumpsys media_session > "$DIR/media_session2.txt" 2>/dev/null
python3 "$DIR/ms.py" "$DIR/media_session2.txt" 2>/dev/null | while read -r l; do say "  diag_$l"; done
adb_ shell dumpsys notification --noredact > "$DIR/notif2.txt" 2>/dev/null
python3 "$DIR/notif.py" "$DIR/notif2.txt" 2>/dev/null | while read -r l; do say "  diag_$l"; done

say "== 8) الفريمات: طبقة → gfxinfo → طرف لطرف → وإلا مش مقاس =="
adb_ shell dumpsys SurfaceFlinger --list > "$DIR/sf_list.txt" 2>/dev/null
say "  sf_list_bytes=$(stat -c%s "$DIR/sf_list.txt" 2>/dev/null)"
say "  sf_layer_candidates=$(grep -c 'tarteel' "$DIR/sf_list.txt" 2>/dev/null)"
SF_OK=0
SF_TRY=0
for CAND in \
  "$(grep -E 'SurfaceView\[[^]]*tarteel[^]]*\].*\(BLAST\)' "$DIR/sf_list.txt" 2>/dev/null | head -1 | tr -d '\r')" \
  "$(grep -E '^[0-9a-f]{6,} com\.tarteel\.app/com\.tarteel\.app\.MainActivity#' "$DIR/sf_list.txt" 2>/dev/null | head -1 | tr -d '\r')" ; do
  [ -z "${CAND:-}" ] && continue
  SF_TRY=$((SF_TRY+1)); hard
  say "  sf_try_${SF_TRY}_layer=${CAND}"
  adb_ shell dumpsys SurfaceFlinger --latency-clear "'$CAND'" > "$DIR/sf_clear_$SF_TRY.txt" 2>&1
  adb_ shell dumpsys SurfaceFlinger --latency "'$CAND'" > "$DIR/sf_before_$SF_TRY.txt" 2>/dev/null
  i=0
  while [ $i -lt 10 ]; do
    adb_ shell input swipe 200 1200 900 1200 140 >/dev/null 2>&1
    sleep 0.35; i=$((i+1)); hard
  done
  adb_ shell dumpsys SurfaceFlinger --latency "'$CAND'" > "$DIR/sf_after_$SF_TRY.txt" 2>/dev/null
  say "  sf_try_${SF_TRY}_before_bytes=$(stat -c%s "$DIR/sf_before_$SF_TRY.txt" 2>/dev/null) after_bytes=$(stat -c%s "$DIR/sf_after_$SF_TRY.txt" 2>/dev/null)"
  python3 "$DIR/sf.py" "$DIR/sf_after_$SF_TRY.txt" 2>/dev/null | while read -r l; do say "  sf${SF_TRY}_$l"; done
  NFR="$(python3 "$DIR/sf.py" "$DIR/sf_after_$SF_TRY.txt" 2>/dev/null | awk -F= '$1=="sf_frames"{print $2}')"
  if [ -n "${NFR:-}" ] && [ "${NFR:-0}" != "0" ]; then SF_OK=1; say "  sf_source=SurfaceFlinger layer=${CAND} frames=${NFR}"; break; fi
  [ "$SF_TRY" -ge 2 ] && break
done
if [ "$SF_OK" = "0" ]; then
  say "  sf_latency_dead_end=YES (٢ محاولات، صفر فريمات — swiftshader)"
  adb_ shell dumpsys gfxinfo $APP reset > "$DIR/gfx_reset.txt" 2>&1
  say "  gfx_reset=$(tr '\n' ' ' < "$DIR/gfx_reset.txt" | cut -c1-60)"
  i=0
  while [ $i -lt 10 ]; do
    adb_ shell input swipe 200 1200 900 1200 140 >/dev/null 2>&1
    sleep 0.35; i=$((i+1)); hard
  done
  adb_ shell dumpsys gfxinfo $APP framestats > "$DIR/gfx_framestats.txt" 2>/dev/null
  say "  gfx_bytes=$(stat -c%s "$DIR/gfx_framestats.txt" 2>/dev/null)"
  python3 "$DIR/gfx.py" "$DIR/gfx_framestats.txt" 2>/dev/null | while read -r l; do say "  $l"; done
  GFR="$(python3 "$DIR/gfx.py" "$DIR/gfx_framestats.txt" 2>/dev/null | awk -F= '$1=="gfx_frames"{print $2}')"
  if [ -n "${GFR:-}" ] && [ "${GFR:-0}" != "0" ]; then SF_OK=1; say "  sf_source=gfxinfo_framestats frames=${GFR}"; fi
fi
if [ "$SF_OK" = "0" ]; then
  say "  e2e_start=طرف_لطرف (سحبة → ثبات الشاشة)"
  adb_ shell 'i=0; t0=$(date +%s%3N); while [ $i -lt 12 ]; do screencap -p /sdcard/p.png; md5sum /sdcard/p.png | cut -c1-8; i=$((i+1)); done; echo "SAMPLER_MS=$(( ($(date +%s%3N) - t0) / 12 ))"' > "$DIR/sampler_cal.txt" 2>/dev/null
  say "  e2e_sampler=$(tail -1 "$DIR/sampler_cal.txt" | tr -d '\r')"
  : > "$DIR/e2e.txt"
  k=0
  while [ $k -lt 10 ]; do
    k=$((k+1)); hard
    T0="$(adb_ shell date +%s%3N 2>/dev/null | tr -d '\r')"
    adb_ shell input swipe 200 1200 900 1200 140 >/dev/null 2>&1
    T1="$(adb_ shell 'prev=""; i=0; while [ $i -lt 40 ]; do h=$(screencap -p /sdcard/p.png; md5sum /sdcard/p.png | cut -c1-8); if [ "$h" = "$prev" ]; then date +%s%3N; break; fi; prev=$h; i=$((i+1)); done' 2>/dev/null | tr -d '\r')"
    if [ -n "${T0:-}" ] && [ -n "${T1:-}" ]; then
      echo $(( T1 - T0 )) >> "$DIR/e2e.txt"
      say "  e2e_turn_${k}=$(( T1 - T0 ))ms"
    else
      say "  e2e_turn_${k}=NONE"
    fi
    sleep 0.6
  done
  python3 "$DIR/e2e.py" "$DIR/e2e.txt" 2>/dev/null | while read -r l; do say "  $l"; done
  EFR="$(python3 "$DIR/e2e.py" "$DIR/e2e.txt" 2>/dev/null | awk -F= '$1=="e2e_n"{print $2}')"
  if [ "${EFR:-0}" -ge 5 ]; then say "  sf_source=e2e_page_turn n=${EFR} (الدقة = فترة العينة)"; else say "  RESULT=FRAMES_UNMEASURED sf=0 gfx=0 e2e=${EFR:-0}"; fi
fi
shot page_after_turns
AFTER_OUT="$(measure "$DIR/page_after_turns.png")"
echo "$AFTER_OUT" | while read -r l; do say "  AFTER_$l"; done
A_BLEED="$(echo "$AFTER_OUT" | sed -n 's/^card_strip_stddev=//p')"
A_GAP="$(echo "$AFTER_OUT" | sed -n 's/^gap_px=//p')"
say "  gate_after_bleed=${A_BLEED:-NONE} gate_after_gap_px=${A_GAP:-NONE}"
if [ -z "${A_BLEED:-}" ]; then
  say "  RESULT=CARD_BLEED_UNMEASURED page=after"
elif [ "${A_BLEED}" = "N/A" ]; then
  say "  gate_after_bleed=N/A_no_text_under_card"
elif python3 -c "import sys; sys.exit(0 if float('${A_BLEED}') <= 0.30 else 1)"; then
  say "  gate_after_bleed=PASS card_strip_stddev=${A_BLEED}"
else
  say "  RESULT=CARD_BLEED card_strip_stddev=${A_BLEED} page=after (نص بيبان جوه الكارت)"; shot card_bleed_after
fi
if [ -n "${A_GAP:-}" ]; then
  if [ "${A_GAP}" -ge 8 ]; then say "  gate_after_gap=PASS gap_px=${A_GAP}"; else say "  RESULT=LINE_CLIPPED gap_px=${A_GAP} card_top_minus_last_ink page=after"; fi
fi
restore
say "== نهاية ${VLABEL} =="
