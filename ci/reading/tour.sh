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
# ١٢ · جولة أول تشغيل: اختبار تفاعل مش صور بس
# ============================================================================
STEP="$DIR/step.py"
cat > "$STEP" <<'PYEOF'
import re, sys
cmd, path = sys.argv[1], sys.argv[2]
t = open(path, encoding="utf-8", errors="replace").read()
rows = []
for tag in re.findall(r"<node\b[^>]*>", t, re.S):
    a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    v = (a.get("text") or a.get("content-desc") or "").strip()
    m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
    if not v or not m: continue
    b = [int(x) for x in m.groups()]
    rows.append((len(re.findall(r"[\u0600-\u06FF]", v)), v, b))
rows.sort(reverse=True)
if not rows:
    print("NONE"); sys.exit(0)
ar, v, b = rows[0]
if cmd == "text":
    print(v[:110].replace("\n", " "))
elif cmd == "bbox":
    print("%d %d %d %d" % (b[0], b[1], b[2], b[3]))
elif cmd == "dim":
    W, H = int(sys.argv[3]), int(sys.argv[4])
    x0, y0, x1, y1 = b
    if y1 + 70 < H - 120:
        print("%d %d" % (W // 2, y1 + 60))
    elif x0 > 70:
        print("%d %d" % (35, (y0 + y1) // 2))
    else:
        print("%d %d" % (W // 2, max(120, y0 - 60)))
PYEOF
step_text() { python3 "$STEP" text "$DIR/$1.xml" 2>/dev/null; }
step_bbox() { python3 "$STEP" bbox "$DIR/$1.xml" 2>/dev/null; }
dim_at()    { python3 "$STEP" dim "$DIR/$1.xml" 1080 2400 2>/dev/null; }

fresh_launch() {
  adb shell am force-stop $APP >/dev/null 2>&1
  sleep 2
  adb shell pm clear $APP >/dev/null 2>&1
  sleep 2
  adb shell pm grant $APP android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
  adb shell cmd appops set $APP POST_NOTIFICATION allow >/dev/null 2>&1
  start_app
  sleep 20
  ensure_app
  adb shell wm dismiss-keyguard >/dev/null 2>&1
  sleep 3
}

say "== ١٢ · جولة أول تشغيل =="
fresh_launch
dump tour_1 >/dev/null 2>&1
shot tour_1
say "  tour1_text=$(step_text tour_1)"
say "  tour1_card_bbox=$(step_bbox tour_1)"
say "  tour1_skip=$(grep -c 'تخطي' "$DIR/tour_1.xml" 2>/dev/null) tour1_next=$(grep -c 'التالي' "$DIR/tour_1.xml" 2>/dev/null)"
say "  tour1_nodes:"
ui all "$DIR/tour_1.xml" 2>/dev/null | head -14 | while IFS= read -r l; do say "    $l"; done

D1="$(dim_at tour_1)"
say "  dim_tap_1=$D1"
if [ -n "$D1" ] && [ "$D1" != "NONE" ]; then
  set -- $D1; adb shell input tap "$1" "$2" >/dev/null 2>&1
fi
sleep 4
dump tour_2 >/dev/null 2>&1
shot tour_2
say "  tour2_text=$(step_text tour_2)"
say "  tour2_nodes:"
ui all "$DIR/tour_2.xml" 2>/dev/null | head -14 | while IFS= read -r l; do say "    $l"; done
T1="$(step_text tour_1)"; T2="$(step_text tour_2)"
say "  advanced_1_to_2=$([ -n "$T2" ] && [ "$T1" != "$T2" ] && echo YES || echo NO)"

D2="$(dim_at tour_2)"
say "  dim_tap_2=$D2"
if [ -n "$D2" ] && [ "$D2" != "NONE" ]; then
  set -- $D2; adb shell input tap "$1" "$2" >/dev/null 2>&1
fi
sleep 4
dump tour_3 >/dev/null 2>&1
shot tour_3
say "  tour3_text=$(step_text tour_3)"
say "  tour3_nodes:"
ui all "$DIR/tour_3.xml" 2>/dev/null | head -14 | while IFS= read -r l; do say "    $l"; done
T3="$(step_text tour_3)"
say "  advanced_2_to_3=$([ -n "$T3" ] && [ "$T3" != "$T2" ] && echo YES || echo NO)"
say "  tour3_skip=$(grep -c 'تخطي' "$DIR/tour_3.xml" 2>/dev/null)"

fresh_launch
dump tskip0 >/dev/null 2>&1
shot tour_skip_before
say "  skip_screen_text=$(step_text tskip0)"
SK="$(tap_ui tskip0 "تخطي" contains bottom)"
say "  skip_tap=$SK"
sleep 6
dump tskip1 >/dev/null 2>&1
shot tour_skip_after
say "  skip_after_text=$(step_text tskip1)"
say "  skip_after_nodes:"
ui all "$DIR/tskip1.xml" 2>/dev/null | head -14 | while IFS= read -r l; do say "    $l"; done
say "  skip_worked=$([ "$(step_text tskip1)" != "$(step_text tskip0)" ] && echo YES || echo NO)"

say "== ١٢ب · نافذة اختيار الترجمة =="
tab_settings
if scroll_find "الترجمة" 12 contains; then
  dump tset1 >/dev/null 2>&1
  say "  translation_row_tap=$(tap_ui tset1 "الترجمة" contains top)"
  sleep 5
  dump tdlg >/dev/null 2>&1
  shot translation_picker
  say "  translation_dialog_nodes:"
  ui all "$DIR/tdlg.xml" 2>/dev/null | head -18 | while IFS= read -r l; do say "    $l"; done
else
  say "  translation_row=NOT_FOUND"
fi
say "== نهاية جولة أول تشغيل =="
