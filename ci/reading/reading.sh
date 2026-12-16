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
# ============================================================================
# ١١ · صفحة القراءة: آية-آية · كلمة-كلمة · دوسة على الآية · المتابعة
# ============================================================================
VERSES="$DIR/verses.py"
cat > "$VERSES" <<'PYEOF'
import sys, re
xmlp = sys.argv[1]
t = open(xmlp, encoding="utf-8", errors="replace").read()
def box(a):
    m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
    return [int(v) for v in m.groups()] if m else None
rows = []
for tag in re.findall(r"<node\b[^>]*>", t, re.S):
    a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    v = (a.get("text") or a.get("content-desc") or "").strip()
    b = box(a)
    if not b: continue
    if len(re.findall(r"[\u0600-\u06FF]", v)) >= 25 and (b[3] - b[1]) > 20:
        rows.append((b, v, a.get("clickable") == "true"))
rows.sort(key=lambda r: (r[0][1], -r[0][0]))
if len(sys.argv) > 2 and sys.argv[2].startswith("tap"):
    i = int(sys.argv[2][3:])
    if i < len(rows):
        b = rows[i][0]
        print("%d %d" % ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2))
    else:
        print("NONE")
else:
    print("verse_nodes=%d" % len(rows))
    for i, (b, v, c) in enumerate(rows):
        print("  v%d %s clk=%s %s" % (i, b, c, v[:46].replace("\n", " ")))
PYEOF
PIX="$DIR/pix.py"
cat > "$PIX" <<'PYEOF'
import sys, re, hashlib
try:
    from PIL import Image
except Exception as e:
    print("PIX_ERROR: pillow مش متاح (%s)" % e); sys.exit(0)

def bands_from_xml(xmlp):
    t = open(xmlp, encoding="utf-8", errors="replace").read()
    def box(a):
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
        return [int(v) for v in m.groups()] if m else None
    rows = []
    for tag in re.findall(r"<node\b[^>]*>", t, re.S):
        a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
        v = (a.get("text") or a.get("content-desc") or "").strip()
        b = box(a)
        if not b: continue
        if len(re.findall(r"[\u0600-\u06FF]", v)) >= 8 and (b[3] - b[1]) > 12:
            rows.append((b, v))
    rows.sort(key=lambda r: (r[0][1], -r[0][0]))
    return rows

def dist(p, q):
    return abs(p[0]-q[0]) + abs(p[1]-q[1]) + abs(p[2]-q[2])

def modal_colour(px):
    from collections import Counter
    c = Counter(px)
    return c.most_common(1)[0][0]

cmd = sys.argv[1]
if cmd == "bands":
    png, xmlp = sys.argv[2], sys.argv[3]
    img = Image.open(png).convert("RGB"); W, H = img.size
    rows = bands_from_xml(xmlp)
    if not rows:
        print("BANDS_NONE (مفيش عقد نص عربي في الشجرة)"); sys.exit(0)
    print("bands=%d size=%dx%d" % (len(rows), W, H))
    for i, (b, v) in enumerate(rows):
        x0, y0, x1, y1 = max(0, b[0]), max(0, b[1]), min(W, b[2]), min(H, b[3])
        if x1 <= x0 or y1 <= y0: continue
        crop = img.crop((x0, y0, x1, y1))
        px = list(crop.getdata())
        bg = modal_colour(px)
        ink = [p for p in px if dist(p, bg) > 90]
        coloured = [p for p in ink if (max(p) - min(p)) > 45]
        if ink:
            ir = sum(p[0] for p in ink)//len(ink); ig = sum(p[1] for p in ink)//len(ink); ib = sum(p[2] for p in ink)//len(ink)
        else:
            ir = ig = ib = -1
        mask = bytearray(len(px))
        for j, p in enumerate(px):
            mask[j] = 1 if dist(p, bg) > 90 else 0
        h = hashlib.md5(bytes(mask)).hexdigest()[:12]
        print("band%d y=%d..%d x=%d..%d bg=%d,%d,%d ink=%d,%d,%d ink_px=%d coloured_px=%d ink_md5=%s %s"
              % (i, y0, y1, x0, x1, bg[0], bg[1], bg[2], ir, ig, ib, len(ink), len(coloured), h, v[:26].replace("\n", " ")))
