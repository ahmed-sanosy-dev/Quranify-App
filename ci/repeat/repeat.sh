#!/usr/bin/env bash
# رن قصير موجّه: التكرار في صفحة القراءة — على SHA مثبّت
set +e
APP=com.tarteel.app
APK="${APK_PATH:-}"
[ -n "$APK" ] && [ -f "$APK" ] || APK="$(find . -name 'app-x86_64-release.apk' 2>/dev/null | head -1)"
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
APK_SHA="$(find . -name 'app_sha.txt' 2>/dev/null | head -1 | xargs cat 2>/dev/null | tr -d '\r\n')"
HARNESS_SHA="$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
say "== التكرار على ff39955 =="
say "  apk_sha=${APK_SHA:-UNKNOWN}"
say "  harness_sha=${HARNESS_SHA:-UNKNOWN}"
say "  apk_path=${APK:-NONE}"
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
                        clickable=a.get("clickable") == "true",
                        checkable=a.get("checkable") == "true"))
    return out
cmd, path = sys.argv[1], sys.argv[2]
ns = nodes(path)
def hits(needle, match):
    r = [n for n in ns if n["box"] and (any(v == needle for v in (n["desc"], n["text"])) if match == "exact"
                                        else any(needle in v for v in (n["desc"], n["text"])))]
    r.sort(key=lambda n: n["box"][1]); return r
if cmd == "has":
    print("YES" if hits(sys.argv[3], sys.argv[4] if len(sys.argv) > 4 else "contains") else "NO")
elif cmd == "tap":
    h = hits(sys.argv[3], sys.argv[4] if len(sys.argv) > 4 else "contains")
    if not h: print("NONE")
    else:
        b = (h[-1] if (len(sys.argv) > 5 and sys.argv[5] == "bottom") else h[0])["box"]
        print("%d %d" % ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2))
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
elif cmd == "tapcheck":
    needle = sys.argv[3]
    tiles = hits(needle, "contains")
    if not tiles:
        print("NONE")
        sys.exit(1)
    t = tiles[0]["box"]
    for n in ns:
        if n["box"] and n.get("checkable"):
            b = n["box"]
            if b[1] >= t[1] and b[3] <= t[3]:
                print("%d %d" % ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2))
                sys.exit(0)
    print("NONE")
    sys.exit(1)
elif cmd == "bounds":
    h = hits(sys.argv[3], sys.argv[4] if len(sys.argv) > 4 else "contains")
    print(h[0]["box"] if h else "NONE")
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
tap_ui() {
  local xy
  xy="$(python3 "$UX" tap "$DIR/$1.xml" "$2" "${3:-contains}" "${4:-top}" 2>/dev/null)"
  if [ -n "$xy" ] && [ "$xy" != "NONE" ]; then set -- $xy; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; else echo NONE; fi
}
start_app() {
  adb shell am start -W -n "$APP/com.tarteel.app.MainActivity" >/dev/null 2>&1
  sleep 4
}
# موضع العلامة: مركز ثقل البكسلات المشبعة في منطقة الآيات
MARK="$DIR/mark.py"
cat > "$MARK" <<'PYEOF'
import sys, collections
from PIL import Image
im = Image.open(sys.argv[1]).convert('RGB')
W, H = im.size
cnt = collections.Counter(im.getdata())
bg = cnt.most_common(1)[0][0]
pts = []
for c, n in cnt.most_common(400):
    if n < 200: continue
    if sum(abs(a - b) for a, b in zip(c, bg)) < 100: continue
    if max(c) - min(c) < 45: continue
    for y in range(0, H, 3):
        for x in range(0, W, 3):
            if im.getpixel((x, y)) == c:
                pts.append(y)
                break
if not pts:
    print('mark=NONE'); sys.exit(0)
