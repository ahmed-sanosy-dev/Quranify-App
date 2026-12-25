#!/usr/bin/env bash
# ============================================================================
# صور الإشعارات والويدجت من جهاز أندرويد حقيقي (API 34) على test10.
# كل خطوة بتعمل dump للشجرة + صورة، والفشل ما بيوقفش الباقي.
# ============================================================================
set +e
APP=com.tarteel.app
# نشاط الإقلاع: بعد ما MainActivity اتحطت في الـmanifest (test18) بقت هي الـlauncher،
# و`am start -n AudioServiceActivity` بقى بيفشل (focus_app=FAIL في كل الخطوات،
# وقياس ١٥ ديسمبر: التطبيق ما فتحش خالص لحد ما الودجت اتضغط). فبنجيب الـlauncher
# المحلول من الباكدج، وبنرجع للقديم كاحتياطي.
ACT=$APP/.MainActivity
LACT="$(adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER $APP 2>/dev/null | tail -1 | tr -d '\r')"
case "$LACT" in
  */*) ACT="$LACT" ;;
esac
# الإقلاع الفعلي: monkey بيفتح نشاط الـLAUNCHER المحلول بنفسه، وده اللي بيشتغل
# بعد ما MainActivity بقت هي الـlauncher. `am start -n AudioServiceActivity`
# بقى بيفشل، و`resolve-activity` من غير `-a MAIN` بيرجع «No activity found» —
# وده اللي خلّى كل خطوات الواجهة تفشل في رن ١٥ ديسمبر (focus_app=FAIL، home_ok=NO).
start_app() {
  local f
  # monkey ما فتحش التطبيق في خطوة الأذان (قياس ١٥ ديسمبر: focus فضل على
  # nexuslauncher)، وresolve-activity بيرجع «No activity found» فـACT مش صالح.
  # بنفتح النشاط بالاسم الصريح ونتأكد من الـfocus قبل ما نرجع.
  adb shell am start -W -n "$APP/com.tarteel.app.MainActivity" > "$DIR/start_main.txt" 2>&1
  sleep 3
  f="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
  case "$f" in *"$APP"*) return 0 ;; esac
  adb shell am start -W -n "$ACT" > "$DIR/start_alt.txt" 2>&1
  sleep 3
  f="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
  case "$f" in *"$APP"*) return 0 ;; esac
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > "$DIR/start_monkey.txt" 2>&1
  sleep 2
  say "  start_fallback=$(tr '\n' ' ' < "$DIR/start_main.txt" 2>/dev/null | cut -c1-90)"
}
# مسار الـAPK: download-artifact بيحافظ على البنية تحت أقل أب مشترك،
# فالملف بيطلع في apk/build/... مش apk/... — بندوّر عليه بدل ما نفترض.
APK="${APK_PATH:-}"
[ -n "$APK" ] && [ -f "$APK" ] || APK="$(find . -name 'app-x86_64-release.apk' 2>/dev/null | head -1)"
[ -n "$APK" ] && [ -f "$APK" ] || APK="$(find . -name '*-release.apk' 2>/dev/null | head -1)"
# نطاق القياس: أزرار الإشعار والشاشة الكاملة بيتقفلوا لحد ما المشغّل الحقيقي يدخل
# (صوت قناة إشعار مش مشغّل، فالأزرار والشاشة على مسار بيتغيّر).
DO_ACTIONS="${DO_ACTIONS:-0}"
DO_FSI_ALLOWED="${DO_FSI_ALLOWED:-0}"
DO_SERVICE="${DO_SERVICE:-0}"
DO_THEMES="${DO_THEMES:-0}"
DO_DENIED="${DO_DENIED:-1}"
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
SUM="$DIR/summary.txt"; : > "$SUM"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; echo "$*" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
sum() { echo "$*" >> "$SUM"; echo "$*"; echo "$*" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }

# بصمة البيلد والهارنس في أول التقرير — عشان أي رقم يبقى معروف هو على إيه
APK_SHA="$(find . -name 'app_sha.txt' 2>/dev/null | head -1 | xargs cat 2>/dev/null | tr -d '\r\n')"
HARNESS_SHA="$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
say "== البيلد =="
say "  apk_sha=${APK_SHA:-UNKNOWN}"
say "  harness_sha=${HARNESS_SHA:-UNKNOWN}"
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
  local n="$1" a=0 sz
  while [ $a -lt 4 ]; do
    adb shell rm -f /sdcard/w.xml >/dev/null 2>&1
    adb shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
    sz="$(adb shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
    if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
      adb shell cat /sdcard/w.xml > "$DIR/$n.xml" 2>/dev/null
      say "  dump_$n=ok bytes=$sz"; return 0
    fi
    if [ $a -ge 1 ]; then adb shell pkill -f uiautomator >/dev/null 2>&1; fi
    adb shell am force-stop com.android.uiautomator >/dev/null 2>&1
    sleep 3; a=$((a + 1))
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$n.xml"; say "  dump_$n=FAIL"; return 1
}
shot() { adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png bytes=$(stat -c%s "$DIR/$1.png" 2>/dev/null)"; }
tap_ui() {
  local xy; xy="$(ui tap "$DIR/$1.xml" "$2" "${3:-contains}" "${4:-top}" 2>/dev/null)"
  if [ -n "$xy" ] && [ "$xy" != "NONE" ]; then set -- $xy; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; else echo NONE; fi
}
scroll_find() {
  local i=0
  # لفوق الأول: الإعدادات بتفضل في آخر موضع من الخطوة اللي قبلها (قياس ١٥ ديسمبر
  # ١٩:٠٠: الصفحة كانت في الآخر فـ«مواقيت الصلاة» و«الثيم» فوق ومش بيتلاقوا).
  for i in 1 2 3 4 5; do adb shell input swipe 540 700 540 1950 200 >/dev/null 2>&1; done
  sleep 1
  i=0
  while [ $i -lt "${2:-10}" ]; do
    dump sc >/dev/null 2>&1
    [ "$(ui has "$DIR/sc.xml" "$1" "${3:-contains}" 2>/dev/null)" = "YES" ] && return 0
    adb shell input swipe 540 1750 540 700 260 >/dev/null 2>&1; sleep 1; i=$((i + 1))
  done
  return 1
}
go_home() {
  local i=0 xy
  ensure_app >/dev/null 2>&1
  for i in 0 1 2 3 4 5; do
    dump gh >/dev/null 2>&1
    if [ "$(ui has "$DIR/gh.xml" "المفضلة" contains 2>/dev/null)" = "YES" ]; then
      xy="$(tap_ui gh "المفضلة" contains top)"
      say "  go_home=$xy"
      sleep 3
      return 0
    fi
    # الشريط السفلي موجود في كل شاشات التطبيق: المصحف هو الشاشة الرئيسية.
    if [ "$(ui has "$DIR/gh.xml" "المصحف" exact 2>/dev/null)" = "YES" ]; then
      xy="$(tap_ui gh "المصحف" exact bottom)"
      say "  go_home_tab=$xy"
      sleep 4
      continue
    fi
    # «رجوع» في صفحة القراءة مش بيستجيب للتاب (رن 49606160510: أربع ضغطات
    # والشجرة ما اتغيرتش)، فـBACK هو الأساس و«رجوع» محاولة واحدة بس.
    if [ $i -eq 0 ] && [ "$(ui has "$DIR/gh.xml" "رجوع" exact 2>/dev/null)" = "YES" ]; then
      xy="$(tap_ui gh "رجوع" exact top)"
      say "  go_home_roroo=$xy"
      sleep 3
      continue
    fi
    say "  go_home_back=$i"
    adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
    sleep 2
  done
  dump gh >/dev/null 2>&1
  if [ "$(ui has "$DIR/gh.xml" "المفضلة" contains 2>/dev/null)" = "YES" ]; then
    xy="$(tap_ui gh "المفضلة" contains top)"
    say "  go_home=$xy"
    sleep 3
    return 0
  fi
  say "  go_home=FAIL"
  return 1
}

tab_settings() {
  go_home
  dump nav >/dev/null 2>&1
  local xy; xy="$(tap_ui nav "الإعدادات" exact top)"
  [ "$xy" = "NONE" ] && { adb shell input tap 900 2280 >/dev/null 2>&1; say "  nav=coord"; } || say "  nav=ui $xy"
  sleep 5
}
# كل الحوارات اللي بتحجب الشجرة: «التطبيق مش بيستجيب» + حوار إذن الإشعارات.
# $1 = allow|deny (الافتراضي allow) — بيحدد نعمل إيه في حوار إذن الإشعارات.
dismiss_dialogs() {
  local mode="${1:-allow}" a=0 xy
  while [ $a -lt 5 ]; do
    dump dlg >/dev/null 2>&1
    if [ "$(ui has "$DIR/dlg.xml" "Close app" contains 2>/dev/null)" = "YES" ] ||
       [ "$(ui has "$DIR/dlg.xml" "isn't responding" contains 2>/dev/null)" = "YES" ] ||
       [ "$(ui has "$DIR/dlg.xml" "لا يستجيب" contains 2>/dev/null)" = "YES" ] ||
       [ "$(ui has "$DIR/dlg.xml" "Wait" exact 2>/dev/null)" = "YES" ]; then
      xy="$(tap_ui dlg "Wait" exact top)"
      [ "$xy" = "NONE" ] && xy="$(tap_ui dlg "Wait" contains top)"
      [ "$xy" = "NONE" ] && xy="$(tap_ui dlg "انتظار" contains top)"
      say "  dialog=anr tap=$xy"
      sleep 3; a=$((a+1)); continue
    fi
    if [ "$(ui has "$DIR/dlg.xml" "send you notifications" contains 2>/dev/null)" = "YES" ] ||
       [ "$(ui has "$DIR/dlg.xml" "إشعارات" contains 2>/dev/null)" = "YES" ]; then
      if [ "$mode" = "deny" ]; then
        xy="$(tap_ui dlg "Don" contains top)"
        [ "$xy" = "NONE" ] && xy="$(tap_ui dlg "لا تسمح" contains top)"
        say "  dialog=perm DENY tap=$xy"
      else
        xy="$(tap_ui dlg "Allow" exact top)"
        [ "$xy" = "NONE" ] && xy="$(tap_ui dlg "Allow" contains top)"
        [ "$xy" = "NONE" ] && xy="$(tap_ui dlg "السماح" contains top)"
        say "  dialog=perm ALLOW tap=$xy"
      fi
      sleep 3; a=$((a+1)); continue
    fi
    return 0
  done
  say "  dialog=still_open"
}

# قياس ١٥ ديسمبر: الاعتماد على شجرة الواجهة لوحدها بيغلط — شاشة اللانشر فيها
# عقد الودجت بـpackage=com.tarteel.app فبتتحسب «التطبيق فاتح» وهو مش فاتح (رن
# 49585464272: الخطوات ١-٣ اشتغلت على اللانشر وفتحت Lens). الحكم بقى من
# ResumedActivity/topResumedActivity، ومCurrentFocus كخط تاني.
focus_app() {
  local act win
  act="$(adb shell dumpsys activity activities 2>/dev/null | grep -E "topResumedActivity|ResumedActivity" | tr -d '\r')"
  case "$act" in *"$APP/"*) return 0 ;; esac
  win="$(adb shell dumpsys window 2>/dev/null | grep -E "mCurrentFocus|mFocusedApp" | tr -d '\r')"
  case "$win" in *"$APP/"*) return 0 ;; esac
  say "  focus_act=$(echo "$act" | tr '\n' ' ' | cut -c1-100)"
  return 1
}
ensure_app() {
  local i=0
  while [ $i -lt 4 ]; do
    dismiss_dialogs allow
    focus_app && { say "  focus_app=ok"; return 0; }
    say "  focus_app=retry$i"
    start_app
    sleep 12; i=$((i+1))
  done
  say "  focus_app=FAIL"
  return 1
}

notif_keys() { adb shell dumpsys notification --noredact 2>/dev/null | grep -oE "key=[^ ,]+" | grep -F "$APP" | sort -u | tr '\n' ' '; }
alarms_when() {
  adb shell dumpsys alarm > "$DIR/$1.txt" 2>/dev/null
  grep -oE "Alarm\{[^}]*com\.tarteel\.app\}" "$DIR/$1.txt" 2>/dev/null | grep -oE "(origWhen|when) [0-9]{10,}" | awk '{print $2}' | sort -n | uniq | tr '\n' ' '
}
set_clock() {
  local tgt="$1" now delta
  adb root >/dev/null 2>&1; sleep 1; adb wait-for-device >/dev/null 2>&1
  adb shell "date -d @$tgt" > /dev/null 2>&1
  now="$(adb shell date +%s 2>/dev/null | tr -d '\r')"; delta=$(( ${now:-0} - tgt ))
  if [ "${delta#-}" -gt 5 ]; then
    adb shell "date -u $(date -u -d "@$tgt" +%m%d%H%M%Y.%S)" > /dev/null 2>&1
    now="$(adb shell date +%s 2>/dev/null | tr -d '\r')"; delta=$(( ${now:-0} - tgt ))
  fi
  echo "$delta"
}
# ينطر مفتاح إشعار جديد ويطبع الثواني، أو NONE
wait_new_notif() {
  local limit="${1:-240}" keys_before t=0 now_keys k new
  keys_before="$(notif_keys)"
  echo "$keys_before" > "$DIR/keys_before_$2.txt"
  while [ $t -lt "$limit" ]; do
    sleep 6; t=$((t + 6))
    now_keys="$(notif_keys)"; new=""
    for k in $now_keys; do echo "$keys_before" | grep -qF "$k" || new="$new $k"; done
    if [ -n "$new" ]; then echo "$t|$(echo $new | awk '{print $1}')"; return 0; fi
  done
  echo "NONE|"
}
# سحب الودجت بحقن الحدث على مستوى /dev/input: ضغط مطوّل، تحريك على ١٤ خطوة،
# إفلات. input motionevent ما بينفعش (كل استدعاء جيستشر جديد)، وdraganddrop
# ما سحبش على المحاكي.
drag_widget() { # drag_widget <x> <y> <tx> <ty>
  local x=$1 y=$2 tx=$3 ty=$4 dev maxx maxy W H sx sy stx sty
  adb shell getevent -pl > "$DIR/getevent.txt" 2>&1
  dev="$(tr -d '\r' < "$DIR/getevent.txt" | awk '/^add device/{d=$4} /ABS_MT_POSITION_X/{print d; exit}')"
  maxx="$(tr -d '\r' < "$DIR/getevent.txt" | grep -m1 "ABS_MT_POSITION_X" | sed -n 's/.*max \([0-9]*\).*/\1/p')"
  maxy="$(tr -d '\r' < "$DIR/getevent.txt" | grep -m1 "ABS_MT_POSITION_Y" | sed -n 's/.*max \([0-9]*\).*/\1/p')"
  W="$(adb shell wm size 2>/dev/null | tr -d '\r' | sed -n 's/.*: \([0-9]*\)x\([0-9]*\).*/\1/p' | head -1)"
  H="$(adb shell wm size 2>/dev/null | tr -d '\r' | sed -n 's/.*: \([0-9]*\)x\([0-9]*\).*/\2/p' | head -1)"
  say "  drag_id=$(adb shell id 2>/dev/null | tr -d '\r' | cut -c1-40)"
  say "  drag_dev=${dev:-none} maxx=${maxx:-0} maxy=${maxy:-0} screen=${W:-0}x${H:-0}"
  if [ -z "$dev" ] || [ -z "$maxx" ] || [ -z "$maxy" ] || [ -z "$W" ] || [ -z "$H" ]; then
    say "  drag_sendevent=UNAVAILABLE"
    return 1
  fi
  sx=$(( x * maxx / W )); sy=$(( y * maxy / H ))
  stx=$(( tx * maxx / W )); sty=$(( ty * maxy / H ))
  say "  drag_dev_coords=$sx,$sy -> $stx,$sty"
  adb shell "D=$dev; SX=$sx; SY=$sy; TX=$stx; TY=$sty
sendevent \$D 3 47 0
sendevent \$D 3 57 1
sendevent \$D 3 53 \$SX
sendevent \$D 3 54 \$SY
sendevent \$D 1 330 1
sendevent \$D 0 0 0
sleep 1
i=1
while [ \$i -le 14 ]; do
  X=\$(( SX + (TX-SX)*i/14 )); Y=\$(( SY + (TY-SY)*i/14 ))
  sendevent \$D 3 53 \$X
  sendevent \$D 3 54 \$Y
  sendevent \$D 0 0 0
  sleep 0.08
  i=\$((i+1))
done
sleep 1
sendevent \$D 3 57 4294967295
sendevent \$D 1 330 0
sendevent \$D 0 0 0" > "$DIR/drag_sendevent.log" 2>&1
  say "  drag_sendevent_exit=$?"
  return 0
}

# حدود من نوع [x1,y1][x2,y2] أو (x1, y1, x2, y2) → «cx cy».
# ممنوع $(( $1 + $3 )) على نص فيه أقواس: bash بيطلع syntax error ويقفل السكربت.
center_of() { # center_of <bounds-string> -> "cx cy" أو NONE
  echo "$1" | grep -oE '[0-9]+' | head -4 | tr '\n' ' ' | awk '{if (NF==4) printf "%d %d", ($1+$3)/2, ($2+$4)/2; else print "NONE"}'
}

# آخر خطوة قبل الملخص: بنسجل آخر ٤٠ سطر من say.log جوه الدليل نفسه
final_dump() {
  tail -60 "$DIR/say.log" 2>/dev/null > "$DIR/say_tail.txt"
}
trap final_dump EXIT