elif cmd == "wash":
    png, xmlp = sys.argv[2], sys.argv[3]
    img = Image.open(png).convert("RGB"); W, H = img.size
    rows = bands_from_xml(xmlp)
    if not rows:
        print("WASH_NONE (مفيش آيات في الشجرة)"); sys.exit(0)
    ty0 = min(r[0][1] for r in rows) - 20; ty1 = max(r[0][3] for r in rows) + 20
    ty0 = max(0, ty0); ty1 = min(H, ty1)
    area = img.crop((0, ty0, W, ty1)); apx = list(area.getdata()); aw = W
    bg = modal_colour(apx)
    tint = bytearray(len(apx))
    for j, p in enumerate(apx):
        d = dist(p, bg)
        tint[j] = 1 if 10 <= d <= 80 else 0
    rows_cnt = []
    for yy in range(ty1 - ty0):
        row = tint[yy*aw:(yy+1)*aw]
        rows_cnt.append(sum(row))
    thr = max(4, int(0.02 * aw))
    best = None; cur = None
    for yy, c in enumerate(rows_cnt):
        if c >= thr:
            if cur is None: cur = [yy, yy]
            else: cur[1] = yy
        else:
            if cur is not None:
                if best is None or (cur[1]-cur[0]) > (best[1]-best[0]): best = cur
                cur = None
    if cur is not None and (best is None or (cur[1]-cur[0]) > (best[1]-best[0])): best = cur
    if not best:
        print("WASH_NONE (مفيش مستطيل تلوين في منطقة النص) · bg=%d,%d,%d" % bg); sys.exit(0)
    wy0 = ty0 + best[0]; wy1 = ty0 + best[1]
    cols = []
    for xx in range(aw):
        cnt = 0
        for yy in range(best[0], best[1]+1):
            if tint[yy*aw+xx]: cnt += 1
        cols.append(cnt)
    xs = [xx for xx, c in enumerate(cols) if c >= 2]
    wx0, wx1 = (min(xs), max(xs)) if xs else (0, aw-1)
    print("wash_bbox x=%d..%d y=%d..%d bg=%d,%d,%d" % (wx0, wx1, wy0, wy1, bg[0], bg[1], bg[2]))
    pad = 30
    bx0, by0, bx1, by1 = max(0, wx0-pad), max(0, wy0-pad), min(W, wx1+pad), min(H, wy1+pad)
    box = img.crop((bx0, by0, bx1, by1)); bpx = list(box.getdata()); bw = bx1-bx0
    ink_ys = []
    for yy in range(by1-by0):
        for xx in range(bw):
            if dist(bpx[yy*bw+xx], bg) > 90:
                ink_ys.append(by0+yy); break
    ink_ys2 = []
    for yy in range(by1-by0-1, -1, -1):
        for xx in range(bw):
            if dist(bpx[yy*bw+xx], bg) > 90:
                ink_ys2.append(by0+yy); break
    if ink_ys and ink_ys2:
        top = min(ink_ys); bot = max(ink_ys2)
        print("ink_in_zone y=%d..%d · wash y=%d..%d · above=%d below=%d"
              % (top, bot, wy0, wy1, wy0-top, bot-wy1))
    else:
        print("ink_in_zone=NONE")
elif cmd == "area":
    xmlp = sys.argv[2]
    rows = bands_from_xml(xmlp)
    if not rows:
        print("NONE"); sys.exit(0)
    x0 = min(r[0][0] for r in rows); y0 = min(r[0][1] for r in rows)
    x1 = max(r[0][2] for r in rows); y1 = max(r[0][3] for r in rows)
    print("%d %d %d %d" % (x0, max(0, y0-16), x1, y1+16))
