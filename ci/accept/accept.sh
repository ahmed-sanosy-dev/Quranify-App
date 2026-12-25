#!/usr/bin/env bash
# رن قصير موجّه: التكرار في صفحة القراءة — على SHA مثبّت
set +e
if [ -f ci/accept/WALK ]; then
  export APK_PATH=ci/accept/mk/mk113.apk
  export EXPECT_SHA=9f1d8a0e798e83985a06963d51b1ea54a159cd82ecf537661b2cd87a6060e8e9
  export EXPECT_BYTES=16386772
  export EVIDENCE="${EVIDENCE:-artifacts}"
  # اسم الفرع من بيانات التطبيق التجريبية نفسها. من غيرها `firstrow` كان
  # بيدوس على زرار «رجوع» (أول عنصر قابل للدوس فوق المحتوى) فالتجربة كلها
  # رجعت للشاشة الأولى — اتشاف في الرن 51577281503.
  export BRANCH_MATCH="مدينة نصر"
  exec timeout 900 bash ci/accept/mk/mk12.sh
fi
if [ -f ci/accept/SURF ]; then
  export EVIDENCE="${EVIDENCE:-artifacts}"
  exec timeout 1500 bash ci/accept/surf11.sh
fi
if [ -f ci/accept/PERSIST ]; then exec bash ci/accept/persist.sh; fi
if [ -f ci/accept/UPGRADE ]; then exec bash ci/accept/upgrade.sh; fi

APP=com.tarteel.app
APK="${APK_PATH:-}"
[ -n "$APK" ] && [ -f "$APK" ] || APK="$(find . -name 'app-x86_64-release.apk' 2>/dev/null | head -1)"
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
APK_SHA="$(find . -name 'app_sha.txt' 2>/dev/null | head -1 | xargs cat 2>/dev/null | tr -d '\r\n')"
HARNESS_SHA="$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
say "== اختبار القبول: المشغّل المشترك على a423427 =="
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
# الجهاز لازم يكون خلص إقلاع قبل أي am start — الرن #4 و#6 فشلوا هنا
# (launch_focus فضل nexuslauncher وكل النودز فاضية).
wait_boot() {
  local i=0
  while [ $i -lt 60 ]; do
    b="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"
    [ "$b" = "1" ] && { say "  boot_completed_after=${i}0s"; return 0; }
    sleep 10; i=$((i+1))
  done
  say "  boot_completed=TIMEOUT"
  return 1
}
start_app() {
  local k=0 f
  adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
  adb shell wm dismiss-keyguard >/dev/null 2>&1
  say "  resolve_activity=$(adb shell cmd package resolve-activity --brief $APP 2>&1 | tail -1 | tr -d '\r' | cut -c1-90)"
  while [ $k -lt 5 ]; do
    adb shell am start -W -n "$APP/com.tarteel.app.MainActivity" > "$DIR/amstart_$k.txt" 2>&1
    say "  amstart_${k}=$(tr '\n' ' ' < "$DIR/amstart_$k.txt" | cut -c1-140)"
    sleep 4
    f="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
    case "$f" in *"$APP"*) [ $k -gt 0 ] && say "  start_app_attempts=$((k+1))"; return 0 ;; esac
    case "$f" in *permissioncontroller*) [ $k -gt 0 ] && say "  start_app_attempts=$((k+1))"; return 0 ;; esac
    sleep 3; k=$((k+1))
  done
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > "$DIR/monkey.txt" 2>&1
  say "  monkey=$(tr '\n' ' ' < "$DIR/monkey.txt" | cut -c1-140)"
  sleep 5
  f="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
  case "$f" in *"$APP"*) say "  start_app=OK_AFTER_MONKEY"; return 0 ;; esac
  say "  start_app=FAILED focus=$(echo "$f" | cut -c1-70)"
  say "  launch_log=$(adb logcat -d 2>/dev/null | grep -iE "tarteel|ActivityManager.*tarteel" | tail -5 | tr '\n' '|' | cut -c1-200)"
  return 1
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
bands_report() { # bands_report <png> <tag>
  python3 - "$1" <<'PYEOF'
import sys, collections
from PIL import Image
im = Image.open(sys.argv[1]).convert('RGB')
W, H = im.size
px = im.load()
bg = collections.Counter(im.getdata()).most_common(1)[0][0]
out = []
void = 0; run = 0
for y in range(0, H, 100):
    n = t = 0
    for yy in range(y, min(y+100, H), 2):
        for x in range(0, W, 2):
            t += 1
            c = px[x, yy]
            if sum(abs(a-b) for a, b in zip(c, bg)) > 40: n += 1
    pct = 100.0*n/max(t,1)
    out.append('%d:%.2f' % (y, pct))
    if pct < 0.2:
        run += 1
        if run == 3: void += 1
    else:
        run = 0
print('bg=#%02X%02X%02X void_blocks=%d %s' % (bg[0], bg[1], bg[2], void, ' '.join(out)))
PYEOF
}

