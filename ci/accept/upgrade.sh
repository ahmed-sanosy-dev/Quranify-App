#!/usr/bin/env bash
# اختبار الترقية فوق نسخة قديمة — مش تصوير شاشات.
#
# السؤال اللي بيجاوب عليه: لو المستخدم عنده نسخة قديمة متسطّبة والعدّاد محفوظ
# على ٣٣، هل تركيب النسخة الجديدة فوقها (adb install -r) بيسيب العدّاد ٣٣؟
# وبيثبت كمان إن النسخة اللي بقت شغالة هي الجديدة فعلًا (versionCode + صفحة
# مصحف بتترسم)، مش نسخة قديمة معلّقة.
set +e
APP=com.tarteel.app
# **النسخة الجديدة لازم تكون APK الإصدار** (موقّع بمفتاح الإصدار). بناء
# workflow المحاكي بيتعمل من غير أسرار التوقيع، فمينفعش يتركب فوق نسخة
# موجودة: `INSTALL_FAILED_UPDATE_INCOMPATIBLE`. عشان كده بنستخدم الملف
# المرفوع جنب الهارنس، وبنسجّل بصمة شهادة الملفين قبل التركيب.
NEW_APK="ci/accept/new-apk/app-x86_64-release.apk"
[ -f "$NEW_APK" ] || NEW_APK="${APK_PATH:-}"
[ -n "$NEW_APK" ] && [ -f "$NEW_APK" ] || NEW_APK="$(find . -name 'app-x86_64-release.apk' -path '*flutter-apk*' 2>/dev/null | head -1)"
OLD_APK="ci/accept/old-apk/app-x86_64-release.apk"
DIR="${EVIDENCE:-artifacts}/upgrade"
mkdir -p "$DIR"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }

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
        pick = sys.argv[5] if len(sys.argv) > 5 else "top"
        b = (h[-1] if pick == "bottom" else h[0])["box"]
        print("%d %d" % ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2))
elif cmd == "all":
    for n in ns:
        v = (n["desc"] or n["text"] or "").strip()
        if v: print("%s | %s" % (n["box"], v[:160]))
