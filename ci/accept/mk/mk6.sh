#!/usr/bin/env bash
# mk1 = يمشي على تطبيق com.mkresto (React Native/Hermes) ويصوّر كل خطوة من الجهاز نفسه.
#  مش جزء من شغل ترتيل ومش بيلمسه. مفيش أي بيانات عميل مكتوبة في السكربت:
#  اسم الفرع بيتبعت وقت التشغيل في BRANCH_MATCH (input في الـworkflow).
#  القياس من الصور: adb exec-out screencap -p. مفيش WebView ولا preview.
set +e
APP=com.mkresto
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
APK="${APK_PATH:-apk/app.apk}"
VLABEL="walk1"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
adb_() { timeout 30 adb "$@"; }
hard() { if [ "$SECONDS" -gt "${HARD_LIMIT:-1500}" ]; then say "  HARD_STOP=elapsed_${SECONDS}s"; restore; exit 0; fi; }
restore() {
  adb_ shell settings put global hide_error_dialogs 0 >/dev/null 2>&1
  adb_ shell wm density reset >/dev/null 2>&1
  adb_ shell wm size reset >/dev/null 2>&1
  say "  hide_error_dialogs_restored=$(adb_ shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"
  say "  density_restored=$(adb_ shell wm density 2>/dev/null | tr -d '\r' | tr '\n' ' ')"
}
shot() { timeout 40 adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png md5=$(md5sum "$DIR/$1.png" 2>/dev/null | cut -c1-8) bytes=$(stat -c%s "$DIR/$1.png" 2>/dev/null)"; }
tapxy() { set -- $1; adb_ shell input tap "$1" "$2" >/dev/null 2>&1; }
topactivity() { adb_ shell dumpsys activity activities 2>/dev/null | tr -d '\r' | grep -m1 'topResumedActivity' | cut -c1-140; }

say "== ${VLABEL}: مشي على تطبيق المطعم وتصوير كل خطوة من الجهاز =="
say "  harness_sha=$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
if [ -f "$APK" ]; then
  say "  apk_file_sha256=$(sha256sum "$APK" | cut -d' ' -f1)"
  say "  apk_file_bytes=$(stat -c%s "$APK")"
else
  say "  RESULT=BLOCKED apk_missing path=${APK}"; exit 0
fi
if [ -n "${EXPECT_SHA:-}" ]; then
  GOT="$(sha256sum "$APK" | cut -d' ' -f1)"
  say "  apk_sha_gate=$( [ "$GOT" = "$EXPECT_SHA" ] && echo MATCH || echo MISMATCH ) expected=${EXPECT_SHA}"
  [ "$GOT" = "$EXPECT_SHA" ] || { say "  RESULT=BLOCKED wrong_sha got=${GOT}"; exit 0; }
fi
if [ -n "${EXPECT_BYTES:-}" ]; then
  GOTB="$(stat -c%s "$APK")"
  say "  apk_bytes_gate=$( [ "$GOTB" = "$EXPECT_BYTES" ] && echo MATCH || echo MISMATCH ) expected=${EXPECT_BYTES}"
  [ "$GOTB" = "$EXPECT_BYTES" ] || { say "  RESULT=BLOCKED wrong_bytes got=${GOTB}"; exit 0; }
fi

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
        m = re.match(r"\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\]", a.get("bounds") or "")
        out.append(dict(desc=desc, text=a.get("text") or "", cls=a.get("class") or "",
                        clickable=a.get("clickable") == "true",
                        box=tuple(int(x) for x in m.groups()) if m else None))
    return out
cmd, path = sys.argv[1], sys.argv[2]
ns = nodes(path)
def lab(n): return (n["desc"] or n["text"] or "").strip()
def ctr(b): return "%d %d" % ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2)
def needle_in(n, needle):
    return needle in lab(n)
def hits(needle):
    return [n for n in ns if n["box"] and needle in lab(n)]
if cmd == "has":
    print("YES" if hits(sys.argv[3]) else "NO")
elif cmd == "count":
    print(len(hits(sys.argv[3])))