# توسيع إشعار واحد جوه المجموعة: (١) نفتح المجموعة بسهم التوسيع الأول،
# (٢) نفتح الإشعار نفسه بسهمه (systemui:id/expand_button اللي في نفس صفه).
# قياس ١٩:٤٣: الدرج المفتوح بيسيب كل صف مطوي، فالأزرار مش بتبان غير بعد (٢).
expand_row_button() { # expand_row_button <xml> <anchor> -> "x y" أو NONE
  python3 - "$1" "$2" <<'PYX'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
anc=sys.argv[2]
def box(a):
    m=re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get('bounds') or "")
    return [int(v) for v in m.groups()] if m else None
rows=[]; btns=[]
for tag in re.findall(r'<node\b[^>]*>', t, re.S):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    b=box(a)
    if not b: continue
    v=(a.get('content-desc') or a.get('text') or '')
    rid=a.get('resource-id') or ''
    if anc in v and b[0] < 600: rows.append(b)
    if 'expand_button' in rid: btns.append(b)
if not rows:
    print("NONE"); sys.exit()
r=rows[0]; cy=(r[1]+r[3])//2
cand=[b for b in btns if b[1] <= cy+60 and b[3] >= cy-60 and b[0] > 700]
cand.sort(key=lambda b: (b[3]-b[1]))
if cand:
    b=cand[0]
    print("%d %d" % ((b[0]+b[2])//2, (b[1]+b[3])//2))
else:
    print("NONE")
PYX
}
capture_shade_item() { # capture_shade_item <tag> <anchorText>
  local tag="$1" anc="$2" grp row h1 h2
  adb shell cmd statusbar expand-notifications >/dev/null 2>&1
  sleep 3
  shot shade_${tag}_collapsed
  dump sh_${tag} >/dev/null 2>&1
  # (١) افتح المجموعة: أول expand_button في الشجرة
  grp="$(python3 - "$DIR/sh_${tag}.xml" <<'PYX'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
for tag in re.findall(r'<node\b[^>]*>', t, re.S):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    if 'expand_button' in (a.get('resource-id') or ''):
        m=re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get('bounds') or "")
        if m:
            b=[int(v) for v in m.groups()]
            print("%d %d" % ((b[0]+b[2])//2,(b[1]+b[3])//2)); break
PYX
)"
  say "  shade_group_expand=$grp"
  if [ -n "$grp" ] && [ "$grp" != "NONE" ]; then adb shell input tap $grp >/dev/null 2>&1; sleep 3; fi
  dump shg_${tag} >/dev/null 2>&1
  # (٢) افتح الإشعار نفسه
  row="$(expand_row_button "$DIR/shg_${tag}.xml" "$anc")"
  say "  shade_item_expand=$row (anchor=$anc)"
  if [ -n "$row" ] && [ "$row" != "NONE" ]; then adb shell input tap $row >/dev/null 2>&1; sleep 3; fi
  shot shade_${tag}_expanded
  dump shx_${tag} >/dev/null 2>&1
  h1="$(md5sum "$DIR/shade_${tag}_collapsed.png" 2>/dev/null | cut -d' ' -f1)"
  h2="$(md5sum "$DIR/shade_${tag}_expanded.png" 2>/dev/null | cut -d' ' -f1)"
  say "  expanded_differs=$([ "$h1" != "$h2" ] && echo YES || echo NO)"
  say "  action_buttons=$(grep -oE 'systemui:id/action[0-9]+' "$DIR/shx_${tag}.xml" 2>/dev/null | sort -u | tr '\n' ' ')"
  say "  action_texts=$(python3 - "$DIR/shx_${tag}.xml" <<'PYX'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
out=[]
for tag in re.findall(r'<node\b[^>]*>', t, re.S):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    rid=(a.get('resource-id') or '')
    v=(a.get('content-desc') or a.get('text') or '').strip()
    if v and ('action' in rid or 'btn' in rid or 'dismiss' in rid or 'mute' in rid or 'undo' in rid):
        out.append(v[:30])
print(" | ".join(out[:8]))
PYX
)"
  say "  shade_item_texts:"
  ui all "$DIR/shx_${tag}.xml" 2>/dev/null | grep -E "أذان|الفجر|كتم|إيقاف|الآن|now|hours|minutes" | head -8 | while IFS= read -r l; do say "    $l"; done
  # الكارت المخصص مش نص: العدّاد بيتقاس بالبكسل، فصورتين بينهم ١٠ ثواني
  shot shade_${tag}_open_a
  sleep 30
  shot shade_${tag}_open_b
  sleep 30
  shot shade_${tag}_open_c
  say "  open_md5=$(md5sum "$DIR/shade_${tag}_open_a.png" "$DIR/shade_${tag}_open_b.png" "$DIR/shade_${tag}_open_c.png" 2>/dev/null | cut -d' ' -f1 | tr '\n' ' ')"
  say "  open_card_texts:"
  ui all "$DIR/shx_${tag}.xml" 2>/dev/null | head -30 | while IFS= read -r l; do say "    $l"; done
}

capture_shade() { # capture_shade <tag>
  local tag="$1" eb h1 h2
  adb shell cmd statusbar expand-notifications >/dev/null 2>&1
  sleep 3
  shot shade_${tag}_collapsed
  # فتح الإشعار: دوس على سهم التوسيع. السحب لتحت جوه الدرج مبقاش بيفتح إشعار
  # على API 34، وكان بيطلع صورة «مفتوحة» مطابقة للمطوية بالبايت.
  dump sh_${tag} >/dev/null 2>&1
  eb="$(python3 - "$DIR/sh_${tag}.xml" <<'PYX'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
for tag in re.findall(r'<node\b[^>]*>', t, re.S):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    rid=a.get('resource-id') or ''
    if 'expand_button' in rid:
        m=re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get('bounds') or "")
        if m:
            b=[int(v) for v in m.groups()]
            print("%d %d" % ((b[0]+b[2])//2,(b[1]+b[3])//2)); break
PYX
)"
  say "  expand_button=${eb:-NONE}"
  if [ -n "$eb" ]; then adb shell input tap $eb >/dev/null 2>&1; sleep 2; fi
  shot shade_${tag}_expanded
  dump shx_${tag} >/dev/null 2>&1
  h1="$(md5sum "$DIR/shade_${tag}_collapsed.png" 2>/dev/null | cut -d' ' -f1)"
  h2="$(md5sum "$DIR/shade_${tag}_expanded.png" 2>/dev/null | cut -d' ' -f1)"
  say "  expanded_differs=$([ "$h1" != "$h2" ] && echo YES || echo NO)"
  say "  action_buttons=$(grep -oE 'systemui:id/action[0-9]+' "$DIR/shx_${tag}.xml" 2>/dev/null | sort -u | tr '\n' ' ')"
  sum "صور/$tag) expanded_differs=$([ "$h1" != "$h2" ] && echo YES || echo NO) action_buttons=$(grep -oE 'systemui:id/action[0-9]+' "$DIR/shx_${tag}.xml" 2>/dev/null | sort -u | wc -l)"
  adb shell dumpsys notification --noredact > "$DIR/notif_$tag.txt" 2>/dev/null
  say "  notif_$tag keys=$(notif_keys | cut -c1-120)"
  sed -n '1,200p' "$DIR/notif_$tag.txt" | grep -E "android.title|android.text|android.bigText|channel=|actions=" | tr -d '\r' | cut -c1-160 | head -10 | while IFS= read -r l; do say "    $l"; done
  adb shell cmd statusbar collapse >/dev/null 2>&1
  sleep 1
}

say "== ٠ · تجهيز =="
adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done' >/dev/null 2>&1
adb root >/dev/null 2>&1; sleep 2; adb wait-for-device >/dev/null 2>&1
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
# الشبكة: من غيرها التلاوة ما بتحمّلش وإشعار المشغّل مالوش وجود أصلاً
adb shell svc wifi enable >/dev/null 2>&1
adb shell svc data enable >/dev/null 2>&1
sleep 6
say "  ping_8888=$(adb shell ping -c2 -W3 8.8.8.8 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-200)"
say "  ping_dns=$(adb shell ping -c1 -W3 google.com 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-160)"
say "  net_ok=$(adb shell ping -c1 -W3 8.8.8.8 2>&1 | grep -c "1 received")"
# ICMP ممكن يكون ممنوع والشبكة شغالة: بنجرب HTTPS فعليًا
say "  https_curl=$(adb shell 'command -v curl >/dev/null 2>&1 && curl -sS -m 10 -o /dev/null -w "%{http_code}" https://example.com || echo NO_CURL' 2>&1 | tr -d '\r' | cut -c1-40)"
say "  https_wget=$(adb shell 'toybox wget -O /dev/null https://example.com 2>&1 | tail -1' 2>&1 | tr -d '\r' | cut -c1-120)"
say "  dns1=$(adb shell getprop net.dns1 2>&1 | tr -d '\r' | cut -c1-40)"
say "  connectivity:"
adb shell dumpsys connectivity 2>/dev/null | grep -E "NetworkAgentInfo|VALIDATED|everValidated|lastValidated" | head -6 | tr -d '\r' | cut -c1-170 | while IFS= read -r l; do say "    $l"; done
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell settings put global auto_time 0 >/dev/null 2>&1
adb shell settings put global auto_time_zone 0 >/dev/null 2>&1
say "  api=$(adb shell getprop ro.build.version.sdk | tr -d '\r') tz=$(adb shell getprop persist.sys.timezone | tr -d '\r')"
say "  launcher_activity=$(adb shell cmd package resolve-activity --brief -c android.intent.category.LAUNCHER $APP 2>/dev/null | tail -1 | tr -d '\r')"
say "  main_intent=$(adb shell dumpsys package $APP 2>/dev/null | grep -A2 "android.intent.action.MAIN" | head -4 | tr -d '\r' | tr '\n' ' ' | cut -c1-200)"
adb uninstall $APP >/dev/null 2>&1
adb install -r -d "$APK" > "$DIR/install.log" 2>&1
say "  install=$(tail -1 "$DIR/install.log" | tr -d '\r')"
if ! adb shell pm list packages 2>/dev/null | grep -q tarteel; then
  say "  FATAL: التطبيق مش مثبّت — apk=$APK"
  sum "FATAL: التطبيق مش مثبّت (apk=$APK) — كل الصور تحت باطلة"
  exit 1
fi
adb shell cmd appops set $APP POST_NOTIFICATION allow >/dev/null 2>&1
adb shell cmd appops set $APP SCHEDULE_EXACT_ALARM allow >/dev/null 2>&1
# إذن الإشعارات بالـgrant مش بالـappops بس: من غير كده نافذة «Allow ترتيل to send
# you notifications?» بتطلع عند أول فتح وبتغطي الشاشة، وضغطة الودجت الساخنة
# بتضرب عليها (قياس ١٣ ديسمبر: after_tap_texts = نافذة الإذن).
adb shell pm grant $APP android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
# شاشة الأذان الكاملة (full-screen intent) محتاجة إذن على API 34 — من غير كده
# الإشعار بيطلع عادي ومفيش شاشة بتغطي الشاشة/القفل.
adb shell cmd appops set $APP USE_FULL_SCREEN_INTENT allow >/dev/null 2>&1
adb shell pm grant $APP android.permission.USE_FULL_SCREEN_INTENT >/dev/null 2>&1
say "  fsi_permission=$(adb shell cmd appops get $APP USE_FULL_SCREEN_INTENT 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-70)"
# استثناء البطارية: isIgnoringBatteryOptimizations = وجود الباكدج في deviceidle whitelist.
say "  batt_perm_declared=$(adb shell dumpsys package $APP 2>/dev/null | grep -c "REQUEST_IGNORE_BATTERY_OPTIMIZATIONS")"
say "  batt_whitelist_before=$(adb shell dumpsys deviceidle whitelist 2>/dev/null | grep -c "com.tarteel.app")"
# التغيير والقراءة التانية بعد ما التطبيق يفتح (شوف batt_inapp تحت).
say "  notif_grant=$(adb shell dumpsys package $APP 2>/dev/null | grep -m1 "POST_NOTIFICATIONS: granted" | tr -d '\r' | cut -c1-90)"
say "  notif=$(adb shell appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
# root عشان نقدر نقرا /data/data/$APP/shared_prefs (من غير root الأمر بيرجع فاضي
# والقياس يطلع كدب). وبنمسح اللوج قبل أول تشغيل عشان نلقط كل سطور Dart من أول لحظة.
adb root >/dev/null 2>&1
sleep 4
say "  adb_root_whoami=$(adb shell whoami 2>/dev/null | tr -d '\r')"
adb logcat -c >/dev/null 2>&1
# ترقية من test18: نكتب prefs قديمة (بدون text_version) قبل أول تشغيل، عشان
# نتأكد إن test19 بيعيد كتابة النص لوحده (TEXT_VERSION) من غير ما المستخدم يمسح حاجة.
OLDXML="$DIR/old_prefs_test18.xml"
cat > "$OLDXML" <<'OLDEOF'
<?xml version='1.0' encoding='utf-8' standalone='yes' ?>
<map>
    <int name="ayah" value="128" />
    <string name="footer">النحل · آية ١٢٨</string>
    <string name="title">آية اليوم</string>
    <string name="body">إِنَّ ٱللَّهَ مَعَ ٱلَّذِينَ ٱتَّقَواْ وَّٱلَّذِينَ هُم مُّحۡسِنُونَ</string>
    <int name="surah" value="16" />
</map>
OLDEOF
adb push "$OLDXML" /data/local/tmp/old_prefs.xml >/dev/null 2>&1
adb shell "mkdir -p /data/data/$APP/shared_prefs" >/dev/null 2>&1
adb shell "cp /data/local/tmp/old_prefs.xml /data/data/$APP/shared_prefs/tarteel_widget.xml" >/dev/null 2>&1
APPUID="$(adb shell stat -c %u /data/data/$APP 2>/dev/null | tr -d '\r')"
adb shell "chown $APPUID:$APPUID /data/data/$APP/shared_prefs/tarteel_widget.xml" >/dev/null 2>&1
adb shell "chmod 660 /data/data/$APP/shared_prefs/tarteel_widget.xml" >/dev/null 2>&1
adb shell "restorecon /data/data/$APP/shared_prefs/tarteel_widget.xml" >/dev/null 2>&1
say "  upgrade_seed_appuid=$APPUID"
say "  upgrade_seed_bytes=$(adb shell "wc -c /data/data/$APP/shared_prefs/tarteel_widget.xml 2>/dev/null" | tr -d '\r' | awk '{print $1}')"
say "  upgrade_seed_has_text_version=$(adb shell "grep -c text_version /data/data/$APP/shared_prefs/tarteel_widget.xml 2>/dev/null" | tr -d '\r')"
start_app
sleep 20
ensure_app
dump home >/dev/null 2>&1
# الـprefs بعد أول فتح للتطبيق وقبل تركيب الودجت: بيفصل «التطبيق ما كتبش» عن
# «الودجت ما قراش». الكتابة بتحصل في main() قبل runApp، فبعد 20 ثانية لازم تكون خلصت.
adb shell "cat /data/data/$APP/shared_prefs/tarteel_widget.xml 2>/dev/null" > "$DIR/prefs_after_launch.xml" 2>&1
say "  prefs_after_launch_bytes=$(wc -c < "$DIR/prefs_after_launch.xml")"
say "  prefs_after_launch=$(tr '\n' ' ' < "$DIR/prefs_after_launch.xml" | cut -c1-300)"
adb logcat -d > "$DIR/logcat_after_launch.txt" 2>/dev/null
say "  logs_after_launch_widget:"
grep -iE "TarteelWidget|tarteel\.widget|home_widget|widget payload|publish widget|update ok|update failed|MissingPlugin|takePendingVerse" "$DIR/logcat_after_launch.txt" 2>/dev/null | tail -20 | cut -c1-190 | while IFS= read -r l; do say "    $l"; done
say "  home_ok=$(ui has "$DIR/home.xml" "الفاتحة" contains 2>/dev/null)"
# استثناء البطارية: شيت «حماية الأذان» بيقرا PowerManager.isIgnoringBatteryOptimizations
# بنفسه، فبنقرا النص من الشجرة قبل وبعد الـwhitelist — دليل من جوه التطبيق.
batt_inapp() { # batt_inapp <tag>
  tab_settings
  if scroll_find "حماية الأذان" 10 contains; then
    say "  batt_${1}_sheet_tap=$(tap_ui sc "حماية الأذان" contains top)"
    sleep 7
    dump "batt_$1" >/dev/null 2>&1
    # البنود مرتّبة بالناقص الأول وليها شارات، فبنطبع الشيت كله عشان نربط
    # اسم كل بند بالنص اللي جنبه، وبنشوف عنوان «الأذان محمي» لو التلاتة تمام.
    say "  batt_${1}_header=$(ui text "$DIR/batt_$1.xml" "الأذان محمي" | head -1)"
    say "  batt_${1}_rows:"
    ui all "$DIR/batt_$1.xml" 2>/dev/null | head -24 | while IFS= read -r l; do say "    $l"; done
    adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
    sleep 3
  else
    say "  batt_${1}_sheet=NOT_FOUND — الشيت مش موجود في الإعدادات"
  fi
}
batt_inapp before
adb shell cmd deviceidle whitelist +$APP >/dev/null 2>&1
adb shell cmd appops set $APP REQUEST_IGNORE_BATTERY_OPTIMIZATIONS allow >/dev/null 2>&1
sleep 3
say "  batt_whitelist_after=$(adb shell dumpsys deviceidle whitelist 2>/dev/null | grep -c "com.tarteel.app")"
say "  batt_appops_after=$(adb shell cmd appops get $APP REQUEST_IGNORE_BATTERY_OPTIMIZATIONS 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-60)"
batt_inapp after

