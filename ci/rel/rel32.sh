#!/usr/bin/env bash
# v32 = نفس rel31 بس بعد عيب رابع: rel31 قاس ودايلوج ANR (Pixel Launcher isn't responding + Close app/Wait)
#  كان فوق الشاشة. الحل: hide_error_dialogs=1 قبل التشغيل + إغلاق أي ANR بـWait وإعادة am start.
#  (v31 = نفس rel30 بس بعد عيب تالت: الـonboarding overlay («ثلاث إيماءات على هذه الشاشة» + «فهمت»)
#  كان فوق الشاشة، فالبانرات طلعت banner_count=0 ودوسة تبويب المواقيت اتمسكت.
#  وكمان زرار البانر في التصميم الجديد «افتح الإعدادات» مش «اسمح»، فالبحث اتوسّع.
#  (rel30 = نفس rel29 بس بعد تصحيح عيبين في الهارنس (rel29 طلّع صفر قياس):
#  (١) Pillow مش متسطّب في السكربت → contrast=NO_PIL وswitches=NO_PIL. اتضاف pip install.
#  (٢) دايلوج إذن الإشعارات بالإنجليزي (Allow / Don't allow) والفحص كان بيدوّر على «السماح» بس،
#      فدايلوج النظام قعد على الشاشة وكل الدمبات طلعت منه. بقى يتعرف بالإنجليزي والعربي ويتقفل بـBACK.
#  تأكيد التغييرات الأربعة في test29 بس (مش إعادة rel27/rel28):
#  (١) البانرات على أول تشغيل: كام واحد ظاهر، وأنهي واحد (من الشجرة، مش من العين).
#  (٢) تباين البانر محسوب جوه الرن من اللقطة: مود الخلفية + مود لون النص + نسبة WCAG.
#  (٣) التغطية: bbox الكارت مقابل bbox صفوف السور → كام بكسل متغطي.
#  (٤) مسار المفتاح في المواقيت: bbox المفتاح + لون المسار ولون المقبض من اللقطة.
#  البوابة: sha256 + bytes + versionCode بالتطابق التام. أي رقم مش مقاس يتقال «مش مقاس».
set +e
APP=com.tarteel.app
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
APK="${APK_PATH:-apk/app-x86_64-release.apk}"
HARNESS_SHA="$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
VLABEL="v32"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
adb_() { timeout 25 adb "$@"; }
hard() { if [ "$SECONDS" -gt "${HARD_LIMIT:-1800}" ]; then say "  HARD_STOP=elapsed_${SECONDS}s"; restore; exit 0; fi; }
restore() { adb_ shell settings put global hide_error_dialogs 0 >/dev/null 2>&1; say "  hide_error_dialogs_restored=$(adb_ shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"; }
shot() { timeout 40 adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png md5=$(md5sum "$DIR/$1.png" 2>/dev/null | cut -c1-8)"; }
tapxy() { set -- $1; adb_ shell input tap "$1" "$2" >/dev/null 2>&1; }

say "== ${VLABEL}: تأكيد التغييرات الأربعة على test29 =="
say "  harness_sha=${HARNESS_SHA:-UNKNOWN}"
if [ -n "${APK:-}" ] && [ -f "$APK" ]; then
  say "  apk_file_sha256=$(sha256sum "$APK" | cut -d' ' -f1)"
  say "  apk_file_bytes=$(stat -c%s "$APK")"
fi
if [ -n "${EXPECT_SHA:-}" ]; then
  GOT_SHA="$(sha256sum "$APK" 2>/dev/null | cut -d' ' -f1)"
  say "  apk_sha_gate=$( [ "$GOT_SHA" = "$EXPECT_SHA" ] && echo MATCH || echo MISMATCH ) expected=${EXPECT_SHA}"
  [ "$GOT_SHA" = "$EXPECT_SHA" ] || { say "  RESULT=BLOCKED wrong_sha got=${GOT_SHA:-NONE}"; restore; exit 0; }
fi
if [ -n "${EXPECT_BYTES:-}" ]; then
  GOT_B="$(stat -c%s "$APK" 2>/dev/null)"
  say "  apk_bytes_gate=$( [ "$GOT_B" = "$EXPECT_BYTES" ] && echo MATCH || echo MISMATCH ) expected=${EXPECT_BYTES}"
  [ "$GOT_B" = "$EXPECT_BYTES" ] || { say "  RESULT=BLOCKED wrong_bytes got=${GOT_B:-NONE}"; restore; exit 0; }
fi

python3 -m pip install --quiet pillow >/dev/null 2>&1 || pip install --quiet pillow >/dev/null 2>&1
say "  pillow=$(python3 -c 'import PIL;print(PIL.__version__)' 2>/dev/null || echo MISSING)"
cat > "$DIR/uix.py" <<'PYEOF'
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
        out.append(dict(desc=desc, text=a.get("text") or "", cls=a.get("class") or "",
                        box=tuple(int(x) for x in m.groups()) if m else None,
                        clickable=a.get("clickable") == "true",
                        checked=a.get("checked") == "true"))
    return out
cmd, path = sys.argv[1], sys.argv[2]
ns = nodes(path)
def labels(n): return [v for v in (n["desc"], n["text"]) if v]
def ctr(b): return "%d %d" % ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2)
def hits(needle):
    return [n for n in ns if n["box"] and any(needle in v for v in labels(n))]