elif cmd == "margin":
    png = sys.argv[2]
    img = Image.open(png).convert("RGB"); W, H = img.size
    def scan(x_from, x_to):
        hits = []
        for x in range(x_from, x_to):
            ys = []
            for y in range(0, H, 2):
                q = img.getpixel((x, y))
                if (max(q) - min(q)) > 30 and max(q) > 60:
                    ys.append(y)
            if len(ys) > 8:
                hits.append((x, len(ys), min(ys), max(ys)))
        return hits
    right = scan(max(0, W - 60), W)
    left = scan(0, min(60, W))
    def rep(tag, hits):
        if not hits:
            print("%s_bar=NONE" % tag); return
        xs = [h[0] for h in hits]
        ys0 = min(h[2] for h in hits); ys1 = max(h[3] for h in hits)
        px = sum(h[1] for h in hits)
        print("%s_bar x=%d..%d (من الحافة اليمين %d..%d) y=%d..%d px=%d"
              % (tag, min(xs), max(xs), W - 1 - max(xs), W - 1 - min(xs), ys0, ys1, px))
    print("size=%dx%d" % (W, H))
    rep("right", right)
    rep("left", left)
elif cmd == "disc":
    png, xmlp, tag = sys.argv[2], sys.argv[3], sys.argv[4]
    img = Image.open(png).convert("RGB"); W, H = img.size
    t = open(xmlp, encoding="utf-8", errors="replace").read()
    found = 0
    for tnode in re.findall(r"<node\b[^>]*>", t, re.S):
        a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tnode))
        v = (a.get("text") or a.get("content-desc") or "").strip()
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
        if not m: continue
        digits = re.findall(r"[\u0660-\u0669\u06F0-\u06F9]", v)
        if not digits or len(digits) > 3 or len(v) > 4: continue
        x0, y0, x1, y1 = (int(z) for z in m.groups())
        if (x1 - x0) > 90 or (y1 - y0) > 90: continue
        found += 1
        pad = 10
        cx0, cy0 = max(0, x0 - pad), max(0, y0 - pad)
        cx1, cy1 = min(W, x1 + pad), min(H, y1 + pad)
        c = img.crop((cx0, cy0, cx1, cy1))
        c.save("disc_%s_%d_1x.png" % (tag, found))
        c3 = c.resize((c.size[0] * 3, c.size[1] * 3), Image.LANCZOS)
        c3.save("disc_%s_%d_3x.png" % (tag, found))
        print("disc%d bbox=%d,%d,%d,%d w=%d h=%d text=%s files=disc_%s_%d_1x.png/3x"
              % (found, x0, y0, x1, y1, x1 - x0, y1 - y0, v, tag, found))
    if found == 0:
        print("discs=NONE (مفيش عقد أرقام صغيرة في الشجرة)")
elif cmd == "navpatch":
    png, tag = sys.argv[2], sys.argv[3]
    img = Image.open(png).convert("RGB"); W, H = img.size
    rect = (440, 2160, 640, 2280)
    x0, y0, x1, y1 = rect[0], rect[1], min(W, rect[2]), min(H, rect[3])
    c = img.crop((x0, y0, x1, y1)); px = list(c.getdata()); n = len(px)
    r = sum(q[0] for q in px)//n; g = sum(q[1] for q in px)//n; b = sum(q[2] for q in px)//n
    c.save("navpatch_%s.png" % tag)
    print("navpatch_%s rect=%d,%d,%d,%d rgb=%d,%d,%d" % (tag, x0, y0, x1, y1, r, g, b))
elif cmd == "crop1":
    png = sys.argv[2]
    x0, y0, x1, y1 = (int(v) for v in sys.argv[3:7])
    out = sys.argv[7]
    img = Image.open(png).convert("RGB")
    x0 = max(0, x0); y0 = max(0, y0); x1 = min(img.size[0], x1); y1 = min(img.size[1], y1)
    c = img.crop((x0, y0, x1, y1))
    c.save(out)
    print("crop1 %s %dx%d" % (out, c.size[0], c.size[1]))