pts.sort()
print('mark_y_min=%d mark_y_max=%d mark_y_centre=%d px=%d' % (pts[0], pts[-1], pts[len(pts)//2], len(pts)))
PYEOF
adb wait-for-device
python3 -m pip install --user --quiet pillow 2>/dev/null || pip3 install --user --quiet pillow 2>/dev/null; python3 -c "import PIL; print('  pillow=', PIL.__version__)"
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
say "  install=$(adb install -r "$APK" 2>&1 | tail -1)"
start_app
say "  launch_focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-90)"
# أول تشغيل بيسأل عن إذن الإشعارات — لازم يتقفل قبل أي ضغطة
dump perm >/dev/null 2>&1
say "  perm_dialog_allow=$(tap_ui perm "Allow" exact top)"
sleep 2
dump perm2 >/dev/null 2>&1
say "  after_perm_focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-80)"
say "  after_perm_allow_still=$(ui all "$DIR/perm2.xml" 2>/dev/null | grep -c "Allow")"
start_app
sleep 3
# ١) صفحة السورة من أيقونة المصحف في الشريط العلوي
adb shell input tap 315 202 >/dev/null 2>&1
sleep 3
dump surahlist >/dev/null 2>&1
say "  surah_row=$(tap_ui surahlist "الفاتحة" contains top)"
sleep 4
dump versepage >/dev/null 2>&1
say "  verse_nodes=$(ui all "$DIR/versepage.xml" 2>/dev/null | grep -cE "بِسْمِ|الْحَمْدُ|ٱلرَّحْمَٰن")"
# ٢) تشغيل آية-آية من زرار الـAppBar (المسار اللي اشتغل في رن القراءة)
adb shell input tap 441 202 >/dev/null 2>&1
sleep 6
dump playeraa >/dev/null 2>&1
say "  playeraa_stop=$(ui all "$DIR/playeraa.xml" 2>/dev/null | grep -c "إيقاف التشغيل")"
say "  playeraa_repeat=$(ui all "$DIR/playeraa.xml" 2>/dev/null | grep -c "تكرار")"
if [ "$(ui all "$DIR/playeraa.xml" 2>/dev/null | grep -c "إيقاف التشغيل")" = "0" ]; then
  say "  playeraa_fallback=verse_sheet"
  say "  verse_tap=$(tap_ui versepage "بِسْمِ" contains top)"
  sleep 2
  dump sheet >/dev/null 2>&1
  say "  sheet_play=$(tap_ui sheet "تشغيل الآية" contains top)"
  sleep 6
fi
dump player >/dev/null 2>&1
shot player_open
say "  player_texts:"
ui all "$DIR/player.xml" 2>/dev/null | grep -E "تكرار|تكرار|آية|من|تشغيل|إيقاف|تالي|سابق" | head -12 | while IFS= read -r l; do say "    $l"; done
say "  repeat_nodes=$(ui all "$DIR/player.xml" 2>/dev/null | grep -c "تكرار")"
# ٣) دوك التكرار: نضغط «تكرار»
say "  repeat_tap=$(tap_ui player "تكرار" contains top)"
sleep 2
dump repeatmenu >/dev/null 2>&1
shot repeat_menu
say "  repeat_menu_texts:"
ui all "$DIR/repeatmenu.xml" 2>/dev/null | grep -E "^.*(١|٢|٣|٥|١٠|تكرار|بلا|إلغاء).*" | head -12 | while IFS= read -r l; do say "    $l"; done
say "  pick3=$(tap_ui repeatmenu "٣" exact top)"
sleep 2
dump repeat_on >/dev/null 2>&1
shot repeat_on
say "  repeat_on_texts:"
ui all "$DIR/repeat_on.xml" 2>/dev/null | grep -E "تكرار|٣|آية|من" | head -12 | while IFS= read -r l; do say "    $l"; done
# ٤) العلامة بتتنقل؟ ٣ إطارات
for i in 1 2 3; do
  shot "mark_$i"
  say "  marker_$i=$(python3 "$MARK" "$DIR/mark_$i.png" 2>/dev/null)"
  sleep 12
done
say "== نهاية التكرار =="
