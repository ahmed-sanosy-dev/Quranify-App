#!/usr/bin/env bash
# v25 = إجابة أسئلة الباني بالقياس على test26/4029، بدون شجرة أثناء التشغيل:
#  uiautomator بيفشل والصفحة شغالة (rel24: ٣ dumps فاضية ورا بعض وهي شغالة فعلًا — الصورة أثبتت التشغيل).
#  فالقياس هنا من الصور: band.py بيقيس لكل شريط ٤٠px متوسط (g-r) للحبر وعدد بكسلات الأكسنت،
#  وبيطلّع الشريط الأكثر خضرة = مكان العلامة. تحرّك العلامة = قفزة y > 60px بتوقيت T.
#  قلبة الصفحة = تغيّر md5 لشريط العنوان (صفحة ٢ → ٣) + صورة محفوظة لكل تغيّر.
#  الشجرة بتتاخد بدوسة متحقَّقة (الإعدادات/التكرار/القفل) بـ٤ محاولات + --compressed + مسارين.
#  البوابة: مفيش قياس قبل ms_state=PLAYING. مفيش كود تطبيق ومفيش بناء. EXPECT_VC=4029.
set +e
APP=com.tarteel.app
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
APK="${APK_PATH:-apk/app-x86_64-release.apk}"
HARNESS_SHA="$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
VLABEL="v25"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
adb_() { timeout 25 adb "$@"; }
hard() { if [ "$SECONDS" -gt "${HARD_LIMIT:-1800}" ]; then say "  HARD_STOP=elapsed_${SECONDS}s"; restore; exit 0; fi; }
restore() { adb_ shell settings put global hide_error_dialogs 0 >/dev/null 2>&1; say "  hide_error_dialogs_restored=$(adb_ shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"; }
# قاعدة التسخين (مقاسة، مش تقدير): في رن 50028243321 — A1 أبطأ من A2 بـ11.3٪ وP1 أبطأ من P2
# بـ10.0٪، نفس الاتجاه في النسختين. ده أثر أول تحميل للصفحة والخط، مش ضوضاء عشوائية.
# القاعدة: أي سلّم أول في جلسة بيتشال من الحساب، أو يتعمل سلّم تسخين قبله وميتحسبش.
# (السكربت ده فحص بصري بدون سلالم؛ القاعدة مطبوعة في اللوج كـwarmup_rule عشان تفضل مع الدليل.)
say "== v22: قياس على الجهاز (test26) — دوسة آية · مشاركة كصورة · تكرار · تتبّع تلقائي · علامة المتابعة =="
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
sleep 8

say "== 2) التنصيب والبوابات =="
[ -n "${APK:-}" ] && [ -f "$APK" ] && { timeout 240 adb install -r "$APK" > "$DIR/install.txt" 2>&1; say "  install=$(tr -d '\r' < "$DIR/install.txt" | tr '\n' ' ' | cut -c1-120)"; }
adb_ shell pm clear $APP > "$DIR/pmclear.txt" 2>&1
say "  pm_clear=$(tr -d '\r' < "$DIR/pmclear.txt" | cut -c1-30)"
VC="$(adb_ shell dumpsys package $APP 2>/dev/null | grep -m1 versionCode | tr -d '\r ' | sed 's/.*versionCode=//;s/[^0-9].*//')"
say "  installed_versionCode=${VC:-NONE} expected=${EXPECT_VC:-ANY}"
[ -n "${EXPECT_VC:-}" ] && [ "${VC:-0}" != "${EXPECT_VC}" ] && { say "  RESULT=BLOCKED wrong_version installed=${VC:-NONE} expected=${EXPECT_VC}"; restore; exit 0; }
ICON_NAMES="$(unzip -p "$APK" resources.arsc 2>/dev/null | grep -a -o -E 'audio_service_[a-z_]*|ic_stat_tarteel' | sort -u | tr '\n' ' ')"
say "  apk_icon_strings_count=$(echo ${ICON_NAMES:-} | wc -w) expected=${EXPECT_ICONS:-8}"
if ! start_app; then say "  RESULT=BLOCKED start_app"; restore; exit 0; fi