elif cmd == "tap":
    h = hits(sys.argv[3])
    h.sort(key=lambda n: (n["box"][1], -n["box"][2]))
    print(ctr(h[0]["box"]) if h else "NONE")
elif cmd == "small":
    mx = int(sys.argv[3]) if len(sys.argv) > 3 else 260
    h = [n for n in ns if n["box"] and (n["box"][2]-n["box"][0]) <= mx and lab(n)]
    h.sort(key=lambda n: (n["box"][1], n["box"][0]))
    print(" ; ".join("%s|%s" % (ctr(n["box"]), lab(n)[:22]) for n in h[:25]))
elif cmd == "zone":
    y0, y1 = int(sys.argv[3]), int(sys.argv[4])
    h = [n for n in ns if n["box"] and y0 <= n["box"][1] <= y1 and lab(n)]
    h.sort(key=lambda n: (n["box"][1], n["box"][0]))
    print(" ; ".join("%s|%s" % (ctr(n["box"]), lab(n)[:24]) for n in h[:30]))
elif cmd == "tapnarrow":
    # زرار صغير جوّه الكارت (زي «+») — بنستثني أي عنصر عريض زي الكارت نفسه
    mx = int(sys.argv[4]) if len(sys.argv) > 4 else 260
    h = [n for n in ns if n["box"] and needle_in(n, sys.argv[3]) and (n["box"][2]-n["box"][0]) <= mx]
    h.sort(key=lambda n: (n["box"][1], n["box"][0]))
    print(ctr(h[0]["box"]) if h else "NONE")