# ------------------------------------------------ ١ · تذكير مناسبة هجرية
# فحص HTTPS حقيقي: فقدان ICMP مش دليل على فشل HTTPS. بنفتح صفحة في Chrome
# وبنقرا الشجرة — ده اللي بيقول النت شغال ولا لأ.
adb shell am start -a android.intent.action.VIEW -d "https://example.com" >/dev/null 2>&1
sleep 14
dump net1 >/dev/null 2>&1
say "  https_example_domain=$(ui has "$DIR/net1.xml" "Example Domain" contains 2>/dev/null)"
say "  https_error_text=$(ui has "$DIR/net1.xml" "ERR_" contains 2>/dev/null)"
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 3

say "== ١ · تذكير مناسبة هجرية =="
tab_settings
if scroll_find "التذكيرات" 12 contains; then
  say "  reminders_row=$(tap_ui sc "التذكيرات" contains top)"
  sleep 7
  dump rem
  say "  reminders_page_nodes:"
  ui all "$DIR/rem.xml" 2>/dev/null | head -30 | while IFS= read -r l; do say "    $l"; done
  shot reminders_page
  # شغّل أول مفتاح تذكير في الصفحة
  XY="$(ui tapcheck "$DIR/rem.xml" "عاشوراء" 2>/dev/null)"
  say "  hijri_switch_ashura=$XY"
  if [ "$XY" != "NONE" ]; then
    set -- $XY; adb shell input tap "$1" "$2" >/dev/null 2>&1
    sleep 6
    dump rem2 >/dev/null 2>&1
    shot reminders_after_toggle
    H_ALARMS="$(alarms_when a_hijri)"
    say "  alarms_after_hijri_toggle=$(echo $H_ALARMS | wc -w) whens=$(echo $H_ALARMS | cut -c1-120)"
    FIRST_H="$(echo $H_ALARMS | awk '{print $1}')"
    if [ -n "$FIRST_H" ]; then
      say "  clock_delta=$(set_clock $(( FIRST_H / 1000 - 45 )))"
      R="$(wait_new_notif 240 hijri)"
      say "  fired=$(echo $R | cut -d'|' -f1)s key=$(echo $R | cut -d'|' -f2)"
      [ "$(echo $R | cut -d'|' -f1)" != "NONE" ] && capture_shade hijri
      sum "1) تذكير هجري: alarms=$(echo $H_ALARMS | wc -w) fired_after=$(echo $R | cut -d'|' -f1)s"
    else
      sum "1) تذكير هجري: FAIL — مفيش ألارم اتسجل"
    fi
  else
    sum "1) تذكير هجري: FAIL — مفيش مفتاح في صفحة التذكيرات"
  fi
else
  say "  reminders_row=NOT_FOUND"
  sum "1) تذكير هجري: FAIL — صف التذكيرات مش ظاهر"
fi

# ---------------------------------------------------------- ٢ · تذكير الورد
say "== ٢ · تذكير الورد =="
ensure_app
tab_settings
dump st0 >/dev/null 2>&1
say "  settings_nodes:"
ui all "$DIR/st0.xml" 2>/dev/null | head -20 | while IFS= read -r l; do say "    $l"; done
if scroll_find "تذكير الورد اليومي" 12 contains; then
  say "  wird_toggle=$(tap_ui sc "تذكير الورد اليومي" contains top)"
  sleep 4
  dismiss_dialogs allow
  sleep 4
  dump wird >/dev/null 2>&1
  ui text "$DIR/wird.xml" "كل يوم الساعة" | while IFS= read -r l; do say "    $l"; done
  W_ALL="$(alarms_when a_wird)"
  say "  alarms=$(echo $W_ALL | wc -w) whens=$(echo $W_ALL | cut -c1-160)"
  W_FIRST="$(echo $W_ALL | awk '{print $1}')"
  if [ -n "$W_FIRST" ]; then
    say "  clock_delta=$(set_clock $(( W_FIRST / 1000 - 45 )))"
    R="$(wait_new_notif 240 wird)"
    say "  fired=$(echo $R | cut -d'|' -f1)s key=$(echo $R | cut -d'|' -f2)"
    [ "$(echo $R | cut -d'|' -f1)" != "NONE" ] && capture_shade wird
    sum "2) تذكير الورد: alarms=$(echo $W_ALL | wc -w) fired_after=$(echo $R | cut -d'|' -f1)s"
  else
    sum "2) تذكير الورد: FAIL — مفيش ألارم"
  fi
else
  say "  wird_row=NOT_FOUND"; sum "2) تذكير الورد: FAIL — الصف مش ظاهر"
fi

# ------------------------------------------------------------- ٣ · إشعار أذان
say "== ٣ · إشعار الأذان =="
ensure_app
# كارت الأذان لازم يتصوّر في الثيم الفاتح كمان: نحوّل الثيم قبل الرشقة.
# لوب الثيمات بعد كده بيغيّر الثيم لكل واحد، فصور الودجت مش بتتأثر.
tab_settings
if scroll_find "الثيم" 8 contains; then
  dump tht0 >/dev/null 2>&1
  say "  adhan_card_theme_tap=$(tap_ui tht0 "ورق المصحف" contains top)"
  sleep 5
fi
tab_settings
if scroll_find "مواقيت الصلاة" 12 contains; then
  say "  prayer=$(tap_ui sc "مواقيت الصلاة" contains top)"
  sleep 8
  dump p0 >/dev/null 2>&1
  shot prayer_times_page
  say "  prayer_times_nodes:"
  ui all "$DIR/p0.xml" 2>/dev/null | head -22 | while IFS= read -r l; do say "    $l"; done
  # التفعيل: مفتاح جنب اسم «الفجر» في قائمة المواقيت (سويتش على شمال الصف).
  fajr="$(tap_ui p0 "أذان الفجر" exact top)"
  [ "$fajr" = "NONE" ] && fajr="$(tap_ui p0 "الفجر" contains top)"
  say "  fajr_switch=$fajr"
  sleep 4
  dismiss_dialogs allow
  sleep 5
  # (٣أ) المسار اللي بيشتغل للمستخدم العادي: USE_FULL_SCREEN_INTENT مرفوض.
  adb shell cmd appops set $APP USE_FULL_SCREEN_INTENT ignore >/dev/null 2>&1
  sleep 2
  say "  fsi_state_denied=$(adb shell cmd appops get $APP USE_FULL_SCREEN_INTENT 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-70)"
  A_ALL="$(alarms_when a_adhan)"
  say "  alarms=$(echo $A_ALL | wc -w) whens=$(echo $A_ALL | cut -c1-160)"
  A_FIRST="$(echo $A_ALL | awk '{print $1}')"
  adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
  sleep 2
  if [ -n "$A_FIRST" ]; then
    say "  clock_delta=$(set_clock $(( A_FIRST / 1000 - 45 )))"
    # الجهاز مقفول قبل الأذان: ده اللي بيبان للمستخدم العادي.
    # لازم قفل شاشة (سحب) يكون مفعّل، وإلا WAKEUP بيرجع للانشر على طول
    # (رن 49730058731: mDreamingLockscreen=false و mCurrentFocus=nexuslauncher،
    #  فالصورة طلعت هوم مش قفل — القياس كان باطل).
    say "  keyguard_enable=$(adb shell settings put secure lockscreen.disabled 0 2>&1; adb shell locksettings set-disabled false 2>&1 | tr -d '\r' | tr '\n' ' ')"
    sleep 2
    adb shell input keyevent KEYCODE_SLEEP >/dev/null 2>&1
    sleep 6
    LC_BEFORE="$(adb logcat -d 2>/dev/null | wc -l)"
    R="$(wait_new_notif 240 adhan)"
    say "  fired=$(echo $R | cut -d'|' -f1)s key=$(echo $R | cut -d'|' -f2)"
    if [ "$(echo $R | cut -d'|' -f1)" != "NONE" ]; then
      adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
      sleep 3
      shot adhan_lockscreen_fsi_denied
      dump lk1 >/dev/null 2>&1
      say "  lockscreen_focus_denied=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-110)"
      say "  lockscreen_texts:"
      ui all "$DIR/lk1.xml" 2>/dev/null | head -14 | while IFS= read -r l; do say "    $l"; done
      # قفل الشاشة: الكارت وزر «إيقاف الأذان» لازم يبانوا من غير فتح القفل.
      say "  keyguard_state=$(adb shell dumpsys window 2>/dev/null | grep -m1 -E 'mDreamingLockscreen|mShowingLockscreen' | tr -d '\r' | cut -c1-90)"
      say "  lockscreen_card=$(grep -c 'الأذان يُبثّ الآن' "$DIR/lk1.xml" 2>/dev/null)"
      say "  lockscreen_stop_btn=$(grep -c 'إيقاف الأذان' "$DIR/lk1.xml" 2>/dev/null)"
      say "  lockscreen_mute_btn=$(grep -c 'كتم' "$DIR/lk1.xml" 2>/dev/null)"
      adb shell dumpsys notification --noredact > "$DIR/notif_lockscreen.txt" 2>/dev/null
      say "  lockscreen_visibility=$(grep -oE 'visibility=[A-Z_]+' "$DIR/notif_lockscreen.txt" | head -3 | tr '\n' ' ')"
      say "  lockscreen_adhan_records=$(grep -c 'channel=adhan_' "$DIR/notif_lockscreen.txt" 2>/dev/null)"
      say "  lockscreen_prayer_name=$(grep -oE '(الفجر|الظهر|العصر|المغرب|العشاء)' "$DIR/lk1.xml" 2>/dev/null | head -3 | tr '\n' ' ')"
      say "  lockscreen_small_icon=$(grep -oE 'icon=Icon\([^)]*\)' "$DIR/notif_lockscreen.txt" 2>/dev/null | head -2 | tr '\n' ' ')"
      say "  keyguard_showing=$(adb shell dumpsys window 2>/dev/null | grep -m1 -E 'isKeyguardShowing|mKeyguardShowing|mCurrentFocus' | tr -d '\r' | cut -c1-110)"
      # (قفل ١) دوسة «كتم» على الكارت المطوي من غير ما نفتح القفل ولا نوسّع
      adb shell dumpsys audio > "$DIR/audio_lk_before.txt" 2>/dev/null
      say "  lk_audio_before=$(grep 'AudioPlaybackConfiguration' "$DIR/audio_lk_before.txt" | grep 'USAGE_ALARM' | head -1 | tr -d '\r' | grep -oE 'piid:[0-9]+|state:[a-z]+' | tr '\n' ' ')"
      LKM="$(ui tap "$DIR/lk1.xml" "كتم" exact bottom)"
      [ "$LKM" = "NONE" ] && LKM="$(ui tap "$DIR/lk1.xml" "كتم" contains bottom)"
      say "  lockscreen_mute_tap=$LKM"
      if [ "$LKM" != "NONE" ] && [ -n "$LKM" ]; then
        adb shell input tap $LKM >/dev/null 2>&1
        sleep 6
        adb shell dumpsys audio > "$DIR/audio_lk_mute.txt" 2>/dev/null
        say "  lockscreen_audio_mute=$(grep 'AudioPlaybackConfiguration' "$DIR/audio_lk_mute.txt" | grep 'USAGE_ALARM' | head -1 | tr -d '\r' | grep -oE 'piid:[0-9]+|state:[a-z]+' | tr '\n' ' ')"
        adb shell dumpsys notification --noredact > "$DIR/notif_lk_mute.txt" 2>/dev/null
        say "  lockscreen_mute_countdown=$(grep -o 'باقي[^)]*' "$DIR/notif_lk_mute.txt" 2>/dev/null | head -1)"
        dump lk2 >/dev/null 2>&1
        shot lockscreen_after_mute
        say "  lockscreen_after_mute_texts:"
        ui all "$DIR/lk2.xml" 2>/dev/null | grep -E "مكتوم|باقي|فتح|كتم|إيقاف" | head -8 | while IFS= read -r l; do say "    $l"; done
        LKU="$(ui tap "$DIR/lk2.xml" "فتح الصوت" contains bottom)"
        [ "$LKU" = "NONE" ] && LKU="$(ui tap "$DIR/lk2.xml" "فتح" exact bottom)"
        say "  lockscreen_unmute_tap=$LKU"
        if [ "$LKU" != "NONE" ] && [ -n "$LKU" ]; then
          adb shell input tap $LKU >/dev/null 2>&1
          sleep 6
          adb shell dumpsys audio > "$DIR/audio_lk_unmute.txt" 2>/dev/null
          say "  lockscreen_audio_unmute=$(grep 'AudioPlaybackConfiguration' "$DIR/audio_lk_unmute.txt" | grep 'USAGE_ALARM' | head -1 | tr -d '\r' | grep -oE 'piid:[0-9]+|state:[a-z]+' | tr '\n' ' ')"
          adb shell dumpsys notification --noredact > "$DIR/notif_lk_unmute.txt" 2>/dev/null
          say "  lockscreen_unmute_countdown=$(grep -o 'باقي[^)]*' "$DIR/notif_lk_unmute.txt" 2>/dev/null | head -1)"
        fi
      fi
      # (قفل ٢) توسيع الكارت الكامل على شاشة القفل: ٣ أزرار + العدّاد
      EXP="$(ui tap "$DIR/lk1.xml" "Expand" contains bottom)"
      [ "$EXP" = "NONE" ] && EXP="$(ui tap "$DIR/lk1.xml" "توسيع" contains bottom)"
      say "  lockscreen_expand_tap=$EXP"
      if [ "$EXP" != "NONE" ] && [ -n "$EXP" ]; then
        adb shell input tap $EXP >/dev/null 2>&1
        sleep 4
        dump lk3 >/dev/null 2>&1
        shot lockscreen_expanded
        say "  lockscreen_expanded_stop=$(grep -c 'إيقاف الأذان' "$DIR/lk3.xml" 2>/dev/null) mute=$(grep -c 'كتم' "$DIR/lk3.xml" 2>/dev/null) fatah=$(grep -c 'فتح' "$DIR/lk3.xml" 2>/dev/null)"
        say "  lockscreen_expanded_countdown=$(grep -o 'باقي[^)]*' "$DIR/lk3.xml" 2>/dev/null | head -1)"
        say "  lockscreen_expanded_texts:"
        ui all "$DIR/lk3.xml" 2>/dev/null | grep -E "الأذان|باقي|إيقاف|كتم|فتح" | head -10 | while IFS= read -r l; do say "    $l"; done
      fi
      adb shell wm dismiss-keyguard >/dev/null 2>&1
      sleep 3
      say "  keyguard_dismissed_focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-110)"
      adb shell dumpsys audio > "$DIR/audio_adhan_fire.txt" 2>/dev/null
      say "  adhan_player_denied=$(grep -F "AudioPlaybackConfiguration" "$DIR/audio_adhan_fire.txt" | grep -F "usage=USAGE_NOTIFICATION" | head -1 | tr -d '\r' | grep -oE "piid:[0-9]+|state:[a-z]+|sampleRate=[0-9]+" | tr '\n' ' ')"
      capture_shade_item adhan "الأذان يُبثّ الآن"
      # «كتم» لازم يتداس والتطبيق شغّال والكارت موجود، مش بعد ما الأذان يخلص
      MUTE="$(ui tap "$DIR/shx_adhan.xml" "كتم" contains bottom 2>/dev/null)"
      say "  mute_btn_live=$MUTE"
      if [ "$MUTE" != "NONE" ] && [ -n "$MUTE" ] && [ "$DO_ACTIONS" = "1" ]; then
        adb shell input tap $MUTE >/dev/null 2>&1
        sleep 6
        adb shell dumpsys notification --noredact > "$DIR/notif_after_mute.txt" 2>/dev/null
        say "  mute_card_still=$(grep -c 'channel=adhan_' "$DIR/notif_after_mute.txt" 2>/dev/null)"
        say "  mute_card_texts=$(grep -oE 'android\.(title|text|subText)=String \([^)]*\)' "$DIR/notif_after_mute.txt" 2>/dev/null | head -4 | tr '\n' ' ')"
        dump shm >/dev/null 2>&1
        shot shade_adhan_after_mute
        say "  mute_tree_texts:"
        ui all "$DIR/shm.xml" 2>/dev/null | grep -E "مكتوم|باقي|كتم|إيقاف" | head -6 | while IFS= read -r l; do say "    $l"; done
        adb shell dumpsys audio > "$DIR/audio_after_mute.txt" 2>/dev/null
        say "  audio_after_mute=$(grep 'AudioPlaybackConfiguration' "$DIR/audio_after_mute.txt" | grep 'USAGE_ALARM' | head -1 | tr -d '\r' | grep -oE 'piid:[0-9]+|state:[a-z]+|mutedState:[a-z]+' | tr '\n' ' ')"
        say "  stream_alarm_after_mute=$(grep -A2 '^- STREAM_ALARM' "$DIR/audio_after_mute.txt" 2>/dev/null | tr -d '\r' | tr '\n' ' ' | cut -c1-110)"
        sleep 15
        adb shell dumpsys audio > "$DIR/audio_after_mute2.txt" 2>/dev/null
        say "  audio_after_mute_15s=$(grep 'AudioPlaybackConfiguration' "$DIR/audio_after_mute2.txt" | grep 'USAGE_ALARM' | head -1 | tr -d '\r' | grep -oE 'piid:[0-9]+|state:[a-z]+|mutedState:[a-z]+' | tr '\n' ' ')"
        say "  stream_alarm_after_mute_15s=$(grep -A2 '^- STREAM_ALARM' "$DIR/audio_after_mute2.txt" 2>/dev/null | tr -d '\r' | tr '\n' ' ' | cut -c1-110)"
        say "  mute_countdown=$(grep -o 'باقي[^)]*' "$DIR/notif_after_mute.txt" 2>/dev/null | head -1)"
        # فك الكتم: الصوت لازم يرجع من نفس المكان، مش يبدأ من الأول.
        UM="$(ui tap "$DIR/shm.xml" "فتح الصوت" contains bottom 2>/dev/null)"
        [ "$UM" = "NONE" ] && UM="$(ui tap "$DIR/shm.xml" "فتح" contains bottom 2>/dev/null)"
        say "  unmute_btn=$UM"
        if [ "$UM" != "NONE" ] && [ -n "$UM" ]; then
          adb shell input tap $UM >/dev/null 2>&1
          sleep 6
          adb shell dumpsys audio > "$DIR/audio_after_unmute.txt" 2>/dev/null
          say "  audio_after_unmute=$(grep 'AudioPlaybackConfiguration' "$DIR/audio_after_unmute.txt" | grep 'USAGE_ALARM' | head -1 | tr -d '\r' | grep -oE 'piid:[0-9]+|state:[a-z]+|mutedState:[a-z]+' | tr '\n' ' ')"
          say "  stream_alarm_after_unmute=$(grep -A2 '^- STREAM_ALARM' "$DIR/audio_after_unmute.txt" 2>/dev/null | tr -d '\r' | tr '\n' ' ' | cut -c1-110)"
          adb shell dumpsys notification --noredact > "$DIR/notif_after_unmute.txt" 2>/dev/null
          say "  unmute_countdown=$(grep -o 'باقي[^)]*' "$DIR/notif_after_unmute.txt" 2>/dev/null | head -1)"
          say "  unmute_card_texts=$(grep -oE 'android\.(title|text|subText)=String \([^)]*\)' "$DIR/notif_after_unmute.txt" 2>/dev/null | head -4 | tr '\n' ' ')"
          dump shu >/dev/null 2>&1
          shot shade_adhan_after_unmute
          say "  unmute_tree_texts:"
          ui all "$DIR/shu.xml" 2>/dev/null | grep -E "مكتوم|باقي|كتم|فتح|إيقاف" | head -6 | while IFS= read -r l; do say "    $l"; done
        fi
      fi
      # (٠) الصوت لازم يطلع من خدمة التطبيق بـUSAGE_ALARM، مش من قناة الإشعار.
      adb shell dumpsys audio > "$DIR/audio_proof_a.txt" 2>/dev/null
      say "  audio_alarm_a=$(grep 'AudioPlaybackConfiguration' "$DIR/audio_proof_a.txt" | grep 'USAGE_ALARM' | head -2 | tr -d '\r' | grep -oE 'piid:[0-9]+|u/pid:[0-9]+/[0-9]+|usage=USAGE_ALARM|state:[a-z]+' | tr '\n' ' ')"
      say "  audio_notif_a=$(grep 'AudioPlaybackConfiguration' "$DIR/audio_proof_a.txt" | grep 'USAGE_NOTIFICATION' | head -2 | tr -d '\r' | grep -oE 'piid:[0-9]+|u/pid:[0-9]+/[0-9]+|state:[a-z]+' | tr '\n' ' ')"
      say "  adhan_service_log=$(grep -c 'AdhanPlaybackService' "$DIR/logcat_full.txt" 2>/dev/null)"
      adb shell dumpsys notification --noredact > "$DIR/notif_proof_a.txt" 2>/dev/null
      say "  notif_texts_a=$(grep -oE 'android\.text=String \(.*\)' "$DIR/notif_proof_a.txt" | head -3 | tr '\n' ' ')"
      say "  notif_small_icon=$(grep -oE 'icon=Icon\([^)]*\)' "$DIR/notif_proof_a.txt" | head -2 | tr '\n' ' ')"
      say "  card_prayer_name_a=$(grep -oE '(الفجر|الظهر|العصر|المغرب|العشاء)' "$DIR/notif_proof_a.txt" | head -3 | tr '\n' ' ')"
      sleep 10
      adb shell dumpsys notification --noredact > "$DIR/notif_proof_b.txt" 2>/dev/null
      say "  notif_texts_b=$(grep -oE 'android\.text=String \(.*\)' "$DIR/notif_proof_b.txt" | head -3 | tr '\n' ' ')"
      say "  countdown_changed=$([ "$(grep -oE 'android\.text=String \(.*\)' "$DIR/notif_proof_a.txt" | head -3 | tr '\n' ' ')" != "$(grep -oE 'android\.text=String \(.*\)' "$DIR/notif_proof_b.txt" | head -3 | tr '\n' ' ')" ] && echo YES || echo NO)"
      adb shell dumpsys audio > "$DIR/audio_proof_b.txt" 2>/dev/null
      say "  audio_alarm_b=$(grep 'AudioPlaybackConfiguration' "$DIR/audio_proof_b.txt" | grep 'USAGE_ALARM' | head -2 | tr -d '\r' | grep -oE 'piid:[0-9]+|u/pid:[0-9]+/[0-9]+|usage=USAGE_ALARM|state:[a-z]+' | tr '\n' ' ')"
      say "  adhan_when_a=$(grep -oE 'when=[0-9]+' "$DIR/notif_proof_a.txt" | head -1) adhan_when_b=$(grep -oE 'when=[0-9]+' "$DIR/notif_proof_b.txt" | head -1)"
      # (ج) الكارت بيمشي لما الأذان يخلص: نستنى لحد ما مشغّل USAGE_ALARM يقف.
      played=0
      while [ $played -lt 30 ]; do
        sleep 20; played=$((played + 1))
        adb shell dumpsys audio > "$DIR/audio_poll.txt" 2>/dev/null
        if ! grep -F 'usage=USAGE_ALARM' "$DIR/audio_poll.txt" | grep -qE 'state:(started|paused)'; then break; fi
      done
      say "  adhan_audio_ended_after_s=$((played * 20))"
      adb shell dumpsys notification --noredact > "$DIR/notif_after_end.txt" 2>/dev/null
      say "  adhan_records_after_end=$(grep -c 'channel=adhan_' "$DIR/notif_after_end.txt" 2>/dev/null)"
      shot after_adhan_end
      # (د) «كتم»: بيعيد الأذان بعد ٥ دقايق ولا بيشيل الكارت بس؟
      MUTE="$(ui tap "$DIR/shx_adhan.xml" "كتم" contains bottom 2>/dev/null)"
      say "  mute_btn=$MUTE"
      if [ "$MUTE" != "NONE" ] && [ -n "$MUTE" ] && [ "$DO_ACTIONS" = "9" ]; then
        adb shell dumpsys alarm > "$DIR/alarm_before_mute.txt" 2>/dev/null
        say "  alarms_before_mute=$(alarms_when alarm_before_mute | wc -w)"
        adb shell input tap $MUTE >/dev/null 2>&1
        sleep 5
        adb shell dumpsys alarm > "$DIR/alarm_after_mute.txt" 2>/dev/null
        say "  alarms_after_mute=$(alarms_when alarm_after_mute | wc -w) whens_after_mute=$(alarms_when alarm_after_mute | cut -c1-120)"
        say "  mute_fired_again_after_s=NONE"
        for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14; do
          sleep 30
          adb shell dumpsys notification --noredact > "$DIR/notif_mute_poll.txt" 2>/dev/null
          w="$(grep -oE 'when=[0-9]+' "$DIR/notif_mute_poll.txt" | head -1)"
          if [ -n "$w" ] && [ "$w" != "$(grep -oE 'when=[0-9]+' "$DIR/notif_after_end.txt" | head -1)" ]; then
            say "  mute_fired_again_after_s=$((i * 30)) new_when=$w"
            shot after_mute_refire
            break
          fi
        done
      fi
      adb shell dumpsys notification --noredact > "$DIR/notif_full_adhan.txt" 2>/dev/null
      say "  adhan_actions_block:"
      python3 - "$DIR/notif_full_adhan.txt" <<'PYX' | while IFS= read -r l; do say "    $l"; done
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
blocks=re.split(r"(?=NotificationRecord\\()", t)
for b in blocks:
    if 'channel=adhan_' in b:
        m=re.search(r"actions=\{(.*?)\n\}", b, re.S)
        print(m.group(0)[:900] if m else "actions=NONE")
        for k in ("android.subText","android.showChronometer","android.chronometerCountDown","android.infoText","when=","showWhen"):
            ln=[l.strip() for l in b.splitlines() if k in l]
            print("%s -> %s" % (k, ln[0][:120] if ln else "MISSING"))
        break
