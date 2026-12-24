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
                        clickable=a.get("clickable") == "true", selected=a.get("selected") == "true",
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
elif cmd == "sel":
    # التبويب المختار في الشريط السفلي (selected=true من uiautomator)
    h = [n for n in ns if n["box"] and n["box"][1] >= 2000 and lab(n)]
    print("selected=" + (" ; ".join(lab(n)[:18] for n in h if n["selected"]) or "NONE"))
    print("tabs=" + " ; ".join("%s@x%d%s" % (lab(n)[:14], (n["box"][0]+n["box"][2])//2, "*" if n["selected"] else "") for n in sorted(h, key=lambda n: n["box"][0])))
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
say "== mk10: 1.1.3 — فرع ← منيو ← تمرير (١٢ صنف) ← + ← فلوس: زون + تأكيد بدون زون =="
GOT="$(sha256sum "$APK" | cut -d' ' -f1)"
say "  apk_sha_gate=$( [ "$GOT" = "$EXPECT_SHA" ] && echo MATCH || echo MISMATCH ) got=$GOT"
[ "$GOT" = "$EXPECT_SHA" ] || { say "  RESULT=BLOCKED wrong_sha"; exit 0; }
timeout 240 adb install -r "$APK" > "$DIR/install.txt" 2>&1
say "  install=$(tr -d '\r' < "$DIR/install.txt" | tr '\n' ' ' | cut -c1-100)"
adb_ shell settings put system font_scale 1.0 >/dev/null 2>&1
adb_ shell wm density 443 >/dev/null 2>&1; sleep 3
adb_ shell am start -W -n "$APP/.MainActivity" >/dev/null 2>&1; sleep 8

say "== ١) ابدأ الطلب ← فرع أول =="
tap_when "ابدأ الطلب" a1 6; sleep 5
dumpx a2 4
ROW="$(ui tap "$DIR/a2.xml" "فرع أول")"
say "  branch_first=$ROW"
[ "$ROW" = "NONE" ] && ROW="$(ui firstrow "$DIR/a2.xml" 600 1900)"
if [ "$ROW" != "NONE" ]; then set -- $ROW; tapxy "$1 $2"; fi
sleep 5
dumpx a3 4
say "  after_branch_first=$(ui all "$DIR/a3.xml" | head -3 | tr '\n' ';' | cut -c1-200)"

say "== ٢) تبويب المنيو ← صورة =="
adb_ shell input tap 540 2232 >/dev/null 2>&1; sleep 6
shot 01_menu
dumpx m1 5
say "  menu_head=$(ui all "$DIR/m1.xml" | head -6 | tr '\n' ';' | cut -c1-500)"
say "  chips_row=$(ui row "$DIR/m1.xml" | head -10 | cut -c1-600)"
say "  clip_menu=$(ui clip "$DIR/m1.xml" 1080 2400 | tr '\n' ' ')"
for c in الكل برجر بطاطس مشروبات بيتزا دجاج ساندويتشات طواجن; do
  say "  chip[$c]=$(ui has "$DIR/m1.xml" "$c")"
done

say "== ٣) تمرير: كل الأصناف الاثني عشر =="
STEP=1
while [ "$STEP" -le 6 ]; do
  hard
  if [ "$STEP" -gt 1 ]; then adb_ shell input swipe 540 1800 540 700 400 >/dev/null 2>&1; sleep 2; fi
  shot 02_scroll$STEP
  dumpx sc$STEP 4
  say "-- scroll $STEP --"
  for n in "برجر فراخ كرسبي" "برجر لحم مزدوج" "بطاطس مقلية" "بيبسي" "بيتزا مارجريتا" "ريزو فراخ" "ساندوتش فاهيتا" "شاورما فراخ" "شاورما لحم سبيشال" "طاجن بطاطس باللحمة" "عصير برتقال فريش" "كشري كبير"; do
    say "  sc${STEP}_item[$n]=$(ui has "$DIR/sc$STEP.xml" "$n")"
  done
  say "  sc${STEP}_prices=$(for p in 135 145 35 20 130 85 90 80 95 110 40 60; do printf "%s=%s " "$p" "$(ui has "$DIR/sc$STEP.xml" "$p")"; done)"
  say "  sc${STEP}_koshary=$(ui near "$DIR/sc$STEP.xml" "كشري كبير" 140)"
  say "  sc${STEP}_koshary_unavail=$(ui has "$DIR/sc$STEP.xml" "غير متاح")"
  STEP=$((STEP+1))
done

say "== ٤) رجوع لأول المنيو + زرار + ← السلة =="
adb_ shell input swipe 540 700 540 1900 300 >/dev/null 2>&1; sleep 1
adb_ shell input swipe 540 700 540 1900 300 >/dev/null 2>&1; sleep 1
adb_ shell input swipe 540 700 540 1900 300 >/dev/null 2>&1; sleep 2
dumpx t1 4
ADDXY="$(ui tapnarrow "$DIR/t1.xml" "+" 300)"
say "  add_button=${ADDXY}"
if [ "$ADDXY" != "NONE" ]; then set -- $ADDXY; tapxy "$1 $2"; sleep 3; fi
adb_ shell input tap 180 2232 >/dev/null 2>&1; sleep 5
shot 03_cart_nozone
dumpx c1 4
say "  cart_confirm_nozone=$(ui all "$DIR/c1.xml" | grep "تأكيد" | tr '\n' ';' | cut -c1-300)"
say "  cart_zones=$(ui all "$DIR/c1.xml" | grep -E "الدقي|الزمالك|المعادي|المهندسين" | tr '\n' ';' | cut -c1-400)"

say "== ٥) تأكيد من غير زون (فلوس) =="
CONF="$(ui tap "$DIR/c1.xml" "تأكيد الأوردر")"
say "  tap_confirm_nozone=${CONF}"
if [ "$CONF" != "NONE" ]; then
  set -- $CONF; tapxy "$1 $2"; sleep 6
  shot 04_confirm_nozone
  dumpx c2 4
  say "  nozone_after=$(ui all "$DIR/c2.xml" | head -40 | tr '\n' ';' | cut -c1-1600)"
  say "  nozone_top=$(adb_ shell dumpsys activity activities 2>/dev/null | tr -d '\r' | grep -m1 'topResumedActivity' | cut -c1-120)"
  say "  nozone_has_error=$(ui has "$DIR/c2.xml" "اختار")"
  say "  nozone_has_done=$(ui has "$DIR/c2.xml" "تم")"
fi

say "== ٦) اختيار الدقي وقراءة الإجمالي =="
BACK="$(ui tap "$DIR/c2.xml" "رجوع")"
if [ "$BACK" != "NONE" ]; then set -- $BACK; tapxy "$1 $2"; sleep 4; dumpx c3 4; else cp "$DIR/c1.xml" "$DIR/c3.xml"; fi
ZONE="$(ui tap "$DIR/c3.xml" "الدقي")"
say "  tap_zone_daqi=${ZONE}"
if [ "$ZONE" != "NONE" ]; then
  set -- $ZONE; tapxy "$1 $2"; sleep 5
  shot 05_zone_daqi
  dumpx c4 4
  say "  daqi_confirm=$(ui all "$DIR/c4.xml" | grep "تأكيد" | tr '\n' ';' | cut -c1-300)"
  say "  daqi_zones=$(ui all "$DIR/c4.xml" | grep -E "الدقي|الزمالك|المعادي|المهندسين" | tr '\n' ';' | cut -c1-400)"
fi
say "  app_pids=$(adb_ shell dumpsys activity activities 2>/dev/null | tr -d '\r' | grep -c "$APP")"
restore
say "== نهاية mk10 =="
