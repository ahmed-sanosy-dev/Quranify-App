#!/usr/bin/env bash
# ============================================================================
# قياس مسار الإشعارات والأذان على محاكي API 34.
#
# تثبيت عادي بدون -g (زي المستخدم) → حالة الإذن قبل أول فتح → البانر العربي →
# منح الإذن → البانر يختفي → تذكير الورد (تسجيل/إلغاء) → أذان صلاة حقيقي
# بيطلع في وقته → صوت القناة لكل واحد من الأربعة أصوات + دليل التشغيل الصوتي.
#
# كل سطر قياس فيه رقم أو MATCH/NO. أي قياس فاشل بيطلع FAIL صريح — مفيش استنتاج.
# المخرجات كلها في $EVIDENCE/notif وبتتحفظ في artifacts.
# ============================================================================
set +e
APP=com.tarteel.app
ACT=$APP/com.ryanheise.audioservice.AudioServiceActivity
# مسار الـAPK: download-artifact بيحافظ على البنية تحت أقل أب مشترك (app/),
# فالملف بيطلع في apk/build/... مش apk/... — بندوّر عليه بدل ما نفترض.
APK="${APK_PATH:-}"
[ -n "$APK" ] && [ -f "$APK" ] || APK="$(find . -name 'app-x86_64-release.apk' 2>/dev/null | head -1)"
[ -n "$APK" ] && [ -f "$APK" ] || APK="$(find . -name '*-release.apk' 2>/dev/null | head -1)"
RES_IDS="${RES_IDS:-}"
[ -n "$RES_IDS" ] && [ -f "$RES_IDS" ] || RES_IDS="$(find . -name 'res_ids.txt' 2>/dev/null | head -1)"
DIR="${EVIDENCE:-artifacts}/notif"
mkdir -p "$DIR"
SUM="$DIR/summary.txt"
: > "$SUM"
say() { echo "$*"; echo "$*" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
sum() { echo "$*" >> "$SUM"; echo "$*"; echo "$*" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }

cp -f "$RES_IDS" "$DIR/res_ids.txt" 2>/dev/null

# ---------------------------------------------------------------- مساعد الشجرة
UX="$DIR/uix.py"
cat > "$UX" <<'PYEOF'
import re, sys


def nodes(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        t = fh.read()
    out = []
    for tag in re.findall(r"<node\b[^>]*>", t, re.S):
        a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
        desc = (a.get("content-desc") or "")
        for k, v in (("&#10;", "\n"), ("&amp;", "&"), ("&quot;", '"'),
                     ("&lt;", "<"), ("&gt;", ">"), ("&#39;", "'")):
            desc = desc.replace(k, v)
        text = a.get("text") or ""
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
        box = tuple(int(x) for x in m.groups()) if m else None
        out.append(dict(desc=desc, text=text, box=box,
                        clickable=a.get("clickable") == "true",
                        checked=a.get("checked") == "true",
                        selected=a.get("selected") == "true",
                        cls=a.get("class") or ""))
    return out


def hits(ns, needle, match):
    out = []
    for n in ns:
        vals = (n["desc"], n["text"])
        ok = any(v == needle for v in vals) if match == "exact" else any(needle in v for v in vals)
        if ok and n["box"]:
            out.append(n)
    out.sort(key=lambda n: n["box"][1])
    return out


def main():
    cmd = sys.argv[1]
    path = sys.argv[2]
    ns = nodes(path)
    if cmd == "has":
        needle = sys.argv[3]
        match = sys.argv[4] if len(sys.argv) > 4 else "contains"
        print("YES" if hits(ns, needle, match) else "NO")
        return 0 if hits(ns, needle, match) else 1
    if cmd == "list":
        needle, match = sys.argv[3], sys.argv[4] if len(sys.argv) > 4 else "contains"
        hs = hits(ns, needle, match)
        if not hs:
            print("NONE")
            return 1
        for n in hs:
            print("y=%-5d box=%s checked=%s selected=%s clickable=%s desc=%r"
                  % (n["box"][1], n["box"], n["checked"], n["selected"],
                     n["clickable"], n["desc"][:110]))
        return 0
    if cmd == "tap":
        needle = sys.argv[3]
        match = sys.argv[4] if len(sys.argv) > 4 else "contains"
        where = sys.argv[5] if len(sys.argv) > 5 else "top"
        hs = hits(ns, needle, match)
        if not hs:
            print("NONE")
            return 1
        n = hs[-1] if where == "bottom" else hs[0]
        x1, y1, x2, y2 = n["box"]
        print("%d %d" % ((x1 + x2) // 2, (y1 + y2) // 2))
        return 0
    if cmd == "state":
        needle = sys.argv[3]
        match = sys.argv[4] if len(sys.argv) > 4 else "exact"
        hs = hits(ns, needle, match)
        if not hs:
            print("NONE")
            return 1
        for n in hs:
            print("checked=%s selected=%s box=%s" % (n["checked"], n["selected"], n["box"]))
        return 0
    if cmd == "text":
        needle = sys.argv[3]
        found = False
        for n in ns:
            for v in (n["desc"], n["text"]):
                if v and needle in v:
                    print(repr(v))
                    found = True
        if not found:
            print("NONE")
            return 1
        return 0
    if cmd == "all":
        for n in ns:
            v = (n["desc"] or n["text"] or "").strip()
            if v:
                print("%s | %s" % (n["box"], v[:160]))
        return 0
    print("unknown cmd", cmd, file=sys.stderr)
    return 2


sys.exit(main())
PYEOF

ui() { python3 "$UX" "$@"; }

# ------------------------------------------------------------------ مساعد adb
dump() {
  local n="$1" a=0 sz
  while [ $a -lt 4 ]; do
    adb shell rm -f /sdcard/w.xml >/dev/null 2>&1
    adb shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
    sz="$(adb shell stat -c '%s' /sdcard/w.xml 2>/dev/null | tr -d '\r')"
    if [ -n "${sz:-}" ] && [ "${sz:-0}" -gt 300 ]; then
      adb shell cat /sdcard/w.xml > "$DIR/$n.xml" 2>/dev/null
      say "  dump_$n=ok bytes=$sz"
      return 0
    fi
    adb shell am force-stop com.android.uiautomator >/dev/null 2>&1
    sleep 2
    a=$((a + 1))
  done
  printf '<hierarchy></hierarchy>' > "$DIR/$n.xml"
  say "  dump_$n=FAIL"
  return 1
}

shot() {
  adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null
  say "  shot=$1.png bytes=$(stat -c%s "$DIR/$1.png" 2>/dev/null)"
}

tap_ui() { # tap_ui <xml> <needle> [exact|contains] [top|bottom]
  local xy
  xy="$(ui tap "$DIR/$1.xml" "$2" "${3:-contains}" "${4:-top}" 2>/dev/null)"
  if [ -n "$xy" ] && [ "$xy" != "NONE" ]; then
    set -- $xy
    adb shell input tap "$1" "$2" >/dev/null 2>&1
    echo "$1 $2"
    return 0
  fi
  echo NONE
  return 1
}

scroll_find() { # scroll_find <needle> [max] [exact|contains]
  local i=0
  while [ $i -lt "${2:-10}" ]; do
    dump sc >/dev/null 2>&1
    if [ "$(ui has "$DIR/sc.xml" "$1" "${3:-contains}" 2>/dev/null)" = "YES" ]; then
      return 0
    fi
    adb shell input swipe 540 1750 540 700 260 >/dev/null 2>&1
    sleep 1
    i=$((i + 1))
  done
  return 1
}

tab_settings() {
  dump nav >/dev/null 2>&1
  local xy
  xy="$(tap_ui nav "الإعدادات" exact top)"
  if [ "$xy" = "NONE" ]; then
    adb shell input tap 900 2280 >/dev/null 2>&1
    say "  nav_settings=coord 900 2280"
  else
    say "  nav_settings=ui $xy"
  fi
  sleep 5
}

# كل الحوارات اللي بتحجب الشجرة: «التطبيق مش بيستجيب» + حوار إذن الإشعارات.
# $1 = allow|deny (الافتراضي allow) — بيحدد نعمل إيه في حوار إذن الإشعارات.
dismiss_dialogs() {
  local mode="${1:-allow}" a=0 xy
  while [ $a -lt 5 ]; do
    dump dlg >/dev/null 2>&1
    if [ "$(ui has "$DIR/dlg.xml" "isn't responding" contains 2>/dev/null)" = "YES" ] ||
       [ "$(ui has "$DIR/dlg.xml" "لا يستجيب" contains 2>/dev/null)" = "YES" ]; then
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

ensure_app() {
  local i=0 f
  while [ $i -lt 4 ]; do
    dismiss_dialogs allow
    f="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
    echo "$f" | grep -q "$APP" && { say "  focus_app=ok"; return 0; }
    say "  focus_app=retry$i ($(echo $f | cut -c1-80))"
    adb shell am start -W -n "$ACT" >/dev/null 2>&1
    sleep 14; i=$((i+1))
  done
  say "  focus_app=FAIL"
  return 1
}

# حالة مشغّل صوت الإشعارات في dumpsys audio (state:started يعني بيرنّ دلوقتي).
player_state() {
  # [^\n] في ERE معناها «أي حرف غير backslash وغير n» مش «أي حرف غير سطر جديد»،
  # فكانت بترجّع فاضي. بنقرا السطر اللي فيه USAGE_NOTIFICATION ونستخرج منه.
  # لازم السطر يبقى AudioPlaybackConfiguration: أول سطر فيه usage=USAGE_NOTIFICATION
  # في dumpsys audio بيبقى سطر ميكسّر من قسم الـvolume ومفيهوش piid ولا state.
  grep -F "AudioPlaybackConfiguration" "$1" 2>/dev/null | grep -F "usage=USAGE_NOTIFICATION" |
    head -1 | tr -d '\r' | grep -oE "piid:[0-9]+|state:[a-z]+|sampleRate=[0-9]+" | tr '\n' ' '
}

alarms_when() { # alarms_when <name> -> "ms ms ms"
  adb shell dumpsys alarm > "$DIR/$1.txt" 2>/dev/null
  grep -oE "Alarm\{[^}]*com\.tarteel\.app\}" "$DIR/$1.txt" 2>/dev/null |
    grep -oE "(origWhen|when) [0-9]{10,}" | awk '{print $2}' | sort -n | uniq | tr '\n' ' '
}

notif_keys() {
  adb shell dumpsys notification --noredact 2>/dev/null |
    grep -oE "key=[^ ,]+" | grep -F "com.tarteel.app" | sort -u | tr '\n' ' '
}

set_clock() { # set_clock <epoch_sec> -> delta seconds (now - target)
  local tgt="$1" now delta
  adb root >/dev/null 2>&1
  sleep 1
  adb wait-for-device >/dev/null 2>&1
  adb shell "date -d @$tgt" > "$DIR/date1.log" 2>&1
  now="$(adb shell date +%s 2>/dev/null | tr -d '\r')"
  delta=$(( ${now:-0} - tgt ))
  if [ "${delta#-}" -gt 5 ]; then
    adb shell "date -u $(date -u -d "@$tgt" +%m%d%H%M%Y.%S)" > "$DIR/date2.log" 2>&1
    now="$(adb shell date +%s 2>/dev/null | tr -d '\r')"
    delta=$(( ${now:-0} - tgt ))
    say "  clock_set_fallback=$(tr -d '\r' < "$DIR/date2.log" | head -1)"
  fi
  echo "$delta"
}

res_id_of() { # res_id_of <name> -> hex id or empty
  grep -E "raw/$1\$" "$DIR/res_ids.txt" 2>/dev/null |
    grep -oE "0x[0-9a-f]+" | head -1
}

# ---- ٥ب · الأذان الافتراضي: من غير ما نلمس إعداد الصوت خالص
run_default_sound() {
  say "== ٥ب · الأذان الافتراضي (من غير أي لمس للصوت) =="
  ensure_app
  sleep 4
  adb shell dumpsys notification --noredact > "$DIR/chan_5b.txt" 2>/dev/null
  local cur got_name got_id
  cur="$(grep -oE "NotificationChannel\{mId='adhan[^']*'[^}]*mDeleted=false[^}]*\}" "$DIR/chan_5b.txt" | head -1)"
  got_name="$(echo "$cur" | grep -oE "mSound=android\.resource://$APP/raw/[a-zA-Z_]+" | grep -oE "[a-zA-Z_]+$")"
  got_id="$(echo "$cur" | grep -oE "mId='adhan[^']*'")"
  say "  default_channel=${got_id:-none} default_sound=${got_name:-none}"
  shot default_sound_page
  adb shell cmd statusbar collapse >/dev/null 2>&1
  adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
  sleep 3
  local keys_before first delta t found key_new new now_keys
  keys_before="$(notif_keys)"
  first="$(alarms_when a_default_fire | awk '{print $1}')"
  say "  next_alarm_ms=$first"
  if [ -z "$first" ]; then
    say "  DEFAULT_FIRE=FAIL مفيش ألارم"
    sum "٥ب) الأذان الافتراضي: FAIL — مفيش ألارم مجدول"
    return 1
  fi
  delta="$(set_clock $(( first / 1000 - 45 )))"
  say "  clock_delta_s=$delta device_date=$(adb shell date | tr -d '\r')"
  t=0; found=NONE; key_new=""
  while [ $t -lt 240 ]; do
    sleep 6; t=$((t + 6))
    now_keys="$(notif_keys)"; new=""
    for k in $now_keys; do echo "$keys_before" | grep -qF "$k" || new="$new $k"; done
    if [ -n "$new" ]; then found="$t"; key_new="$(echo $new | awk '{print $1}')"; break; fi
  done
  say "  fired_after_wait_s=$found"
  if [ "$found" = "NONE" ]; then
    say "  DEFAULT_FIRE=FAIL مفيش إشعار جديد"
    sum "٥ب) الأذان الافتراضي: FAIL — مفيش إشعار"
    return 1
  fi
  adb shell dumpsys audio > "$DIR/audio_default_fire.txt" 2>/dev/null
  adb shell dumpsys notification --noredact > "$DIR/notif_default.txt" 2>/dev/null
  say "  player_at_fire=$(player_state "$DIR/audio_default_fire.txt")"
  say "  posted:"
  sed -n "/$(echo "$key_new" | sed 's/[|]/\\|/g')/,+12p" "$DIR/notif_default.txt" | tr -d '\r' | grep -E "channel=|android.title|android.text" | cut -c1-160 | head -6 | while IFS= read -r l; do say "    $l"; done
  local piid ev dur wait_s last
  piid="$(player_state "$DIR/audio_default_fire.txt" | grep -oE "piid:[0-9]+" | head -1)"
  wait_s=0; last=""
  while [ $wait_s -lt 260 ]; do
    sleep 10; wait_s=$((wait_s + 10))
    adb shell dumpsys audio > "$DIR/audio_default_last.txt" 2>/dev/null
    last="$(player_state "$DIR/audio_default_last.txt")"
    echo "$last" | grep -q "state:started" || break
  done
  ev="$(grep -E "player ${piid:-piid:0} event:(started|stopped)" "$DIR/audio_default_last.txt" 2>/dev/null | tail -2)"
  dur="$(echo "$ev" | awk '{n=split($2,t,":"); s=t[1]*3600+t[2]*60+t[3]+t[4]/1000; if($5 ~ /started/){st=s; has=1} else if(has){printf "%.1f", s-st; f=1}} END{if(!f) printf "NOT_MEASURED"}')"
  say "  player_piid=${piid:-none} poll_end_s=$wait_s played_s=$dur"
  say "  player_events=$(echo "$ev" | tr '\n' ';')"
  shot default_heads_up
  sum "٥ب) الأذان الافتراضي (من غير لمس الصوت): قناة=${got_id:-none} صوت=${got_name:-none} | طلع بعد ${found}s | piid=${piid:-none} | مدة_التشغيل=${dur}s"
  return 0
}

# ============================================================================
say "== ٠ · الجهاز =="
adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done' >/dev/null 2>&1
adb root >/dev/null 2>&1
sleep 2
adb wait-for-device >/dev/null 2>&1
say "  api=$(adb shell getprop ro.build.version.sdk | tr -d '\r') abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r')"
say "  tz=$(adb shell getprop persist.sys.timezone | tr -d '\r') date=$(adb shell date | tr -d '\r')"
say "  apk=$APK bytes=$(stat -c%s "$APK" 2>/dev/null)"
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure anr_show_background 0 >/dev/null 2>&1
adb shell settings put global auto_time 0 >/dev/null 2>&1
adb shell settings put global auto_time_zone 0 >/dev/null 2>&1
say "  zen_mode=$(adb shell settings get global zen_mode | tr -d '\r')"
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1
sleep 1

say "== ١ · تثبيت بدون -g (زي المستخدم) =="
adb uninstall $APP >/dev/null 2>&1
adb install -r -d "$APK" > "$DIR/install.log" 2>&1
say "  install_exit=$? tail=$(tail -2 "$DIR/install.log" | tr '\n' ' ' | tr -d '\r')"
adb shell pm clear $APP >/dev/null 2>&1
if ! adb shell pm list packages 2>/dev/null | grep -q tarteel; then
  say "  FATAL: التطبيق مش مثبّت — apk=$APK"
  say "  install_log=$(tail -3 "$DIR/install.log" 2>/dev/null | tr '\n' ' ')"
  sum "FATAL: التطبيق مش مثبّت (apk=$APK) — كل القياسات تحت باطلة"
  exit 1
fi
adb shell dumpsys package $APP > "$DIR/pkg_install.txt" 2>/dev/null
say "  targetSdk=$(grep -m1 targetSdkVersion "$DIR/pkg_install.txt" | tr -d '\r' | tr -s ' ')"
say "  appops_POST_NOTIFICATION_before_launch=$(adb shell appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
say "  runtime_perms_before_launch:"
grep -E "POST_NOTIFICATIONS|SCHEDULE_EXACT_ALARM|RECEIVE_BOOT_COMPLETED|WAKE_LOCK|FOREGROUND_SERVICE:" "$DIR/pkg_install.txt" | tr -d '\r' | head -8 | while IFS= read -r l; do say "    $(echo "$l" | tr -s ' ')"; done
say "  appops_SCHEDULE_EXACT_ALARM_before_launch=$(adb shell appops get $APP SCHEDULE_EXACT_ALARM 2>&1 | tr -d '\r' | tr '\n' ' ')"
A0="$(alarms_when a_install)"
say "  alarms_after_install=$(echo $A0 | wc -w)"
sum "1) تثبيت بدون -g: POST_NOTIFICATION=$(adb shell appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ') | SCHEDULE_EXACT_ALARM=$(adb shell appops get $APP SCHEDULE_EXACT_ALARM 2>&1 | tr -d '\r' | tr '\n' ' ') | alarms=$(echo $A0 | wc -w)"

say "== ٢ · أول فتح: حوار الإذن + البانر =="
adb logcat -c >/dev/null 2>&1
adb shell am start -W -n "$ACT" > "$DIR/launch1.log" 2>&1
sleep 18
say "  == حوارات أول فتح (بنرفض إذن الإشعارات عشان البانر يبان) =="
dismiss_dialogs deny
sleep 3
j=0
while [ $j -lt 3 ]; do
  dump pre_b0 >/dev/null 2>&1
  if [ "$(ui has "$DIR/pre_b0.xml" "isn't responding" contains 2>/dev/null)" = "YES" ] ||
     [ "$(ui has "$DIR/pre_b0.xml" "Close app" contains 2>/dev/null)" = "YES" ]; then
    say "  anr_again_retry=$j"
    dismiss_dialogs deny
    sleep 4
    j=$((j+1))
  else
    break
  fi
done
i=0
while [ $i -lt 3 ] && ! adb shell dumpsys window 2>/dev/null | grep -q "$APP"; do
  say "  first_launch_not_foreground_retry=$i"
  adb shell am start -W -n "$ACT" >/dev/null 2>&1
  sleep 12
  dismiss_dialogs deny
  i=$((i+1))
done
sleep 2
dump b0
cp -f "$DIR/b0.xml" "$DIR/b1.xml"
say "  focus_after_first_launch=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-100)"
say "  home_rendered=$(ui has "$DIR/b0.xml" "الفاتحة" contains 2>/dev/null)"
say "  appops_after_first_launch=$(adb shell appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
BANNER="$(ui has "$DIR/b1.xml" "الإشعارات مقفولة" contains 2>/dev/null)"
say "  banner_visible=$BANNER"
say "  banner_text_exact:"
ui text "$DIR/b1.xml" "الإشعارات مقفولة" | while IFS= read -r l; do say "    $l"; done
say "  banner_button:"
ui text "$DIR/b1.xml" "افتح الإعدادات" | while IFS= read -r l; do say "    $l"; done
shot blocked
sum "2) البانر والإذن مقفول: banner_visible=$BANNER | appops=$(adb shell appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"

say "== ٣ · منح الإذن ثم خلفية/أمامية → البانر يختفي =="
adb shell pm grant $APP android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
adb shell cmd appops set --uid $APP POST_NOTIFICATION allow >/dev/null 2>&1
adb shell cmd appops set $APP POST_NOTIFICATION allow >/dev/null 2>&1
say "  appops_after_grant=$(adb shell appops get $APP POST_NOTIFICATION 2>&1 | tr -d '\r' | tr '\n' ' ')"
say "  pm_grant_check=$(adb shell dumpsys package $APP 2>/dev/null | grep -m1 "POST_NOTIFICATIONS" | tr -d '\r' | tr -s ' ')"
adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
sleep 4
say "  background_focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-120)"
adb shell am start -W -n "$ACT" > "$DIR/launch2.log" 2>&1
sleep 12
ensure_app
sleep 2
dump b2
GONE="$(ui has "$DIR/b2.xml" "الإشعارات مقفولة" contains 2>/dev/null)"
say "  banner_after_grant_bg_fg=$GONE (المطلوب NO)"
if [ "$GONE" = "YES" ]; then
  say "  البانر لسه ظاهر بعد الخلفية/الأمامية — إعادة تشغيل باردة"
  adb shell am force-stop $APP >/dev/null 2>&1
  sleep 2
  adb shell am start -W -n "$ACT" > "$DIR/launch2b.log" 2>&1
  sleep 14
  ensure_app
  dump b2
  GONE="$(ui has "$DIR/b2.xml" "الإشعارات مقفولة" contains 2>/dev/null)"
  say "  banner_after_grant_cold=$GONE"
fi
say "  home_rendered_after_grant=$(ui has "$DIR/b2.xml" "الفاتحة" contains 2>/dev/null)"
shot allowed
sum "3) بعد منح الإذن وخلفية/أمامية: banner=$GONE | home=$(ui has "$DIR/b2.xml" "الفاتحة" contains 2>/dev/null)"

say "== ٤ · تذكير الورد: تسجيل ثم إلغاء (والأذان ما يتمسحش) =="
tab_settings
dump st0 >/dev/null 2>&1
say "  settings_page_nodes:"
ui all "$DIR/st0.xml" 2>/dev/null | head -22 | while IFS= read -r l; do say "    $l"; done
if scroll_find "تذكير الورد اليومي" 10 contains; then
  say "  wird_row=found"
  dump w0
  W_BEFORE="$(alarms_when a_wird_before)"
  say "  alarms_before=$(echo $W_BEFORE | wc -w)"
  say "  wird_tap=$(tap_ui w0 "تذكير الورد اليومي" contains top)"
  sleep 4
  dismiss_dialogs allow
  sleep 4
  dump w1
  say "  wird_subtitle_on:"
  ui text "$DIR/w1.xml" "كل يوم الساعة" | while IFS= read -r l; do say "    $l"; done
  W_ON="$(alarms_when a_wird_on)"
  say "  alarms_after_on=$(echo $W_ON | wc -w)"
  say "  wird_tap_off=$(tap_ui w1 "تذكير الورد اليومي" contains top)"
  sleep 6
  dump w2
  W_OFF="$(alarms_when a_wird_off)"
  say "  alarms_after_off=$(echo $W_OFF | wc -w)"
  printf '%s\n' $W_BEFORE | sort -n > "$DIR/w_before.txt"
  printf '%s\n' $W_OFF | sort -n > "$DIR/w_off.txt"
  if diff -q "$DIR/w_before.txt" "$DIR/w_off.txt" >/dev/null 2>&1; then
    ADHAN_KEPT=YES
  else
    ADHAN_KEPT=NO
    say "  adhan_alarm_diff:"
    diff "$DIR/w_before.txt" "$DIR/w_off.txt" | head -10 | while IFS= read -r l; do say "    $l"; done
  fi
  shot wird_off
  sum "4) تذكير الورد: alarms before=$(echo $W_BEFORE | wc -w) on=$(echo $W_ON | wc -w) off=$(echo $W_OFF | wc -w) | ألارمات الأذان زي ما هي=$ADHAN_KEPT"
else
  say "  wird_row=NOT_FOUND"
  sum "4) تذكير الورد: FAIL — الصف مش ظاهر في الإعدادات"
fi

say "== ٥ · المواقيت: تفعيل أذان الفجر =="
adb shell cmd appops set $APP SCHEDULE_EXACT_ALARM allow >/dev/null 2>&1
say "  exact_alarm_after_grant=$(adb shell appops get $APP SCHEDULE_EXACT_ALARM 2>&1 | tr -d '\r' | tr '\n' ' ')"
say "  canScheduleExact=$(adb shell dumpsys package $APP 2>/dev/null | grep -m1 -A0 "SCHEDULE_EXACT_ALARM" | tr -d '\r' | tr -s ' ')"
tab_settings
if scroll_find "مواقيت الصلاة" 12 contains; then
  say "  prayer_row=$(tap_ui sc "مواقيت الصلاة" contains top)"
  sleep 8
  dump p0
  say "  prayer_page=$(ui has "$DIR/p0.xml" "صوت التنبيه" contains 2>/dev/null)"
  say "  next_prayer_line:"
  ui text "$DIR/p0.xml" "الصلاة الجاية" | while IFS= read -r l; do say "    $l"; done
  ui text "$DIR/p0.xml" "باقي" | while IFS= read -r l; do say "    $l"; done
  say "  fajr_switch_matches_before_toggle:"
  ui list "$DIR/p0.xml" "أذان الفجر" exact | while IFS= read -r l; do say "    $l"; done
  say "  fajr_toggle=$(tap_ui p0 "أذان الفجر" exact top)"
  sleep 4
  dismiss_dialogs allow
  sleep 6
  dump p1
  say "  fajr_switch_state_after_toggle:"
  ui state "$DIR/p1.xml" "أذان الفجر" exact | while IFS= read -r l; do say "    $l"; done
  adb shell dumpsys notification --noredact > "$DIR/chan_default.txt" 2>/dev/null
  say "  channel_after_enable_default:"
  grep -oE "mId='adhan[^']*'[^}]*" "$DIR/chan_default.txt" | head -3 | while IFS= read -r l; do
    say "    $(echo "$l" | grep -oE "mId='[^']*'|mSound=[^,]*|mImportance=[0-9]+" | tr '\n' ' ')"
  done
  A_ADHAN="$(alarms_when a_adhan_on)"
  say "  alarms_after_adhan=$(echo $A_ADHAN | wc -w)"
  say "  alarm_whens=$(echo $A_ADHAN | cut -c1-200)"
  sum "5) أذان الفجر مفعّل: alarms=$(echo $A_ADHAN | wc -w) | exact_alarm=$(adb shell appops get $APP SCHEDULE_EXACT_ALARM 2>&1 | tr -d '\r' | tr '\n' ' ')"
else
  say "  prayer_row=NOT_FOUND"
  sum "5) المواقيت: FAIL — الصف مش ظاهر"
fi

# ------------------------------------------------------- ٦ · الأصوات الأربعة
run_sound() { # run_sound <key> <arabic-label>
  local key="$1" label="$2"
  say "== ٦ · صوت: $key ($label) =="
  ensure_app
  sleep 6
  if ! scroll_find "صوت التنبيه" 12 contains; then
    say "  sound_section=NOT_FOUND"
    sum "6/$key) FAIL — قسم «صوت التنبيه» مش ظاهر"
    return 1
  fi
  dump s_$key
  say "  chip_matches:"
  ui list "$DIR/s_$key.xml" "$label" exact | while IFS= read -r l; do say "    $l"; done
  say "  chip_tap=$(tap_ui s_$key "$label" exact bottom)"
  sleep 6
  dump s2_$key
  say "  chip_state_after:"
  ui state "$DIR/s2_$key.xml" "$label" exact | while IFS= read -r l; do say "    $l"; done
  shot sound_$key

  adb shell dumpsys notification --noredact > "$DIR/chan_$key.txt" 2>/dev/null
  say "  channel_block_$key:"
  grep -oE "mId='adhan[^']*'[^}]*" "$DIR/chan_$key.txt" | head -3 | while IFS= read -r l; do
    say "    $(echo "$l" | grep -oE "mId='[^']*'|mSound=[^,]*|mImportance=[0-9]+" | tr '\n' ' ')"
  done
  local want_name got_name want_hex got_hex match cur
  want_name="adhan_$key"
  want_hex="$(res_id_of "$want_name")"
  # القناة الحالية = أول قناة adhan لسه شغالة (mDeleted=false). القديمة بتفضل في
  # الـdump كـtombstone بـmDeleted=true، وكانت بتتقري كإنها القناة الحالية.
  cur="$(grep -oE "NotificationChannel\{mId='adhan[^']*'[^}]*mDeleted=false[^}]*\}" "$DIR/chan_$key.txt" | head -1)"
  got_name="$(echo "$cur" | grep -oE "mSound=android\.resource://$APP/raw/[a-zA-Z_]+" | grep -oE "[a-zA-Z_]+$")"
  got_id="$(echo "$cur" | grep -oE "mId='adhan[^']*'")"
  got_hex="$(res_id_of "${got_name:-none}")"
  if [ -n "$got_name" ] && [ "$got_name" = "$want_name" ]; then match=YES; else match=NO; fi
  say "  sound_wanted=$want_name (hex $want_hex) channel=${got_id:-none} channel_sound=${got_name:-none} (hex ${got_hex:-none}) match=$match"
  say "  channel_line=$(echo "$cur" | cut -c1-300)"

  # ---- إطلاق إشعار حقيقي على القناة دي
  # ممنوع force-stop هنا: بيشيل ألارمات الباكدج، فالإشعار ما هيطلعش خالص.
  # بنبعت التطبيق للخلفية بس، والألارم يفضل مجديول زي ما هو.
  adb shell cmd statusbar collapse >/dev/null 2>&1
  adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
  sleep 3
  say "  focus_after_home=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r' | cut -c1-100)"
  local keys_before first delta
  keys_before="$(notif_keys)"
  say "  notif_keys_before=$(echo $keys_before | cut -c1-160)"
  first="$(alarms_when a_fire_$key | awk '{print $1}')"
  say "  next_alarm_ms=$first"
  if [ -z "$first" ]; then
    say "  FIRE=FAIL مفيش ألارم مجدول"
    sum "6/$key) channel=$want got=$gothex match=$match | fire=FAIL(no alarm)"
    return 1
  fi
  delta="$(set_clock $(( first / 1000 - 45 )))"
  say "  clock_delta_s=$delta (المطلوب ≤ 5) device_date=$(adb shell date | tr -d '\r')"
  local t=0 found=NONE key_new=""
  while [ $t -lt 240 ]; do
    sleep 6
    t=$((t + 6))
    local now_keys new
    now_keys="$(notif_keys)"
    new=""
    for k in $now_keys; do
      echo "$keys_before" | grep -qF "$k" || new="$new $k"
    done
    if [ -n "$new" ]; then
      found="$t"
      key_new="$(echo $new | awk '{print $1}')"
      break
    fi
  done
  say "  fired_after_wait_s=$found"
  if [ "$found" = "NONE" ]; then
    adb shell dumpsys notification --noredact > "$DIR/notif_none_$key.txt" 2>/dev/null
    say "  FIRE=FAIL — مفيش إشعار جديد خلال ٢٤٠ ثانية"
    say "  alarms_now=$(alarms_when a_after_$key | wc -w) device_date=$(adb shell date | tr -d '\r')"
    say "  logcat_notif:"
    adb logcat -d 2>/dev/null | grep -iE "tarteel.*(notif|alarm|adhan)|NotificationService.*tarteel" | tail -8 | cut -c1-180 | while IFS= read -r l; do say "    $l"; done
    sum "6/$key) channel=$want got=$gothex match=$match | fire=FAIL"
    return 1
  fi
  adb shell dumpsys audio > "$DIR/audio_$key.txt" 2>/dev/null
  say "  player_at_fire=$(player_state "$DIR/audio_$key.txt")"
  adb shell dumpsys media.audio_flinger > "$DIR/flinger_$key.txt" 2>/dev/null
  adb shell dumpsys notification --noredact > "$DIR/notif_$key.txt" 2>/dev/null
  adb logcat -d > "$DIR/logcat_$key.txt" 2>/dev/null
  say "  notif_key_new=$key_new"
  say "  posted_record:"
  sed -n "/$(echo "$key_new" | sed 's/[|]/\\|/g')/,+18p" "$DIR/notif_$key.txt" | tr -d '\r' | grep -E "key=|channel=|importance=|android.title|android.text|sound=" | cut -c1-200 | head -8 | while IFS= read -r l; do say "    $l"; done
  local ap
  ap="$(grep -cE "USAGE_NOTIFICATION" "$DIR/audio_$key.txt" 2>/dev/null)"
  say "  audio_usage_notification_lines=$ap"
  say "  audio_players:"
  grep -E "state:started|USAGE_NOTIFICATION|com\.tarteel" "$DIR/audio_$key.txt" 2>/dev/null | tr -d '\r' | cut -c1-200 | head -8 | while IFS= read -r l; do say "    $l"; done
  say "  flinger_tracks:"
  grep -iE "active|Frames written|sample rate|usage" "$DIR/flinger_$key.txt" 2>/dev/null | tr -d '\r' | cut -c1-160 | head -10 | while IFS= read -r l; do say "    $l"; done
  # الأذان طوله ١٥٣–٢٣٣ ثانية (ffprobe). بنقيس حالة المشغّل على +١٠/+٢٠/+٤٠/+٦٠
  # ثانية من غير أي لمس للشاشة ولا فتح للدرج، عشان لو الصوت وقف يبقى وقف لوحده.
  sleep 10
  adb shell dumpsys audio > "$DIR/audio10_$key.txt" 2>/dev/null
  say "  player_at_10s=$(player_state "$DIR/audio10_$key.txt")"
  sleep 10
  adb shell dumpsys audio > "$DIR/audio20_$key.txt" 2>/dev/null
  say "  player_at_20s=$(player_state "$DIR/audio20_$key.txt")"
  sleep 20
  adb shell dumpsys audio > "$DIR/audio40_$key.txt" 2>/dev/null
  say "  player_at_40s=$(player_state "$DIR/audio40_$key.txt")"
  sleep 20
  adb shell dumpsys audio > "$DIR/audio60_$key.txt" 2>/dev/null
  say "  player_at_60s=$(player_state "$DIR/audio60_$key.txt")"
  # بنسيب الجهاز في حاله لحد ما الصوت يقف لوحده (بحد أقصى ٢٦٠ ثانية) عشان نقيس
  # الطول الحقيقي بدل ما نفتح الدرج فيقطعه. الدرج بيتفتح بعد كده خالص.
  local wait_s=60 last=""
  cp -f "$DIR/audio60_$key.txt" "$DIR/audio_last_$key.txt" 2>/dev/null
  while [ $wait_s -lt 260 ]; do
    sleep 10; wait_s=$((wait_s + 10))
    adb shell dumpsys audio > "$DIR/audio_last_$key.txt" 2>/dev/null
    last="$(player_state "$DIR/audio_last_$key.txt")"
    echo "$last" | grep -q "state:started" || break
  done
  say "  player_poll_end_s=$wait_s state_then=$(echo ${last:-EMPTY} | tr ' ' '_')"
  local ev dur piid
  piid="$(player_state "$DIR/audio_$key.txt" | grep -oE "piid:[0-9]+" | head -1)"
  say "  player_piid=${piid:-none}"
  ev="$(grep -E "player ${piid:-piid:0} event:(started|stopped)" "$DIR/audio_last_$key.txt" 2>/dev/null | tail -2)"
  say "  player_events=$(echo "$ev" | tr '\n' ';')"
  dur="$(echo "$ev" | awk '{n=split($2,t,":"); s=t[1]*3600+t[2]*60+t[3]+t[4]/1000; if($5 ~ /started/){st=s; has=1} else if(has){printf "%.1f", s-st; f=1}} END{if(!f) printf "NOT_MEASURED"}')"
  say "  player_played_s=$dur"
  shot heads_up_$key
  adb shell dumpsys media.audio_flinger > "$DIR/flinger60_$key.txt" 2>/dev/null
  adb shell cmd statusbar expand-notifications >/dev/null 2>&1
  sleep 3
  shot shade_$key
  adb shell cmd statusbar collapse >/dev/null 2>&1
  sum "6/$key) قناة=${got_id:-none} صوت=${got_name:-none} (متوقع $want_name) match=$match | طلع بعد ${found}s | مشغّل عند الإطلاق=$(player_state "$DIR/audio_$key.txt") | +٦٠ث=$(player_state "$DIR/audio60_$key.txt") | استنى لحد ${wait_s}ث | مدة_التشغيل=${dur}s"
  return 0
}

run_default_sound

for pair in "makkah:أذان مكة" "madinah:أذان المدينة" "classic:أذان كلاسيكي" "fajr:أذان الفجر"; do
  run_sound "${pair%%:*}" "${pair#*:}"
done

say "== الملخص =="
cat "$SUM" | while IFS= read -r l; do say "$l"; done
say "== نهاية القياس =="
exit 0