PYX
      say "  adhan_fields=$(python3 - "$DIR/notif_full_adhan.txt" <<'PYX'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
blocks=re.split(r"(?=NotificationRecord\()", t)
for b in blocks:
    if 'channel=adhan_' in b:
        act=re.findall(r'\[\d\] "([^"]+)"', b)
        sub=re.findall(r"android\.subText=(.*)", b)
        ch=re.findall(r"showChronometer=(\w+)", b)
        cc=re.findall(r"chronometerCountDown=(\w+)", b)
        wn=re.findall(r"when=(\d+)", b)
        tx=re.findall(r"android\.text=String \((.*?)\)", b)
        print("actions=%s | subText=%s | showChronometer=%s | countDown=%s | when=%s | text=%s" % (act, sub[0].strip() if sub else "?", ch[0] if ch else "?", cc[0] if cc else "?", wn[0] if wn else "?", tx[0] if tx else ""))
        break
PYX
)"
      say "  adhan_title_body=$(python3 - "$DIR/notif_full_adhan.txt" <<'PYX'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
blocks=re.split(r"(?=NotificationRecord\()", t)
for b in blocks:
    if 'com.tarteel.app' in b and ('adhan_' in b or 'أذان' in b):
        ti=re.findall(r"android\.title=String \((.*?)\)\n", b)
        tx=re.findall(r"android\.text=String \((.*?)\)\n", b)
        ch=re.findall(r"channel=([a-z_]+)", b)
        if ti or tx:
            print("channel=%s title=%r text=%r" % (ch[0] if ch else "?", ti[0] if ti else "", tx[0] if tx else ""))
            break
PYX
)"
      say "  adhan_notif_channel=$(grep -oE "id=5[0-9]+ tag=null[^:]{0,60}: Notification\(channel=[a-z_]+" "$DIR/notif_adhan.txt" 2>/dev/null | head -1)"
      # (١) أزرار الإشعار: العناوين من الشجرة بعد التوسيع، والدوس مرة واحدة من الدرج.
      say "  adhan_action_titles:"
      ui all "$DIR/shx_adhan.xml" 2>/dev/null | grep -E "إيقاف|كتم|وقف|صامت" | head -6 | while IFS= read -r l; do say "    $l"; done
      AB="SKIPPED"
      if [ "$DO_ACTIONS" = "1" ]; then
        AB="$(ui tap "$DIR/shx_adhan.xml" "إيقاف" contains bottom 2>/dev/null)"
        [ "$AB" = "NONE" ] && AB="$(ui tap "$DIR/shx_adhan.xml" "كتم" contains bottom 2>/dev/null)"
        adb shell dumpsys audio > "$DIR/audio_before_stop.txt" 2>/dev/null
        say "  audio_before_stop=$(grep -F "AudioPlaybackConfiguration" "$DIR/audio_before_stop.txt" | grep -F "usage=USAGE_NOTIFICATION" | head -1 | tr -d '\r' | grep -oE "piid:[0-9]+|state:[a-z]+" | tr '\n' ' ')"
      fi
      say "  adhan_stop_btn=$AB"
      if [ "$AB" != "NONE" ] && [ -n "$AB" ]; then
        adb shell input tap $AB >/dev/null 2>&1
        sleep 6
        adb logcat -d 2>/dev/null | tail -n +$((LC_BEFORE + 1)) > "$DIR/after_action_click.txt" 2>/dev/null
        say "  after_click_main_activity_starts=$(grep -cE "START u0 \{com\.tarteel\.app/" "$DIR/after_action_click.txt" 2>/dev/null)"
        say "  after_click_app_proc_starts=$(grep -cE "Start proc [0-9]+:com\.tarteel\.app" "$DIR/after_action_click.txt" 2>/dev/null)"
        say "  after_click_focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-110)"
        adb shell dumpsys audio > "$DIR/audio_after_stop.txt" 2>/dev/null
        say "  audio_after_stop=$(grep -F "AudioPlaybackConfiguration" "$DIR/audio_after_stop.txt" | grep -F "usage=USAGE_NOTIFICATION" | head -1 | tr -d '\r' | grep -oE "piid:[0-9]+|state:[a-z]+" | tr '\n' ' ')"
        say "  audio_notif_stopped_count=$(grep -F "AudioPlaybackConfiguration" "$DIR/audio_after_stop.txt" | grep -F "usage=USAGE_NOTIFICATION" | grep -c "state:stopped" 2>/dev/null)"
        adb shell dumpsys notification --noredact > "$DIR/notif_after_stop.txt" 2>/dev/null
        say "  notif_after_stop_tarteel_records=$(grep -c "pkg=com.tarteel.app" "$DIR/notif_after_stop.txt" 2>/dev/null)"
        say "  notif_after_stop_adhan_present=$(grep -c "أذان الفجر" "$DIR/notif_after_stop.txt" 2>/dev/null)"
        shot after_adhan_stop
      elif [ "$DO_ACTIONS" != "1" ]; then
        say "  adhan_stop_btn=DEFERRED — الأزرار بتتقاس لما المشغّل الحقيقي يدخل (صوت قناة إشعار دلوقتي)"
      else
        say "  adhan_stop_btn=NOT_FOUND — مش هدوس بالإحداثيات من غير نص؛ الأثر مش مقاس"
      fi
      # (٢) القنوات بالمعرّف: صامتة ولا بصوت.
      adb shell dumpsys notification_manager > "$DIR/channels.txt" 2>/dev/null
      say "  channels_by_id:"
      grep -oE "NotificationChannel\{mId='[^']+'.{0,600}" "$DIR/channels.txt" 2>/dev/null | grep -E "mId='(downloads|reminder|adhan_[a-z_]+)'" | while IFS= read -r l; do
        say "    $(echo "$l" | grep -oE "mId='[^']+'|mImportance=[0-9]+|mSound=[^,]*|mVibrationEnabled=[a-z]+" | tr '\n' ' ')"
      done
      # (٣ب) نفس الإشعار لكن USE_FULL_SCREEN_INTENT مسموح — الفرق هو الدليل.
      if [ "$DO_FSI_ALLOWED" = "1" ]; then
      adb shell cmd appops set $APP USE_FULL_SCREEN_INTENT allow >/dev/null 2>&1
      sleep 2
      say "  fsi_state_allowed=$(adb shell cmd appops get $APP USE_FULL_SCREEN_INTENT 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-70)"
      A2_ALL="$(alarms_when a_adhan2)"
      A2="$(echo $A2_ALL | awk '{print $1}')"
      say "  alarms2=$(echo $A2_ALL | wc -w) whens2=$(echo $A2_ALL | cut -c1-120)"
      adb shell cmd statusbar collapse >/dev/null 2>&1
      adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
      if [ -n "$A2" ]; then
        say "  clock_delta2=$(set_clock $(( A2 / 1000 - 45 )))"
        adb shell input keyevent KEYCODE_SLEEP >/dev/null 2>&1
        sleep 6
        R2="$(wait_new_notif 240 adhan2)"
        say "  fired2=$(echo $R2 | cut -d'|' -f1)s"
        adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
        sleep 3
        shot adhan_fullscreen
        dump fs1 >/dev/null 2>&1
        say "  fullscreen_focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-110)"
        say "  fullscreen_texts:"
        ui all "$DIR/fs1.xml" 2>/dev/null | head -12 | while IFS= read -r l; do say "    $l"; done
        say "  fullscreen_has_stop=$(ui has "$DIR/fs1.xml" "إيقاف" contains 2>/dev/null)"
      else
        say "  alarms2=NONE — مفيش ألارم تاني للشاشة الكاملة"
      fi
      else
        say "  fullscreen=DEFERRED — الشاشة الكاملة بتتقاس لما تتبني مع المشغّل"
      fi
      sum "3) إشعار الأذان: fired_after=$(echo $R | cut -d'|' -f1)s | channel=$(grep -oE "channel=[a-z_]+" "$DIR/notif_adhan.txt" 2>/dev/null | sort -u | grep adhan | head -1) | fsi_denied=$(adb shell cmd appops get $APP USE_FULL_SCREEN_INTENT 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-40)"
    else
      sum "3) إشعار الأذان: FAIL — مفيش إشعار خلال ٢٤٠ ثانية"
    fi
  else
    sum "3) إشعار الأذان: FAIL — مفيش ألارم"
  fi
else
  sum "3) إشعار الأذان: FAIL — صفحة المواقيت مش ظاهرة"
fi

# ------------------------------------- ٤ · إشعار المشغّل (أزرار التحكم)
say "== ٤ · إشعار المشغّل =="
go_home
dump h2 >/dev/null 2>&1
say "  home_nodes_for_player:"
ui all "$DIR/h2.xml" 2>/dev/null | head -10 | while IFS= read -r l; do say "    $l"; done
say "  net=$(adb shell ping -c1 -W2 8.8.8.8 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-100)"
say "  surah_row=$(tap_ui h2 "الفاتحة" contains top)"
sleep 8
# قبل الضغط على تشغيل: الدرج مقفول والتركيز على التطبيق. من غير كده الضغطة
# بتفتح درج الإشعارات وs2 بيطلع شاشة الدرج مش المشغّل.
adb shell cmd statusbar collapse >/dev/null 2>&1
sleep 2
ensure_app
sleep 3
dump s1 >/dev/null 2>&1
say "  focus_before_play=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-100)"
# exact مش contains: «تشغيل» كجزء من نص بيلقط «قائمة التشغيل» في الشريط العلوي
# (y=202) والضغطة هناك بتفتح درج الإشعارات بدل ما تشغّل.
PLAY="$(tap_ui s1 "تشغيل" exact top)"
say "  play_button=$PLAY"
sleep 20
dump s2 >/dev/null 2>&1
say "  play_state=$(ui text "$DIR/s2.xml" "إيقاف مؤقت" | head -1)"
say "  player_error=$(ui text "$DIR/s2.xml" "جرّب تاني" | head -1)"
if [ "$(ui has "$DIR/s2.xml" "إيقاف مؤقت" contains 2>/dev/null)" != "YES" ]; then
  say "  play_retry=1 (focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-80))"
  adb shell cmd statusbar collapse >/dev/null 2>&1
  sleep 2
  ensure_app
  sleep 3
  dump s2 >/dev/null 2>&1
  PLAY2="$(tap_ui s2 "تشغيل" exact top)"
  say "  play_button_retry=$PLAY2"
  sleep 15
  dump s2b >/dev/null 2>&1
  say "  play_state_after_retry=$(ui text "$DIR/s2b.xml" "إيقاف مؤقت" | head -1)"
fi
# حالة التشغيل الحقيقية من النظام مش من الواجهة: media_session + audio
adb shell dumpsys media_session > "$DIR/media_session.txt" 2>/dev/null
say "  media_session_state=$(grep -oE "state=(PLAYING|PAUSED|ERROR|NONE|BUFFERING|STOPPED)\([0-9]+\)" "$DIR/media_session.txt" 2>/dev/null | sort -u | tr '\n' ' ')"
say "  media_session_lines=$(grep -c "com.tarteel.app" "$DIR/media_session.txt" 2>/dev/null)"
grep -E "com.tarteel.app|state=PlaybackState|playbackState" "$DIR/media_session.txt" 2>/dev/null | head -6 | tr -d '\r' | cut -c1-150 | while IFS= read -r l; do say "    $l"; done
adb shell dumpsys audio > "$DIR/audio_player.txt" 2>/dev/null
say "  audio_started=$(grep -c "state:started" "$DIR/audio_player.txt" 2>/dev/null)"
capture_shade player
adb shell dumpsys notification --noredact 2>/dev/null | grep -oE "template=[A-Za-z.\$]+|channel=[a-z_]+" | sort | uniq -c | head -8 | while IFS= read -r l; do say "    notif_$l"; done
shot player_screen
say "  media_actions=$(grep -oE 'systemui:id/action[0-9]+' "$DIR/shx_player.xml" 2>/dev/null | sort -u | wc -l)"
sum "4) إشعار المشغّل: media_state=$(grep -oE "state=(PLAYING|PAUSED|ERROR|NONE|BUFFERING|STOPPED)\([0-9]+\)" "$DIR/media_session.txt" 2>/dev/null | sort -u | tr '\n' ' ') | audio_started=$(grep -c "state:started" "$DIR/audio_player.txt" 2>/dev/null) | pause_btn=$(ui has "$DIR/s2.xml" "إيقاف مؤقت" contains 2>/dev/null) | action_buttons=$(grep -oE 'systemui:id/action[0-9]+' "$DIR/shx_player.xml" 2>/dev/null | sort -u | wc -l) | keys=$(notif_keys | cut -c1-90)"

# --------------------------------------------------------------- ٥ · الويدجت
say "== ٥ · الويدجت على الشاشة الرئيسية =="
adb shell cmd statusbar collapse >/dev/null 2>&1
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 3
dump w0 >/dev/null 2>&1
shot home_before_widget
say "  home_nodes_before:"
ui all "$DIR/w0.xml" 2>/dev/null | head -12 | while IFS= read -r l; do say "    $l"; done
# ضغطة طويلة على مساحة فاضية
dismiss_dialogs allow
adb shell input swipe 540 1100 540 1100 1200 >/dev/null 2>&1
sleep 3
dump w1 >/dev/null 2>&1
shot home_longpress
say "  longpress_nodes:"
ui all "$DIR/w1.xml" 2>/dev/null | head -20 | while IFS= read -r l; do say "    $l"; done
W_TAP="$(tap_ui w1 "Widgets" contains top)"
say "  widgets_menu=$W_TAP"
if [ "$W_TAP" = "NONE" ]; then W_TAP="$(tap_ui w1 "الويدجت" contains top)"; say "  widgets_menu_ar=$W_TAP"; fi
sleep 4
dump w2 >/dev/null 2>&1
shot widget_picker
say "  picker_nodes:"
ui all "$DIR/w2.xml" 2>/dev/null | head -25 | while IFS= read -r l; do say "    $l"; done
APP_TAP=NONE
for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
  dump wp >/dev/null 2>&1
  if [ "$(ui has "$DIR/wp.xml" "ترتيل" contains 2>/dev/null)" = "YES" ]; then
    APP_TAP="$(tap_ui wp "ترتيل" contains top)"; say "  picker_found_at_scroll=$i"; break
  fi
  adb shell input swipe 540 1800 540 700 300 >/dev/null 2>&1
  sleep 1
done
say "  app_in_picker=$APP_TAP"
sleep 4
dump w3 >/dev/null 2>&1
shot widget_preview
say "  preview_nodes:"
ui all "$DIR/w3.xml" 2>/dev/null | head -25 | while IFS= read -r l; do say "    $l"; done
PREV="$(python3 - "$DIR/w3.xml" <<'PYX'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
def box(a):
    m=re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get('bounds') or "")
    return [int(v) for v in m.groups()] if m else None