elif cmd == "numxy":
    best = None
    for n in ns:
        for v in (n["desc"], n["text"]):
            v = (v or "").strip()
            m2 = re.match(r"^([٠-٩0-9]+)\s*من", v) or re.fullmatch(r"[٠-٩0-9]+", v)
            if m2:
                area = (n["box"][2] - n["box"][0]) * (n["box"][3] - n["box"][1])
                if best is None or area > best[0]:
                    b = n["box"]; best = (area, "%d %d %s" % ((b[0]+b[2])//2, (b[1]+b[3])//2, m2.group(1)))
    print(best[1] if best else "NONE")
elif cmd == "num":
    # أكبر عقدة نصها أرقام عربية-هندية أو لاتينية = عدّاد الشاشة
    best = None
    for n in ns:
        for v in (n["desc"], n["text"]):
            v = (v or "").strip()
            m2 = re.match(r"^([٠-٩0-9]+)\s*من", v) or re.fullmatch(r"[٠-٩0-9]+", v)
            if m2:
                area = (n["box"][2] - n["box"][0]) * (n["box"][3] - n["box"][1])
                if best is None or area > best[0]: best = (area, v, n["box"])
    print(best[1] if best else "NONE")
PYEOF
ui() { python3 "$UX" "$@"; }

_raw_dump() {
  local a=0 sz
  while [ $a -lt 3 ]; do
    adb shell rm -f /sdcard/w.xml >/dev/null 2>&1
    adb shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
    sz="$(adb shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
    if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
      adb shell cat /sdcard/w.xml > "$DIR/$1.xml" 2>/dev/null; return 0
    fi
    sleep 2; a=$((a+1))
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$1.xml"; say "  dump_$1=FAIL"; return 1
}
# المحاكي بيصحى وهو لسه بيرسم، فحوار «Pixel Launcher isn't responding»
# بيغطّي الشاشة وكل النودز بتطلع منه. أي dump بيتأكد الأول إن الشاشة نضيفة.
dump() {
  local g=0 xy name
  _raw_dump "$1"
  while grep -q "responding" "$DIR/$1.xml" 2>/dev/null && [ $g -lt 5 ]; do
    xy="$(python3 "$UX" tap "$DIR/$1.xml" "Wait" exact 2>/dev/null)"
    [ "$xy" = "NONE" ] && xy="$(python3 "$UX" tap "$DIR/$1.xml" "Close app" exact 2>/dev/null)"
    if [ "$xy" = "NONE" ]; then adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1; else set -- $xy; adb shell input tap "$1" "$2" >/dev/null 2>&1; fi
    say "  anr_cleared_$g=${xy}"
    sleep 3; g=$((g+1))
    _raw_dump "$1"
  done
  return 0
}
shot() { adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png bytes=$(stat -c%s "$DIR/$1.png" 2>/dev/null)"; }
tap_ui() {
  local xy
  xy="$(python3 "$UX" tap "$DIR/$1.xml" "$2" "${3:-contains}" 2>/dev/null)"
  if [ -n "$xy" ] && [ "$xy" != "NONE" ]; then set -- $xy; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; else echo NONE; fi
}
wait_boot() {
  local i=0
  while [ $i -lt 90 ]; do
    b="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"
    [ "$b" = "1" ] && { say "  boot_completed_after=${i}0s"; return 0; }
    sleep 10; i=$((i+1))
  done
  say "  boot_completed=TIMEOUT"; return 1
}
start_app() {
  local k=0 f
  dump "pre_start_$1" >/dev/null 2>&1
  adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
  adb shell wm dismiss-keyguard >/dev/null 2>&1
  while [ $k -lt 5 ]; do
    adb shell am start -W -n "$APP/com.tarteel.app.MainActivity" > "$DIR/am_$1_$k.txt" 2>&1
    sleep 4
    f="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
    case "$f" in *"$APP"*|*permissioncontroller*) return 0 ;; esac
    sleep 3; k=$((k+1))
  done
  return 1
}
dismiss_dialog() {
  local tag="$1" xy
  dump "dlg_$tag" >/dev/null 2>&1
  for label in "Don’t allow" "Don't allow" "Allow" "السماح" "عدم السماح"; do
    xy="$(tap_ui "dlg_$tag" "$label" exact)"
    if [ "$xy" != "NONE" ]; then say "  dismissed_dialog=$label"; sleep 2; return 0; fi
  done
  return 0
}
pkg_info() { adb shell dumpsys package $APP 2>/dev/null | grep -E 'versionCode|versionName|lastUpdateTime|firstInstallTime' | tr -d '\r' | tr '\n' ' '; }

# بيوصل لشاشة السبحة من الإعدادات ويرجّع قيمة العدّاد
open_tasbih() {
  local tag="$1" i=0 xy
  start_app "$tag" >/dev/null 2>&1
  sleep 3
  for i in 1 2 3; do
    dump "nav_${tag}_$i" >/dev/null 2>&1
    xy="$(tap_ui "nav_${tag}_$i" "الإعدادات" exact)"
    [ "$xy" != "NONE" ] && break
    xy="$(tap_ui "nav_${tag}_$i" "الإعدادات" contains)"
    [ "$xy" != "NONE" ] && break
    sleep 2
  done
  sleep 3
  dump "set_${tag}" >/dev/null 2>&1
  xy="$(tap_ui "set_${tag}" "التسبيح" contains)"
  say "  open_tasbih_tap=${tag}:${xy}"
  sleep 4
  dump "tasbih_${tag}" >/dev/null 2>&1
}

say "== اختبار الترقية فوق نسخة قديمة =="
say "  new_apk=${NEW_APK:-NONE} bytes=$(stat -c%s "$NEW_APK" 2>/dev/null)"
say "  old_apk=${OLD_APK} bytes=$(stat -c%s "$OLD_APK" 2>/dev/null)"

cert_sha() {
  python3 - "$1" <<'PYEOF'
import struct, hashlib, sys
d=open(sys.argv[1],'rb').read()
m=d.rfind(b'APK Sig Block 42')
if m<0: print('NO_V2_BLOCK'); raise SystemExit
s2=struct.unpack('<Q', d[m-8:m])[0]; S=(m+16)-(8+s2); p=S+8
while p<m-8:
    ln=struct.unpack('<Q', d[p:p+8])[0]; idv=struct.unpack('<I', d[p+8:p+12])[0]
    if idv==0x7109871a:
        b=d[p+12:p+8+ln]; u=lambda o: struct.unpack('<I', b[o:o+4])[0]
        o=12; o+=u(o)+4; o+=4; cl=u(o); o+=4
        print(hashlib.sha256(b[o:o+cl]).hexdigest()); raise SystemExit
    p+=8+ln
print('NO_V2_SIGNER')
PYEOF
}
say "  cert_old=$(cert_sha "$OLD_APK")"
say "  cert_new=$(cert_sha "$NEW_APK")"

wait_boot || true
# حوارات «isn't responding» بتتغطّى على الشاشة وضغط «Wait» مش بيقفلها على
# المحاكي البطيء. بنخفي حوارات الأخطاء من أصله ونقتل اللانشر المعلّق.
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
say "  hide_error_dialogs=$(adb shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
adb shell am force-stop com.android.launcher3 >/dev/null 2>&1
sleep 3
say "  launcher_killed=1"
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
# المحاكي بيصحى أحيانًا ولسه بيرسم: حوار «Pixel Launcher isn't responding»
# بيغطّي الشاشة وكل النودز بتطلع منه. بنقفله الأول.
for i in 1 2 3; do
  dump boot_$i >/dev/null 2>&1
  xy="$(tap_ui boot_$i "Wait" exact)"
  [ "$xy" = "NONE" ] && xy="$(tap_ui boot_$i "Close app" exact)"
  say "  anr_dismiss_$i=$xy"
  [ "$xy" = "NONE" ] && break
  sleep 3
done

# ---------- ١) تثبيت النسخة القديمة من نضيف ----------
say "  uninstall_before=$(adb uninstall $APP 2>&1 | tail -1)"
adb install -r "$OLD_APK" > "$DIR/install_old.txt" 2>&1
say "  install_old=$(tr '\n' ' ' < "$DIR/install_old.txt" | cut -c1-200)"
say "  old_pkg=$(pkg_info)"

# ---------- ٢) العدّاد على قيمة معروفة ----------
# **مش ٣٣:** ٣٣ هو هدف الدورة الافتراضي، فالعدّاد بيقفل الدورة ويرجع صفر —
# يعني القيمة «المعروفة» كانت هتبقى صفر في الحالتين ومش هتثبت حاجة. بنستخدم
# ١٧: قيمة مش هدف، ومش صفر، فأي تغيير بيبان.
TARGET='١٧'

# نلاقي صف «التسبيح» في الإعدادات، بالسحب لو مش ظاهر
open_tasbih() {
  local tag="$1" i xy
  start_app "$tag" >/dev/null 2>&1
  sleep 4
  dismiss_dialog "$tag"
  for i in 1 2 3; do
    dump "nav_${tag}_$i" >/dev/null 2>&1
    xy="$(python3 "$UX" tap "$DIR/nav_${tag}_$i.xml" "الإعدادات" exact bottom 2>/dev/null)"
    [ "$xy" = "NONE" ] && xy="$(python3 "$UX" tap "$DIR/nav_${tag}_$i.xml" "الإعدادات" contains bottom 2>/dev/null)"
    if [ "$xy" != "NONE" ]; then set -- $xy; adb shell input tap "$1" "$2" >/dev/null 2>&1; break; fi
    sleep 2
  done
  say "  tab_settings_${tag}=$xy"
  sleep 5
  dump "check_${tag}" >/dev/null 2>&1
  if ! grep -q "المحتوى" "$DIR/check_${tag}.xml" 2>/dev/null; then
    say "  settings_not_reached_${tag}=1"
    for cx in 1080-144 144 396 648 900 936; do :; done
    for cx in 900 648 396 144 1044; do
      adb shell input tap "$cx" 2192 >/dev/null 2>&1; sleep 3
      dump "check2_${tag}" >/dev/null 2>&1
      if grep -q "المحتوى" "$DIR/check2_${tag}.xml" 2>/dev/null; then say "  settings_reached_at_x=$cx"; break; fi
    done
  fi
  for i in 1 2 3 4 5 6 7 8 9 10; do
    dump "set_${tag}_$i" >/dev/null 2>&1
    # الصف في الإعدادات اسمه بالظبط «السبحة» (content-desc)، ومطابقة
    # «contains» على كلمة قصيرة زي «عداد» كانت بتقع على صف تاني.
    for label in "السبحة" "التسبيح" "المسبحة"; do
      xy="$(python3 "$UX" tap "$DIR/set_${tag}_$i.xml" "$label" exact 2>/dev/null)"
      [ "$xy" != "NONE" ] && { set -- $xy; adb shell input tap "$1" "$2" >/dev/null 2>&1; }
      if [ "$xy" != "NONE" ]; then say "  open_tasbih_${tag}=$label@$xy (scroll=$i)"; break 2; fi
    done
    adb shell input swipe 540 1700 540 800 300 >/dev/null 2>&1
    sleep 2
  done
  sleep 6
  dump "tasbih_${tag}" >/dev/null 2>&1
}

# نقرا العدّاد ونضغط على نصّه نفسه لحد ما يوصل للقيمة
set_counter() {
  local tag="$1" want="$2" i xy v
  for i in $(seq 1 40); do
    dump "cnt_$i" >/dev/null 2>&1
    xy="$(python3 "$UX" numxy "$DIR/cnt_$i.xml" 2>/dev/null)"
    [ "$xy" = "NONE" ] && { say "  counter_node=NOT_FOUND iter=$i"; return 1; }
    set -- $xy
    v="$3"
    [ "$i" -eq 1 ] && say "  counter_node_at=$1,$2 value=$v"
    [ "$v" = "$want" ] && { say "  counter_reached=$v after_taps=$((i-1))"; return 0; }
    adb shell input tap "$1" "$2" >/dev/null 2>&1
    sleep 0.4
  done
  say "  counter_reached=NO last=$v"; return 1
}

# --- على النسخة القديمة: نضبط العدّاد على ١٧ ---
open_tasbih old
say "  old_tasbih_texts:"
ui all "$DIR/tasbih_old.xml" 2>/dev/null | head -12 | while IFS= read -r l; do say "    $l"; done
say "  counter_start=$(ui num "$DIR/tasbih_old.xml" 2>/dev/null)"
set_counter old "$TARGET" || true
sleep 2
dump tasbih_set >/dev/null 2>&1
before="$(ui num "$DIR/tasbih_set.xml" 2>/dev/null)"
say "  counter_set_value=$before (target=$TARGET)"
# **الحفظ في النسخة القديمة بيحصل بزرار «حفظ الورد» بس** — الدوس على الحلقة
# لوحده مش بيكتب في التخزين. من غير الخطوة دي التجربة بتقيس صفر في الحالتين
# ومش بتقول حاجة عن الترقية.
dump before_save >/dev/null 2>&1
xy="$(python3 "$UX" tap "$DIR/before_save.xml" "حفظ الورد" exact 2>/dev/null)"
[ "$xy" = "NONE" ] && xy="$(python3 "$UX" tap "$DIR/before_save.xml" "حفظ" contains 2>/dev/null)"
if [ "$xy" != "NONE" ]; then set -- $xy; adb shell input tap "$1" "$2" >/dev/null 2>&1; fi
say "  save_button=$xy"
sleep 3
shot upgrade_counter_before

# تأكيد إن القيمة اتخزنت فعلًا في النسخة القديمة: قفل وإعادة فتح قبل الترقية
adb shell am force-stop $APP >/dev/null 2>&1
sleep 3
open_tasbih oldreopen
say "  counter_old_after_restart=$(ui num "$DIR/tasbih_oldreopen.xml" 2>/dev/null)"

# نطلع من التطبيق عشان الحفظ يتم والتطبيق يتقفل
adb shell am force-stop $APP >/dev/null 2>&1
sleep 2

# ---------- ٣) تركيب الجديدة فوقها ----------
ls -la "$NEW_APK" > "$DIR/new_apk_ls.txt" 2>&1
md5sum "$NEW_APK" >> "$DIR/new_apk_ls.txt" 2>&1
adb install -r "$NEW_APK" > "$DIR/install_new.txt" 2>&1
say "  install_new_exit=$?"
say "  install_new=$(tr '\n' ' ' < "$DIR/install_new.txt" | cut -c1-200)"
say "  new_pkg=$(pkg_info)"
say "  launch_after_upgrade=$(start_app new && echo OK || echo FAIL)"

open_tasbih new
after="$(ui num "$DIR/tasbih_new.xml" 2>/dev/null)"
say "  counter_after_raw=$after"
say "  counter_after_upgrade=$after"
shot upgrade_counter_after
say "  counter_after_texts:"
ui all "$DIR/tasbih_new.xml" 2>/dev/null | head -12 | while IFS= read -r l; do say "    $l"; done
if [ "$after" = "$before" ] && [ "$after" != "NONE" ] && [ -n "$after" ]; then
  say "  RESULT_COUNTER=PRESERVED ($before)"
else
  say "  RESULT_COUNTER=CHANGED before=$before after=$after"
fi

# ---------- ٤) المصحف في النسخة الجديدة ----------
# الشاشة كانت مفتوحة على مسار مدفوع (التسبيح)، فمفيش شريط سفلي. بنرجع للشل
# الأول وبعدين ندوس تبويب المصحف — عشان الصورة تبيّن إن النسخة الجديدة
# بترسم الصفحات فعلًا مش نسخة قديمة معلّقة.
adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 2
adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 3
dump shell_after_back >/dev/null 2>&1
xy="$(python3 "$UX" tap "$DIR/shell_after_back.xml" "المصحف" exact bottom 2>/dev/null)"
[ "$xy" = "NONE" ] && xy="$(python3 "$UX" tap "$DIR/shell_after_back.xml" "المصحف" contains bottom 2>/dev/null)"
if [ "$xy" != "NONE" ]; then set -- $xy; adb shell input tap "$1" "$2" >/dev/null 2>&1; fi
say "  open_mushaf_tab=$xy"
sleep 6
dump mushaf >/dev/null 2>&1
shot upgrade_mushaf
say "  mushaf_texts:"
ui all "$DIR/mushaf.xml" 2>/dev/null | head -10 | while IFS= read -r l; do say "    $l"; done
# صفحة قراءة فعلية: افتح أول سورة من القائمة لو ظهرت
xy="$(python3 "$UX" tap "$DIR/mushaf.xml" "الفاتحة" contains 2>/dev/null)"
if [ "$xy" != "NONE" ]; then
  set -- $xy; adb shell input tap "$1" "$2" >/dev/null 2>&1
  say "  open_surah=$xy"
  sleep 6
  dump mushaf_page >/dev/null 2>&1
  shot upgrade_mushaf_page
  ui all "$DIR/mushaf_page.xml" 2>/dev/null | head -8 | while IFS= read -r l; do say "    $l"; done
fi

say "== نهاية اختبار الترقية =="