elif cmd == "crop":
    png = sys.argv[2]
    x0, y0, x1, y1 = (int(v) for v in sys.argv[3:7])
    out = sys.argv[7]
    img = Image.open(png).convert("RGB")
    x0 = max(0, x0); y0 = max(0, y0); x1 = min(img.size[0], x1); y1 = min(img.size[1], y1)
    c = img.crop((x0, y0, x1, y1))
    c = c.resize((c.size[0]*2, c.size[1]*2), Image.LANCZOS)
    c.save(out)
    print("crop %s %dx%d" % (out, c.size[0], c.size[1]))

PYEOF
margin() { # margin <png> <tag>
  python3 "$PIX" margin "$DIR/$1.png" > "$DIR/margin_$2.txt" 2>&1
  say "  margin_$2:"
  sed -n '1,4p' "$DIR/margin_$2.txt" | while IFS= read -r l; do say "    $l"; done
}
bands() { # bands <png> <xml> <tag>
  local out="$DIR/bands_$3.txt"
  python3 "$PIX" bands "$DIR/$1.png" "$DIR/$2.xml" > "$out" 2>&1
  say "  bands_$3:"
  sed -n '1,14p' "$out" | while IFS= read -r l; do say "    $l"; done
  say "  marked_$3=$(sed -n '2,200p' "$out" | grep -oE 'band[0-9]+|coloured_px=[0-9]+' | paste - - 2>/dev/null | sort -t= -k2 -nr | head -1 | tr '\n' ' ')"
}
discs() { # discs <png> <xml> <tag>
  python3 "$PIX" disc "$DIR/$1.png" "$DIR/$2.xml" "$3" > "$DIR/disc_$3.txt" 2>&1
  say "  discs_$3:"
  sed -n '1,6p' "$DIR/disc_$3.txt" | while IFS= read -r l; do say "    $l"; done
}
wash() { # wash <png> <xml> <tag>
  python3 "$PIX" wash "$DIR/$1.png" "$DIR/$2.xml" > "$DIR/wash_$3.txt" 2>&1
  say "  wash_$3:"
  sed -n '1,4p' "$DIR/wash_$3.txt" | while IFS= read -r l; do say "    $l"; done
}
crop1zone() { # crop1zone <png> <xml> <tag>  — قص ١× بدون تكبير
  local a tag="$3" png="$1" xml="$2"
  a="$(python3 "$PIX" area "$DIR/$xml.xml" 2>/dev/null)"
  if [ -n "$a" ] && [ "$a" != "NONE" ]; then
    say "  crop1_$tag=$(python3 "$PIX" crop1 "$DIR/$png.png" $a "$DIR/crop1_$tag.png" 2>&1)"
  fi
}
cropzone() { # cropzone <png> <xml> <tag>
  local a tag="$3" png="$1" xml="$2"
  a="$(python3 "$PIX" area "$DIR/$xml.xml" 2>/dev/null)"
  if [ -n "$a" ] && [ "$a" != "NONE" ]; then
    say "  crop_$tag=$(python3 "$PIX" crop "$DIR/$png.png" $a "$DIR/crop_$tag.png" 2>&1)"
  else
    say "  crop_$tag=SKIPPED (مفيش منطقة آيات)"
  fi
}

say "== ١١ · صفحة القراءة =="
start_app
sleep 18
ensure_app
adb shell wm dismiss-keyguard >/dev/null 2>&1

say "  -- إعدادات القراءة --"
tab_settings
for s in 1 2 3 4 5 6 7 8 9 10 11 12; do
  dump rst_$s >/dev/null 2>&1
  say "  settings_${s}_rows:"
  ui all "$DIR/rst_$s.xml" 2>/dev/null | grep -E "آية|كلمة|تلاوة|تتبع|تظليل|تشغيل|تحديد|القراءة" | head -8 | while IFS= read -r l; do say "    $l"; done
  adb shell input swipe 540 1750 540 700 260 >/dev/null 2>&1
  sleep 1