found={}
for tag in re.findall(r'<node\b[^>]*>', t, re.S):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    rid=a.get('resource-id') or ''
    for w in ('widget_preview_container','widget_preview'):
        if rid.endswith(w) and w not in found:
            b=box(a)
            if b: found[w]=b
b=found.get('widget_preview_container') or found.get('widget_preview')
print("[%d,%d][%d,%d]" % tuple(b) if b else "NONE")
PYX
)"
say "  preview_bounds=$PREV"
ADD_BTN="$(tap_ui w3 "Add" contains top)"
say "  add_button=$ADD_BTN"
if [ "$ADD_BTN" != "NONE" ]; then
  sleep 4
  dump w3b >/dev/null 2>&1
  shot widget_after_add
fi
# الأوامر المتاحة على input (بنكتبها قبل أي محاولة سحب، عشان تتحفظ مهما حصل)
timeout 30 adb shell input > "$DIR/input_usage.txt" 2>&1
say "  input_usage_probe_exit=$?"
# لو ما قدرناش نقرا حدود المعاينة، بنستخدم إحداثيات الصندوق المعروف على pixel_6:
# [57,1556][1023,2142] → النص (540,1849)
if [ "$PREV" = "NONE" ] || [ -z "$PREV" ]; then
  PREV="[57,1556][1023,2142]"
  say "  preview_bounds=FALLBACK $PREV"
fi
CENTER="$(center_of "${PREV:-NONE}")"
say "  preview_center=$CENTER"
if [ "$CENTER" != "NONE" ] && [ -n "$CENTER" ]; then
  set -- $CENTER
  X=$1; Y=$2
  say "  drag_from=$X $Y"
  say "  input_usage=$(tr '\n' ' ' < "$DIR/input_usage.txt" | tr -d '\r' | cut -c1-240)"
  timeout 40 adb shell input draganddrop $X $Y 540 900 2000 > "$DIR/drag_draganddrop.log" 2>&1
  sleep 6
  dump w4 >/dev/null 2>&1
  if [ "$(ui has "$DIR/w4.xml" "آية اليوم من ترتيل" contains 2>/dev/null)" = "YES" ]; then
    say "  draganddrop=FAIL ($(tr '\n' ' ' < "$DIR/drag_draganddrop.log" | cut -c1-120)) — بنجرّب sendevent"
    drag_widget $X $Y 540 900
    sleep 6
    dump w4 >/dev/null 2>&1
  else
    say "  draganddrop=OK"
  fi
fi
dump w4 >/dev/null 2>&1
adb shell dumpsys appwidget > "$DIR/appwidget.txt" 2>/dev/null
say "  appwidget_tarteel_lines=$(grep -c "com.tarteel.app" "$DIR/appwidget.txt" 2>/dev/null)"
say "  appwidget_bound:"
grep -A4 "com.tarteel.app" "$DIR/appwidget.txt" 2>/dev/null | grep -E "provider|host|appWidgetId|bound|package" | head -8 | while IFS= read -r l; do say "    $l"; done
if [ "$(ui has "$DIR/w4.xml" "آية اليوم من ترتيل" contains 2>/dev/null)" = "YES" ]; then
  say "  widget_still_in_picker=YES — بنجرّب ضغط مطوّل على المعاينة نفسه"
  PB="$(ui bounds "$DIR/w4.xml" "آية اليوم من ترتيل" contains 2>/dev/null)"
  say "  preview_tile_bounds=$PB"
fi
sleep 6
shot widget_placed
# الودجت بعد الإفلات بيفضل في وضع تحجيم (مقابض زرقاء) وشجرة accessibility فاضية،
# فبنلمس مساحة فاضية تحت عشان نخرج، وبعدها نصوّر الشاشة الرئيسية ونضغط على الودجت.
adb shell input tap 540 1450 >/dev/null 2>&1
sleep 4
dump w4 >/dev/null 2>&1
shot widget_home
say "  widget_home_texts:"
ui all "$DIR/w4.xml" 2>/dev/null | head -20 | while IFS= read -r l; do say "    $l"; done
say "  widget_home_ayat=$(ui has "$DIR/w4.xml" "يُسْرًا" contains 2>/dev/null)"
say "  widget_home_android_only=$(ui text "$DIR/w4.xml" "أندرويد" | head -1)"
# الحجم التاني للودجت (٢×٢): من وضع التحجيم نسحب المقبض الأيمن لليسار.
# أحمد رفض شكل الودجت، فمحتاجين نشوف الحجمين.
WB="$(ui bounds "$DIR/w4.xml" "آية" contains 2>/dev/null)"
say "  widget_size1_bounds=$WB"
adb shell input swipe 540 830 540 830 1000 >/dev/null 2>&1
sleep 3
adb shell input swipe 1023 830 560 830 900 >/dev/null 2>&1
sleep 3
adb shell input tap 540 1500 >/dev/null 2>&1
sleep 4
dump w4b >/dev/null 2>&1
shot widget_home_2x2
say "  widget_size2_texts:"
ui all "$DIR/w4b.xml" 2>/dev/null | head -12 | while IFS= read -r l; do say "    $l"; done
say "  widget_size2_bounds=$(ui bounds "$DIR/w4b.xml" "آية" contains 2>/dev/null)"
# الضغط على الودجت في الحالة العادية — ممنوع force-stop هنا: بيحط التطبيق في
# stopped state والنظام بيعطّل الودجت والـPendingIntent بتاعه، فالضغطة تبقى بلا معنى.
say "  api_level=$(adb shell getprop ro.build.version.sdk | tr -d '\r')"
# أ) ضغطة عادية والتطبيق حي في الخلفية (مفيش kill): بنبعته للخلفية الأول عشان
#    ما نختبرش «استئناف شاشة المشغّل» بدل ما نختبر الودجت.
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 3
dismiss_dialogs allow
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 2
say "  focus_before_widget_tap=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-100)"
WWC="$(center_of "$(ui bounds "$DIR/w4.xml" "آية" contains 2>/dev/null)")"
[ "$WWC" = "NONE" ] && WWC="540 800"
say "  warm_tap_at=$WWC"
adb shell input tap $WWC >/dev/null 2>&1
sleep 12
shot after_widget_tap
dump w5 >/dev/null 2>&1
# محتوى الودجت: هل التطبيق كتب «آية اليوم» في SharedPreferences ولا الودجت على الافتراضي؟
adb shell "cat /data/data/$APP/shared_prefs/tarteel_widget.xml 2>/dev/null" > "$DIR/widget_prefs.xml" 2>&1
say "  widget_prefs_bytes=$(wc -c < "$DIR/widget_prefs.xml")"
adb logcat -d > "$DIR/logcat_full.txt" 2>/dev/null
say "  logcat_full_bytes=$(wc -c < "$DIR/logcat_full.txt")"
say "  logcat_flutter_lines=$(grep -ciE "flutter|tarteel\.widget|home_widget" "$DIR/logcat_full.txt" 2>/dev/null)"
say "  logcat_dart_widget_all:"
grep -iE "flutter|tarteel\.widget|home_widget|widget payload|publish widget|update ok|update failed|MissingPlugin|takePendingVerse|pending\(boot\)|nav ready" "$DIR/logcat_full.txt" 2>/dev/null | tail -30 | cut -c1-200 | while IFS= read -r l; do say "    $l"; done
say "  widget_prefs=$(tr '\n' ' ' < "$DIR/widget_prefs.xml" | cut -c1-320)"
# قيم الودجت من الـprefs نفسها (مصدر الحكم لمطابقة النص) — بتتقرا بالـroot.
WBODY="$(sed -n 's:.*name="body">\([^<]*\)</string>.*:\1:p' "$DIR/widget_prefs.xml" 2>/dev/null | head -1)"
WTITLE="$(sed -n 's:.*name="title">\([^<]*\)</string>.*:\1:p' "$DIR/widget_prefs.xml" 2>/dev/null | head -1)"
WFOOT="$(sed -n 's:.*name="footer">\([^<]*\)</string>.*:\1:p' "$DIR/widget_prefs.xml" 2>/dev/null | head -1)"
WSURA="$(sed -n 's:.*name="surah" value="\([0-9]*\)".*:\1:p' "$DIR/widget_prefs.xml" 2>/dev/null | head -1)"
WAYA="$(sed -n 's:.*name="ayah" value="\([0-9]*\)".*:\1:p' "$DIR/widget_prefs.xml" 2>/dev/null | head -1)"
say "  prefs_title=$WTITLE"
say "  prefs_body=$WBODY"
say "  prefs_footer=$WFOOT"
say "  prefs_surah=$WSURA ayah=$WAYA"
say "  prefs_text_version=$(sed -n 's:.*name="text_version">\([^<]*\)</string>.*:\1:p' "$DIR/widget_prefs.xml" 2>/dev/null | head -1)"
say "  prefs_body_head20=$(printf '%s' "$WBODY" | cut -c1-20)"
# سلسلة اللوج بتتحسب في آخر الرن (بعد الدوس البارد) — شوف chain_final تحت.
# قبل كده كانت بتتحسب هنا، فحلقات الحالة الباردة (pending(boot) وnotifyDart)
# كانت دايمًا بتطلع صفر لأنها بتحصل بعد الدوس البارد.
say "  widget_logcat:"
adb logcat -d 2>/dev/null | grep -iE "TarteelWidget|tarteel.widget|widget update" | tail -10 | cut -c1-190 | while IFS= read -r l; do say "    $l"; done
say "  widget_saved_true=$(adb logcat -d 2>/dev/null | grep -c "TarteelWidget: buildViews saved=true")"
say "  widget_seeded=$(adb logcat -d 2>/dev/null | grep "widget payload seeded" | tail -2 | cut -c1-170)"
say "  widget_update_ok=$(adb logcat -d 2>/dev/null | grep "update ok len=" | tail -2 | cut -c1-170)"
say "  widget_pending_boot=$(adb logcat -d 2>/dev/null | grep "pending(boot)" | tail -2 | cut -c1-170)"
say "  widget_nav_ready=$(adb logcat -d 2>/dev/null | grep -i "nav ready" | tail -2 | cut -c1-170)"
say "  widget_click_intent=$(adb logcat -d 2>/dev/null | grep "TarteelWidget: click intent" | tail -1 | cut -c1-160)"
say "  widget_crash=$(adb logcat -d 2>/dev/null | grep -cE "FATAL EXCEPTION|AndroidRuntime.*tarteel")"
say "  app_start_events=$(adb logcat -d 2>/dev/null | grep -E "ActivityManager.*com.tarteel.app|Start proc.*tarteel" | tail -4 | cut -c1-170 | tr '\n' ';')"
say "  focus_after_widget_tap=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-110)"
say "  after_tap_texts:"
ui all "$DIR/w5.xml" 2>/dev/null | head -25 | while IFS= read -r l; do say "    $l"; done
# ب) am kill (مش force-stop): بيقتل العملية من غير stopped state.
# لازم التطبيق يبقى في الخلفية عشان am kill يشتغل، فبنبعته للخلفية الأول.
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 3
# قتل حقيقي: am kill ما بيقتلش تطبيق عنده AudioService في المقدمة (قياس ١٣ ديسمبر:
# الـpid فضل زي ما هو فالدوس كان على تطبيق حي والقياس باطل). بنقتل بالـroot ونتأكد.
KPID="$(adb shell pidof $APP 2>/dev/null | tr -d '\r' | awk '{print $1}')"
say "  app_pid_before_kill=$KPID"
if [ -n "$KPID" ]; then
  adb shell "kill -9 $KPID" >/dev/null 2>&1
  sleep 5
  if [ -n "$(adb shell pidof $APP 2>/dev/null | tr -d '\r')" ]; then
    adb shell "su 0 kill -9 $KPID" >/dev/null 2>&1
    sleep 3
  fi
