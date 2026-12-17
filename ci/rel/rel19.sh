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
APK_P="${APK_P_PATH:-apk/app-p.apk}"
APK_R="${APK_R_PATH:-apk/app-r.apk}"
HARNESS_SHA="$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
VLABEL="v19"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
adb_() { timeout 25 adb "$@"; }
hard() { if [ "$SECONDS" -gt "${HARD_LIMIT:-1800}" ]; then say "  HARD_STOP=elapsed_${SECONDS}s"; restore; exit 0; fi; }
restore() { adb_ shell settings put global hide_error_dialogs 0 >/dev/null 2>&1; say "  hide_error_dialogs_restored=$(adb_ shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"; }
say "== v19: تلات نسخ في رن واحد — A=+28 · P=+27 · R=v1.0.11 =="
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
    LIM = 1 << 62
    cand = [x for x in (a, r) if 0 < x < LIM]
    if not cand:
        continue
    ts.append(cand[0])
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

hdrshot() {
  # لازمة: shot() بتطبع سطر لـstdout، والـcommand substitution بيلقطه مع الهيدر
  # ⇒ hdr بيطلع سطرين والمقارنة بتفشل دايمًا. (رن 49992319587: كل السلالم طلعت NO لهذا السبب)
  shot "page_$1_$2" >/dev/null
  pagelabel "$DIR/page_$1_$2.png" "$DIR/page_$1_$2_head.png" | tail -1
}
rewind_dense() {
  # الرجوع لازم يتحقق: ١٠ سحبات عكسية، وبعدها تصحيح خطوة بخطوة (ورا ٦ / قدام ٦).
  # السلّم اللي مايرجعش لنفس الصفحة بيتعلم sf_<tag>_valid.txt = NO وبيتشال من المقارنة.
  local tag="$1" i=0 k=0 hdr=""
  i=0
  while [ $i -lt 10 ]; do
    adb_ shell input swipe 900 1200 200 1200 140 >/dev/null 2>&1
    sleep 0.35; i=$((i+1)); hard
  done
  hdr="$(hdrshot "$tag" rewind0)"
  say "  ${tag}_rewind0_hdr=${hdr:-NONE}"
  if [ -n "${hdr:-}" ] && [ "${hdr}" = "${TARGET_HDR:-Y}" ]; then
    say "  ${tag}_rewind=YES(10)"; echo YES > "$DIR/sf_${tag}_valid.txt"; return 0
  fi
  k=0
  while [ $k -lt 6 ]; do
    k=$((k+1))
    adb_ shell input swipe 900 1200 200 1200 140 >/dev/null 2>&1
    sleep 0.45
    hdr="$(hdrshot "$tag" back$k)"
    say "  ${tag}_rewind_back${k}_hdr=${hdr:-NONE}"
    if [ -n "${hdr:-}" ] && [ "${hdr}" = "${TARGET_HDR:-Y}" ]; then
      say "  ${tag}_rewind=YES(10+${k}back)"; echo YES > "$DIR/sf_${tag}_valid.txt"; return 0
    fi
  done
  k=0
  while [ $k -lt 6 ]; do
    k=$((k+1))
    adb_ shell input swipe 200 1200 900 1200 140 >/dev/null 2>&1
    sleep 0.45
    hdr="$(hdrshot "$tag" fwd$k)"
    say "  ${tag}_rewind_fwd${k}_hdr=${hdr:-NONE}"
    if [ -n "${hdr:-}" ] && [ "${hdr}" = "${TARGET_HDR:-Y}" ]; then
      say "  ${tag}_rewind=YES(10-${k}fwd)"; echo YES > "$DIR/sf_${tag}_valid.txt"; return 0
    fi
  done
  say "  ${tag}_rewind=NO (٢٢ سحبة ومافيش تطابق) — السلّم ده بيتشال من المقارنة"
  echo NO > "$DIR/sf_${tag}_valid.txt"; return 1
}
ladder() {
  local tag="$1" i=0
  say "  ${tag}_audio_state=$(mstate) ${tag}_notif_blocks=$(nblocks "$tag")"
  adb_ shell dumpsys SurfaceFlinger --latency-clear "'$LAYER'" > "$DIR/sf_${tag}_clear.txt" 2>&1
  adb_ shell dumpsys SurfaceFlinger --latency "'$LAYER'" > "$DIR/sf_${tag}_before.txt" 2>/dev/null
  i=0
  while [ $i -lt 10 ]; do
    adb_ shell input swipe 200 1200 900 1200 140 >/dev/null 2>&1
    sleep 0.35; i=$((i+1)); hard
  done
  adb_ shell dumpsys SurfaceFlinger --latency "'$LAYER'" > "$DIR/sf_${tag}_after.txt" 2>/dev/null
  python3 "$DIR/sf.py" "$DIR/sf_${tag}_after.txt" 2>/dev/null | while read -r l; do say "  ${tag}_$l"; done
  rewind_dense "$tag"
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

# ===== v19: تلات نسخ في رن واحد، كل واحدة بنفس المسار بالحرف =====
# R = v1.0.11 (مفيش إشعار، مفيش إصلاح setState) · P = +27 (إشعار، من غير الإصلاح) · A = +28 (الاتنين).
# الوضع أ لكل نسخة = الصوت شغال (الإشعار حقيقة مسجلة مش شرط — v1.0.11 مش عنده إشعار أصلاً).
# كل نسخة: pm clear قبل التشغيل عشان كلها تبدأ من نفس الحالة، وسلّمين، ورجوع متحقق.

pagelabel() { python3 "$DIR/head.py" "$1" "$2" 2>/dev/null | head -1; }
mstate() {
  local pid
  pid="$(adb_ shell pidof $APP 2>/dev/null | tr -d '\r' | awk '{print $1}')"
  adb_ shell dumpsys audio 2>/dev/null | grep -m1 -E "u/pid:[0-9]+/${pid:-0}" | grep -o 'state:[a-z]*' | head -1 | sed 's/state://'
}
nblocks() {
  adb_ shell dumpsys notification --noredact > "$DIR/notif_$1.txt" 2>/dev/null
  python3 "$DIR/notif.py" "$DIR/notif_$1.txt" 2>/dev/null | awk -F= '$1=="notif_tarteel_blocks"{print $2}'
}

cat > "$DIR/compare.py" <<'PYEOF'
import sys, os
d = sys.argv[1]
def stats(tag):
    v = os.path.join(d, "sf_%s_valid.txt" % tag)
    if os.path.exists(v) and open(v).read().strip() != "YES":
        return None
    p = os.path.join(d, "sf_%s_after.txt" % tag)
    if not os.path.exists(p):
        return None
    lines = [l.strip() for l in open(p, encoding="utf-8", errors="replace").read().splitlines() if l.strip()]
    if not lines or not lines[0].isdigit():
        return None
    refresh = int(lines[0]); ts = []
    for l in lines[1:]:
        q = l.split()
        if len(q) < 3:
            continue
        try:
            a, r = int(q[1]), int(q[2])
        except Exception:
            continue
        LIM = 1 << 62
        cand = [x for x in (a, r) if 0 < x < LIM]
        if not cand:
            continue
        ts.append(cand[0])
    ts.sort()
    if len(ts) < 3:
        return None
    dd = sorted([(ts[i + 1] - ts[i]) / 1e6 for i in range(len(ts) - 1)])
    pct = lambda q: dd[min(len(dd) - 1, int(q * len(dd)))]
    return dict(frames=len(ts), p50=pct(.5), p90=pct(.9), p95=pct(.95), p99=pct(.99),
                over16=sum(1 for x in dd if x > 16.67),
                over33=sum(1 for x in dd if x > 33.33),
                janky=sum(1 for x in dd if x > 1.5 * refresh / 1e6))
KEYS = ("frames", "p50", "p90", "p95", "p99", "over16", "over33", "janky")
got = {}
for tag in ("A1", "A2", "P1", "P2", "R1", "R2"):
    s = stats(tag)
    if s is None:
        print("cmp_%s=NONE" % tag)
        continue
    got[tag] = s
    print("cmp_%s_frames=%d p50=%.1f p90=%.1f p95=%.1f p99=%.1f over16=%d over33=%d janky=%d" % (
        tag, s["frames"], s["p50"], s["p90"], s["p95"], s["p99"], s["over16"], s["over33"], s["janky"]))
def mean(tags, k):
    v = [got[t][k] for t in tags if t in got]
    return (sum(v) / len(v)) if v else None
def pctdelta(a, b):
    if a in (None, 0) or b is None:
        return None
    return (b - a) / a * 100.0
pairs = [("noiseA", ("A1",), ("A2",)),
         ("noiseP", ("P1",), ("P2",)),
         ("noiseR", ("R1",), ("R2",)),
         ("P_vs_A", ("A1", "A2"), ("P1", "P2")),
         ("A_vs_R", ("R1", "R2"), ("A1", "A2")),
         ("P_vs_R", ("R1", "R2"), ("P1", "P2"))]
for name, ref, cmp in pairs:
    for k in KEYS:
        a = mean(ref, k); b = mean(cmp, k)
        dv = pctdelta(a, b)
        if dv is None:
            continue
        print("delta_%s_%s_pct=%+.1f (ref=%.1f cmp=%.1f)" % (name, k, dv, a, b))
PYEOF

dl_apk() {
  local url="$1" out="$2"
  if [ -z "${url:-}" ]; then return 1; fi
  if [ -f "$out" ]; then return 0; fi
  curl -sSL -o "$out" "$url" > "$DIR/dl_$(basename "$out").txt" 2>&1
  [ -s "$out" ] && return 0 || return 1
}

run_build() {
  local tag="$1" apk="$2" expect="$3" icons="$4" i=0
  say "== بناء ${tag}: $(basename "$apk") expect_vc=${expect} icons=${icons} =="
  if [ ! -f "$apk" ]; then say "  RESULT=BLOCKED apk_missing tag=${tag} path=${apk}"; return 1; fi
  say "  ${tag}_apk_sha256=$(sha256sum "$apk" | cut -d' ' -f1)"
  say "  ${tag}_apk_bytes=$(stat -c%s "$apk")"
  # لازم uninstall قبل التنصيب: نسخة أقل versionCode بترفض فوق الأعلى
  # (INSTALL_FAILED_VERSION_DOWNGRADE — رن 50026691580: P=4027 و R=4015 فوق A=4028).
  adb_ shell pm uninstall $APP > "$DIR/uninstall_${tag}.txt" 2>&1
  say "  ${tag}_uninstall=$(tr -d '\r' < "$DIR/uninstall_${tag}.txt" | tr '\n' ' ' | cut -c1-60)"
  timeout 240 adb install -r "$apk" > "$DIR/install_${tag}.txt" 2>&1
  say "  ${tag}_install=$(tr -d '\r' < "$DIR/install_${tag}.txt" | tr '\n' ' ' | cut -c1-160)"
  adb_ shell pm clear $APP > "$DIR/pmclear_${tag}.txt" 2>&1
  say "  ${tag}_pm_clear=$(tr -d '\r' < "$DIR/pmclear_${tag}.txt" | cut -c1-40)"
  VC_NOW="$(adb_ shell dumpsys package $APP 2>/dev/null | grep -m1 versionCode | tr -d '\r ' | sed 's/.*versionCode=//;s/[^0-9].*//')"
  say "  ${tag}_installed_versionCode=${VC_NOW:-NONE} expected=${expect}"
  if [ "${VC_NOW:-0}" != "${expect}" ]; then
    say "  RESULT=BLOCKED wrong_version tag=${tag} installed=${VC_NOW:-NONE} expected=${expect}"
    say "  ${tag}_install_reason=$(grep -o 'INSTALL_FAILED_[A-Z_]*' "$DIR/install_${tag}.txt" 2>/dev/null | head -1)"
    return 1
  fi
  ICON_NAMES="$(unzip -p "$apk" resources.arsc 2>/dev/null | grep -a -o 'audio_service_[a-z_]*' | sort -u | tr '\n' ' ')"
  say "  ${tag}_apk_icon_strings_count=$(echo ${ICON_NAMES:-} | wc -w)"
  if [ "$icons" = "required" ] && [ "$(echo ${ICON_NAMES:-} | wc -w)" = "0" ]; then
    say "  RESULT=APK_ICONS_MISSING tag=${tag} (البناء نفسه غلط)"; return 1
  fi
  if ! start_app; then say "  RESULT=BLOCKED start_app tag=${tag}"; return 1; fi
  dump "shell0_${tag}"
  NAVXY="$(python3 "$DIR/uix.py" nav "$DIR/shell0_${tag}.xml" "المصحف" 2100)"
  say "  ${tag}_nav_mushaf_xy=${NAVXY}"
  [ "$NAVXY" = "NONE" ] && { say "  RESULT=BLOCKED nav tag=${tag}"; return 1; }
  tapxy "$NAVXY"; sleep 5; clear_dialogs
  dump "afternav_${tag}"
  SURAHXY="$(python3 "$DIR/uix.py" name "$DIR/afternav_${tag}.xml" "البقرة" 400)"
  say "  ${tag}_surah_row=${SURAHXY}"
  [ "$SURAHXY" = "NONE" ] && { say "  RESULT=BLOCKED surah tag=${tag}"; return 1; }
  tapxy "$SURAHXY"; sleep 10; clear_dialogs
  shot "page_start_${tag}"
  i=0
  while [ $i -lt 12 ]; do
    adb_ shell input swipe 200 1200 900 1200 140 >/dev/null 2>&1
    sleep 0.5; i=$((i+1)); hard
  done
  shot "page_dense_${tag}"
  DENSE_OUT="$(measure "$DIR/page_dense_${tag}.png")"
  echo "$DENSE_OUT" | while read -r l; do say "  ${tag}_DENSE_$l"; done
  DENSE_HDR="$(pagelabel "$DIR/page_dense_${tag}.png" "$DIR/page_dense_${tag}_head.png")"
  say "  page_hdr_${tag}=${DENSE_HDR:-NONE}"
  DENSE_BTN="$(echo "$DENSE_OUT" | awk -F= '$1=="button_center"{print $2}')"
  # صفحة المرجع = صفحة أول نسخة (A). أي نسخة تانية لازم توصلها بالتصحيح خطوة بخطوة،
  # وإلا النسخة كلها تتشال من المقارنة (page_match=NO) — مفيش رقم على صفحة تانية.
  if [ -z "${TARGET_HDR:-}" ]; then
    TARGET_HDR="${DENSE_HDR:-NONE}"
    say "  target_page_hdr=${TARGET_HDR}"
  fi
  if [ -n "${DENSE_HDR:-}" ] && [ "${DENSE_HDR}" = "${TARGET_HDR:-x}" ]; then
    say "  page_align_${tag}=YES(0)"
  else
    AL_OK=0; k=0
    while [ $k -lt 6 ] && [ "$AL_OK" = 0 ]; do
      k=$((k+1))
      adb_ shell input swipe 900 1200 200 1200 140 >/dev/null 2>&1
      sleep 0.45
      h="$(hdrshot "$tag" alignback$k)"
      say "  page_align_${tag}_back${k}_hdr=${h:-NONE}"
      if [ -n "${h:-}" ] && [ "${h}" = "${TARGET_HDR:-x}" ]; then AL_OK=1; say "  page_align_${tag}=YES(${k}back)"; fi
      hard
    done
    k=0
    while [ $k -lt 6 ] && [ "$AL_OK" = 0 ]; do
      k=$((k+1))
      adb_ shell input swipe 200 1200 900 1200 140 >/dev/null 2>&1
      sleep 0.45
      h="$(hdrshot "$tag" alignfwd$k)"
      say "  page_align_${tag}_fwd${k}_hdr=${h:-NONE}"
      if [ -n "${h:-}" ] && [ "${h}" = "${TARGET_HDR:-x}" ]; then AL_OK=1; say "  page_align_${tag}=YES(${k}fwd)"; fi
      hard
    done
    if [ "$AL_OK" = 0 ]; then
      say "  page_align_${tag}=NO (١٢ خطوة تصحيح ومافيش تطابق مع ${TARGET_HDR:-NONE})"
      echo NO > "$DIR/sf_${tag}1_valid.txt"; echo NO > "$DIR/sf_${tag}2_valid.txt"
      say "  RESULT=NO_COMMON_PAGE tag=${tag} (النسخة دي مش على صفحة المرجع — بتتشال من المقارنة)"
      return 1
    fi
    shot "page_aligned_${tag}"
    A_OUT="$(measure "$DIR/page_aligned_${tag}.png")"
    B2="$(echo "$A_OUT" | awk -F= '$1=="button_center"{print $2}')"
    [ -n "${B2:-}" ] && DENSE_BTN="$B2"
  fi
  eval "PAGE_HDR_${tag}=\"${DENSE_HDR:-NONE}\""
  say "  ${tag}_play_tap_xy=${DENSE_BTN:-NONE}"
  [ "${DENSE_BTN:-NONE}" = "NONE" ] && { say "  RESULT=BLOCKED play_button_not_found tag=${tag}"; return 1; }
  A_PRE="$(mstate)"; A_TAPS=0
  say "  ${tag}_modeA_state_before_tap=${A_PRE:-NONE}"
  while [ "${A_PRE:-}" != "started" ] && [ "$A_TAPS" -lt 2 ]; do
    A_TAPS=$((A_TAPS+1)); tapxy "$DENSE_BTN"; sleep 7; A_PRE="$(mstate)"
    say "  ${tag}_modeA_tap_${A_TAPS}_state=${A_PRE:-NONE}"; hard
  done
  NB="$(nblocks "modeA_${tag}")"
  say "  ${tag}_modeA_taps=${A_TAPS} ${tag}_modeA_audio_state=${A_PRE:-NONE} ${tag}_modeA_notif_blocks=${NB:-NONE}"
  if [ "${A_PRE:-}" != "started" ]; then
    say "  RESULT=BLOCKED modeA_not_established tag=${tag} audio=${A_PRE:-NONE}"; return 1
  fi
  if [ "${NB:-0}" = "0" ]; then say "  ${tag}_modeA_notif_present=NO"; else say "  ${tag}_modeA_notif_present=YES"; fi
  adb_ shell dumpsys SurfaceFlinger --list > "$DIR/sf_list_${tag}.txt" 2>/dev/null
  LAYER="$(grep -E 'SurfaceView\[[^]]*tarteel[^]]*\].*\(BLAST\)' "$DIR/sf_list_${tag}.txt" 2>/dev/null | head -1 | tr -d '\r')"
  say "  ${tag}_sf_layer=${LAYER:-NONE}"
  [ -z "${LAYER:-}" ] && { say "  RESULT=FRAMES_UNMEASURED tag=${tag} no_surfaceview_layer"; return 1; }
  ladder "${tag}1"
  ladder "${tag}2"
  return 0
}

say "== 2) تلات نسخ: A=+28 · P=+27 · R=v1.0.11 =="
dl_apk "${APK_P_URL:-}" "$APK_P" && say "  P_apk_source=${APK_P_URL:-NONE}" || say "  P_apk_source=MISSING"
dl_apk "${APK_R_URL:-}" "$APK_R" && say "  R_apk_source=${APK_R_URL:-NONE}" || say "  R_apk_source=MISSING"
say "  A_apk_source=${APK:-NONE}"

ALIGNED_A=0; ALIGNED_P=0; ALIGNED_R=0
run_build A "$APK" "${EXPECT_VC:-0}" required && ALIGNED_A=1
run_build P "$APK_P" "${VC_P:-0}" required && ALIGNED_P=1
run_build R "$APK_R" "${VC_R:-0}" noicons && ALIGNED_R=1

say "== 3) تطابق الصفحة (شرط قبول أي رقم) =="
say "  target_page_hdr=${TARGET_HDR:-NONE}"
say "  page_hdr_A=${PAGE_HDR_A:-NONE} aligned_A=${ALIGNED_A}"
say "  page_hdr_P=${PAGE_HDR_P:-NONE} aligned_P=${ALIGNED_P}"
say "  page_hdr_R=${PAGE_HDR_R:-NONE} aligned_R=${ALIGNED_R}"
say "  page_match_A_P=$([ "${ALIGNED_A}" = 1 ] && [ "${ALIGNED_P}" = 1 ] && echo YES || echo NO)"
say "  page_match_A_R=$([ "${ALIGNED_A}" = 1 ] && [ "${ALIGNED_R}" = 1 ] && echo YES || echo NO)"
say "  page_match_P_R=$([ "${ALIGNED_P}" = 1 ] && [ "${ALIGNED_R}" = 1 ] && echo YES || echo NO)"

if [ "${ALIGNED_A}" = 1 ] && [ "${ALIGNED_P}" = 1 ] && [ "${ALIGNED_R}" = 1 ]; then
  say "  page_match_all=YES"
  say "== 4) المقارنة (كل رقم مقروء من sf_*_after.txt، والسلالم غير الصالحة بتتشال) =="
  python3 "$DIR/compare.py" "$DIR" 2>/dev/null | while read -r l; do say "  $l"; done
else
  say "  page_match_all=NO"
  say "  RESULT=NO_COMMON_PAGE aligned_A=${ALIGNED_A} aligned_P=${ALIGNED_P} aligned_R=${ALIGNED_R} (مفيش أرقام: الصفحة شرط)"
fi
shot page_end
restore
say "== نهاية ${VLABEL} =="