if cmd == "count":
    print(len(hits(sys.argv[3])))
elif cmd == "has":
    print("YES" if hits(sys.argv[3]) else "NO")
elif cmd == "tap":
    h = hits(sys.argv[3])
    print(ctr(h[0]["box"]) if h else "NONE")
elif cmd == "nav":
    needle, ymin = sys.argv[3], int(sys.argv[4])
    h = [n for n in ns if n["box"] and n["box"][1] >= ymin and any(v.strip() == needle for v in labels(n))]
    h.sort(key=lambda n: n["box"][1])
    print(ctr(h[0]["box"]) if h else "NONE")
elif cmd == "all":
    for n in ns:
        v = (n["desc"] or n["text"] or "").strip()
        if v: print("%s | %s | %s" % (n["box"], v[:150].replace("\n", "/"), n["cls"].split(".")[-1]))
PYEOF
ui() { python3 "$DIR/uix.py" "$@"; }
say "  uix_selfcheck=$(python3 -c 'import py_compile,sys;py_compile.compile(sys.argv[1],doraise=True);print("OK")' "$DIR/uix.py" 2>/dev/null || echo FAIL)"

dumpx() {
  local name="$1" tries="${2:-5}" k=0 sz path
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
        say "  dump_$name=ok try=$k bytes=$sz"
        return 0
      fi
    done
    sleep 3
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$name.xml"
  say "  dump_$name=FAIL tries=$tries"
  return 1
}

cat > "$DIR/contrast.py" <<'PYEOF'
import sys, re, math
from collections import Counter
try:
    from PIL import Image
except Exception:
    print("contrast=NO_PIL"); sys.exit(0)
