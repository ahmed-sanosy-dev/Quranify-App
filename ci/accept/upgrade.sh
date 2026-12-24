#!/usr/bin/env bash
# اختبار الترقية فوق نسخة قديمة — مش تصوير شاشات.
#
# السؤال اللي بيجاوب عليه: لو المستخدم عنده نسخة قديمة متسطّبة والعدّاد محفوظ
# على ٣٣، هل تركيب النسخة الجديدة فوقها (adb install -r) بيسيب العدّاد ٣٣؟
# وبيثبت كمان إن النسخة اللي بقت شغالة هي الجديدة فعلًا (versionCode + صفحة
# مصحف بتترسم)، مش نسخة قديمة معلّقة.
set +e
APP=com.tarteel.app
NEW_APK="${APK_PATH:-}"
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
        b = h[0]["box"]; print("%d %d" % ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2))
elif cmd == "all":
    for n in ns:
        v = (n["desc"] or n["text"] or "").strip()
        if v: print("%s | %s" % (n["box"], v[:160]))
elif cmd == "num":
    # أكبر عقدة نصها أرقام عربية-هندية أو لاتينية = عدّاد الشاشة
    best = None
    for n in ns:
        for v in (n["desc"], n["text"]):
            v = (v or "").strip()
            if re.fullmatch(r"[٠-٩0-9]+", v):
                area = (n["box"][2] - n["box"][0]) * (n["box"][3] - n["box"][1])
                if best is None or area > best[0]: best = (area, v, n["box"])
    print(best[1] if best else "NONE")
PYEOF
ui() { python3 "$UX" "$@"; }

dump() {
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
shot() { adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png bytes=$(stat -c%s "$DIR/$1.png" 2>/dev/null)"; }
tap_ui() {
  local xy
  xy="$(python3 "$UX" tap "$DIR/$1.xml" "$2" "${3:-contains}" 2>/dev/null)"
  if [ -n "$xy" ] && [ "$xy" != "NONE" ]; then set -- $xy; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; else echo NONE; fi
}
wait_boot() {
  local i=0
  while [ $i -lt 60 ]; do
    b="$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')"
    [ "$b" = "1" ] && { say "  boot_completed_after=${i}0s"; return 0; }
    sleep 10; i=$((i+1))
  done
  say "  boot_completed=TIMEOUT"; return 1
}
start_app() {
  local k=0 f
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

wait_boot || true
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1

# ---------- ١) تثبيت النسخة القديمة من نضيف ----------
say "  uninstall_before=$(adb uninstall $APP 2>&1 | tail -1)"
say "  install_old=$(adb install -r "$OLD_APK" 2>&1 | tail -1)"
say "  old_pkg=$(pkg_info)"

# ---------- ٢) العدّاد على قيمة معروفة ----------
# **مش ٣٣:** ٣٣ هو هدف الدورة الافتراضي، فالعدّاد بيقفل الدورة ويرجع صفر —
# يعني القيمة «المعروفة» كانت هتبقى صفر في الحالتين ومش هتثبت حاجة. بنستخدم
# ١٧: قيمة مش هدف، ومش صفر، فأي تغيير بيبان.
TARGET='١٧'
open_tasbih old
say "  old_tasbih_texts:"
ui all "$DIR/tasbih_old.xml" 2>/dev/null | head -12 | while IFS= read -r l; do say "    $l"; done
before="$(ui num "$DIR/tasbih_old.xml" 2>/dev/null)"
say "  counter_before_taps=$before"
# بنلاقي نقطة الضغط اللي بتزوّد العدّاد فعلًا بدل ما نفترض إحداثيات.
POINT=""
for cand in "540 1000" "540 1150" "540 1300" "540 850" "540 1450"; do
  set -- $cand
  adb shell input tap "$1" "$2" >/dev/null 2>&1; sleep 1
  dump probe >/dev/null 2>&1
  v="$(ui num "$DIR/probe.xml" 2>/dev/null)"
  say "  probe_${1}x${2}=$v"
  if [ -n "$v" ] && [ "$v" != "NONE" ] && [ "$v" != "$before" ]; then POINT="$1 $2"; break; fi
done
say "  counter_point=${POINT:-NONE}"
if [ -n "$POINT" ]; then
  set -- $POINT
  for i in $(seq 1 40); do
    dump loop >/dev/null 2>&1
    v="$(ui num "$DIR/loop.xml" 2>/dev/null)"
    [ "$v" = "$TARGET" ] && break
    adb shell input tap "$1" "$2" >/dev/null 2>&1; sleep 0.6
  done
fi
sleep 2
dump tasbih_set >/dev/null 2>&1
before="$(ui num "$DIR/tasbih_set.xml" 2>/dev/null)"
say "  counter_set_value=$before (target=$TARGET)"
shot upgrade_counter_before
say "  counter_before_texts:"
ui all "$DIR/tasbih_set.xml" 2>/dev/null | head -12 | while IFS= read -r l; do say "    $l"; done

# نطلع من التطبيق عشان الحفظ يتم والتطبيق يتقفل
adb shell am force-stop $APP >/dev/null 2>&1
sleep 2

# ---------- ٣) تركيب الجديدة فوقها ----------
say "  install_new=$(adb install -r "$NEW_APK" 2>&1 | tail -1)"
say "  new_pkg=$(pkg_info)"
say "  launch_after_upgrade=$(start_app new && echo OK || echo FAIL)"

open_tasbih new
after="$(ui num "$DIR/tasbih_new.xml" 2>/dev/null)"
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
start_app mushaf >/dev/null 2>&1
sleep 3
dump nav_mushaf >/dev/null 2>&1
xy="$(tap_ui nav_mushaf "المصحف" exact)"
[ "$xy" = "NONE" ] && xy="$(tap_ui nav_mushaf "المصحف" contains)"
say "  open_mushaf_tap=$xy"
sleep 6
dump mushaf >/dev/null 2>&1
shot upgrade_mushaf
say "  mushaf_texts:"
ui all "$DIR/mushaf.xml" 2>/dev/null | head -12 | while IFS= read -r l; do say "    $l"; done

say "== نهاية اختبار الترقية =="
