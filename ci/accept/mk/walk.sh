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
say "  hide_error_dialogs_set=$(adb_ shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"

say "== 1) التنصيب والبوابة =="
timeout 240 adb install -r "$APK" > "$DIR/install.txt" 2>&1
say "  install=$(tr -d '\r' < "$DIR/install.txt" | tr '\n' ' ' | cut -c1-120)"
PKG_LINE="$(adb_ shell dumpsys package $APP 2>/dev/null | tr -d '\r' | grep -m1 -E 'versionCode|versionName' | cut -c1-120)"
say "  pkg=${PKG_LINE}"
say "  pkg_installed=$(adb_ shell pm list packages 2>/dev/null | tr -d '\r' | grep -c "^package:${APP}$")"
adb_ shell pm clear $APP >/dev/null 2>&1
say "  pm_clear=done"

say "== 2) مقاس الشاشة (٣٩٠dp) + font_scale=1.0 =="
say "  font_scale_before=$(adb_ shell settings get system font_scale 2>/dev/null | tr -d '\r')"
adb_ shell settings put system font_scale 1.0 >/dev/null 2>&1
say "  font_scale_after=$(adb_ shell settings get system font_scale 2>/dev/null | tr -d '\r')"
say "  size_before=$(adb_ shell wm size 2>/dev/null | tr -d '\r' | tr '\n' ' ')"
say "  density_before=$(adb_ shell wm density 2>/dev/null | tr -d '\r' | tr '\n' ' ')"
adb_ shell wm density 443 >/dev/null 2>&1; sleep 3
say "  density_after=$(adb_ shell wm density 2>/dev/null | tr -d '\r' | tr '\n' ' ')"
PXW="$(adb_ shell wm size 2>/dev/null | tr -d '\r' | sed -n 's/.*: \([0-9]*\)x\([0-9]*\).*/\1/p')"
PXH="$(adb_ shell wm size 2>/dev/null | tr -d '\r' | sed -n 's/.*: [0-9]*x\([0-9]*\).*/\1/p')"
say "  px=${PXW:-NONE}x${PXH:-NONE} dp=$(( ${PXW:-1080} * 160 / 443 ))x$(( ${PXH:-2400} * 160 / 443 )) (density=443)"

say "== 3) الإقلاع وشاشة البداية =="
adb_ shell am force-stop $APP >/dev/null 2>&1; sleep 2
adb_ shell am start -W -n "$APP/.MainActivity" > "$DIR/amstart.txt" 2>&1
say "  amstart=$(tr -d '\r' < "$DIR/amstart.txt" | tr '\n' ' ' | cut -c1-160)"
sleep 2
shot 01_splash
say "  top_after_start=$(topactivity)"
dumpx s1 5
say "  s1_labels=$(ui all "$DIR/s1.xml" | head -12 | tr '\n' ';' | cut -c1-400)"

say "== 4) ابدأ الطلب =="
tap_when "ابدأ الطلب" s2 8
sleep 3
shot 02_after_start
dumpx s3 4
say "  s3_labels=$(ui all "$DIR/s3.xml" | head -14 | tr '\n' ';' | cut -c1-500)"

say "== 5) اختيار الفرع =="
if [ -n "${BRANCH_MATCH:-}" ]; then
  tap_when "$BRANCH_MATCH" s4 6
else
  ROW="$(ui firstrow "$DIR/s3.xml" 300 1900)"
  say "  branch_row_fallback=${ROW}"
  set -- $ROW
  [ "$1" != "NONE" ] && { say "  tap_s4=firstrow@$1 $2"; tapxy "$1 $2"; }
fi
sleep 3
shot 03_branch_picked
dumpx s5 4
say "  s5_labels=$(ui all "$DIR/s5.xml" | head -14 | tr '\n' ';' | cut -c1-500)"

say "== 6) كمّل للمنيو =="
tap_when "كمّل للمنيو" s6 6
sleep 4
shot 04_menu
dumpx s7 5
say "  s7_labels=$(ui all "$DIR/s7.xml" | head -18 | tr '\n' ';' | cut -c1-600)"
say "  tabs_order=$(ui tabs "$DIR/s7.xml")"