xml, png = sys.argv[1], sys.argv[2]
def lin(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
def L(r, g, b): return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
def ratio(c1, c2):
    a, b = L(*c1), L(*c2)
    hi, lo = (a, b) if a > b else (b, a)
    return (hi + 0.05) / (lo + 0.05)
t = open(xml, encoding="utf-8", errors="replace").read()
nodes = []
for tag in re.findall(r"<node\b[^>]*>", t):
    a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
    lab = ((a.get("text") or "") + " " + (a.get("content-desc") or "")).strip().replace("\n", "/")
    if m: nodes.append((tuple(int(x) for x in m.groups()), lab, a.get("class") or ""))
im = Image.open(png).convert("RGB"); px = im.load(); W, H = im.size
def measure(box, label, thr=100):
    x0, y0, x1, y1 = box
    x0 = max(0, x0); y0 = max(0, y0); x1 = min(W, x1); y1 = min(H, y1)
    reg = [(x, y) for y in range(y0, y1) for x in range(x0, x1)]
    if not reg:
        print("%s=NOREGION" % label); return
    bg = Counter(px[x, y] for x, y in reg).most_common(1)[0][0]
    tp = [(x, y) for x, y in reg if math.dist(px[x, y], bg) > thr]
    if not tp:
        print("%s=NO_TEXT bg=#%02X%02X%02X" % (label, bg[0], bg[1], bg[2])); return
    tm = Counter(px[x, y] for x, y in tp).most_common(1)[0]
    print("%s bg=#%02X%02X%02X text=#%02X%02X%02X textpx=%d/%d ratio=%.2f:1"
          % (label, bg[0], bg[1], bg[2], tm[0][0], tm[0][1], tm[0][2], tm[1], len(tp), ratio(tm[0], bg)))
KW = ("هيرنّ", "إشعارات", "الإشعارات")
cards = []
for b, lab, cls in nodes:
    if not lab: continue
    if any(k in lab for k in KW) and (b[3] - b[1]) >= 120 and (b[2] - b[0]) >= 600:
        cards.append((b, lab))
print("banner_count=%d" % len(cards))
for i, (b, lab) in enumerate(cards, 1):
    print("banner_%d bbox=[%d,%d][%d,%d] h=%d text=%s" % (i, b[0], b[1], b[2], b[3], b[3] - b[1], lab[:70]))
    measure((b[0], b[1], b[2], b[1] + max(60, (b[3] - b[1]) // 2)), "banner_%d_title" % i)
buttons = [(b, lab) for b, lab, cls in nodes if ("اسمح" in lab or "افتح" in lab)]
print("button_count=%d" % len(buttons))
for i, (b, lab) in enumerate(buttons, 1):
    print("button_%d bbox=[%d,%d][%d,%d] text=%s" % (i, b[0], b[1], b[2], b[3], lab[:60]))
    measure(b, "button_%d" % i)
rows = [(b, lab) for b, lab, cls in nodes if "آية" in lab]
if rows and cards:
    for i, (rb, rl) in enumerate(rows[:4]):
        best = None
        for b, lab in cards:
            ov = max(0, min(b[3], rb[3]) - max(b[1], rb[1]))
            if best is None or ov > best[0]: best = (ov, lab)
        h = max(1, rb[3] - rb[1])
        print("row=%s bbox=[%d,%d][%d,%d] covered_px=%d of %d = %d%%" % (rl[:20], rb[0], rb[1], rb[2], rb[3], best[0], h, round(100.0 * best[0] / h)))
else:
    print("rows=NONE")
PYEOF

cat > "$DIR/crop.py" <<'PYEOF'
import sys
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
x0, y0, x1, y1, scale = [int(v) for v in sys.argv[3:8]]
im = Image.open(src).convert("RGB").crop((x0, y0, x1, y1))
im = im.resize((im.width * scale, im.height * scale), Image.LANCZOS)
im.save(out)
print("crop=%s %dx%d" % (out, im.width, im.height))
PYEOF

cat > "$DIR/switches.py" <<'PYEOF'
import sys, re
from collections import Counter
try:
    from PIL import Image
except Exception:
    print("switches=NO_PIL"); sys.exit(0)
xml, png = sys.argv[1], sys.argv[2]
t = open(xml, encoding="utf-8", errors="replace").read()
im = Image.open(png).convert("RGB"); px = im.load(); W, H = im.size
ns = []
for tag in re.findall(r"<node\b[^>]*>", t):
    a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
    lab = ((a.get("text") or "") + " " + (a.get("content-desc") or "")).strip().replace("\n", "/")
    if m: ns.append((tuple(int(x) for x in m.groups()), lab, a.get("class") or "",
                     a.get("checkable"), a.get("checked")))
sw = [n for n in ns if "Switch" in n[2] or n[3] == "true"]
mode = "switch_or_checkable"
if not sw:
    mode = "fallback_row_edge"
    # مسح عام لصفوف المحتوى (المفاتيح في Flutter مش بتتعرض كـSwitch): صفوف بعرض الشاشة ولها نص.
    sw = [n for n in ns if n[1] and (n[0][2] - n[0][0]) >= 600 and 200 <= n[0][1] <= 2100
          and 60 <= (n[0][3] - n[0][1]) <= 260]
print("switch_mode=%s found=%d" % (mode, len(sw)))
for b, lab, cls, chkable, chk in sw[:10]:
    x0, y0, x1, y1 = b
    midy = (y0 + y1) // 2
    strip = [px[x, y] for y in range(max(0, midy - 10), min(H, midy + 10)) for x in range(max(0, x1 - 150), min(W, x1))]
    top = Counter(strip).most_common(3)
    print("row=%s checked=%s bounds=[%d,%d][%d,%d] edge=%s" % (
        lab[:40] or "-", chk, x0, y0, x1, y1,
        " ".join("#%02X%02X%02X:%d" % (c[0][0], c[0][1], c[0][2], c[1]) for c in top)))
if not sw: print("switches=NONE")
PYEOF

adb_ shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
say "  hide_error_dialogs_set=$(adb_ shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"
say "== 1) التنصيب والبوابة =="
[ -n "${APK:-}" ] && [ -f "$APK" ] && { timeout 240 adb install -r "$APK" > "$DIR/install.txt" 2>&1; say "  install=$(tr -d '\r' < "$DIR/install.txt" | tr '\n' ' ' | cut -c1-120)"; }
adb_ shell pm clear $APP > "$DIR/pmclear.txt" 2>&1
say "  pm_clear=$(tr -d '\r' < "$DIR/pmclear.txt" | cut -c1-30)"
VC="$(adb_ shell dumpsys package $APP 2>/dev/null | grep -m1 versionCode | tr -d '\r ' | sed 's/.*versionCode=//;s/[^0-9].*//')"
say "  installed_versionCode=${VC:-NONE} expected=${EXPECT_VC:-ANY}"
if [ -n "${EXPECT_VC:-}" ] && [ "${EXPECT_VC}" != "0" ] && [ "${VC:-0}" != "${EXPECT_VC}" ]; then
  say "  RESULT=BLOCKED wrong_version installed=${VC:-NONE} expected=${EXPECT_VC}"; restore; exit 0
fi
say "  post_notifications=$(adb_ shell dumpsys package $APP 2>/dev/null | tr -d '\r' | grep -A2 -i 'POST_NOTIFICATIONS' | tr '\n' ' ' | cut -c1-200)"
say "  appops_exact_alarm=$(adb_ shell cmd appops get $APP SCHEDULE_EXACT_ALARM 2>/dev/null | tr -d '\r' | tr '\n' ' ')"

say "== 2) أول تشغيل: الرئيسية والبانرات =="
adb_ shell am start -W -n "$APP/com.tarteel.app.MainActivity" > "$DIR/amstart.txt" 2>&1
say "  amstart=$(tr -d '\r' < "$DIR/amstart.txt" | tr '\n' ' ' | cut -c1-140)"
sleep 10
dumpx fl0 5
say "  fl0_labels=$(ui all "$DIR/fl0.xml" | head -20 | tr '\n' ';' | cut -c1-500)"
for d in 1 2 3; do
  DIALOG="$(python3 - "$DIR/fl0.xml" <<'PYD'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
n=0
for tag in re.findall(r'<node\b[^>]*>',t):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"',tag))
    lab=((a.get('text') or '')+' '+(a.get('content-desc') or ''))
    if any(k in lab for k in ('Allow','allow','السماح','سماح')):
        n+=1
print(n)
PYD
)"
  say "  dialog_${d}_permission_nodes=${DIALOG:-0}"
  [ "${DIALOG:-0}" = "0" ] && break
  say "  dialog_${d}_action=BACK (مش بدوس Allow — عشان إذن الإشعارات يفضل مقفول زي أول تشغيل حقيقي)"
  adb_ shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 4
  dumpx fl0 4
done
for a in 1 2; do
  ANR="$(python3 - "$DIR/fl0.xml" <<'PYA'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
hit='NO'
for tag in re.findall(r'<node\b[^>]*>',t):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"',tag))
    lab=((a.get('text') or '')+' '+(a.get('content-desc') or ''))
    if "isn't responding" in lab or 'لا يستجيب' in lab:
        hit='YES'
print(hit)
PYA
)"
  say "  anr_${a}_present=${ANR}"
  [ "$ANR" != "YES" ] && break
  W="$(ui tap "$DIR/fl0.xml" "Wait")"
  say "  anr_${a}_action=Wait@${W}"
  [ "$W" != "NONE" ] && tapxy "$W"
  sleep 3
  adb_ shell am start -n "$APP/com.tarteel.app.MainActivity" >/dev/null 2>&1; sleep 8
  dumpx fl0 4
done

for o in 1 2 3; do
  ONB="$(ui has "$DIR/fl0.xml" "ثلاث إيماءات")"
  say "  onboarding_${o}_present=${ONB}"
  [ "$ONB" != "YES" ] && break
  for LBL in "فهمت" "تم" "تخطي" "التالي"; do
    XY="$(ui tap "$DIR/fl0.xml" "$LBL")"
    if [ "$XY" != "NONE" ]; then say "  onboarding_${o}_tap=${LBL}@${XY}"; tapxy "$XY"; break; fi
  done
  sleep 4
  dumpx fl0 4
done

if [ "$(ui has "$DIR/fl0.xml" "المصحف")" != "YES" ]; then
  say "  home_not_visible=YES retry=am_start"
  adb_ shell am start -W -n "$APP/com.tarteel.app.MainActivity" >/dev/null 2>&1; sleep 8
fi
dumpx fl 5
shot first_launch_home
say "  banner_adhan_present=$(ui has "هيرنّ")"
say "  banner_allow_nodes=$(ui count "اسمح")"
say "  fl_labels=$(ui all "$DIR/fl.xml" | head -26 | tr '\n' ';' | cut -c1-700)"
say "  post_notifications_after_launch=$(adb_ shell dumpsys package $APP 2>/dev/null | tr -d '\r' | grep -A2 -i 'POST_NOTIFICATIONS' | tr '\n' ' ' | cut -c1-200)"
echo "--- قياس البانر ---" >> "$DIR/say.log"
python3 "$DIR/contrast.py" "$DIR/fl.xml" "$DIR/first_launch_home.png" 2>/dev/null | while read -r L; do say "  $L"; done
CARD_BOX="$(python3 - "$DIR/fl.xml" <<'PY'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
for tag in re.findall(r'<node\b[^>]*>',t):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"',tag))
    lab=((a.get('text') or '')+' '+(a.get('content-desc') or ''))
    if 'هيرنّ' in lab:
        m=re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]',a.get('bounds') or '')
        if m: print(' '.join(m.groups())); sys.exit(0)
print('NONE')
PY
)"
say "  card_box=${CARD_BOX}"
if [ "$CARD_BOX" != "NONE" ]; then
  set -- $CARD_BOX
  Y0=$(( $2 - 20 )); [ "$Y0" -lt 0 ] && Y0=0
  say "  $(python3 "$DIR/crop.py" "$DIR/first_launch_home.png" "$DIR/banner_card_2x.png" 0 "$Y0" 1080 $(( $4 + 20 )) 2)"
fi

say "== 3) المواقيت: مسار المفتاح =="
MVX="$(ui nav "$DIR/fl.xml" "المواقيت" 2100)"
say "  mawaqit_tab_xy=${MVX}"
for m in 1 2 3; do
  tapxy "$MVX"; sleep 6
  dumpx mq 5
  if [ "$(ui has "$DIR/mq.xml" "مواقيت")" = "YES" ]; then say "  mawaqit_open_try=${m}"; break; fi
  say "  mawaqit_try${m}=NO"
  MVX="$(ui nav "$DIR/mq.xml" "المواقيت" 2100)"
  sleep 2
done
say "  mawaqit_open=$(ui has "$DIR/mq.xml" "مواقيت")"
shot mawaqit_switches
say "  mq_labels=$(ui all "$DIR/mq.xml" | head -26 | tr '\n' ';' | cut -c1-700)"
python3 "$DIR/switches.py" "$DIR/mq.xml" "$DIR/mawaqit_switches.png" 2>/dev/null | while read -r L; do say "  $L"; done

restore
say "== نهاية ${VLABEL} =="
