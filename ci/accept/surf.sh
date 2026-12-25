#!/usr/bin/env bash
# mk1 = يمشي على تطبيق com.mkresto (React Native/Hermes) ويصوّر كل خطوة من الجهاز نفسه.
#  مش جزء من شغل ترتيل ومش بيلمسه. مفيش أي بيانات عميل مكتوبة في السكربت:
#  اسم الفرع بيتبعت وقت التشغيل في BRANCH_MATCH (input في الـworkflow).
#  القياس من الصور: adb exec-out screencap -p. مفيش WebView ولا preview.
set +e
APP=com.tarteel.app
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
APK="${APK_PATH:-}"
[ -n "$APK" ] && [ -f "$APK" ] || APK="$(find . -name 'app-x86_64-release.apk' 2>/dev/null | head -1)"
[ -n "$APK" ] && [ -f "$APK" ] || { echo "RESULT=BLOCKED apk_missing path=$APK" >> "${EVIDENCE:-artifacts}/shots/say.log"; exit 0; }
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
elif cmd == "btn":
    h = [n for n in ns if n["box"] and n["cls"].endswith("Button") and lab(n).strip() == sys.argv[3].strip()]
    h.sort(key=lambda n: n["box"][1])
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
say "== surf: ترتيل — جرد الأسطح من الـAPK، ٣٩٠×٨٤٤ =="
say "  apk=$(sha256sum "$APK" | cut -d' ' -f1) bytes=$(stat -c%s "$APK")"
timeout 300 adb install -r -g "$APK" > "$DIR/install.txt" 2>&1
say "  install=$(tr -d '\r' < "$DIR/install.txt" | tr '\n' ' ' | cut -c1-120)"
say "  pkg=$(adb_ shell dumpsys package $APP 2>/dev/null | tr -d '\r' | grep -E 'versionCode|versionName' | tr '\n' ' ' | cut -c1-140)"
adb_ shell pm clear $APP >/dev/null 2>&1
say "  grant_notif=$(adb_ shell pm grant $APP android.permission.POST_NOTIFICATIONS 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-80)"
adb_ shell settings put system font_scale 1.0 >/dev/null 2>&1
adb_ shell wm size 780x1688 >/dev/null 2>&1
adb_ shell wm density 320 >/dev/null 2>&1
sleep 3
say "  size=$(adb_ shell wm size 2>/dev/null | tr -d '\r' | tr '\n' ' ')"
say "  density=$(adb_ shell wm density 2>/dev/null | tr -d '\r' | tr '\n' ' ')"

go() { # go <label> <shotname> <dumpname>
  local label="$1" name="$2" dn="$3" XY
  hard
  dumpx "$dn" 4 >/dev/null 2>&1
  XY="$(ui tap "$DIR/$dn.xml" "$label")"
  if [ "$XY" = "NONE" ]; then say "  tap_${name}=NOTFOUND label=\"${label}\""; return 1; fi
  set -- $XY; tapxy "$1 $2"; sleep 4
  shot "$name"
  dumpx "${dn}_after" 4 >/dev/null 2>&1
  say "  ${name}_labels=$(ui all "$DIR/${dn}_after.xml" | head -14 | tr '\n' ';' | cut -c1-700)"
  return 0
}

# التشغيل: am start فشل في الرن 51805242484 بـ«Activity class does not exist»،
# فبنشغّل بالـmonkey اللي بيلاقي الـlauncher activity من الـmanifest، ولو ظهرت
# شاشة صلاحيات بنسمح منها. الصورة مابتتاخدش غير لما التطبيق يكون في المقدمة.
LAUNCH="$(adb_ shell monkey -p "$APP" -c android.intent.category.LAUNCHER 1 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-160)"
say "  monkey=$LAUNCH"
sleep 12
try=0
while [ "$try" -lt 4 ]; do
  try=$((try+1))
  TOP="$(topactivity)"
  say "  top_try$try=$TOP"
  case "$TOP" in
    *"$APP"*) break ;;
    *permissioncontroller*)
      dumpx perm$try 3 >/dev/null 2>&1
      XY="$(ui btn "$DIR/perm$try.xml" "السماح")"
      [ "$XY" = "NONE" ] && XY="$(ui btn "$DIR/perm$try.xml" "Allow")"
      [ "$XY" = "NONE" ] && XY="$(ui tap "$DIR/perm$try.xml" "أثناء استخدام")"
      [ "$XY" = "NONE" ] && XY="$(ui btn "$DIR/perm$try.xml" "أثناء استخدام التطبيق")"
      say "  perm_tap$try=$XY"
      if [ "$XY" != "NONE" ]; then set -- $XY; tapxy "$1 $2"; else adb_ shell input keyevent 66 >/dev/null 2>&1; fi
      sleep 6 ;;
    *) sleep 6 ;;
  esac
done
TOP="$(topactivity)"
say "  top_before_shots=$TOP"
case "$TOP" in
  *"$APP"*) say "  foreground=YES" ;;
  *) say "  RESULT=BLOCKED app_not_foreground top=$TOP"; restore; exit 0 ;;