done

toggle_candidate() { # toggle_candidate <needle>
  local f xy
  for f in "$DIR"/rst_*.xml; do
    if [ "$(ui has "$f" "$1" contains 2>/dev/null)" = "YES" ]; then
      xy="$(python3 "$UX" tapcheck "$f" "$1" 2>/dev/null)"
      if [ -n "$xy" ] && [ "$xy" != "NONE" ]; then
        set -- $xy; adb shell input tap "$1" "$2" >/dev/null 2>&1; echo "$1 $2"; return 0
      fi
    fi
  done
  echo NONE
}
say "  toggle_ayah=$(toggle_candidate "تشغيل آية آية")"
say "  toggle_ayah2=$(toggle_candidate "آية آية")"
say "  toggle_follow=$(toggle_candidate "شكل علامة المتابعة")"
sleep 3
dump rst_after >/dev/null 2>&1
shot settings_reading_after
say "  settings_after_toggles:"
ui all "$DIR/rst_after.xml" 2>/dev/null | grep -E "آية|كلمة|تلاوة" | head -10 | while IFS= read -r l; do say "    $l"; done

go_home
dump rhome >/dev/null 2>&1
say "  home_nodes:"
ui all "$DIR/rhome.xml" 2>/dev/null | head -18 | while IFS= read -r l; do say "    $l"; done
say "  mushaf_icon=$(tap_ui rhome "المصحف" exact top)"
sleep 6
dump rsura >/dev/null 2>&1
say "  mushaf_icon_nodes:"
ui all "$DIR/rsura.xml" 2>/dev/null | head -10 | while IFS= read -r l; do say "    $l"; done
say "  open_surah=$(tap_ui rsura "الفاتحة" contains top)"
sleep 8
dump rpage >/dev/null 2>&1
VN="$(python3 "$VERSES" "$DIR/rpage.xml" 2>/dev/null | head -1)"
say "  first_try=$VN"
if [ "$VN" = "verse_nodes=0" ]; then
  say "  pages_tab=$(tap_ui rsura "صفحات" contains top)"
  sleep 6
  dump rpage2 >/dev/null 2>&1
  say "  open_surah_retry=$(tap_ui rpage2 "الفاتحة" contains top)"
  sleep 8
  dump rpage >/dev/null 2>&1
  say "  second_try=$(python3 "$VERSES" "$DIR/rpage.xml" 2>/dev/null | head -1)"
fi
say "  surah_list_nodes:"
ui all "$DIR/rsura.xml" 2>/dev/null | head -10 | while IFS= read -r l; do say "    $l"; done
sleep 7
dump rpage >/dev/null 2>&1
shot reading_page
say "  reading_page_head:"
ui all "$DIR/rpage.xml" 2>/dev/null | head -26 | while IFS= read -r l; do say "    $l"; done
say "  reading_page_verses:"
python3 "$VERSES" "$DIR/rpage.xml" 2>&1 | head -14 | while IFS= read -r l; do say "    $l"; done
say "  reading_page_controls:"
ui all "$DIR/rpage.xml" 2>/dev/null | grep -E "تشغيل|استمع|ابدأ|تلاوة|قائمة التشغيل|صفحة|جزء|إيقاف" | head -8 | while IFS= read -r l; do say "    $l"; done
cropzone reading_page rpage page