elif cmd == "row":
    h = [n for n in ns if n["box"] and lab(n)]
    h.sort(key=lambda n: (n["box"][1] // 40, -n["box"][0]))
    print(" ; ".join("%s@x%d,y%d" % (lab(n)[:26], (n["box"][0]+n["box"][2])//2, n["box"][1]) for n in h[:40]))
elif cmd == "near":
    # أصغر عنصر قابل للدوس جوّه/جنب صندوق فيه نص معيّن
    t = [n for n in ns if n["box"] and sys.argv[3] in lab(n)]
    if not t: print("NONE"); raise SystemExit
    b = t[0]["box"]; pad = int(sys.argv[4]) if len(sys.argv) > 4 else 60
    c = [n for n in ns if n["box"] and n["clickable"] and n["box"][0] >= b[0]-pad and n["box"][2] <= b[2]+pad
         and n["box"][1] >= b[1]-pad and n["box"][3] <= b[3]+pad]
    c.sort(key=lambda n: (n["box"][2]-n["box"][0])*(n["box"][3]-n["box"][1]))
    print(("%d %d" % ((c[0]["box"][0]+c[0]["box"][2])//2, (c[0]["box"][1]+c[0]["box"][3])//2)) if c else "NONE")
elif cmd == "all":
    for n in ns:
        v = lab(n)
        if v: print("%s | %s | %s | clickable=%s" % (n["box"], v[:120].replace("\n", "/"), n["cls"].split(".")[-1], n["clickable"]))
elif cmd == "tabs":
    # ترتيب العناصر القابلة للدوس في آخر ٣٠٠ بكسل من الشاشة: إحداثي x بيكشف اتجاه الواجهة (RTL ولا LTR)
    h = [n for n in ns if n["box"] and n["box"][1] >= 2000 and lab(n)]
    h.sort(key=lambda n: n["box"][0])
    print(" ; ".join("%s@x%d" % (lab(n)[:18], (n["box"][0] + n["box"][2]) // 2) for n in h))
elif cmd == "clip":
    W, H = int(sys.argv[3]), int(sys.argv[4])
    bad = [n for n in ns if n["box"] and (n["box"][0] < 0 or n["box"][1] < 0 or n["box"][2] > W or n["box"][3] > H) and lab(n)]
    print("clipped_nodes=%d" % len(bad))
    for n in bad[:6]:
        print("  clip=%s | %s" % (n["box"], lab(n)[:70].replace("\n", "/")))
elif cmd == "firstrow":
    # أول صف قابل للدوس في منطقة المحتوى (مش شريط سفلي) — للدوس على أي عنصر منيو بدون كتابة اسمه
    ymin, ymax = int(sys.argv[3]), int(sys.argv[4])
    h = [n for n in ns if n["box"] and n["clickable"] and ymin <= n["box"][1] <= ymax and n["box"][3] - n["box"][1] >= 60]
    h.sort(key=lambda n: n["box"][1])
    print(("%s | %s" % (ctr(h[0]["box"]), lab(h[0])[:40])) if h else "NONE")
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
    sleep 2
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$name.xml"
  say "  dump_$name=FAIL tries=$tries"
  return 1
}

# تدوس على نص، وتعيد المحاولة لحد ما النص يظهر (أو tries تخلص)
tap_when() {
  local label="$1" name="$2" tries="${3:-8}" k=0 XY
  while [ $k -lt "$tries" ]; do
    k=$((k+1)); hard
    dumpx "$name" 3 >/dev/null 2>&1
    XY="$(ui tap "$DIR/$name.xml" "$label")"
    if [ "$XY" != "NONE" ]; then
      say "  tap_${name}=\"${label}\"@${XY} try=${k}"
      tapxy "$XY"
      return 0
    fi
    sleep 2
  done
  say "  tap_${name}=NOTFOUND label=\"${label}\" tries=${tries}"
  return 1
}


adb_ shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
say "== mk5: 1.1.2 — فرع ← منيو ← سلة ← شبكة مقطوعة =="
GOT="$(sha256sum "$APK" | cut -d' ' -f1)"
say "  apk_sha_gate=$( [ "$GOT" = "$EXPECT_SHA" ] && echo MATCH || echo MISMATCH ) got=$GOT"
[ "$GOT" = "$EXPECT_SHA" ] || { say "  RESULT=BLOCKED wrong_sha"; exit 0; }

say "  uninstall=$(timeout 120 adb uninstall $APP 2>&1 | tr -d '\r' | tr '\n' ' ')"
timeout 240 adb install "$APK" > "$DIR/install.txt" 2>&1
say "  install=$(tr -d '\r' < "$DIR/install.txt" | tr '\n' ' ' | cut -c1-100)"
say "  pkg=$(adb_ shell dumpsys package $APP 2>/dev/null | tr -d '\r' | grep -E 'versionCode|versionName' | tr '\n' ' ' | cut -c1-120)"
adb_ shell pm clear $APP >/dev/null 2>&1
adb_ shell settings put system font_scale 1.0 >/dev/null 2>&1
adb_ shell wm density 443 >/dev/null 2>&1; sleep 3
say "  density=$(adb_ shell wm density 2>/dev/null | tr -d '\r' | tr '\n' ' ')"

adb_ shell am start -W -n "$APP/.MainActivity" >/dev/null 2>&1; sleep 7
shot 01_start
dumpx st 4
say "  start_labels=$(ui all "$DIR/st.xml" | head -8 | tr '\n' ';' | cut -c1-300)"

say "== 2) ابدأ الطلب + قايمة الفروع =="
tap_when "ابدأ الطلب" a1 6; sleep 5
dumpx a2 5
shot 02_branches
say "  branch_labels=$(ui all "$DIR/a2.xml" | head -16 | tr '\n' ';' | cut -c1-700)"
say "  crash_after_start=$(adb_ shell dumpsys activity activities 2>/dev/null | tr -d '\r' | grep -c "$APP")"
ROW="$(ui firstrow "$DIR/a2.xml" 600 1900)"
say "  branch_pick=$ROW"
set -- $ROW
if [ "$1" != "NONE" ]; then tapxy "$1 $2"; fi
sleep 5
shot 03_after_branch
dumpx a3 4
say "  after_branch=$(ui all "$DIR/a3.xml" | head -12 | tr '\n' ';' | cut -c1-500)"

say "== 3) المنيو =="
# تبويب «المنيو» في الشريط السفلي — «كمّل للمنيو» بيرجّع للرئيسية
adb_ shell input tap 540 2232 >/dev/null 2>&1
say "  tap_menu_tab=540 2232"
sleep 6
dumpx a5 5
shot 04_menu
say "  menu_labels=$(ui all "$DIR/a5.xml" | head -40 | tr '\n' ';' | cut -c1-1200)"
say "  has_old_item=$(ui has "$DIR/a5.xml" "كلاسيك برجر")"
say "  has_demo_banner=$(ui has "$DIR/a5.xml" "بيانات تجريبية")"
say "  chips_zone=$(ui zone "$DIR/a5.xml" 330 640)"
say "  small_buttons=$(ui small "$DIR/a5.xml" 300)"
say "  clip_menu=$(ui clip "$DIR/a5.xml" 1080 2400 | tr '\n' ';')"

say "== 6) المنيو: ١٢ صنف + ٨ شرائح (تحقّق بالاسم) =="
dumpx m1 5
shot 02_menu
say "  menu_all=$(ui all "$DIR/m1.xml" | head -90 | tr '\n' ';' | cut -c1-3000)"
say "  chips_row=$(ui row "$DIR/m1.xml" | cut -c1-900)"
say "  clip_menu=$(ui clip "$DIR/m1.xml" 1080 2400 | tr '\n' ' ')"
say "  has_old_item=$(ui has "$DIR/m1.xml" كلاسيك)"
say "  has_demo_banner=$(ui has "$DIR/m1.xml" بيانات تجريبية)"
for n in "برجر فراخ كرسبي" "برجر لحم مزدوج" "بطاطس مقلية" "بيبسي" "بيتزا مارجريتا" "ريزو فراخ" "ساندوتش فاهيتا" "شاورما فراخ" "شاورما لحم سبيشال" "طاجن بطاطس باللحمة" "عصير برتقال فريش" "كشري كبير"; do
  say "  item[$n]=$(ui has "$DIR/m1.xml" "$n")"
done
for p in 135 145 35 20 130 85 90 80 95 110 40 60; do
  say "  price[$p]=$(ui has "$DIR/m1.xml" "$p")"
done
for c in الكل برجر بطاطس مشروبات بيتزا دجاج ساندوتشات طواجن; do
  say "  chip[$c]=$(ui has "$DIR/m1.xml" "$c")"
done

say "== 7) إضافة صنف عادي للسلة =="
ADDXY="$(ui tapnarrow "$DIR/m1.xml" "+" 300)"
[ "$ADDXY" = "NONE" ] && ADDXY="$(ui tapnarrow "$DIR/m1.xml" أضف 300)"
say "  add_button=${ADDXY}"
if [ "$ADDXY" != "NONE" ]; then
  set -- $ADDXY; tapxy "$1 $2"; sleep 3
  shot 03_after_add
  dumpx m2 4
  say "  after_add=$(ui all "$DIR/m2.xml" | head -20 | tr '\n' ';' | cut -c1-800)"
fi

say "== 8) كشري كبير (المفروض مقطوع) =="
KXY="$(ui near "$DIR/m1.xml" "كشري كبير" 120)"
say "  koshary_near_clickable=${KXY}"
if [ "$KXY" != "NONE" ]; then
  set -- $KXY; tapxy "$1 $2"; sleep 3
  shot 04_koshary_tap
  dumpx m3 4
  say "  after_koshary=$(ui all "$DIR/m3.xml" | head -24 | tr '\n' ';' | cut -c1-900)"
fi

say "== 9) السلة =="
CARTXY="$(ui tap "$DIR/m1.xml" السلة)"
say "  cart_tab=${CARTXY}"
if [ "$CARTXY" != "NONE" ]; then
  set -- $CARTXY; tapxy "$1 $2"; sleep 4
fi
shot 05_cart
dumpx m4 4
say "  cart_labels=$(ui all "$DIR/m4.xml" | head -30 | tr '\n' ';' | cut -c1-1200)"
say "  fatal_count=$(adb_ shell dumpsys activity activities 2>/dev/null | tr -d '\r' | grep -c "$APP")"
restore
say "== نهاية mk6 =="