esac
shot 01_favorites
dumpx s1 5
say "  01_labels=$(ui all "$DIR/s1.xml" | head -16 | tr '\n' ';' | cut -c1-800)"
say "  01_nav=$(ui tabs "$DIR/s1.xml" | cut -c1-300)"

say "-- ٢ المصحف --"
go "المصحف" 02_mushaf_list s2

say "-- ٣ صفحة القراءة --"
dumpx s3 4 >/dev/null 2>&1
ROW="$(ui firstrow "$DIR/s3.xml" 300 1400)"
say "  reading_row=$ROW"
if [ "$ROW" != "NONE" ]; then set -- $ROW; tapxy "$1 $2"; sleep 6; fi
shot 03_reading
dumpx s3b 5
say "  03_labels=$(ui all "$DIR/s3b.xml" | head -20 | tr '\n' ';' | cut -c1-900)"

say "-- ٤ خيارات الآية --"
AYAH="$(ui tap "$DIR/s3b.xml" "﴿")"
say "  ayah_tap=${AYAH}"
if [ "$AYAH" = "NONE" ]; then AYAH="540 900"; fi
set -- $AYAH; tapxy "$1 $2"; sleep 4
shot 04_verse_sheet
dumpx s4 5
say "  04_labels=$(ui all "$DIR/s4.xml" | head -26 | tr '\n' ';' | cut -c1-1100)"

say "-- ٥ التكرار --"
REP="$(ui tap "$DIR/s4.xml" "تكرار")"
say "  repeat_tap=${REP}"
if [ "$REP" != "NONE" ]; then set -- $REP; tapxy "$1 $2"; sleep 4; shot 05_repeat; dumpx s5 4; say "  05_labels=$(ui all "$DIR/s5.xml" | head -20 | tr '\n' ';' | cut -c1-900)"; fi

say "-- ٦ المشاركة كصورة --"
dumpx s6 4 >/dev/null 2>&1
SH="$(ui tap "$DIR/s4.xml" "مشاركة")"
say "  share_tap=${SH}"
if [ "$SH" != "NONE" ]; then set -- $SH; tapxy "$1 $2"; sleep 6; shot 06_share; dumpx s6b 4; say "  06_labels=$(ui all "$DIR/s6b.xml" | head -22 | tr '\n' ';' | cut -c1-900)"; fi

say "-- ٧ المشغّل --"
adb_ shell input keyevent 4 >/dev/null 2>&1; sleep 2
adb_ shell input keyevent 4 >/dev/null 2>&1; sleep 3
dumpx s7 4 >/dev/null 2>&1
PL="$(ui tap "$DIR/s7.xml" "تشغيل")"
[ "$PL" = "NONE" ] && PL="$(ui tap "$DIR/s7.xml" "استمع")"
say "  play_tap=${PL}"
if [ "$PL" != "NONE" ]; then set -- $PL; tapxy "$1 $2"; sleep 6; shot 07_player; dumpx s7b 4; say "  07_labels=$(ui all "$DIR/s7b.xml" | head -20 | tr '\n' ';' | cut -c1-900)"; fi

say "-- ٨ المواقيت --"
dumpx s8 4 >/dev/null 2>&1
go "المواقيت" 08_prayer s8
say "-- ٩ القبلة --"
go "القبلة" 09_qibla s9
say "-- ١٠ الإعدادات --"
go "الإعدادات" 10_settings s10
say "-- ١١ الأذكار --"
dumpx s11 4 >/dev/null 2>&1
AZ="$(ui tap "$DIR/s11.xml" "الأذكار")"
say "  azkar_tap=${AZ}"
if [ "$AZ" != "NONE" ]; then set -- $AZ; tapxy "$1 $2"; sleep 5; shot 11_azkar; dumpx s11b 4; say "  11_labels=$(ui all "$DIR/s11b.xml" | head -18 | tr '\n' ';' | cut -c1-800)"; adb_ shell input keyevent 4 >/dev/null 2>&1; sleep 3; fi
say "-- ١٢ السبحة --"
dumpx s12 4 >/dev/null 2>&1
TB="$(ui tap "$DIR/s12.xml" "السبحة")"
say "  tasbih_tap=${TB}"
if [ "$TB" != "NONE" ]; then set -- $TB; tapxy "$1 $2"; sleep 5; shot 12_tasbih; dumpx s12b 4; say "  12_labels=$(ui all "$DIR/s12b.xml" | head -18 | tr '\n' ';' | cut -c1-800)"; adb_ shell input keyevent 4 >/dev/null 2>&1; sleep 3; fi
say "-- ١٣ التنزيلات --"
dumpx s13 4 >/dev/null 2>&1
DL="$(ui tap "$DIR/s13.xml" "التنزيلات")"
say "  downloads_tap=${DL}"
if [ "$DL" != "NONE" ]; then set -- $DL; tapxy "$1 $2"; sleep 5; shot 13_downloads; dumpx s13b 4; say "  13_labels=$(ui all "$DIR/s13b.xml" | head -18 | tr '\n' ';' | cut -c1-800)"; fi

say "  app_pids=$(adb_ shell dumpsys activity activities 2>/dev/null | tr -d '\r' | grep -c "$APP")"
adb_ shell wm size reset >/dev/null 2>&1
adb_ shell wm density reset >/dev/null 2>&1
restore
say "== نهاية surf =="