fi
KAFTER="$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
say "  app_pid_after_kill=$KAFTER"
say "  cold_start_valid=$([ -z "$KAFTER" ] && echo YES || echo NO)"
WC="$(center_of "$(ui bounds "$DIR/w4.xml" "آية" contains 2>/dev/null)")"
[ "$WC" = "NONE" ] && WC="540 800"
say "  cold_tap_at=$WC"
adb shell input tap $WC >/dev/null 2>&1
sleep 12
shot after_widget_tap_kill
shot reading_page_cold
dump w6 >/dev/null 2>&1
# مطابقة النص: نص الآية اللي في الودجت (من الـprefs) لازم يظهر حرفيًا في صفحة القراءة.
if [ -n "$WBODY" ]; then
  say "  reading_page_has_body_exact=$(ui has "$DIR/w6.xml" "$WBODY" exact 2>/dev/null)"
  say "  reading_page_has_body_head20=$(ui has "$DIR/w6.xml" "$(printf '%s' "$WBODY" | cut -c1-20)" contains 2>/dev/null)"
  say "  reading_page_body_hits:"
  ui text "$DIR/w6.xml" "$(printf '%s' "$WBODY" | cut -c1-20)" 2>/dev/null | head -3 | while IFS= read -r l; do say "    $l"; done
  # فرق الحروف بالأكواد: لو النص مش حرفي، ده اللي بيقول المصدرين فين بالظبط.
  RPV="$(ui text "$DIR/w6.xml" "$(printf '%s' "$WBODY" | cut -c1-20)" 2>/dev/null | head -1 | sed -E "s/^'(.*)' box=.*$/\1/")"
  say "  reading_page_body_raw=$RPV"
  python3 - "$WBODY" "$RPV" >> "$DIR/say.log" 2>&1 <<'PYEOF'
import sys
a, b = sys.argv[1], sys.argv[2]
if a == b:
    print("  body_diff=NONE (نص الودجت = نص صفحة القراءة حرفيًا)")
else:
    print("  body_diff_len widget=%d page=%d" % (len(a), len(b)))
    shown = 0
    for i, (x, y) in enumerate(zip(a, b)):
        if x != y:
            print("  body_diff_at_%d widget=%r U+%04X page=%r U+%04X" % (i, x, ord(x), y, ord(y)))
            shown += 1
            if shown >= 6:
                break
    if shown == 0:
        print("  body_diff=prefix_equal (الفرق بعد نهاية الأقصر)")
PYEOF
else
  say "  reading_page_has_body_exact=NA (prefs_body فاضي)"
fi
# سلسلة اللوج كاملة بعد الدوس البارد: كل حلقة بعددها وبأول سطر منها.
adb logcat -d > "$DIR/logcat_final.txt" 2>/dev/null
say "  logcat_final_bytes=$(wc -c < "$DIR/logcat_final.txt")"
for MK in "refresh requested" "update called body_len=" "update ok len=" "prefs written by widget" "buildViews" "launched from widget" "takePendingVerse {" "widget verse pending(boot)=" "notifyDart verse="; do
  KEY="$(printf '%s' "$MK" | tr ' ={' '___')"
  say "  chain_final[${KEY}]_count=$(grep -cF "$MK" "$DIR/logcat_final.txt" 2>/dev/null)"
  say "  chain_final[${KEY}]_first=$(grep -F "$MK" "$DIR/logcat_final.txt" 2>/dev/null | head -1 | cut -c1-190)"
done
say "  focus_after_tap_kill=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-110)"
say "  after_tap_kill_texts:"
ui all "$DIR/w6.xml" 2>/dev/null | head -20 | while IFS= read -r l; do say "    $l"; done
sum "5ب) الودجت بعد التركيب: ayat_in_tree=$(ui has "$DIR/w4.xml" "يُسْرًا" contains 2>/dev/null) | focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-70)"
sum "5) الويدجت: محاولة من ${PREV:-none} | placed_text=$(ui has "$DIR/w4.xml" "آية" contains 2>/dev/null) | focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-70)"
say "  home_after_place:"
ui all "$DIR/w4.xml" 2>/dev/null | head -30 | while IFS= read -r l; do say "    $l"; done
say "  widget_text_lines:"
ui text "$DIR/w4.xml" "آية" | while IFS= read -r l; do say "    $l"; done
ui text "$DIR/w4.xml" "أندرويد" | while IFS= read -r l; do say "    ANDROID_ONLY $l"; done
# دوس على الويدجت
WT="$(ui text "$DIR/w4.xml" "آية" | head -1)"
say "  widget_text_found=$WT"
WTB="$(ui bounds "$DIR/w4.xml" "آية" contains 2>/dev/null)"
say "  widget_bounds=$WTB"
WTC="$(center_of "${WTB:-NONE}")"
say "  widget_center=$WTC"
if [ "$WTC" != "NONE" ] && [ -n "$WTC" ]; then
  set -- $WTC
  adb shell input tap $1 $2 >/dev/null 2>&1
  sleep 6
  shot after_widget_tap
  dump w5 >/dev/null 2>&1
  say "  focus_after_widget_tap=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-110)"
  sum "5) الويدجت: placed=$(ui has "$DIR/w4.xml" "آية" contains 2>/dev/null) tapped_focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-80)"
else
  sum "5) الويدجت: FAIL — مفيش نص آية على الشاشة الرئيسية"
fi

# ------------------------------------- ٦ · POST_NOTIFICATIONS مرفوض
if [ "$DO_DENIED" = "1" ]; then
say "== ٦ · POST_NOTIFICATIONS مرفوض =="
adb shell pm revoke $APP android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
adb shell cmd appops set $APP POST_NOTIFICATIONS ignore >/dev/null 2>&1
sleep 3
say "  notif_perm_denied=$(adb shell dumpsys package $APP 2>/dev/null | grep -m1 "POST_NOTIFICATIONS" | tr -d '\r' | cut -c1-90)"
ensure_app
sleep 6
dump nb1 >/dev/null 2>&1
shot notif_denied_home
say "  denied_banner=$(ui text "$DIR/nb1.xml" "الإشعارات مقفولة" | head -1)"
say "  denied_banner_settings_btn=$(ui has "$DIR/nb1.xml" "افتح الإعدادات" contains 2>/dev/null)"
# السنيك-بار بيطلع عند تفعيل أول صلاة: نطفي الفجر ونشغّله تاني.
tab_settings
if scroll_find "مواقيت الصلاة" 12 contains; then
  say "  prayer2=$(tap_ui sc "مواقيت الصلاة" contains top)"
  sleep 8
  dump p1 >/dev/null 2>&1
  say "  fajr_off=$(tap_ui p1 "أذان الفجر" exact top)"
  sleep 5
  dump p2 >/dev/null 2>&1
  say "  fajr_on=$(tap_ui p2 "أذان الفجر" exact top)"
  sleep 4
  dump nb2 >/dev/null 2>&1
  shot notif_denied_snackbar
  say "  snackbar_settings_btn=$(ui has "$DIR/nb2.xml" "افتح الإعدادات" contains 2>/dev/null)"
  say "  snackbar_texts:"
  ui all "$DIR/nb2.xml" 2>/dev/null | grep -E "الإشعارات|إعدادات" | head -6 | while IFS= read -r l; do say "    $l"; done
fi
# الأذان مش المفروض يوصل والإذن مرفوض — القياس هنا إن مفيش إشعار جديد.
A3_ALL="$(alarms_when a_adhan_denied)"
A3="$(echo $A3_ALL | awk '{print $1}')"
say "  alarms_denied=$(echo $A3_ALL | wc -w) whens_denied=$(echo $A3_ALL | cut -c1-120)"
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
R3="NONE"
if [ -n "$A3" ]; then
  say "  clock_delta3=$(set_clock $(( A3 / 1000 - 45 )))"
  R3="$(wait_new_notif 150 adhan_denied)"
  say "  denied_fired=$(echo $R3 | cut -d'|' -f1)s (NONE = متوقع)"
fi
sum "6) POST_NOTIFICATIONS مرفوض: banner=$(ui has "$DIR/nb1.xml" "الإشعارات مقفولة" contains 2>/dev/null) | snackbar=$(ui has "$DIR/nb2.xml" "افتح الإعدادات" contains 2>/dev/null) | adhan_fired=$(echo $R3 | cut -d'|' -f1)"
else
  say "  step6=SKIPPED (DO_DENIED=0)"
fi


# ------------------------------------- ٧ · خدمة الأذان الأصلية (AdhanPlaybackService)
if [ "$DO_SERVICE" = "1" ]; then
say "== ٧ · خدمة الأذان الأصلية =="

svc_state() { # svc_state <tag>
  adb shell dumpsys activity services $APP > "$DIR/svc_$1.txt" 2>/dev/null
  say "  svc_$1_has_service=$(grep -c "AdhanPlaybackService" "$DIR/svc_$1.txt" 2>/dev/null)"
  say "  svc_$1_foreground=$(grep -oE "isForeground=[a-z]+" "$DIR/svc_$1.txt" 2>/dev/null | head -1)"
}
audio_state() { # audio_state <tag>
  adb shell dumpsys audio > "$DIR/aud_$1.txt" 2>/dev/null
  say "  aud_$1_alarm=$(grep -F "AudioPlaybackConfiguration" "$DIR/aud_$1.txt" | grep -F "usage=USAGE_ALARM" | head -1 | tr -d '\r' | grep -oE "piid:[0-9]+|state:[a-z]+|sampleRate=[0-9]+" | tr '\n' ' ')"
  say "  aud_$1_alarm_count=$(grep -F "AudioPlaybackConfiguration" "$DIR/aud_$1.txt" | grep -F "usage=USAGE_ALARM" | wc -l)"
  say "  aud_$1_stream_alarm=$(grep -E "STREAM_ALARM" "$DIR/aud_$1.txt" 2>/dev/null | head -2 | tr -d '\r' | tr '\n' ' ' | cut -c1-160)"
}
ringer() { # ringer <tag>
  say "  ringer_$1_zen=$(adb shell settings get global zen_mode 2>/dev/null | tr -d '\r')"
  say "  ringer_$1_mode=$(adb shell dumpsys audio 2>/dev/null | grep -iE "Ringer mode|ringer mode" | head -1 | tr -d '\r' | cut -c1-80)"
}
# يفتح الإشعار في الدرج ويطبع نص الأزرار
shade_actions() { # shade_actions <tag>
  capture_shade "$1"
  say "  ${1}_action_titles:"
  ui all "$DIR/shx_$1.xml" 2>/dev/null | grep -E "إيقاف|كتم|وقف" | head -8 | while IFS= read -r l; do say "    $l"; done
}
# يشغّل أذان جديد: يجيب أول ألارم، يقدّم الساعة، يستنى إشعار جديد، ويرجّع الثواني
fire_next() { # fire_next <tag>
  local tag="$1" A W R
  A="$(alarms_when "a_$tag")"
  say "  ${tag}_alarms=$(echo $A | wc -w) whens=$(echo $A | cut -c1-120)"
  W="$(echo $A | awk '{print $1}')"
  if [ -z "$W" ]; then echo "NONE"; return 0; fi
  say "  ${tag}_clock_delta=$(set_clock $(( W / 1000 - 45 )))"
  adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
  R="$(wait_new_notif 240 "$tag")"
  say "  ${tag}_fired=$(echo $R | cut -d'|' -f1)s"
  echo "$(echo $R | cut -d'|' -f1)"
}

# (أ) force-stop بيلغي الألارمات؟ ده قياس قبل أي حاجة.
adb shell am force-stop $APP >/dev/null 2>&1
sleep 4
say "  after_force_stop_pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
say "  after_force_stop_alarms=$(alarms_when a_after_fs | wc -w)"
say "  after_force_stop_alarm_whens=$(grep -c "com.tarteel.app" "$DIR/a_after_fs.txt" 2>/dev/null)"
# نرجّع التطبيق ونفعّل الأذان تاني (force-stop شال الألارمات)
start_app
sleep 12
ensure_app
say "  relaunch_pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
say "  relaunch_alarms=$(alarms_when a_relaunch | wc -w)"

# (ب) قتل العملية (kill -9 مش force-stop) + الجهاز صامت، ونشوف المنبّه بيصحّي الخدمة
ringer before
adb shell cmd audio set-ringer-mode silent >/dev/null 2>&1
sleep 2
ringer silent
KPID2="$(adb shell pidof $APP 2>/dev/null | tr -d '\r' | awk '{print $1}')"
say "  svc_kill_pid_before=$KPID2"
[ -n "$KPID2" ] && adb shell "kill -9 $KPID2" >/dev/null 2>&1
sleep 4
say "  svc_kill_pid_after=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
LC2="$(adb logcat -d 2>/dev/null | wc -l)"
F1="$(fire_next svc1)"
say "  svc1_start_proc=$(adb logcat -d 2>/dev/null | tail -n +$((LC2 + 1)) | grep -cE "Start proc [0-9]+:com\.tarteel\.app" 2>/dev/null)"
say "  svc1_start_service=$(adb logcat -d 2>/dev/null | tail -n +$((LC2 + 1)) | grep -cE "AdhanPlaybackService|START u0 .*AdhanAlarmReceiver|Broadcast.*AdhanAlarmReceiver" 2>/dev/null)"
svc_state svc1
audio_state svc1
ringer during

