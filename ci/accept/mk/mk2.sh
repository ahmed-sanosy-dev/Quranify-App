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
say "== mk2: الطلب كامل — منيو ← أضف ← سلة ← تأكيد =="
if [ -f "$APK" ]; then
  say "  apk_file_sha256=$(sha256sum "$APK" | cut -d' ' -f1)"
  GOT="$(sha256sum "$APK" | cut -d' ' -f1)"
  say "  apk_sha_gate=$( [ "$GOT" = "$EXPECT_SHA" ] && echo MATCH || echo MISMATCH )"
  [ "$GOT" = "$EXPECT_SHA" ] || { say "  RESULT=BLOCKED wrong_sha"; exit 0; }
else
  say "  RESULT=BLOCKED apk_missing"; exit 0
fi

timeout 240 adb install -r "$APK" > "$DIR/install.txt" 2>&1
say "  install=$(tr -d '\r' < "$DIR/install.txt" | tr '\n' ' ' | cut -c1-100)"
adb_ shell pm clear $APP >/dev/null 2>&1
adb_ shell settings put system font_scale 1.0 >/dev/null 2>&1
adb_ shell wm density 443 >/dev/null 2>&1; sleep 3
say "  density=$(adb_ shell wm density 2>/dev/null | tr -d '\r' | tr '\n' ' ')"

adb_ shell am force-stop $APP >/dev/null 2>&1; sleep 2
adb_ shell am start -W -n "$APP/.MainActivity" >/dev/null 2>&1
sleep 5
shot 01_home

tap_when "ابدأ الطلب" m2 6; sleep 3; shot 02_branches
tap_when "${BRANCH_MATCH:-مدينة نصر}" m3 6; sleep 3; shot 03_branch
tap_when "كمّل للمنيو" m4 6; sleep 4; shot 04_menu
dumpx m5 4
say "  menu_rows=$(ui all "$DIR/m5.xml" | grep -c 'clickable=True')"

# «أضف» جوّه كارت الصنف — ده اللي بيحط في السلة (مفيش شاشة تفاصيل)
tap_when "أضف" m6 6; sleep 3; shot 05_added
dumpx m7 4
say "  after_add=$(ui all "$DIR/m7.xml" | head -8 | tr '\n' ';' | cut -c1-300)"

tap_when "السلة" m8 6; sleep 4; shot 06_cart
dumpx m9 5
say "  cart_labels=$(ui all "$DIR/m9.xml" | head -20 | tr '\n' ';' | cut -c1-700)"

for lbl in "تأكيد الأوردر" "تأكيد الطلب" "تأكيد" "كمّل" "إتمام" "اعمل الأوردر" "اطلب"; do
  if [ "$(ui has "$DIR/m9.xml" "$lbl")" = "YES" ]; then
    say "  confirm_label=$lbl"
    tap_when "$lbl" m10 4; sleep 5; shot 07_confirm; dumpx m11 5
    say "  confirm_labels=$(ui all "$DIR/m11.xml" | head -18 | tr '\n' ';' | cut -c1-600)"
    break
  fi
done
say "  confirm_seen=$(ui has "$DIR/m9.xml" "تأكيد")"

# لو ظهر تأكيد تاني (dialog)، دوس عليه
if [ -f "$DIR/m11.xml" ] && [ "$(ui has "$DIR/m11.xml" "تأكيد")" = "YES" ]; then
  tap_when "تأكيد" m12 3; sleep 5; shot 08_confirmed; dumpx m13 4
  say "  done_labels=$(ui all "$DIR/m13.xml" | head -16 | tr '\n' ';' | cut -c1-600)"
fi
shot 09_final

adb_ shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 3; shot 10_back1
dumpx m14 3
say "  back1_top=$(topactivity)"
adb_ shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 3; shot 11_back2
dumpx m15 3
say "  back2_top=$(topactivity)"

for f in m5 m9 m11 m13; do
  [ -f "$DIR/$f.xml" ] && say "  clip_$f=$(ui clip "$DIR/$f.xml" 1080 2400 | tr '\n' ';')"
done
adb_ shell logcat -d -v time > "$DIR/logcat.txt" 2>/dev/null
say "  fatal_count=$(tr -d '\r' < "$DIR/logcat.txt" | grep -c 'FATAL EXCEPTION')"
restore
say "== نهاية mk2 =="