# عتبة الفراغ: ٣ شرائط متتالية تحت ٠٫٢٪ = فراغ حقيقي.
# السبب: مسافة السطر بين آيتين بتطلع ٠٫٧٨–٠٫٩٣٪ (بكسلات صاعدة/هابطة بسيطة)،
# فالفراغ الحقيقي لازم يبقى أقل من كده بكتير — ٠٫٠٠٪ مش ٠٫٨٪.
# العتبة اللي من غير سبب بتتغيّر بعد شهر.
tree_vs_pixels() { # tree_vs_pixels <xml> <png>
  python3 - "$1" "$2" <<'PYEOF'
import sys, re, collections
from PIL import Image
xml, png = sys.argv[1], sys.argv[2]
try:
    s = open(xml, encoding='utf-8', errors='ignore').read()
except Exception:
    print('TREE=NONE'); sys.exit(0)
im = Image.open(png).convert('RGB')
W, H = im.size
sx, sy = W/1080.0, H/2400.0
bg = collections.Counter(im.getdata()).most_common(1)[0][0]
nodes = []
for m in re.finditer(r'(?:text|content-desc)="([^"]+)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', s):
    t = m.group(1).strip().split('&#10;')[0]
    if not t: continue
    x0, y0, x1, y1 = (int(m.group(i)) for i in (2,3,4,5))
    x0, x1 = int(x0*sx), int(x1*sx); y0, y1 = int(y0*sy), int(y1*sy)
    if x1-x0 < 2 or y1-y0 < 2: continue
    n = tot = 0
    for y in range(y0, y1, 2):
        for x in range(x0, x1, 2):
            tot += 1
            c = im.getpixel((x, y))
            if sum(abs(a-b) for a,b in zip(c, bg)) > 40: n += 1
    nodes.append((t, 100.0*n/max(tot,1), (x0,y0,x1,y1)))
inv = [x for x in nodes if x[1] < 1.0]
print('texts=%d invisible=%d%s' % (len(nodes), len(inv),
      ('  ' + ' | '.join('%s:%.1f%%' % (t[:18], r) for t, r, b in inv[:6])) if inv else ''))
PYEOF
}
adb wait-for-device
wait_boot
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
# ---------- (أ) التشغيل من القشرة
start_app
sleep 3
# قبل أي قياس: التطبيق وقع ولا لسه بيقلع؟ «مفيش فوكس» و«وقع» بيبانوا زي بعض.
adb logcat -d -b crash > "$DIR/crash.txt" 2>/dev/null
adb logcat -d > "$DIR/logcat_boot.txt" 2>/dev/null
say "  crash_fatal=$(grep -cE 'FATAL EXCEPTION|AndroidRuntime' "$DIR/crash.txt" 2>/dev/null)"
say "  logcat_tarteel_errors=$(grep -iE 'FATAL|AndroidRuntime|com\.tarteel.*(Exception|Error)' "$DIR/logcat_boot.txt" 2>/dev/null | wc -l)"
say "  crash_head:"
grep -A6 -m2 "FATAL EXCEPTION" "$DIR/crash.txt" 2>/dev/null | head -14 | while IFS= read -r l; do say "    $l"; done
dump shell0 >/dev/null 2>&1
say "  shell_nav_nodes=$(ui all "$DIR/shell0.xml" 2>/dev/null | grep -cE "المواقيت|المصحف|القبلة|الإعدادات")"
NAVXY="$(python3 - "$DIR/shell0.xml" <<'PYEOF'
import sys, re
s=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
for m in re.finditer(r'(?:text|content-desc)="([^"]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', s):
    if m.group(1).strip()=='المصحف':
        x0,y0,x1,y1=(int(m.group(i)) for i in (2,3,4,5))
        if y0>2100:
            print((x0+x1)//2,(y0+y1)//2); break
else:
    print('NONE')
PYEOF
)"
say "  shell_nav_mushaf_xy=$NAVXY"
if [ "$NAVXY" != "NONE" ]; then set -- $NAVXY; adb shell input tap "$1" "$2" >/dev/null 2>&1; fi
say "  shell_mushaf_tab=$NAVXY"
sleep 5
dump shellplayer >/dev/null 2>&1
shot shell_player
say "  shell_play_texts:"
ui all "$DIR/shellplayer.xml" 2>/dev/null | grep -E "تشغيل|سورة|آية|الفاتحة" | head -8 | while IFS= read -r l; do say "    $l"; done
say "  shell_play_tap=$(tap_ui shellplayer "تشغيل" contains top)"
sleep 8
adb shell dumpsys audio > "$DIR/audio_shell_play.txt" 2>/dev/null
say "  shell_audio_started=$(grep -F 'AudioPlaybackConfiguration' "$DIR/audio_shell_play.txt" 2>/dev/null | grep -cE 'state:started')"
# ---------- (ب) نفتح صفحة القراءة والمشغّل شغّال من القشرة
adb shell input tap 315 202 >/dev/null 2>&1
sleep 3
dump surahlist >/dev/null 2>&1
say "  surah_row=$(tap_ui surahlist "الفاتحة" contains top)"
sleep 5
dump pageA >/dev/null 2>&1
shot page_from_shell
say "  pathA_bands=$(bands_report "$DIR/page_from_shell.png")"
say "  pathA_tree=$(tree_vs_pixels "$DIR/pageA.xml" "$DIR/page_from_shell.png")"
say "  pathA_card_nodes=$(ui all "$DIR/pageA.xml" 2>/dev/null | grep -cE "الآية|مشاري|إيقاف التلاوة")"
say "  pathA_card_texts:"
ui all "$DIR/pageA.xml" 2>/dev/null | grep -E "الآية|مشاري|إيقاف التلاوة|تكرار" | head -8 | while IFS= read -r l; do say "    $l"; done
say "  pathA_nav_nodes=$(ui all "$DIR/pageA.xml" 2>/dev/null | grep -cE "المواقيت|القبلة|الإعدادات")"
say "  pathA_nav_tap=$(tap_ui pageA "المواقيت" contains top)"
sleep 4
dump afternav >/dev/null 2>&1
shot after_nav_tap
say "  pathA_left_page=$(ui all "$DIR/afternav.xml" 2>/dev/null | grep -cE "الفجر|الظهر|العصر|المغرب|العشاء")"
say "  pathA_afternav_bands=$(bands_report "$DIR/after_nav_tap.png")"
# ---------- (ج) التشغيل من جوّه الصفحة
adb shell input tap 315 202 >/dev/null 2>&1
sleep 3
dump surahlist2 >/dev/null 2>&1
say "  surah_row2=$(tap_ui surahlist2 "الفاتحة" contains top)"
sleep 4
adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 2
dump pageB0 >/dev/null 2>&1
say "  pageB0_sheet=$(ui all "$DIR/pageB0.xml" 2>/dev/null | grep -c "إغلاق")"
say "  verse_tap=$(tap_ui pageB0 "بِسْمِ" contains top)"
sleep 2
dump sheet >/dev/null 2>&1
say "  sheet_play=$(tap_ui sheet "تشغيل الآية" contains top)"
sleep 6
dump pageB >/dev/null 2>&1
shot page_from_page
say "  pathB_bands=$(bands_report "$DIR/page_from_page.png")"
say "  pathB_tree=$(tree_vs_pixels "$DIR/pageB.xml" "$DIR/page_from_page.png")"
say "  pathB_card_nodes=$(ui all "$DIR/pageB.xml" 2>/dev/null | grep -cE "الآية|مشاري|إيقاف التلاوة")"
say "  pathB_nav_nodes=$(ui all "$DIR/pageB.xml" 2>/dev/null | grep -cE "المواقيت|القبلة|الإعدادات")"
# آخر سطر نص مقابل أعلى الشريط
python3 - "$DIR/pageB.xml" <<'PYEOF'
import sys, re
s=open(sys.argv[1],encoding='utf-8',errors='ignore').read()
def nodes(pat):
    out=[]
    for m in re.finditer(r'text="([^"]+)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', s):
        out.append((m.group(1).strip(), int(m.group(2)),int(m.group(3)),int(m.group(4)),int(m.group(5))))
    return out