# (ج) أزرار الإشعار: «إيقاف» و«كتم» من غير فتح التطبيق
if [ "$DO_ACTIONS" = "1" ] && [ "$F1" != "NONE" ]; then
  shade_actions adhan
  LC3="$(adb logcat -d 2>/dev/null | wc -l)"
  ST="$(ui tap "$DIR/shx_adhan.xml" "إيقاف" exact bottom 2>/dev/null)"
  say "  svc_stop_btn=$ST"
  if [ "$ST" != "NONE" ] && [ -n "$ST" ]; then
    adb shell input tap $ST >/dev/null 2>&1
    sleep 6
    adb logcat -d 2>/dev/null | tail -n +$((LC3 + 1)) > "$DIR/svc_after_stop_click.txt" 2>/dev/null
    say "  svc_after_stop_main_starts=$(grep -cE "START u0 \{com\.tarteel\.app/" "$DIR/svc_after_stop_click.txt" 2>/dev/null)"
    say "  svc_after_stop_proc_starts=$(grep -cE "Start proc [0-9]+:com\.tarteel\.app" "$DIR/svc_after_stop_click.txt" 2>/dev/null)"
    audio_state after_stop
    svc_state after_stop
  fi
fi

# (د) إشعار جديد ثم سحبه من الدرج: لازم الصوت يقف والخدمة تخرج من foreground
F2="$(fire_next svc2)"
if [ "$F2" != "NONE" ]; then
  adb shell cmd statusbar expand-notifications >/dev/null 2>&1
  sleep 3
  dump sh_svc2 >/dev/null 2>&1
  shot shade_svc2
  NB="$(ui bounds "$DIR/sh_svc2.xml" "أذان" contains 2>/dev/null)"
  say "  svc2_notif_bounds=$NB"
  if [ -n "$NB" ] && [ "$NB" != "NONE" ]; then
    set -- $(echo "$NB" | tr -d '[]' | tr ',' ' ' | awk '{print $1, $2, $3, $4}')
    Y=$(( ($2 + $4) / 2 ))
    adb shell input swipe 900 $Y 120 $Y 300 >/dev/null 2>&1
    sleep 5
    say "  svc2_after_swipe_notif_present=$(adb shell dumpsys notification --noredact 2>/dev/null | grep -c "pkg=com.tarteel.app")"
    audio_state after_swipe
    svc_state after_swipe
  else
    say "  svc2_swipe=NOT_FOUND — الإشعار مش في الشجرة"
  fi
fi

# (هـ) «كتم» من الإشعار: الصوت يفضل شغال بس صامت
F3="$(fire_next svc3)"
if [ "$DO_ACTIONS" = "1" ] && [ "$F3" != "NONE" ]; then
  shade_actions adhan3
  MU="$(ui tap "$DIR/shx_adhan3.xml" "كتم" exact bottom 2>/dev/null)"
  say "  svc_mute_btn=$MU"
  if [ "$MU" != "NONE" ] && [ -n "$MU" ]; then
    adb shell input tap $MU >/dev/null 2>&1
    sleep 5
    audio_state after_mute
    svc_state after_mute
  fi
fi

# (و) الخدمة تقف لوحدها عند نهاية الملف
F4="$(fire_next svc4)"
if [ "$F4" != "NONE" ]; then
  T=0
  while [ $T -lt 330 ]; do
    sleep 15; T=$((T + 15))
    N="$(adb shell dumpsys notification --noredact 2>/dev/null | grep -c "pkg=com.tarteel.app")"
    S="$(adb shell dumpsys activity services $APP 2>/dev/null | grep -c "AdhanPlaybackService")"
    say "  svc4_poll_${T}s notif=$N service=$S"
    [ "$S" = "0" ] && [ "$N" = "0" ] && break
  done
  audio_state after_end
  svc_state after_end
  sum "7) الخدمة عند النهاية: توقفت بعد ${T}s | service=$(grep -c "AdhanPlaybackService" "$DIR/svc_after_end.txt" 2>/dev/null) | notif=$(adb shell dumpsys notification --noredact 2>/dev/null | grep -c "pkg=com.tarteel.app")"
fi
# نرجّع الصوت للوضع العادي
adb shell cmd audio set-ringer-mode normal >/dev/null 2>&1
say "  ringer_restored=$(adb shell dumpsys audio 2>/dev/null | grep -iE "Ringer mode" | head -1 | tr -d '\r' | cut -c1-60)"
fi


# ------------------------------------- ٨ · صور الثيمات الأربعة (ودجتين على الهوم)
if [ "$DO_THEMES" = "1" ]; then
say "== ٨ · صور الثيمات =="

# فحص الأرقام: أي رقم لاتيني في نصوص الودجت/الإشعار = عيب.
latin_digits() { # latin_digits <file>
  grep -oE "[0-9]" "$1" 2>/dev/null | wc -l
}
arabic_digits() { # arabic_digits <file>
  grep -oE "[٠-٩]" "$1" 2>/dev/null | wc -l
}
# ودجت إضافي من زر Add في الـpicker (بيتحط بحجمه الافتراضي ٤×٢)
# صفحة الهوم الأولى: بعد HOME اللانشر بيرجع آخر صفحة (وصلنا لصفحة Discover
# في رن 49640197834 والصور طلعت غلط)، فبنسحب يمين ٣ مرات قبل أي صورة.
home_page1() {
  adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
  sleep 3
  local i
  for i in 1 2 3; do adb shell input swipe 150 1200 900 1200 220 >/dev/null 2>&1; done
  sleep 2
  dump hp >/dev/null 2>&1
  local pg
  pg="$(ui all "$DIR/hp.xml" 2>/dev/null | grep -iE 'page [0-9]|صفحة [0-9]|Page 1' | head -1)"
  say "  home_page_indicator=${pg:-NONE}"
}

# اختيار معاينة معيّنة من شاشة معاينات الودجت بالعلامة النصية.
pick_preview() { # pick_preview <xml> <marker-regex>
  python3 - "$1" "$2" <<'PYX'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
pat=sys.argv[2]
def box(a):
    m=re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get('bounds') or "")
    return [int(v) for v in m.groups()] if m else None
hits=[]
for tag in re.findall(r'<node\b[^>]*>', t, re.S):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    v=(a.get('content-desc') or a.get('text') or '')
    rid=(a.get('resource-id') or '')
    b=box(a)
    if b and re.search(pat, v + " " + rid): hits.append(b)
if hits:
    x0=min(b[0] for b in hits); y0=min(b[1] for b in hits); x1=max(b[2] for b in hits); y1=max(b[3] for b in hits)
    print("%d %d" % ((x0+x1)//2, (y0+y1)//2))
else:
    print("NONE")
PYX
}

add_widget_from_picker() {
  home_page1
  dismiss_dialogs allow
  adb shell input swipe 540 1950 540 1950 1200 >/dev/null 2>&1
  sleep 3
  dump th1 >/dev/null 2>&1
  local wt
  wt="$(tap_ui th1 "Widgets" contains top)"
  [ "$wt" = "NONE" ] && wt="$(tap_ui th1 "الويدجت" contains top)"
  say "  themes_widgets_menu=$wt"
  sleep 4
  local i at=NONE
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    dump th2 >/dev/null 2>&1
    if [ "$(ui has "$DIR/th2.xml" "ترتيل" contains 2>/dev/null)" = "YES" ]; then
      at="$(tap_ui th2 "ترتيل" contains top)"; say "  themes_picker_scroll=$i"; break
    fi
    adb shell input swipe 540 1800 540 700 300 >/dev/null 2>&1
    sleep 1
  done
  say "  themes_app_in_picker=$at"
  sleep 4
  dump th3 >/dev/null 2>&1
  shot widget_preview_2
  say "  themes_preview_nodes:"
  ui all "$DIR/th3.xml" 2>/dev/null | head -18 | while IFS= read -r l; do say "    $l"; done
  # زر Add مش موجود على اللانشر ده (themes_add_btn=NONE في رن 49559733158)،
  # والمسار اللي نجح في الخطوة ٥ هو سحب المعاينة نفسها على الهوم.
  local pb c i
  pb="NONE"
  for i in 1 2 3 4; do
    dump th3 >/dev/null 2>&1
    pb="$(pick_preview "$DIR/th3.xml" 'widget_body|widget_title|آية اليوم')"
    [ "$pb" != "NONE" ] && break
    adb shell input swipe 900 1850 150 1850 250 >/dev/null 2>&1
    sleep 2
  done
  say "  themes_preview_from=$pb"
  [ "$pb" = "NONE" ] || [ -z "$pb" ] && pb="[57,1556][1023,2142]"
  c="$(center_of "$pb")"
  say "  themes_drag_from=$c to=540 1350"
  if [ "$c" != "NONE" ] && [ -n "$c" ]; then
    set -- $c
    timeout 40 adb shell input draganddrop $1 $2 540 1350 2000 > "$DIR/drag2.log" 2>&1
    sleep 6
    dump th4 >/dev/null 2>&1
    if [ "$(ui has "$DIR/th4.xml" "آية اليوم" contains 2>/dev/null)" = "YES" ]; then
      say "  themes_drag2=draganddrop_unsure — بنجرّب sendevent"
      drag_widget $1 $2 540 1350
      sleep 6
    else
      say "  themes_drag2=OK"
    fi
  fi
  sleep 4
  adb shell input tap 540 2050 >/dev/null 2>&1
  sleep 3
}

# (٠) إقلاع بارد: بعد ودجت/قراءة التطبيق بيفضل على صفحة القراءة (شاشة بلا
# شريط سفلي)، وبعدها tab_settings بيضيع (قياس ١٩:٤٣: gh.xml كانت صفحة السور،
# «الإعدادات» مش في الشجرة، والأربع صور طلعوا نفس الثيم). force-stop آمن هنا
# لأن خطوة الأذان خلصت.
adb shell am force-stop $APP >/dev/null 2>&1
sleep 3
start_app
sleep 15
ensure_app
say "  themes_cold_start_focus_ok=YES"

# (١) ودجتين على الهوم: الأول موجود من الخطوة ٥ (٤×٢ مصغّر لـ٢×٢)، بنضيف واحد تاني.
add_widget_from_picker
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 4
dump thw >/dev/null 2>&1
say "  themes_widget_count=$(ui all "$DIR/thw.xml" 2>/dev/null | grep -c "آية اليوم")"
add_prayer_widget
say "  themes_home_after_second:"
ui all "$DIR/thw.xml" 2>/dev/null | head -20 | while IFS= read -r l; do say "    $l"; done

# ودجت المواقيت (٤×٢) على صفحة تانية: نفس مسار السحب، ومصدر السحب هو
# معاينة الصلاة نفسها (بندوّر على نص «الفجر»/تاريخ هجري في شاشة المعاينة).
add_prayer_widget() {
  home_page1
  dismiss_dialogs allow
  adb shell input swipe 900 1200 150 1200 260 >/dev/null 2>&1
  sleep 3
  adb shell input swipe 540 1950 540 1950 1200 >/dev/null 2>&1
  sleep 3
  dump pw1 >/dev/null 2>&1
  local wt
  wt="$(tap_ui pw1 "Widgets" contains top)"
  [ "$wt" = "NONE" ] && wt="$(tap_ui pw1 "الويدجت" contains top)"
  say "  prayer_widgets_menu=$wt"
  sleep 4
  local i at=NONE
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    dump pw2 >/dev/null 2>&1
    if [ "$(ui has "$DIR/pw2.xml" "ترتيل" contains 2>/dev/null)" = "YES" ]; then
      at="$(tap_ui pw2 "ترتيل" contains top)"; break
    fi
    adb shell input swipe 540 1800 540 700 300 >/dev/null 2>&1
    sleep 1
  done
  say "  prayer_app_in_picker=$at"
  sleep 4
  local pb=NONE j
  for j in 1 2 3 4; do
    dump pw3 >/dev/null 2>&1
    pb="$(python3 - "$DIR/pw3.xml" <<'PYX'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
def box(a):
    m=re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get('bounds') or "")
    return [int(v) for v in m.groups()] if m else None
hits=[]
for tag in re.findall(r'<node\b[^>]*>', t, re.S):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    v=(a.get('content-desc') or a.get('text') or '')
    b=box(a)
    if b and re.search(r'prayer_widget_countdown|prayer_label_fajr|prayer_widget_hijri', v + " " + (a.get('resource-id') or '')):
        hits.append(b)
if hits:
    x0=min(b[0] for b in hits); y0=min(b[1] for b in hits); x1=max(b[2] for b in hits); y1=max(b[3] for b in hits)
    print("%d %d" % ((x0+x1)//2, (y0+y1)//2))
else:
    print("NONE")
PYX
)"
    [ "$pb" != "NONE" ] && break
    adb shell input swipe 900 1850 150 1850 250 >/dev/null 2>&1
    sleep 2
  done
  say "  prayer_preview_from=$pb"
  if [ "$pb" != "NONE" ] && [ -n "$pb" ]; then
    set -- $pb
    timeout 40 adb shell input draganddrop $1 $2 540 900 2000 > "$DIR/dragprayer.log" 2>&1
    sleep 6
    dump pw4 >/dev/null 2>&1
    if [ "$(ui has "$DIR/pw4.xml" "الفجر" contains 2>/dev/null)" != "YES" ]; then
      say "  prayer_drag=fallback_sendevent"
      drag_widget $1 $2 540 900
      sleep 6
      dump pw4 >/dev/null 2>&1
    else
      say "  prayer_drag=OK"
    fi
  fi
  sleep 4
  dump pw5 >/dev/null 2>&1
  say "  prayer_widget_nodes=$(ui all "$DIR/pw5.xml" 2>/dev/null | grep -cE "الفجر|الظهر|العصر|المغرب|العشاء")"
  adb shell input swipe 150 1200 900 1200 260 >/dev/null 2>&1
  sleep 3
}

# (٢) الثيمات: من الإعدادات، كارت الثيم عنده semantics باسمه.
theme_shot() { # theme_shot <id> <nameAr>
  local id="$1" nm="$2" tap
  tab_settings
  if scroll_find "الثيم" 8 contains; then
    say "  theme_${id}_section=OK"
    sleep 2
    dump tht >/dev/null 2>&1
    tap="$(tap_ui tht "$nm" contains top)"
    say "  theme_${id}_card_tap=$tap"
    if [ "$tap" = "NONE" ]; then
      adb shell input swipe 540 1500 540 900 300 >/dev/null 2>&1
      sleep 2
      dump tht >/dev/null 2>&1
      tap="$(tap_ui tht "$nm" contains top)"
      say "  theme_${id}_card_tap_after_scroll=$tap"
    fi
    sleep 5
    dump thset_$id >/dev/null 2>&1
    shot settings_$id
    say "  theme_${id}_refresh_log=$(adb logcat -d 2>/dev/null | grep -o 'refreshWidgets theme=[a-z_]*' | tail -2 | tr '\n' ' ')"
    say "  theme_${id}_settings_nodes:"
    ui all "$DIR/thset_$id.xml" 2>/dev/null | head -10 | while IFS= read -r l; do say "    $l"; done
  else
    say "  theme_${id}_section=NOT_FOUND"
  fi
  home_page1
  # ودجت المواقيت على الصفحة التانية: صورة + نصوص
  adb shell input swipe 900 1200 150 1200 260 >/dev/null 2>&1
  sleep 3
  dump "thp_$id" >/dev/null 2>&1
  tn="$(ui all "$DIR/thp_$id.xml" 2>/dev/null | grep -cE "الفجر|الظهر|العصر|المغرب|العشاء")"
  tries=0
  while [ "${tn:-0}" -eq 0 ] && [ $tries -lt 3 ]; do
    say "  theme_prayer_${id}_widget_missing=1 (محاولة $((tries+1)))"
    adb shell input swipe 150 1200 900 1200 260 >/dev/null 2>&1
    sleep 2
    adb shell input swipe 900 1200 150 1200 260 >/dev/null 2>&1
    sleep 3
    dump "thp_$id" >/dev/null 2>&1
    tn="$(ui all "$DIR/thp_$id.xml" 2>/dev/null | grep -cE "الفجر|الظهر|العصر|المغرب|العشاء")"
    tries=$((tries+1))
  done
  if [ "${tn:-0}" -gt 0 ]; then
    shot "theme_prayer_$id"
    if [ "$id" = "mihrab_night" ] && [ ! -f "$DIR/times_beside_widget.png" ]; then
      tab_settings
      if scroll_find "مواقيت الصلاة" 12 contains; then
        say "  times_beside_widget_tap=$(tap_ui sc "مواقيت الصلاة" contains top)"
        sleep 8
        dump tbx >/dev/null 2>&1
        shot times_beside_widget
        say "  times_beside_widget_texts:"
        ui all "$DIR/tbx.xml" 2>/dev/null | grep -E "الفجر|الشروق|الظهر|العصر|المغرب|العشاء" | head -12 | while IFS= read -r l; do say "    $l"; done
      fi
      home_page1
      adb shell input swipe 900 1200 150 1200 260 >/dev/null 2>&1
      sleep 3
      dump "thp_$id" >/dev/null 2>&1
    fi
  else
    say "  theme_prayer_${id}_shot=SKIPPED (nodes=0 بعد ٣ محاولات)"
  fi
  say "  theme_prayer_${id}_all_texts:"
  ui all "$DIR/thp_$id.xml" 2>/dev/null | head -26 | while IFS= read -r l; do say "    $l"; done
  say "  theme_prayer_${id}_nodes=$(ui all "$DIR/thp_$id.xml" 2>/dev/null | grep -cE "الفجر|الظهر|العصر|المغرب|العشاء")"
  say "  theme_prayer_${id}_has_shuruq=$(ui has "$DIR/thp_$id.xml" "الشروق" contains 2>/dev/null) has_next_label=$(ui has "$DIR/thp_$id.xml" "الصلاة القادمة" contains 2>/dev/null) has_remaining_label=$(ui has "$DIR/thp_$id.xml" "متبقي" contains 2>/dev/null) has_brand=$(ui has "$DIR/thp_$id.xml" "ترتيل" contains 2>/dev/null)"
  say "  theme_prayer_${id}_rect=$(python3 - "$DIR/thp_$id.xml" <<'PYX'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
def box(a):
    m=re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get('bounds') or "")
    return [int(v) for v in m.groups()] if m else None
hits=[]
for tag in re.findall(r'<node\b[^>]*>', t, re.S):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    rid=(a.get('resource-id') or '')
    b=box(a)
    if b and ('prayer_widget' in rid or 'prayer_label_' in rid or 'prayer_time_' in rid): hits.append(b)
if hits:
    x0=min(b[0] for b in hits); y0=min(b[1] for b in hits); x1=max(b[2] for b in hits); y1=max(b[3] for b in hits)
    print("%d,%d,%d,%d w=%d h=%d" % (x0,y0,x1,y1,x1-x0,y1-y0))
else:
    print("NONE")
PYX
)"
  say "  screen=$(adb shell wm size 2>/dev/null | tr -d '\r' | tr '\n' ' ') density=$(adb shell wm density 2>/dev/null | tr -d '\r' | tr '\n' ' ')"
  adb shell dumpsys appwidget > "$DIR/appwidget_$id.txt" 2>/dev/null
  say "  prayer_appwidget_alloc:"
  grep -B3 -A6 -i "tarteel" "$DIR/appwidget_$id.txt" 2>/dev/null | grep -iE "provider|appWidgetId|min|max|size" | head -8 | while IFS= read -r l; do say "    $l"; done
  adb shell input swipe 150 1200 900 1200 260 >/dev/null 2>&1
  sleep 3
  dump "th_$id" >/dev/null 2>&1
  shot "theme_$id"
  say "  theme_${id}_texts:"
  ui all "$DIR/th_$id.xml" 2>/dev/null | grep -E "آية اليوم|آية|الشرح|النحل|ترتيل" | head -6 | while IFS= read -r l; do say "    $l"; done
  say "  theme_${id}_latin_digits=$(latin_digits "$DIR/th_$id.xml") arabic_digits=$(arabic_digits "$DIR/th_$id.xml")"
  say "  theme_${id}_widget_nodes=$(ui all "$DIR/th_$id.xml" 2>/dev/null | grep -c "آية اليوم")"
  say "  theme_${id}_widget_bounds=$(ui bounds "$DIR/th_$id.xml" "آية اليوم" contains 2>/dev/null)"
  say "  theme_${id}_widget_prefs=$(adb shell "cat /data/data/$APP/shared_prefs/tarteel_widget.xml 2>/dev/null" | tr -d '\r' | grep -oE 'themeId|theme_id|>[a-z_]+<' | head -4 | tr '\n' ' ')"
}

theme_shot mihrab_night "ليلة المحراب"
theme_shot parchment "ورق المصحف"
theme_shot nile "نيلي"
theme_shot abbasid "عبّاسي"

# (٣) رجوع لثيم ١ وإشعار الأذان مفتوح
theme_shot mihrab_night "ليلة المحراب"
F5="$(fire_next thadhan)"
if [ "$F5" != "NONE" ]; then
  capture_shade_item thadhan "الأذان يُبثّ الآن"
  say "  notif_adhan_theme1_latin_digits=$(latin_digits "$DIR/shx_thadhan.xml") arabic_digits=$(arabic_digits "$DIR/shx_thadhan.xml")"
  say "  notif_adhan_theme1_texts:"
  ui all "$DIR/shx_thadhan.xml" 2>/dev/null | head -16 | while IFS= read -r l; do say "    $l"; done