V1="$(python3 "$VERSES" "$DIR/rpage.xml" tap1 2>/dev/null)"
say "  verse_tap_at=$V1"
if [ -n "$V1" ] && [ "$V1" != "NONE" ]; then
  set -- $V1; adb shell input tap "$1" "$2" >/dev/null 2>&1
  sleep 4
  dump rverse >/dev/null 2>&1
  shot verse_options
  say "  verse_sheet_nodes:"
  ui all "$DIR/rverse.xml" 2>/dev/null | head -24 | while IFS= read -r l; do say "    $l"; done
  say "  verse_sheet_options:"
  ui all "$DIR/rverse.xml" 2>/dev/null | grep -E "تشغيل الآية|تفسير|نسخ|مشاركة|حفظ|استماع" | head -8 | while IFS= read -r l; do say "    $l"; done
  OPT="$(tap_ui rverse "تفسير" contains top)"
  say "  option_tapped=$OPT"
  sleep 4
  dump ropt >/dev/null 2>&1
  shot verse_option_open
  say "  after_option_texts:"
  ui all "$DIR/ropt.xml" 2>/dev/null | head -8 | while IFS= read -r l; do say "    $l"; done
  adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
  sleep 2
  # الآية اللي تحت في الصفحة: البطاقة لازم تقلب فوق مش تحت
  VB="$(python3 "$VERSES" "$DIR/rpage.xml" tap9 2>/dev/null)"
  say "  verse_tap_bottom_at=$VB"
  if [ -n "$VB" ] && [ "$VB" != "NONE" ]; then
    set -- $VB; adb shell input tap "$1" "$2" >/dev/null 2>&1
    sleep 4
    dump rverse_b >/dev/null 2>&1
    shot verse_options_bottom
    say "  verse_sheet_bottom_nodes:"
    ui all "$DIR/rverse_b.xml" 2>/dev/null | head -20 | while IFS= read -r l; do say "    $l"; done
    adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
    sleep 2
  fi
  dump rback >/dev/null 2>&1
  if [ "$(ui has "$DIR/rback.xml" "المصحف" exact 2>/dev/null)" = "YES" ]; then
    say "  back_to_reading=$(tap_ui rback "المصحف" exact bottom)"
    sleep 4
  fi
else
  say "  verse_tap=SKIPPED (مفيش عقد آية في الشجرة)"
fi

dump rp0 >/dev/null 2>&1
PLAY="$(tap_ui rp0 "تشغيل آية-آية" contains bottom)"
[ "$PLAY" = "NONE" ] && PLAY="$(tap_ui rp0 "تشغيل آية" contains bottom)"
[ "$PLAY" = "NONE" ] && PLAY="$(tap_ui rp0 "تشغيل" exact bottom)"
say "  play_tap=$PLAY"
sleep 6
say "  audio_started_after_play=$(adb shell dumpsys audio 2>/dev/null | grep -c 'state:started')"
sleep 10
dump rplay1 >/dev/null 2>&1
shot reading_play_1
bands reading_play_1 rplay1 play1
discs reading_play_1 rplay1 play1
cropzone reading_play_1 rplay1 play1
crop1zone reading_play_1 rplay1 play1
margin reading_play_1 play1
sleep 22
dump rplay2 >/dev/null 2>&1
shot reading_play_2
bands reading_play_2 rplay2 play2
discs reading_play_2 rplay2 play2
cropzone reading_play_2 rplay2 play2
crop1zone reading_play_2 rplay2 play2
margin reading_play_2 play2
sleep 22
dump rplay3 >/dev/null 2>&1
shot reading_play_3
bands reading_play_3 rplay3 play3
discs reading_play_3 rplay3 play3
cropzone reading_play_3 rplay3 play3
crop1zone reading_play_3 rplay3 play3
margin reading_play_3 play3
say "  progress_texts=$(ui all "$DIR/rplay1.xml" 2>/dev/null | grep -oE '[0-9٠-٩]+:[0-9٠-٩]+' | head -4 | tr '\n' ' ')"
PAUSE="$(tap_ui rplay3 "إيقاف مؤقت" contains bottom)"
[ "$PAUSE" = "NONE" ] && PAUSE="$(tap_ui rplay3 "إيقاف" exact bottom)"
say "  pause_tap=$PAUSE"
sleep 4
dump rpause >/dev/null 2>&1
shot player_paused
say "  player_paused_texts:"
ui all "$DIR/rpause.xml" 2>/dev/null | grep -E "تشغيل|إيقاف|0:|[٠-٩]+:[٠-٩]+" | head -8 | while IFS= read -r l; do say "    $l"; done
say "  player_paused_progress=$(ui all "$DIR/rpause.xml" 2>/dev/null | grep -oE '[0-9٠-٩]+:[0-9٠-٩]+' | head -4 | tr '\n' ' ')"
say "  audio_started_count=$(adb shell dumpsys audio 2>/dev/null | grep -c 'state:started')"
say "  media_session=$(adb shell dumpsys media_session 2>/dev/null | grep -m2 -E 'state=PlaybackState|active=' | tr -d '\r' | tr '\n' ' ' | cut -c1-140)"