nav=[n for n in nodes('') if n[0] in ('المواقيت','المصحف','القبلة','الإعدادات')]
text=[n for n in nodes('') if n[0] and n[0] not in ('المواقيت','المصحف','القبلة','الإعدادات')]
if nav and text:
    navtop=min(n[2] for n in nav)
    last=max(text, key=lambda n: n[4])
    gap=navtop-last[4]
    print('last_text=%r ends_y=%d nav_top=%d gap_px=%d gap_dp=%.2f' % (last[0][:20], last[4], navtop, gap, gap/2.625))
else:
    print('gap=NOT_MEASURED nav=%d texts=%d' % (len(nav), len(text)))
PYEOF

# ---------- (د) شاشات من الإعدادات: بتبان من نفس التطبيق؟
for pair in "الأذكار:azkar" "التسبيح:tasbih" "التنزيلات:downloads"; do
  label="${pair%%:*}"; tag="${pair##*:}"
  start_app >/dev/null 2>&1
  sleep 4
  tab_settings >/dev/null 2>&1
  sleep 2
  if scroll_find "$label" 20 contains; then
    dump "set_$tag" >/dev/null 2>&1
    xy="$(tap_ui "set_$tag" "$label" contains top)"
    say "  open_${tag}=$xy"
    sleep 4
    dump "scr_$tag" >/dev/null 2>&1
    shot "screen_$tag"
    say "  bands_${tag}=$(bands_report "$DIR/screen_$tag.png")"
    say "  tree_${tag}=$(tree_vs_pixels "$DIR/scr_$tag.xml" "$DIR/screen_$tag.png")"
    say "  texts_${tag}:"
    ui all "$DIR/scr_$tag.xml" 2>/dev/null | head -8 | while IFS= read -r l; do say "    $l"; done
    adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
    sleep 2
  else
    say "  open_${tag}=NOT_FOUND_IN_SETTINGS"
  fi
done

say "== نهاية القبول =="