fi
fi

say "== ٩ · آخر الإعدادات · صف الورد · هل «now» من النظام =="
ensure_app
tab_settings
for i in 1 2 3 4 5 6; do adb shell input swipe 540 1900 540 800 250 >/dev/null 2>&1; done
sleep 2
dump setbot >/dev/null 2>&1
shot settings_bottom
say "  settings_bottom_tail:"
ui all "$DIR/setbot.xml" 2>/dev/null | tail -10 | while IFS= read -r l; do say "    $l"; done
OVERLAP="$(python3 - "$DIR/setbot.xml" <<'PYX'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
nodes=[]
for tag in re.findall(r'<node\b[^>]*>', t, re.S):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    m=re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get('bounds') or "")
    if not m: continue
    b=[int(v) for v in m.groups()]
    v=(a.get('content-desc') or a.get('text') or '').strip()
    nodes.append((b, v, a.get('package','')))
pill=[n for n in nodes if n[1] in ('الإعدادات','المواقيت','المصحف','القبلة') and n[0][1] > 1900]
if not pill:
    print("  nav_pill=NONE"); sys.exit()
py0=min(p[0][1] for p in pill); py1=max(p[0][3] for p in pill)
print("  nav_pill_top=%d bottom=%d" % (py0, py1))
rows=[n for n in nodes if n[2]=='com.tarteel.app' and n[1] and n[0][1] >= py0-500 and n[0][1] <= py0+200]
for b,v,_ in sorted(rows, key=lambda n: n[0][1])[-4:]:
    print("  row y=%d..%d overlaps_pill=%s text=%s" % (b[1], b[3], "YES" if b[3] > py0 else "NO", v[:40]))
PYX
)"
echo "$OVERLAP" | while IFS= read -r l; do say "$l"; done
if scroll_find "تذكير الورد" 10 contains; then
  say "  wird_row_bounds=$(ui bounds "$DIR/sc.xml" "تذكير الورد" contains)"
  dump wird2 >/dev/null 2>&1
  shot wird_row
else
  say "  wird_row=NOT_FOUND_AFTER_SCROLL"
fi
adb shell dumpsys notification --noredact > "$DIR/notif_full.txt" 2>/dev/null
say "  notif_full_bytes=$(stat -c%s "$DIR/notif_full.txt" 2>/dev/null)"
say "  notif_when_fields=$(grep -oE 'when=[0-9]+' "$DIR/notif_full.txt" | head -6 | tr '\n' ' ')"
say "  notif_showWhen=$(grep -oE 'showWhen=[a-z]+' "$DIR/notif_full.txt" | head -6 | tr '\n' ' ')"
say "  locale_before=$(adb shell getprop persist.sys.locale 2>/dev/null | tr -d '\r')"
# سؤال «now / 5h» اتحسم من حقول الإشعار (when= timestamp و showWhen=true ومفيش نص)،
# فمفيش ريبوت لتجربة اللغة.


say "== ١٠ · إذن المنبّه الدقيق: مرفوض ثم مسموح =="
adb shell cmd appops set $APP SCHEDULE_EXACT_ALARM deny >/dev/null 2>&1
sleep 2
say "  exact_denied_state=$(adb shell cmd appops get $APP SCHEDULE_EXACT_ALARM 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-90)"
ensure_app
tab_settings
if scroll_find "مواقيت الصلاة" 12 contains; then
  say "  denied_prayer_tap=$(tap_ui sc "مواقيت الصلاة" contains top)"
  sleep 8
  dump p0d >/dev/null 2>&1
  shot prayer_times_denied
  say "  denied_page_texts:"
  ui all "$DIR/p0d.xml" 2>/dev/null | grep -iE "إذن|منبّه|منبه|دقيق|لن يرن|فعّل|تمكين|منح|السماح|الضبط" | head -8 | while IFS= read -r l; do say "    $l"; done
  df="$(tap_ui p0d "أذان الفجر" exact top)"
  [ "$df" = "NONE" ] && df="$(tap_ui p0d "الفجر" contains top)"
  say "  denied_fajr_switch=$df"
  sleep 5
  dump p0d2 >/dev/null 2>&1
  shot prayer_times_denied_after_toggle
  say "  denied_after_toggle_texts:"
  ui all "$DIR/p0d2.xml" 2>/dev/null | grep -iE "إذن|منبّه|منبه|دقيق|لن يرن|فعّل|تمكين|منح|السماح" | head -8 | while IFS= read -r l; do say "    $l"; done
  say "  denied_grant_candidates:"
  ui all "$DIR/p0d2.xml" 2>/dev/null | grep -iE "السماح|منح|تمكين|إعدادات الإذن|افتح الإعدادات" | head -5 | while IFS= read -r l; do say "    $l"; done
fi
say "  denied_alarm_count=$(alarms_when a_denied | wc -w) denied_whens=$(alarms_when a_denied | cut -c1-140)"
say "  denied_tarteel_alarm_lines=$(adb shell dumpsys alarm 2>/dev/null | grep -ci tarteel)"
adb shell dumpsys notification --noredact > "$DIR/notif_denied.txt" 2>/dev/null
say "  denied_adhan_cards=$(grep -ci 'أذان' "$DIR/notif_denied.txt")"
adb shell cmd appops set $APP SCHEDULE_EXACT_ALARM allow >/dev/null 2>&1
sleep 2
say "  exact_allowed_state=$(adb shell cmd appops get $APP SCHEDULE_EXACT_ALARM 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-90)"
dump p0a >/dev/null 2>&1
af="$(tap_ui p0a "أذان الفجر" exact top)"
[ "$af" = "NONE" ] && af="$(tap_ui p0a "الفجر" contains top)"
say "  allowed_fajr_toggle=$af"
sleep 4
dump p0a2 >/dev/null 2>&1
af2="$(tap_ui p0a2 "أذان الفجر" exact top)"
[ "$af2" = "NONE" ] && af2="$(tap_ui p0a2 "الفجر" contains top)"
say "  allowed_fajr_toggle_again=$af2"
sleep 5
say "  allowed_alarm_count=$(alarms_when a_allowed | wc -w) allowed_whens=$(alarms_when a_allowed | cut -c1-140)"
shot prayer_times_allowed

final_dump
say "== الملخص =="

# ---------------------------------------------------------------- ١٣ · كارت الأذان على الأربع ثيمات
say "== ١٣ · كارت الأذان على الثيمات =="
CARDCOL="$DIR/cardcol.py"
cat > "$CARDCOL" <<'PYEOF'
import sys, re, collections
from PIL import Image
xml, png = sys.argv[1], sys.argv[2]
try:
    s = open(xml, encoding='utf-8', errors='ignore').read()
except Exception:
    print('CARD_NODE=NONE (مفيش ملف شجرة)'); sys.exit(0)
boxes = []
for m in re.finditer(r'resource-id="com\.tarteel\.app:id/(adhan_card[a-z_]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', s):
    boxes.append(tuple(int(x) for x in m.groups()[1:]))
if not boxes:
    print('CARD_NODE=NONE'); sys.exit(0)
x0 = min(b[0] for b in boxes); y0 = min(b[1] for b in boxes)
x1 = max(b[2] for b in boxes); y1 = max(b[3] for b in boxes)
im = Image.open(png).convert('RGB')
W, H = im.size
sx, sy = W / 1080.0, H / 2400.0
x0, x1 = int(x0 * sx), int(x1 * sx); y0, y1 = int(y0 * sy), int(y1 * sy)
inner = im.crop((x0 + 12, y0 + 12, x1 - 12, y1 - 12))
cnt = collections.Counter(inner.getdata())
bg = cnt.most_common(1)[0][0]
ink = None
for col, n in cnt.most_common(60):
    if sum(abs(a - b) for a, b in zip(col, bg)) > 60 and n > 200:
        ink = col; break
def lum(c):
    def f(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2])
cr = 0.0
if ink:
    l1, l2 = sorted((lum(bg), lum(ink)), reverse=True)
    cr = (l1 + 0.05) / (l2 + 0.05)
i = ink or (0, 0, 0)
print('CARD_NODES=%d bbox=%d,%d-%d,%d bg=#%02X%02X%02X ink=#%02X%02X%02X contrast=%.2f:1' % (
    len(boxes), x0, y0, x1, y1, bg[0], bg[1], bg[2], i[0], i[1], i[2], cr))
PYEOF
nav_shot() { # nav_shot <themeTag>
  local t="$1" y0 y1
  y0=2240; y1=2400
  adb exec-out screencap -p > "$DIR/nav_$t.png" 2>/dev/null
  python3 - "$DIR/nav_$t.png" "$DIR/nav_${t}_4x.png" "$y0" "$y1" <<'PYEOF'
import sys
from PIL import Image
src, out, y0, y1 = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
im = Image.open(src).convert('RGB')
c = im.crop((0, y0, im.size[0], y1))
c.resize((c.size[0]*4, c.size[1]*4), Image.LANCZOS).save(out)
print('nav4x=%dx%d' % (c.size[0]*4, c.size[1]*4))
PYEOF
  say "  nav_${t}_4x=$DIR/nav_${t}_4x.png"
}
SUCOL="$DIR/surahcol.py"
cat > "$SUCOL" <<'PYEOF'
import sys, collections
from PIL import Image
im = Image.open(sys.argv[1]).convert('RGB')
W, H = im.size
cnt = collections.Counter(im.getdata())
bg = cnt.most_common(1)[0][0]
def lum(c):
    def f(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2])
def cr(a, b):
    l1, l2 = sorted((lum(a), lum(b)), reverse=True)
    return (l1 + 0.05) / (l2 + 0.05)
def far(c):
    return sum(abs(a - b) for a, b in zip(c, bg)) > 90
def sat(c):
    return max(c) - min(c) > 45
normal = collections.Counter(); marked = collections.Counter()
for c, n in cnt.most_common(600):
    if not far(c) or n < 40:
        continue
    (marked if sat(c) else normal)[c] += n
ncol = normal.most_common(1)[0][0] if normal else None
mcol = marked.most_common(1)[0][0] if marked else None
out = ['bg=#%02X%02X%02X' % bg]
if ncol:
    out.append('text=#%02X%02X%02X cr=%.2f:1' % (ncol[0], ncol[1], ncol[2], cr(ncol, bg)))
if mcol:
    out.append('marked=#%02X%02X%02X cr=%.2f:1' % (mcol[0], mcol[1], mcol[2], cr(mcol, bg)))
# لون القرص/الحلقة: أكتر لون مشبع في الشريط الشمال (الأقراص)
strip = collections.Counter()
for x in range(int(W * 0.04), int(W * 0.17)):
    for y in range(int(H * 0.18), int(H * 0.72)):
        c = im.getpixel((x, y))
        if far(c) and sat(c):
            strip[c] += 1
if strip:
    rc = strip.most_common(1)[0][0]
    out.append('disc=#%02X%02X%02X cr=%.2f:1' % (rc[0], rc[1], rc[2], cr(rc, bg)))
print(' '.join(out))
PYEOF
surah_page() { # surah_page <themeTag>
  local t="$1" xy
  start_app >/dev/null 2>&1
  sleep 6
  adb shell input tap 315 202 >/dev/null 2>&1
  sleep 3
  dump "surahlist_$t" >/dev/null 2>&1
  xy="$(tap_ui "surahlist_$t" "الفاتحة" contains top)"
  say "  surah_tap_$t=$xy"
  sleep 4
  shot "surah_$t"
  say "  surah_colour_$t=$(python3 "$SUCOL" "$DIR/surah_$t.png" 2>/dev/null)"
  # خيارات الآية: مشاركة (صورة) — بنضغط الآية الأولى
  dump "surahpage_$t" >/dev/null 2>&1
  local vy; vy="$(tap_ui "surahpage_$t" "بِسْمِ" contains top)"
  say "  verse_tap_$t=$vy"
  sleep 2
  dump "versesheet_$t" >/dev/null 2>&1
  say "  verse_sheet_$t:"
  ui all "$DIR/versesheet_$t.xml" 2>/dev/null | grep -E "تشغيل الآية|تفسير|نسخ|مشاركة|حفظ" | head -6 | while IFS= read -r l; do say "    $l"; done
  local sh; sh="$(tap_ui "versesheet_$t" "مشاركة" contains top)"
  say "  share_tap_$t=$sh"
  sleep 4
  dump "share_$t" >/dev/null 2>&1
  shot "share_$t"
  say "  share_texts_$t:"
  ui all "$DIR/share_$t.xml" 2>/dev/null | grep -E "مشاركة|صورة|نسخ|حفظ|واتساب|تنزيل|إلغاء" | head -8 | while IFS= read -r l; do say "    $l"; done
  adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
  sleep 1
  adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
  sleep 2
}
set_theme() {
  start_app >/dev/null 2>&1
  sleep 6
  tab_settings
  if scroll_find "الثيم" 8 contains; then
    dump thset0 >/dev/null 2>&1
    local xy; xy="$(tap_ui thset0 "$1" contains top)"
    say "  theme_pick_$2=$xy"
    sleep 5
    dump thset1 >/dev/null 2>&1
    shot "theme_settings_$2"
    nav_shot "$2"
  else
    say "  theme_section_$2=NOT_FOUND"
  fi
}
theme_card() {
  local A W R CH
  # نفتح التطبيق عشان يعيد جدولة المنبّهات قبل كل ثيم (بدون force-stop)
  start_app >/dev/null 2>&1
  sleep 8
  A="$(alarms_when "a_thadhan_$1")"
  say "  card_alarms_$1=$(echo $A | wc -w) whens=$(echo $A | cut -c1-100)"
  W="$(echo $A | awk '{print $1}')"
  if [ -z "$W" ]; then say "  card_fire_$1=NO_ALARM"; return 0; fi
  say "  card_clock_delta_$1=$(set_clock $(( W / 1000 - 45 )))"
  adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
  R="$(wait_new_notif 240 "thadhan_$1")"
  say "  card_fired_$1=$(echo $R | cut -d'|' -f1)s"
  adb shell dumpsys notification --noredact > "$DIR/notif_card_$1.txt" 2>/dev/null
  CH="$(grep -c 'channel=adhan_playback' "$DIR/notif_card_$1.txt" 2>/dev/null)"
  say "  card_adhan_channel_$1=${CH:-0}"
  say "  card_subtext_$1=$(grep -oE 'android\.subText=(String \([^)]*\)|null)' "$DIR/notif_card_$1.txt" 2>/dev/null | head -2 | tr '\n' ' ')"
  if [ "${CH:-0}" = "0" ]; then say "  card_$1=NOT_FIRED"; return 0; fi
  capture_shade_item "thadhan_$1" "الأذان يُبثّ الآن"
  say "  card_texts_$1:"
  ui all "$DIR/shx_thadhan_$1.xml" 2>/dev/null | grep -E "أذان|باقي|مضى|مدة|تسجيل|إيقاف|كتم" | head -10 | while IFS= read -r l; do say "    $l"; done
  say "  card_colour_$1=$(python3 "$CARDCOL" "$DIR/shx_thadhan_$1.xml" "$DIR/shade_thadhan_$1_expanded.png" 2>/dev/null)"
  adb shell input keyevent KEYCODE_SLEEP >/dev/null 2>&1
  sleep 5
  adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
  sleep 4
  dump "lkcard_$1" >/dev/null 2>&1
  shot "lock_card_$1"
  say "  lock_card_texts_$1:"
  ui all "$DIR/lkcard_$1.xml" 2>/dev/null | grep -E "الأذان|باقي|إيقاف|كتم|الفجر|الظهر|العصر|المغرب|العشاء" | head -8 | while IFS= read -r l; do say "    $l"; done
  adb shell wm dismiss-keyguard >/dev/null 2>&1
  sleep 3
  capture_shade_item "thstop_$1" "الأذان يُبثّ الآن" >/dev/null 2>&1
  local st; st="$(tap_ui "shx_thstop_$1" "إيقاف الأذان" contains top)"
  say "  card_stop_$1=$st"
  sleep 3
  adb shell dumpsys audio > "$DIR/audio_after_stop_$1.txt" 2>/dev/null
  say "  card_audio_after_stop_$1=$(grep -F 'AudioPlaybackConfiguration' "$DIR/audio_after_stop_$1.txt" 2>/dev/null | grep -cE 'state:(started|paused)')"
  # الكارت نفسه اختفى؟ سجل إشعارات + شجرة الدرج بعد الوقف
  adb shell dumpsys notification --noredact > "$DIR/notif_after_stop_$1.txt" 2>/dev/null
  say "  card_gone_$1=$(grep -c 'channel=adhan_playback' "$DIR/notif_after_stop_$1.txt" 2>/dev/null)"
  capture_shade_item "thgone_$1" "ورد القرآن" >/dev/null 2>&1
  say "  card_gone_nodes_$1=$(grep -c 'com.tarteel.app:id/adhan_card' "$DIR/shx_thgone_$1.xml" 2>/dev/null)"
}
set_theme "ليلة المحراب" mihrab_night
theme_card mihrab_night
surah_page mihrab_night
set_theme "ورق المصحف" parchment
theme_card parchment
surah_page parchment
set_theme "نيلي" nile
theme_card nile
surah_page nile
set_theme "عبّاسي" abbasid
theme_card abbasid
surah_page abbasid
say "== نهاية كارت الثيمات =="

cat "$SUM" | while IFS= read -r l; do say "$l"; done
say "== نهاية الصور =="
exit 0