pagelabel() { python3 "$DIR/head.py" "$1" "$2" 2>/dev/null | head -1; }
labels() {
  python3 - "$1" <<'PY'
import re,sys
xml=open(sys.argv[1],encoding='utf-8',errors='replace').read()
out=[]
for m in re.finditer(r'<node[^>]*>',xml):
    s=m.group(0)
    tx=re.search(r'text="([^"]*)"',s); cd=re.search(r'content-desc="([^"]*)"',s)
    v=((tx.group(1) if tx else '') or (cd.group(1) if cd else '')).strip()
    if v: out.append(v.replace('\n','/'))
print(' | '.join(out[:30]))
PY
}
findxy() {
  python3 - "$1" "$2" <<'PY'
import re,sys
xml=open(sys.argv[1],encoding='utf-8',errors='replace').read()
pat=sys.argv[2]
for m in re.finditer(r'<node[^>]*>',xml):
    s=m.group(0)
    tx=re.search(r'text="([^"]*)"',s); cd=re.search(r'content-desc="([^"]*)"',s); b=re.search(r'bounds="([^"]*)"',s)
    v=((tx.group(1) if tx else '')+' '+(cd.group(1) if cd else '')).strip()
    if pat in v and b:
        n=[int(x) for x in re.findall(r'-?\d+',b.group(1))]
        print('%d %d'%((n[0]+n[2])//2,(n[1]+n[3])//2)); sys.exit(0)
print('NONE')
PY
}
has() { grep -q "$2" "$1" 2>/dev/null && echo YES || echo NO; }
cat > "$DIR/attr.py" <<'PYEOF'
import re,sys
xml=open(sys.argv[1],encoding='utf-8',errors='replace').read()
needle=sys.argv[2]
for tag in re.findall(r'<node\b[^>]*>',xml):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"',tag))
    v=(a.get('text') or '')+' '+(a.get('content-desc') or '')
    if needle in v:
        lab=(a.get('text') or a.get('content-desc') or '')[:46]
        print('label=%s|checked=%s|enabled=%s|clickable=%s|bounds=%s'%(lab,a.get('checked'),a.get('enabled'),a.get('clickable'),a.get('bounds')))
        sys.exit(0)
print('label=NONE|checked=NONE|enabled=NONE|clickable=NONE|bounds=NONE')
PYEOF
attr() { python3 "$DIR/attr.py" "$1" "$2" 2>/dev/null; }

cat > "$DIR/band.py" <<'PYEOF'
import sys, hashlib
try:
    from PIL import Image
except Exception:
    print('NO_PIL'); sys.exit(0)
im=Image.open(sys.argv[1]).convert('RGB')
W,H=im.size
px=im.load()
y0=int(sys.argv[2]); y1=int(sys.argv[3])
BAND=40
rows=[]
acc=0
for yb in range(y0,y1-BAND,BAND):
    ink=0; rs=gs=0
    for y in range(yb,yb+BAND,3):
        for x in range(0,W,3):
            r,g,b=px[x,y]
            if r+g+b>390:
                ink+=1; rs+=r; gs+=g
                if abs(r-47)<=45 and abs(g-216)<=45 and abs(b-168)<=50: acc+=1
    if ink>=60:
        rows.append(((gs-rs)//ink, yb+BAND//2, ink))
rows.sort(reverse=True)
top=im.crop((0,60,W,300)).resize((W//4,60))
h=hashlib.md5(top.tobytes()).hexdigest()[:8]
best=rows[0] if rows else (0,0,0)
top3=','.join('%d:%d'%(r[1],r[0]) for r in rows[:3])
print('y=%d gr=%d ink=%d acc=%d top=%s t3=%s'%(best[1],best[0],best[2],acc,h,top3))
PYEOF
cat > "$DIR/diff.py" <<'PYEOF'
import sys, hashlib
try:
    from PIL import Image, ImageChops
except Exception:
    print('NO_PIL'); sys.exit(0)
t0=Image.open(sys.argv[1]).convert('RGB')
cur=Image.open(sys.argv[2]).convert('RGB')
y0=int(sys.argv[3]); y1=int(sys.argv[4])
W=t0.width
a=t0.crop((0,y0,W,y1)); b=cur.crop((0,y0,W,y1))
d=ImageChops.difference(a,b).convert('L')
mask=d.point(lambda v: 255 if v>28 else 0)
h=mask.histogram()
n=h[255] if len(h)>255 else 0
bbox=mask.getbbox()
box='NONE'
if bbox:
    box='%d,%d,%d,%d'%(bbox[0],bbox[1]+y0,bbox[2],bbox[3]+y0)
top=cur.crop((0,60,W,300)).resize((W//4,60))
th=hashlib.md5(top.tobytes()).hexdigest()[:8]
print('changed=%d box=%s top=%s'%(n,box,th))
PYEOF
cat > "$DIR/verses.py" <<'PYEOF'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
nodes=[]
for tag in re.findall(r'<node\b[^>]*>',t):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"',tag))
    m=re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]',a.get('bounds') or '')
    if not m: continue
    b=[int(x) for x in m.groups()]
    lab=((a.get('text') or '')+' '+(a.get('content-desc') or '')).strip()
    nodes.append((b,lab))
MARK=re.compile('\ufeeb?[\\s\u200f]*([\u0660-\u0669]+)\\s*\ufeee?')
verses=[]; cur=None
for b,lab in nodes:
    w=b[2]-b[0]; h=b[3]-b[1]
    mm=MARK.search(lab)
    if mm and len(lab)<=10:
        if cur:
            cur['num']=mm.group(1); verses.append(cur); cur=None
        continue
    if not lab: continue
    if h>520 or w>=1050 or w*h>900000: continue
    if b[1]<270 or b[3]>1940: continue
    if w*h<3000: continue
    if cur is None:
        cur={'num':'?','box':list(b)}
    else:
        cur['box']=[min(cur['box'][0],b[0]),min(cur['box'][1],b[1]),max(cur['box'][2],b[2]),max(cur['box'][3],b[3])]
if cur: verses.append(cur)
for v in verses:
    if v['num']!='?':
        print('%s %d %d %d %d'%(v['num'],v['box'][0],v['box'][1],v['box'][2],v['box'][3]))
PYEOF
verses() { python3 "$DIR/verses.py" "$1" 2>/dev/null; }
band() { python3 "$DIR/band.py" "$1" 520 1930 2>/dev/null; }
mstate() {
  adb_ shell dumpsys media_session > "$DIR/ms_tmp.txt" 2>/dev/null
  python3 "$DIR/ms.py" "$DIR/ms_tmp.txt" 2>/dev/null | awk -F= '$1=="ms_state"{print $2}'
}
alllabels() {
  python3 - "$1" <<'PY'
import re,sys
xml=open(sys.argv[1],encoding='utf-8',errors='replace').read()
out=[]
for tag in re.findall(r'<node\b[^>]*>',xml):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"',tag))
    v=((a.get('text') or '') or (a.get('content-desc') or '')).strip()
    if v: out.append(v.replace('\n','/'))
print(' | '.join(out))
PY
}
is_settings() { grep -qE 'الثيم|الأذان|سرعة التلاوة' "$1" 2>/dev/null && echo YES || echo NO; }
# dump مع ٤ محاولات: /sdcard ثم /data/local/tmp ثم --compressed
dumpx() {
  local name="$1" tries="${2:-4}" k=0 sz path
  while [ $k -lt "$tries" ]; do
    k=$((k+1)); hard
    for path in /sdcard/w.xml /data/local/tmp/w.xml; do
      adb_ shell rm -f "$path" >/dev/null 2>&1
      if [ "$k" -ge 3 ]; then
        timeout 40 adb shell uiautomator dump --compressed "$path" >/dev/null 2>&1
      else
        timeout 40 adb shell uiautomator dump "$path" >/dev/null 2>&1
      fi
      sz="$(adb_ shell stat -c '%s' "$path" 2>/dev/null | tr -d '\r')"
      if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
        adb_ shell cat "$path" > "$DIR/$name.xml" 2>/dev/null
        say "  dump_$name=ok try=$k bytes=$sz path=$path"
        return 0
      fi
    done
    sleep 3
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$name.xml"
  say "  dump_$name=FAIL tries=$tries"
  return 1
}
tap_verified() {
  local xy="$1" name="$2" check="$3" k=0 ok=NO
  while [ $k -lt 4 ]; do
    k=$((k+1)); hard
    tapxy "$xy"; sleep 4
    dumpx "${name}_t$k" 2
    ok="$($check "$DIR/${name}_t$k.xml")"
    say "  ${name}_tap${k}=${xy} check=${ok}"
    [ "$ok" = "YES" ] && { cp "$DIR/${name}_t$k.xml" "$DIR/${name}_ok.xml"; return 0; }
    sleep 2
  done
  return 1
}

say "== 3) الإعدادات: صفوف كاملة + سرعة التلاوة واقفة =="
dumpx s0 4
NAVX="$(python3 "$DIR/uix.py" nav "$DIR/s0.xml" "الإعدادات" 2100)"
say "  settings_nav_xy=${NAVX}"
[ "$NAVX" = "NONE" ] && { say "  RESULT=NOT_MEASURED no_settings_tab"; restore; exit 0; }
if tap_verified "$NAVX" set is_settings; then
  cp "$DIR/set_ok.xml" "$DIR/s1.xml"
else
  say "  RESULT=NOT_MEASURED settings_did_not_open"; shot settings_fail; restore; exit 0
fi
say "  speed_row_paused=$(attr "$DIR/s1.xml" "سرعة التلاوة")"
SPX="$(findxy "$DIR/s1.xml" "سرعة التلاوة")"
say "  speed_row_xy=${SPX}"
if [ "$SPX" != "NONE" ]; then
  tapxy "$SPX"; sleep 4
  dumpx speed_sheet 4
  say "  speed_sheet_labels=$(alllabels "$DIR/speed_sheet.xml" | cut -c1-400)"
  shot speed_sheet
  say "  speed_row_after_tap=$(attr "$DIR/speed_sheet.xml" "سرعة التلاوة")"
  adb_ shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 3
  dumpx speed_back 4
  say "  speed_row_after_back=$(attr "$DIR/speed_back.xml" "سرعة التلاوة")"
  cp "$DIR/speed_back.xml" "$DIR/s1.xml"
fi
say "  toggle_ayah_by_ayah=$(attr "$DIR/s1.xml" "تشغيل آية آية")"
say "  toggle_word=$(attr "$DIR/s1.xml" "تمييز الكلمة أثناء التلاوة")"
say "  marker_row=$(attr "$DIR/s1.xml" "شكل علامة المتابعة")"
say "  translation_row=$(attr "$DIR/s1.xml" "الترجمة")"
say "  next_surah_row=$(attr "$DIR/s1.xml" "المتابعة للسورة")"
if attr "$DIR/s1.xml" "تشغيل آية آية" | grep -q 'checked=true'; then
  say "  ayah_mode_already_on=YES"
else
  AXY="$(findxy "$DIR/s1.xml" "تشغيل آية آية")"
  say "  ayah_mode_off_tap=${AXY}"
  if [ "$AXY" != "NONE" ]; then
    tapxy "$AXY"; sleep 3
    dumpx s_ayah 3
    say "  ayah_mode_after_tap=$(attr "$DIR/s_ayah.xml" "تشغيل آية آية")"
    cp "$DIR/s_ayah.xml" "$DIR/s1.xml"
  fi
fi
shot settings_0
: > "$DIR/settings_union.txt"
for k in 1 2 3 4 5 6 7 8; do
  alllabels "$DIR/s1.xml" >> "$DIR/settings_union.txt"; echo >> "$DIR/settings_union.txt"
  adb_ shell input swipe 540 1500 540 500 260 >/dev/null 2>&1; sleep 2
  dumpx "s_$k" 2; cp "$DIR/s_$k.xml" "$DIR/s1.xml"
done
alllabels "$DIR/s1.xml" >> "$DIR/settings_union.txt"
say "  settings_rows_all=$(tr -d '\n' < "$DIR/settings_union.txt" | sed 's/  */ /g' | cut -c1-1400)"

say "== 4) المصحف ← البقرة =="
adb_ shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 3
dumpx p0 4
NAV2="$(python3 "$DIR/uix.py" nav "$DIR/p0.xml" "المصحف" 2100)"
say "  nav_mushaf_xy=${NAV2}"
tapxy "$NAV2"; sleep 4
dumpx p1 4
SURAH="$(python3 "$DIR/uix.py" name "$DIR/p1.xml" "البقرة" 400)"
say "  surah_row=${SURAH}"
tapxy "$SURAH"; sleep 9
shot page_open
say "  page_ms_state=$(mstate)"
dumpx p2 6
say "  page_labels=$(alllabels "$DIR/p2.xml" | cut -c1-260)"
say "  band_at_open=$(band "$DIR/page_open.png")"

say "== 5) وضع آية-آية: إيقاف ← مرجع واقف ← دوسة على آية ← تشغيل الآية =="
S="$(mstate)"
if [ "$S" = "PLAYING" ]; then
  PB="$(python3 "$DIR/uix.py" name "$DIR/p2.xml" "العفاسي" 1800)"
  if [ "$PB" != "NONE" ]; then set -- $PB; tapxy "$1 $2"; else tapxy "833 2004"; say "  pause_tap=833 2004 (من شجرة t1.xml بتاعة rel22: زرار المشغّل [778,1949][888,2059])"; fi
  sleep 4
fi
say "  ms_state_before_t0=$(mstate)"
sleep 2
timeout 25 adb exec-out screencap -p > "$DIR/t0_paused.png" 2>/dev/null
say "  t0_md5=$(md5sum "$DIR/t0_paused.png" | cut -c1-8)"
say "  t0_ms_state=$(mstate)"
VX=540; VY=913
VL="$(verses "$DIR/p2.xml" | sed -n '3p')"
if [ -n "$VL" ]; then
  set -- $VL; VX=$(( ($2 + $4) / 2 )); VY=$(( ($3 + $5) / 2 )); say "  verse_tap_source=tree verse=$VL"
else
  say "  verse_tap_source=fixed 540 913 (من شجرة t1.xml بتاعة rel22: نص الآية ٣ [116,729][966,1097])"
fi
say "  verse_tap=${VX} ${VY}"
tapxy "$VX $VY"; sleep 4
shot ayah_card_tap
dumpx v1 6
say "  card_labels=$(alllabels "$DIR/v1.xml" | cut -c1-320)"
CARD="$(findxy "$DIR/v1.xml" "تشغيل الآية")"
if [ "$CARD" = "NONE" ]; then
  CARD="926 1227"; say "  card_play_fallback=926 1227 (من كارت rel22)"
else
  say "  card_play_from_tree=${CARD}"
fi
tapxy "$CARD"; sleep 5
PLAYED=0
k=0
while [ $k -lt 8 ]; do
  k=$((k+1)); hard
  S="$(mstate)"; say "  wait_${k}_ms_state=${S:-NONE}"
  [ "$S" = "PLAYING" ] && { PLAYED=1; break; }
  sleep 6
done
say "  playback_started=${PLAYED} mode=ayah_by_ayah"
if [ "$PLAYED" = "0" ]; then
  shot after_play_fail
  say "  RESULT=NOT_MEASURED no_playback_after_ayah_tap"
  restore; say "== نهاية ${VLABEL} =="; exit 0
fi
T0=$(date +%s); ZERO=0
for k in 1 2 3 4 5 6; do
  sleep 2; hard
  timeout 25 adb exec-out screencap -p > "$DIR/f_$k.png" 2>/dev/null
  D="$(python3 "$DIR/diff.py" "$DIR/t0_paused.png" "$DIR/f_$k.png" 300 1900 2>/dev/null)"
  say "  F${k} T=$(( $(date +%s) - T0 ))s $D"
  case "$D" in *"changed=0 "*) ZERO=$((ZERO+1));; esac
done
say "  marker_zero_frames=${ZERO}_of_6"
say "== 6ب) تتبّع ١٢٠ ثانية بنفس الفرق =="
PREVY=-1; MOVES=0; TURNS=0; PREVTOP=""
for k in $(seq 1 60); do
  hard
  timeout 25 adb exec-out screencap -p > "$DIR/tmp.png" 2>/dev/null
  D="$(python3 "$DIR/diff.py" "$DIR/t0_paused.png" "$DIR/tmp.png" 300 1900 2>/dev/null)"
  BOX="$(echo "$D" | sed -n 's/.*box=\([^ ]*\).*/\1/p')"
  TOPH="$(echo "$D" | sed -n 's/.*top=\([0-9a-f]*\).*/\1/p')"
  NOW=$(( $(date +%s) - T0 ))
  if [ -n "$BOX" ] && [ "$BOX" != "NONE" ]; then
    BY="$(echo "$BOX" | cut -d, -f2)"; Y2="$(echo "$BOX" | cut -d, -f4)"; BH=$(( Y2 - BY ))
    if [ "$BH" -le 200 ]; then
      if [ "$PREVY" -ge 0 ] && [ $((BY-PREVY)) -gt 60 ]; then
        MOVES=$((MOVES+1)); say "  T=${NOW}s mark_moved from_y=${PREVY} to_y=${BY} h=${BH} $D"; cp "$DIR/tmp.png" "$DIR/move_${MOVES}_${NOW}s.png"
      fi
      PREVY="$BY"
    else
      say "  T=${NOW}s big_change h=${BH} $D"
    fi
  fi
  if [ -n "$PREVTOP" ] && [ "$TOPH" != "$PREVTOP" ]; then
    TURNS=$((TURNS+1)); say "  T=${NOW}s top_changed ${PREVTOP}->${TOPH} $D"
    cp "$DIR/tmp.png" "$DIR/top_${TURNS}_${NOW}s.png"
    cp "$DIR/tmp.png" "$DIR/t0_paused.png"; PREVY=-1
    say "  T=${NOW}s new_reference_after_top_change"
  fi
  PREVTOP="$TOPH"
  sleep 1
done
say "  mark_moves=${MOVES} top_changes=${TURNS}"

say "== 7) التكرار =="
dumpx r1 6
REP="$(findxy "$DIR/r1.xml" "تكرار")"
say "  repeat_in_tree=${REP}"
BAR2="$(python3 "$DIR/uix.py" name "$DIR/r1.xml" "العفاسي" 1800)"
say "  playerbar_center=${BAR2}"
if [ "$REP" = "NONE" ] && [ "$BAR2" != "NONE" ]; then
  set -- $BAR2
  adb_ shell input swipe "$1" "$2" "$1" "$2" 900 >/dev/null 2>&1; sleep 3
  dumpx r2 6
  say "  longpress_labels=$(alllabels "$DIR/r2.xml" | cut -c1-400)"
  REP="$(findxy "$DIR/r2.xml" "تكرار")"; say "  repeat_after_longpress=${REP}"
fi
if [ "$REP" != "NONE" ]; then
  tapxy "$REP"; sleep 3; dumpx r3 4
  say "  repeat_sheet_labels=$(alllabels "$DIR/r3.xml" | cut -c1-400)"
  shot repeat_sheet
  THREE="$(findxy "$DIR/r3.xml" "3")"
  say "  repeat_3_xy=${THREE}"
  if [ "$THREE" != "NONE" ]; then
    tapxy "$THREE"; sleep 3; dumpx r4 4
    say "  after_repeat3_labels=$(alllabels "$DIR/r4.xml" | cut -c1-400)"
    shot repeat_set
    say "== 7ب) تتبّع التكرار ١٢٠ ثانية بالفرق =="
    timeout 25 adb exec-out screencap -p > "$DIR/r0.png" 2>/dev/null
    say "  r0_md5=$(md5sum "$DIR/r0.png" | cut -c1-8)"
    T1=$(date +%s); PREVY=-1; N=0
    for k in $(seq 1 48); do
      hard
      timeout 25 adb exec-out screencap -p > "$DIR/tmp.png" 2>/dev/null
      D="$(python3 "$DIR/diff.py" "$DIR/r0.png" "$DIR/tmp.png" 300 1900 2>/dev/null)"
      BOX="$(echo "$D" | sed -n 's/.*box=\([^ ]*\).*/\1/p')"
      NOW=$(( $(date +%s) - T1 ))
      if [ -n "$BOX" ] && [ "$BOX" != "NONE" ]; then
        BY="$(echo "$BOX" | cut -d, -f2)"; Y2="$(echo "$BOX" | cut -d, -f4)"; BH=$(( Y2 - BY ))
        if [ "$BH" -le 200 ]; then
          if [ "$PREVY" -ge 0 ] && [ $((BY-PREVY)) -gt 60 ]; then N=$((N+1)); say "  RT=${NOW}s moved from_y=${PREVY} to_y=${BY} h=${BH} $D"; fi
          PREVY="$BY"
        else
          say "  RT=${NOW}s big_change h=${BH} $D"; cp "$DIR/tmp.png" "$DIR/r0.png"; PREVY=-1
        fi
      fi
      sleep 1
    done
    say "  repeat_moves=${N}"
    say "== 7ج) قفل/فتح =="
    adb_ shell input keyevent KEYCODE_POWER >/dev/null 2>&1; sleep 8
    adb_ shell input keyevent KEYCODE_POWER >/dev/null 2>&1; sleep 3
    adb_ shell wm dismiss-keyguard >/dev/null 2>&1; sleep 4
    dumpx lock1 6
    say "  after_unlock_labels=$(alllabels "$DIR/lock1.xml" | cut -c1-400)"
    say "  after_unlock_ms_state=$(mstate)"
    shot after_unlock
  fi
else
  say "  repeat_control=NOT_FOUND (شجرة + دوسة مطوّلة)"
fi
say "== 8) سرعة التلاوة أثناء التشغيل =="
adb_ shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 3
dumpx sp0 4
SPNAV="$(python3 "$DIR/uix.py" nav "$DIR/sp0.xml" "الإعدادات" 2100)"
say "  settings_nav_playing_xy=${SPNAV}"
if tap_verified "$SPNAV" sp is_settings; then
  say "  speed_row_playing=$(attr "$DIR/sp_ok.xml" "سرعة التلاوة")"
  say "  toggle_ayah_playing=$(attr "$DIR/sp_ok.xml" "تشغيل آية آية")"
  shot settings_playing
else
  say "  settings_playing=NOT_OPEN"
fi
say "  ms_state_after_settings=$(mstate)"
restore
say "== نهاية ${VLABEL} =="