tab_settings
say "  word_toggle=$(toggle_candidate "تمييز الكلمة أثناء التلاوة")"
say "  word_toggle2=$(toggle_candidate "تمييز الكلمة")"
sleep 3
dump rst_word >/dev/null 2>&1
shot settings_word
say "  settings_word_rows:"
ui all "$DIR/rst_word.xml" 2>/dev/null | grep -E "كلمة|آية|تلاوة|قارئ" | head -10 | while IFS= read -r l; do say "    $l"; done
go_home
dump rp2 >/dev/null 2>&1
say "  back_mushaf=$(tap_ui rp2 "المصحف" exact bottom)"
sleep 4
dump rp2b >/dev/null 2>&1
say "  reopen_surah=$(tap_ui rp2b "الفاتحة" contains top)"
sleep 7
dump rw1 >/dev/null 2>&1
shot reading_word_1
bands reading_word_1 rw1 word1
discs reading_word_1 rw1 word1
wash reading_word_1 rw1 word1
cropzone reading_word_1 rw1 word1
crop1zone reading_word_1 rw1 word1
sleep 20
dump rw2 >/dev/null 2>&1
shot reading_word_2
bands reading_word_2 rw2 word2
discs reading_word_2 rw2 word2
wash reading_word_2 rw2 word2
cropzone reading_word_2 rw2 word2
crop1zone reading_word_2 rw2 word2
say "  word_page_verses:"
python3 "$VERSES" "$DIR/rw2.xml" 2>&1 | head -10 | while IFS= read -r l; do say "    $l"; done

say "  -- المتابعة --"
dump rfb >/dev/null 2>&1
PAGE_BEFORE="$(ui all "$DIR/rfb.xml" 2>/dev/null | grep -oE "صفحة [٠-٩]+|جزء [٠-٩]+|آية [٠-٩]+|سورة [^ ]+" | head -3 | tr '\n' ' ')"
say "  page_before=$PAGE_BEFORE"
shot follow_before
for k in 1 2 3 4 5 6 7 8 9 10 11 12; do
  sleep 20
  dump rfn >/dev/null 2>&1
  PAGE_NOW="$(ui all "$DIR/rfn.xml" 2>/dev/null | grep -oE "صفحة [٠-٩]+|جزء [٠-٩]+|آية [٠-٩]+|سورة [^ ]+" | head -3 | tr '\n' ' ')"
  say "  follow_iter=$k page_now=$PAGE_NOW"
  if [ -n "$PAGE_NOW" ] && [ "$PAGE_NOW" != "$PAGE_BEFORE" ]; then
    say "  follow_changed=YES"
    shot follow_after
    bands follow_after rfn follow
    cropzone follow_after rfn follow
    break
  fi
done
say "  follow_end_page=$(ui all "$DIR/rfn.xml" 2>/dev/null | grep -oE "صفحة [0-9٠-٩]+|جزء [0-9٠-٩]+|آية [0-9٠-٩]+|سورة [^ ]+" | head -3 | tr '\n' ' ')"
say "== نهاية قياسات القراءة =="