say "== 7) أي عنصر من المنيو =="
ROW="$(ui firstrow "$DIR/s7.xml" 500 1900)"
say "  item_row=${ROW}"
set -- $ROW
if [ "$1" != "NONE" ]; then say "  tap_item=@$1 $2"; tapxy "$1 $2"; fi
sleep 3
shot 05_item
dumpx s8 4
say "  s8_labels=$(ui all "$DIR/s8.xml" | head -16 | tr '\n' ';' | cut -c1-500)"

say "== 8) أضف للسلة =="
tap_when "أضف للسلة" s9 6
sleep 3
shot 06_added
dumpx s10 4
say "  s10_labels=$(ui all "$DIR/s10.xml" | head -14 | tr '\n' ';' | cut -c1-500)"

say "== 9) تبويب السلة =="
tap_when "السلة" s11 6
sleep 3
shot 07_cart
dumpx s12 4
say "  s12_labels=$(ui all "$DIR/s12.xml" | head -18 | tr '\n' ';' | cut -c1-600)"

say "== 10) تأكيد الأوردر =="
tap_when "تأكيد الأوردر" s13 6
sleep 5
shot 08_confirm
dumpx s14 5
say "  s14_labels=$(ui all "$DIR/s14.xml" | head -18 | tr '\n' ';' | cut -c1-600)"
say "  done_marker=$(ui has "$DIR/s14.xml" "الأوردر اتحفظ")"
sleep 3
shot 09_done
dumpx s15 4
say "  s15_labels=$(ui all "$DIR/s15.xml" | head -18 | tr '\n' ';' | cut -c1-600)"

say "== 11) زرار الرجوع: من تبويب المنيو ومن الجذر =="
tap_when "المنيو" s16 5
sleep 3
dumpx s17 3
say "  before_back_1=$(ui all "$DIR/s17.xml" | head -4 | tr '\n' ';' | cut -c1-200)"
adb_ shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 3
shot 10_back_from_menu
dumpx s18 3
say "  after_back_1_top=$(topactivity)"
say "  after_back_1_labels=$(ui all "$DIR/s18.xml" | head -8 | tr '\n' ';' | cut -c1-300)"
adb_ shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 3
shot 11_back_from_root
dumpx s19 3
say "  after_back_2_top=$(topactivity)"
say "  after_back_2_labels=$(ui all "$DIR/s19.xml" | head -8 | tr '\n' ';' | cut -c1-300)"
say "  app_foreground_after_back=$(adb_ shell dumpsys activity activities 2>/dev/null | tr -d '\r' | grep -c "$APP")"

say "== 12) فحص القصّ عند الحواف =="
for f in s3 s7 s12 s14 s19; do
  [ -f "$DIR/$f.xml" ] && say "  clip_$f=$(ui clip "$DIR/$f.xml" "${PXW:-1080}" "${PXH:-2400}" | tr '\n' ';')"
done

say "== 13) logcat =="
adb_ shell logcat -d -v time > "$DIR/logcat.txt" 2>/dev/null
say "  logcat_lines=$(wc -l < "$DIR/logcat.txt" 2>/dev/null)"
tr -d '\r' < "$DIR/logcat.txt" | grep -iE 'AndroidRuntime|ReactNativeJS' | tail -40 > "$DIR/logcat_errors.txt"
say "  logcat_error_lines=$(wc -l < "$DIR/logcat_errors.txt" 2>/dev/null)"
say "  --- logcat tail (AndroidRuntime|ReactNativeJS) ---"
while IFS= read -r L; do say "  $L"; done < "$DIR/logcat_errors.txt"
say "  fatal_count=$(tr -d '\r' < "$DIR/logcat.txt" | grep -c 'FATAL EXCEPTION')"
say "  rn_error_count=$(tr -d '\r' < "$DIR/logcat.txt" | grep -ciE 'ReactNativeJS.*(error|Error)')"

restore
say "== نهاية ${VLABEL} =="
