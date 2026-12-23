#!/usr/bin/env bash
# ============================================================================
# قياس المشغّل على محاكي حقيقي — ١٩ ديسمبر ٢٠٢٦
#
# ٤) مهم: `dumpsys media_session` فيه جلسات كل التطبيقات (بلوتوث · يوتيوب …).
# أول نسخة من السكربت كانت بتاخد أول سطر PlaybackState في الملف، فقرأت جلسة
# com.google.android.bluetooth (خطأ «Bluetooth audio disconnected») مش جلسة
# تطبيقنا. دلوقتي بنقرا قسم com.tarteel.app بالاسم، وبنسجّل كل السطور في
# المخرجات عشان أي حد يراجعها.
# ============================================================================
set +e
APP=com.tarteel.app
DIR="${EVIDENCE:-artifacts}/audio"
mkdir -p "$DIR"
SUM="$DIR/summary.txt"; : > "$SUM"
say() { echo "$*" | tee -a "$DIR/say.log" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
sum() { echo "$*" | tee -a "$SUM" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }

APK_URL="${AUDIT_APK_URL:-https://github.com/ahmed-sanosy-dev/Quranify-App/releases/download/v1.0.22-test/app-x86_64-release.apk}"
APK="$DIR/audit.apk"

cat > "$DIR/ms.py" <<'PYEOF'
import re, subprocess, sys

def dump():
    return subprocess.run(["adb", "shell", "dumpsys", "media_session"],
                          capture_output=True, text=True).stdout

def blocks(text):
    """يقسم الـdump لمجموعات، كل مجموعة تبدأ بسطر media-session."""
    out, cur = [], None
    for line in text.splitlines():
        if re.match(r"^\s*media-session\s", line):
            if cur is not None:
                out.append(cur)
            cur = [line]
        elif cur is not None:
            cur.append(line)
    if cur is not None:
        out.append(cur)
    return out

def app_block(text):
    for b in blocks(text):
        if "com.tarteel.app" in b[0]:
            return "\n".join(b)
    return None

if __name__ == "__main__":
    text = dump()
    open(sys.argv[1] if len(sys.argv) > 1 else "/tmp/ms_full.txt", "w").write(text)
    sec = app_block(text)
    if sec is None:
        print("NO_SESSION"); sys.exit(0)
    m = re.search(r"state=PlaybackState \{([^}]*)\}", sec)
    item = re.search(r"active item id=(-?\d+)", sec)
    if not m:
        print("NO_STATE|None|%s" % (item.group(1) if item else "None")); sys.exit(0)
    raw = m.group(1)
    st = re.search(r"state=([A-Z]+)\((\d+)\)", raw)
    pos = re.search(r"position=(\d+)", raw)
    err = re.search(r"error=([^,}]*)", raw)
    print("%s|%s|%s|%s" % (st.group(1) if st else "None",
                           pos.group(1) if pos else "None",
                           item.group(1) if item else "None",
                           (err.group(1).strip() if err else "")))
PYEOF

ms() { python3 "$DIR/ms.py" "$DIR/media_session_full.txt"; }

say "== 1) تنزيل الـAPK =="
# ٢٢ ديسمبر ٢٠٢٦ — رن 50951332966 نزّل v1.0.23-test ومرّره في APK_PATH،
# والسكربت نزّل الافتراضي v1.0.22-test وقاس عليه: «success» على نسخة غلط.
# لو الـworkflow حدّد APK_PATH، هو اللي بيتقاس — مش الافتراضي.
if [ -n "${APK_PATH:-}" ] && [ -f "${APK_PATH}" ]; then
  APK="$APK_PATH"
  APK_URL="${AUDIT_APK_URL:-workflow:$APK_PATH}"
  say "apk_source=workflow path=$APK_PATH"
else
  curl -sSL -o "$APK" "$APK_URL"
  say "apk_source=download"
fi
BYTES="$(stat -c%s "$APK" 2>/dev/null || echo 0)"
SHA="$(sha256sum "$APK" | cut -d' ' -f1)"
say "apk_url=$APK_URL"
say "apk_bytes=$BYTES"
say "apk_sha256=$SHA"
if [ "$BYTES" -lt 1000000 ]; then
  sum "RESULT=APK_DOWNLOAD_FAILED bytes=$BYTES"
  exit 0
fi

say "== 2) التثبيت =="
# ٢٢ ديسمبر ٢٠٢٦ — أكسبيليتي مفعّلة على مستوى النظام عشان شجرة الدلالات
# تظهر لـuiautomator (من غير مجسّات جوه التطبيق).
adb shell settings put secure accessibility_enabled 1 >/dev/null 2>&1
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell settings put secure immersive_mode_confirmations confirmed >/dev/null 2>&1
adb install -r -g "$APK" > "$DIR/install.txt" 2>&1
VC="$(adb shell dumpsys package $APP | grep -m1 versionCode | tr -d '\r' | sed 's/^ *//')"
say "install=$(tr '\n' ' ' < "$DIR/install.txt" | cut -c1-100)"
say "installed_$VC"
# هوية الـAPK اللي اتقاس فعلًا: الاسم والنسخة والبصمة. أي تقرير بيبدأ بيها.
VNAME="$(adb shell dumpsys package $APP | grep -m1 versionName | tr -d '\r' | awk -F= '{print $2}')"
say "apk_versionName=$VNAME"
printf 'url=%s\nbytes=%s\nsha256=%s\nversionCode=%s\nversionName=%s\n' \
  "$APK_URL" "$BYTES" "$SHA" "$VC" "$VNAME" > "$DIR/apk_identity.txt"

adb shell am start -W -n "$APP/com.tarteel.app.MainActivity" > "$DIR/start.txt" 2>&1
sleep 4
say "focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"

shot() { adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; }
dump() { adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml "$DIR/$1.xml" >/dev/null 2>&1; }

descs() {  # descs <xml> -> كل اللافتات مفصولة بـ |
  python3 - "$1" <<'PYD'
import re, sys
t = open(sys.argv[1], encoding="utf-8", errors="replace").read()
d = [x for x in re.findall(r'content-desc="([^"]+)"', t) if x.strip()]
print(" | ".join(d[:40]))
PYD
}



# goto_reading — من أول وجديد لسطح المصحف. كل بند بيمشي لوحده عشان فشل
# بند ما يسحبش اللي بعده (الرن اللي فات: البطاقة فتحت مرة واحدة بس).
# ٢٢ ديسمبر ٢٠٢٦ — رن 50966846343: `reading_entry=NO_SURAH` والـdescs بتاعة
# الإعدادات طلعت «Open account menu | Search… | Voice search» — يعني تطبيق
# جوجل كان في المقدمة، مش ترتيل. الفلو كله اتخطى والقياس ضاع (وبوابة الأدلة
# فشّلت الرن، وده اللي عايزينه). قبل أي خطوة تفاعل: نتأكد مين في المقدمة.
# ٢٢ ديسمبر ٢٠٢٦ — `mResumedActivity` مش موجود في أندرويد ١٥+ (الـdumpsys
# بيرجّع فاضي)، فـensure_app كانت بتفشل دايمًا. بنقرا تلات إشارات.
current_focus() {
  F="$(adb shell dumpsys activity activities 2>/dev/null \
        | grep -m1 -E 'mResumedActivity|topResumedActivity' | tr -d '\r')"
  if [ -z "$F" ]; then
    F="$(adb shell dumpsys window 2>/dev/null | grep -m1 -E 'mCurrentFocus|mFocusedApp' | tr -d '\r')"
  fi
  printf '%s' "$F"
}

ensure_app() {
  for i in 1 2 3; do
    F="$(current_focus)"
    case "$F" in
      *com.tarteel.app*) say "foreground_ok=$F"; return 0;;
    esac
    if [ -z "$F" ]; then
      # مفيش إشارة أصلًا: منقدرش نحكم — بنعمل am start وبنكمّل بدل ما نفشل الفلو.
      say "foreground_signal=none"
      adb shell am start -W -n "$APP/com.tarteel.app.MainActivity" >/dev/null 2>&1
      sleep 4
      return 0
    fi
    say "foreground_fix[$i]=$F"
    adb shell am start -W -n "$APP/com.tarteel.app.MainActivity" >/dev/null 2>&1
    sleep 4
  done
  say "foreground_fail=1"
  return 1
}


cat > "$DIR/ui.py" <<'PYEOF'
import re, sys
def nodes(path):
    t = open(path, encoding="utf-8", errors="replace").read()
    out = []
    for tag in re.findall(r"<node\b[^>]*>", t, re.S):
        a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
        desc = a.get("content-desc") or ""
        for k, v in (("&#10;", "\n"), ("&amp;", "&"), ("&quot;", '"'), ("&lt;", "<"), ("&gt;", ">")):
            desc = desc.replace(k, v)
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
        out.append(dict(desc=desc, text=a.get("text") or "",
                        box=tuple(int(x) for x in m.groups()) if m else None,
                        clickable=a.get("clickable") == "true",
                        cls=a.get("class") or ""))
    return out
path, needle = sys.argv[2], sys.argv[3]
ns = [n for n in nodes(path) if n["box"]]
hits = [n for n in ns if needle and (needle in n["text"] or needle in n["desc"])]
def _area(n):
    b = n["box"]; return (b[2]-b[0])*(b[3]-b[1])
hits.sort(key=lambda n: (not n["clickable"], "Button" not in n["cls"], _area(n)))  # الأدق أولًا
if len(sys.argv) > 4 and sys.argv[4] == "all":
    for h in hits:
        b = h["box"]; print("%d %d" % ((b[0]+b[2])//2, (b[1]+b[3])//2))
    sys.exit(0)
if hits:
    b = hits[0]["box"]; print("%d %d" % ((b[0]+b[2])//2, (b[1]+b[3])//2)); sys.exit(0)
print("NONE")
PYEOF

tap_text() {
  local xy; xy="$(python3 "$DIR/ui.py" tap "$1" "$2" 2>/dev/null)"
  if [ -z "$xy" ] || [ "$xy" = "NONE" ]; then return 1; fi
  adb shell input tap $xy >/dev/null 2>&1
  return 0
}

# ============================================================================
# وضع «جلسة نظيفة فقط» — بيتفعّل لما رابط الـAPK فيه `fresh`.
#
# ليه: الجولة الكاملة بتعمل شغل كتير (جولة، إعدادات، مشاركة، ودجت) وبتوصل
# البروسيس لـ٦٧٠ ميجا وبتخلي المحاكي يعمل swap. ساعتها أي ANR مش ممكن
# ننسبه للتطبيق. الوضع ده بيعمل سيناريو أحمد بالظبط وبس: افتح → الفاتحة →
# شغّل → دقيقة كاملة → دوس «تكرار الآية» من **مركز** الزرار (بلافتته).
# ============================================================================
# الوضع: الـworkflow بيسلّم مسار محلي للـAPK، فمفيش رابط أصلي في السكربت.
# بنقرا مدخل `expect_vc` (اللي الـworkflow بيمرّره كـEXPECT_VC والسكربت مش
# بيستخدمه في أي بوابة) ونستخدمه علامة: `fresh` = جلسة نظيفة وبس.
case "${EXPECT_VC:-}" in
  *noplay*) ONLY=noplay ;;
  *fresh*) ONLY=fresh ;;
  *) ONLY=full ;;
esac
say "mode=$ONLY expect_vc=${EXPECT_VC:-}"

if [ "$ONLY" = "fresh" ] || [ "$ONLY" = "noplay" ]; then
  adb logcat -c >/dev/null 2>&1
  adb shell am force-stop "$APP" >/dev/null 2>&1
  sleep 2
  adb shell am start -W -n "$APP/com.tarteel.app.MainActivity" >/dev/null 2>&1
  sleep 9
  shot f_home
  dump f_home
  for n in "فهمت" "تخطي" "تخطى"; do
    if tap_text "$DIR/f_home.xml" "$n"; then say "f_onboarding=$n"; sleep 2; dump f_home; break; fi
  done
  tap_text "$DIR/f_home.xml" "المصحف" || say "f_mushaf=NO_LABEL"
  sleep 4
  dump f_list
  say "f_list=$(descs "$DIR/f_list.xml" 2>/dev/null | cut -c1-120)"
  tap_text "$DIR/f_list.xml" "الفاتحة" || say "f_fatiha=NO_LABEL"
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    dump f_reading
    grep -q "صفحة" "$DIR/f_reading.xml" 2>/dev/null && break
    sleep 2
  done
  say "f_reading=$(descs "$DIR/f_reading.xml" 2>/dev/null | cut -c1-200)"
  shot f_reading_png
  # كارت الآية: نفس الإحداثي اللي أثبت نفسه في الرنات السابقة، وبعده بحث
  # عن لافتة «تشغيل الآية» بدل ما نفترض إن الكارت فتح.
  F_CARD=0
  for xy in "542 1159" "540 1200" "500 1000"; do
    adb shell input tap $xy >/dev/null 2>&1
    sleep 3
    dump f_vo
    if grep -q "تشغيل الآية" "$DIR/f_vo.xml" 2>/dev/null; then say "f_card_at=$xy"; F_CARD=1; break; fi
  done
  say "f_card=$F_CARD"
  if [ "$F_CARD" = "1" ]; then
    if [ "$ONLY" = "noplay" ]; then
      # مجموعة ضابطة: نفس الشاشة ونفس الكارت، من غير تشغيل صوت.
      say "f_play=skipped_control"
      adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
      sleep 1
    elif tap_text "$DIR/f_vo.xml" "تشغيل الآية"; then say "f_play=ok"; else say "f_play=NO_LABEL"; fi
    sleep 10
    dump f_playing
    say "f_playing=$(descs "$DIR/f_playing.xml" 2>/dev/null | cut -c1-200)"
    PID="$(adb shell pidof "$APP" 2>/dev/null | tr -d '\r' | awk '{print $1}')"
    say "f_pid=$PID"
    if [ -n "$PID" ]; then
      adb shell dumpsys meminfo "$PID" > "$DIR/f_mem_10s.txt" 2>/dev/null
      say "f_mem_10s=$(grep -m1 'TOTAL PSS' "$DIR/f_mem_10s.txt" | tr -s ' ')"
      adb shell top -H -b -n 1 -d 1 -p "$PID" > "$DIR/f_top_10s.txt" 2>/dev/null
      say "f_top_10s=$(grep -E '^ *[0-9]+' "$DIR/f_top_10s.txt" | head -3 | tr -s ' ' | tr '\n' '|')"
    fi
    sleep 20
    if [ -n "$PID" ]; then
      adb shell dumpsys meminfo "$PID" > "$DIR/f_mem_30s.txt" 2>/dev/null
      say "f_mem_30s=$(grep -m1 'TOTAL PSS' "$DIR/f_mem_30s.txt" | tr -s ' ')"
      say "f_unknown_30s=$(grep -m1 'Unknown' "$DIR/f_mem_30s.txt" | tr -s ' ')"
    fi
    sleep 30
    if [ -n "$PID" ]; then
      adb shell dumpsys meminfo "$PID" > "$DIR/f_mem_60s.txt" 2>/dev/null
      say "f_mem_60s=$(grep -m1 'TOTAL PSS' "$DIR/f_mem_60s.txt" | tr -s ' ')"
      say "f_unknown_60s=$(grep -m1 'Unknown' "$DIR/f_mem_60s.txt" | tr -s ' ')"
      adb shell top -H -b -n 1 -d 1 -p "$PID" > "$DIR/f_top_60s.txt" 2>/dev/null
      say "f_top_60s=$(grep -E '^ *[0-9]+' "$DIR/f_top_60s.txt" | head -3 | tr -s ' ' | tr '\n' '|')"
      # تفصيل الذاكرة بالخريطة: عشان نعرف النمو في Dart ولا في مكوّنات الصوت.
      adb shell dumpsys meminfo -d "$PID" > "$DIR/f_mem_detail_60s.txt" 2>/dev/null
      adb shell dumpsys media_session > "$DIR/f_media_session_60s.txt" 2>/dev/null
      adb shell dumpsys audio > "$DIR/f_audio_60s.txt" 2>/dev/null
      say "f_audiocount=$(grep -c 'player piid' "$DIR/f_audio_60s.txt" 2>/dev/null)"
      say "f_sessions=$(grep -c 'MediaSession' "$DIR/f_media_session_60s.txt" 2>/dev/null)"
    fi
    say "f_focus_before=$(adb shell dumpsys activity activities 2>/dev/null | grep -m1 -E 'mResumedActivity|topResumedActivity' | tr -d '\r' | tr -s ' ' | cut -c1-90)"
    dump f_before_tap
    REP="$(python3 - "$DIR/f_before_tap.xml" <<'PYR'
import re, sys
t = open(sys.argv[1], encoding="utf-8", errors="replace").read()
for m in re.finditer(r'<node[^>]*>', t):
    tag = m.group(0)
    d = re.search(r'content-desc="([^"]*)"', tag)
    b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag)
    if d and "تكرار الآية" in d.group(1) and b:
        x1, y1, x2, y2 = (int(v) for v in b.groups())
        print("%d %d %d %d %d %d" % ((x1+x2)//2, (y1+y2)//2, x1, y1, x2, y2))
        break
PYR
)"
    if [ -n "$REP" ]; then
      set -- $REP
      say "f_repeat_bounds=[$3,$4][$5,$6] center=$1,$2"
      adb shell input tap "$1" "$2" >/dev/null 2>&1
      say "f_tap=ok"
    else
      say "f_tap=NO_REPEAT_NODE"
    fi
    sleep 3
    shot f_after_repeat
    dump f_after_repeat_xml
    say "f_descs_after=$(descs "$DIR/f_after_repeat_xml.xml" 2>/dev/null | cut -c1-220)"
    say "f_focus_after=$(adb shell dumpsys activity activities 2>/dev/null | grep -m1 -E 'mResumedActivity|topResumedActivity' | tr -d '\r' | tr -s ' ' | cut -c1-90)"
    sleep 4
    say "f_focus_7s=$(adb shell dumpsys activity activities 2>/dev/null | grep -m1 -E 'mResumedActivity|topResumedActivity' | tr -d '\r' | tr -s ' ' | cut -c1-90)"
    say "f_pid_after=$(adb shell pidof "$APP" 2>/dev/null | tr -d '\r')"
    adb logcat -d > "$DIR/f_logcat.txt" 2>/dev/null
    say "f_anr=$(grep -c 'ANR in com.tarteel.app' "$DIR/f_logcat.txt" 2>/dev/null)"
    say "f_force_finish=$(grep -c 'Force finishing activity com.tarteel.app' "$DIR/f_logcat.txt" 2>/dev/null)"
    say "f_anr_reason=$(grep -m1 'Reason:' "$DIR/f_logcat.txt" 2>/dev/null | cut -c1-200)"
    shot f_final
  fi
  sum "RESULT=FRESH_ONLY"
  say "FRESH_DONE"
  exit 0
fi

shot 00_home
dump 00_home

say "== 3) تخطي الحلقة التعريفية =="
for n in "فهمت" "تخطي" "تخطى" "Skip"; do
  if tap_text "$DIR/00_home.xml" "$n"; then say "onboarding_skip=$n"; sleep 2; break; fi
done

say "== 4) اختيار السورة =="
tap_text "$DIR/00_home.xml" "المصحف" || true
sleep 2
dump 01_list
XY0="$(python3 "$DIR/ui.py" tap "$DIR/01_list.xml" "الفاتحة" all 2>/dev/null | sort -k2 -n | tail -1)"
if [ -n "$XY0" ] && [ "$XY0" != "NONE" ]; then adb shell input tap $XY0 >/dev/null 2>&1; say "surah_tap=الفاتحة:$XY0"; else say "surah_tap=NONE"; fi
sleep 6
shot 02_player
dump 02_player
say "focus_after_tap=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "state_after_surah=$(ms)"
# لو الدوسة ما بدأتش تشغيل (فتحت سطح القراءة مثلًا): دوس «تشغيل» في الكارت
case "$(ms)" in
  NONE*|PAUSED*|null*)
    for L in "تشغيل" "افتح المشغّل" "شغّل"; do
      if tap_text "$DIR/02_player.xml" "$L"; then say "play_tap=$L"; sleep 4; break; fi
    done
    ;;
esac
say "state_after_playtap=$(ms)"

say "== 5) قياس التشغيل (بالإيقاف مش بالقراءة اللحظية) =="
# لو مفيش جلسة تشغيل: ارجع للرئيسية وافتح المشغّل من الكارت المصغّر،
# ودوس تشغيل. ده المسار اللي أثبت استقراره في قياس التنزيل.
case "$(ms)" in
  NONE*|null*)
    adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
    sleep 2
    adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
    sleep 2
    dump 04_home
    if tap_text "$DIR/04_home.xml" "فتح المشغّل"; then sleep 5; say "mini_player_open=ok"; else say "mini_player_open=NONE"; fi
    dump 04_player
    say "descs_04_player=$(descs "$DIR/04_player.xml" | cut -c1-160)"
    for L in "تشغيل" "شغّل"; do
      if tap_text "$DIR/04_player.xml" "$L"; then sleep 4; say "play_tap2=$L"; break; fi
    done
    ;;
esac
say "state_after_surah=$(ms)"
adb shell cmd media_session dispatch play >/dev/null 2>&1
sleep 8
adb shell cmd media_session dispatch pause > "$DIR/dispatch_pause1.txt" 2>&1
sleep 2
P1="$(ms)"; say "pause1=$P1"
shot 04_paused
adb shell cmd media_session dispatch play >/dev/null 2>&1
sleep 10
adb shell cmd media_session dispatch pause > "$DIR/dispatch_pause2.txt" 2>&1
sleep 2
P2="$(ms)"; say "pause2=$P2"
adb shell cmd media_session dispatch play >/dev/null 2>&1
sleep 1
shot 04_playing

python3 - "$DIR" "$P1" "$P2" <<'PYEOF'
import json, os, sys
d, p1, p2 = sys.argv[1], sys.argv[2], sys.argv[3]
def pos(v):
    parts = v.split("|")
    return int(parts[1]) if len(parts) > 1 and parts[1].isdigit() else None
def st(v):
    return v.split("|")[0] if v else None
a, b = pos(p1), pos(p2)
rep = {"pause1": p1, "pause2": p2, "state1": st(p1), "state2": st(p2),
       "advanced_ms": (b - a) if None not in (a, b) else None}
json.dump(rep, open(os.path.join(d, "position.json"), "w"), ensure_ascii=False, indent=1)
print(json.dumps(rep, ensure_ascii=False))
PYEOF
ADV="$(python3 -c "import json;print(json.load(open('$DIR/position.json'))['advanced_ms'])")"
say "position_advanced_ms=$ADV"

say "== 6) المشغل المنفصل =="
# الشريط الصغير على الرئيسية، مش في صفحة القراءة.
adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 2
dump 05_home_back
say "mini_bar_node=$(python3 "$DIR/ui.py" tap "$DIR/05_home_back.xml" "فتح المشغّل" 2>/dev/null)"
if tap_text "$DIR/05_home_back.xml" "فتح المشغّل"; then
  say "open_player=label"
elif tap_text "$DIR/05_home_back.xml" "الفاتحة"; then
  say "open_player=title_row"
else
  say "open_player=NONE"
fi
sleep 4
shot 06_standalone_player
dump 06_standalone_player
say "focus_in_player=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "state_in_player=$(ms)"

say "== 6ب) أزرار الإشعار (تست محسوم) =="
adb shell dumpsys notification --noredact > "$DIR/notification.txt" 2>&1
grep -E "pkg=com.tarteel.app|actions=|android.title|android.text" "$DIR/notification.txt" | head -8 >> "$DIR/say.log"
CUR="$(ms)"; say "btn_before=$CUR"
CASE_STATE="$(echo "$CUR" | cut -d'|' -f1)"
if [ "$CASE_STATE" = "PLAYING" ]; then
  adb shell cmd media_session dispatch pause > "$DIR/dispatch_a.txt" 2>&1
  say "btn_sent=pause"
else
  adb shell cmd media_session dispatch play > "$DIR/dispatch_a.txt" 2>&1
  say "btn_sent=play"
fi
sleep 3
say "btn_after=$(ms)"
shot 07_after_button

say "== 6ج) التالي خمس مرات (نسبة الفشل) =="
for n in 1 2 3 4 5; do
  adb shell cmd media_session dispatch next > "$DIR/dispatch_next_$n.txt" 2>&1
  sleep 4
  say "next_$n=$(ms)"
done
shot 08_after_next

say "== 6د) صفحة مليانة: الكارت بيغطي نص؟ =="
adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 1
adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 2
dump 09_home
if tap_text "$DIR/09_home.xml" "البقرة"; then say "long_surah_tap=البقرة"; else say "long_surah_tap=NONE"; fi
sleep 6
shot 09_full_page
dump 09_full_page
say "state_full_page=$(ms)"
adb shell cmd media_session dispatch play >/dev/null 2>&1
sleep 3
shot 09b_full_page_playing
say "state_full_page_playing=$(ms)"

say "== 7) الأداء =="
adb shell dumpsys gfxinfo "$APP" reset >/dev/null 2>&1
for i in 1 2 3 4 5; do adb shell input swipe 900 1200 200 1200 140 >/dev/null 2>&1; sleep 1; done
adb shell dumpsys gfxinfo "$APP" > "$DIR/gfxinfo.txt" 2>&1
grep -E "Total frames|Janky frames|50th percentile|90th percentile" "$DIR/gfxinfo.txt" | head -4 >> "$DIR/say.log"

say "== 8) جولة الأسطح =="
adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 1
adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 2

surface() {  # surface <اسم> <لافتة التبويب>
  local name="$1" label="$2"
  # ارجع للرئيسية الأول: الشاشات المدفوعة (المصحف/الإعدادات) بتغطي شريط
  # التنقل، فالبحث عن اللافتة في شجرة الشاشة المدفوعة بيرجع صفر.
  adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
  sleep 1
  dump "s_$name"
  if tap_text "$DIR/s_$name.xml" "$label"; then
    sleep 3
    shot "s_$name"
    dump "s_${name}_on"
    local nodes
    nodes="$(python3 - "$DIR/s_${name}_on.xml" <<'PY'
import re, sys
t = open(sys.argv[1], encoding="utf-8", errors="replace").read()
d = [x for x in re.findall(r'content-desc="([^"]+)"', t) if x.strip()]
print(len(d))
PY
)"
    say "surface_$name=nodes:$nodes"
    say "top_surface_$name=$(descs "$DIR/s_${name}_on.xml" | cut -c1-200)"
  else
    say "surface_$name=TAB_NOT_FOUND"
  fi
}

for pair in "favorites:مفضلة" "mushaf:المصحف" "times:المواقيت" "qibla:القبلة" "settings:الإعدادات"; do
  surface "${pair%%:*}" "${pair##*:}"
done

say "== 8ب) شجرة الإعدادات =="
adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 1
dump s_settings_home
tap_text "$DIR/s_settings_home.xml" "الإعدادات" || true
sleep 3
dump s_settings_tree
shot s_settings_tree
dump s_settings_tree
python3 - "$DIR/s_settings_tree.xml" > "$DIR/settings_nodes.txt" <<'PY'
import re, sys
t = open(sys.argv[1], encoding="utf-8", errors="replace").read()
for d in re.findall(r'content-desc="([^"]+)"', t):
    d = d.strip()
    if d:
        print(d.replace("\n", " | "))
PY
wc -l < "$DIR/settings_nodes.txt" | xargs echo "settings_nodes=" >> "$DIR/say.log"
head -40 "$DIR/settings_nodes.txt" >> "$DIR/say.log"

say "== 9) أسطح من الإعدادات =="
adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 1
dump s_root
tap_text "$DIR/s_root.xml" "الإعدادات" || true
sleep 3

# جمع لافتات الإعدادات كلها بالسحب.
: > "$DIR/settings_all.txt"
for i in 1 2 3 4; do
  dump "s_scroll_$i"
  python3 - "$DIR/s_scroll_$i.xml" >> "$DIR/settings_all.txt" <<'PY'
import re, sys
t = open(sys.argv[1], encoding="utf-8", errors="replace").read()
for d in re.findall(r'content-desc="([^"]+)"', t):
    d = d.strip().replace("\n", " | ")
    if d:
        print(d)
PY
  adb shell input swipe 540 1700 540 700 300 >/dev/null 2>&1
  sleep 1
done
sort -u "$DIR/settings_all.txt" > "$DIR/settings_all_sorted.txt"
say "settings_all_labels=$(wc -l < "$DIR/settings_all_sorted.txt")"
cat "$DIR/settings_all_sorted.txt" >> "$DIR/say.log"

goto_settings() {
  local k probe
  for k in 1 2 3; do
    dump "gs_$k"
    probe="$(descs "$DIR/gs_$k.xml")"
    case "$probe" in *"المحتوى"*) return 0 ;; esac
    adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
    sleep 1
  done
  # آخر حل: تبويب الإعدادات في شريط التنقل
  adb shell input tap 150 2163 >/dev/null 2>&1
  sleep 2
  dump "gs_nav"
  probe="$(descs "$DIR/gs_nav.xml")"
  case "$probe" in *"المحتوى"*) return 0 ;; esac
  return 1
}

visit_row() {  # visit_row <اسم> <لافتة>
  local name="$1" label="$2" i xy y before after
  goto_settings || true
  # لفوق الأول
  for i in 1 2 3 4 5 6; do adb shell input swipe 540 700 540 1700 250 >/dev/null 2>&1; done
  sleep 1
  dump "v_${name}_0"
  before="$(descs "$DIR/v_${name}_0.xml")"
  for i in 1 2 3 4 5 6 7 8 9 10; do
    xy="$(python3 "$DIR/ui.py" tap "$DIR/v_${name}_$i.xml" "$label" 2>/dev/null)"
    if [ -n "$xy" ] && [ "$xy" != "NONE" ]; then
      y="${xy#* }"
      if [ "$y" -gt 300 ] && [ "$y" -lt 2140 ]; then
        adb shell input tap $xy >/dev/null 2>&1
        sleep 3
        dump "v_${name}_on"
        after="$(descs "$DIR/v_${name}_on.xml")"
        # لو ما فتحش: قرّب الصف لنص الشاشة وجرّب تاني
        local t=1
        while [ "$after" = "$before" ] && [ "$t" -le 3 ]; do
          adb shell input swipe 540 $((y+80)) 540 $((y-400)) 300 >/dev/null 2>&1
          sleep 1
          dump "v_${name}_retry$t"
          xy="$(python3 "$DIR/ui.py" tap "$DIR/v_${name}_retry$t.xml" "$label" 2>/dev/null)"
          if [ -z "$xy" ] || [ "$xy" = "NONE" ]; then break; fi
          y="${xy#* }"
          adb shell input tap $xy >/dev/null 2>&1
          sleep 3
          dump "v_${name}_on"
          after="$(descs "$DIR/v_${name}_on.xml")"
          t=$((t+1))
        done
        shot "v_$name"
        say "row_$name=nodes:$(printf '%s' "$after" | awk -F'|' '{n=0; for(i=1;i<=NF;i++) if ($i ~ /[^ ]/) n++; print n}')"
        say "top_$name=$(printf '%s' "$after" | cut -c1-160)"
        if [ "$after" = "$before" ]; then say "row_${name}_nav=NO_NAV"; else say "row_${name}_nav=OPENED"; fi
        return 0
      elif [ "$y" -le 300 ]; then
        adb shell input swipe 540 900 540 1500 300 >/dev/null 2>&1
      else
        adb shell input swipe 540 1500 540 900 300 >/dev/null 2>&1
      fi
      sleep 1
    else
      adb shell input swipe 540 1700 540 700 300 >/dev/null 2>&1
      sleep 1
    fi
    dump "v_${name}_$((i+1))"
  done
  say "row_$name=NOT_FOUND"
  return 1
}

for pair in "downloads:التنزيلات" "khatma:الختمة" "azkar:الأذكار" "reminders:التذكيرات" "widget:الودجت" "about:عن التطبيق"; do
  visit_row "${pair%%:*}" "${pair##*:}"
done

# التراخيص: من داخل «عن التطبيق»
visit_row licenses_about "عن التطبيق" || true
xy="$(python3 "$DIR/ui.py" tap "$DIR/v_licenses_about_on.xml" "التراخيص" 2>/dev/null)"
[ -z "$xy" ] && xy="NONE"
if [ -n "$xy" ] && [ "$xy" != "NONE" ]; then
  adb shell input tap $xy >/dev/null 2>&1
  sleep 3
  shot "v_licenses"
  dump "v_licenses_on"
  say "row_licenses=nodes:$(python3 - "$DIR/v_licenses_on.xml" <<'PYX'
import re, sys
t = open(sys.argv[1], encoding="utf-8", errors="replace").read()
print(len([x for x in re.findall(r'content-desc="([^"]+)"', t) if x.strip()]))
PYX
)"
  say "top_licenses=$(descs "$DIR/v_licenses_on.xml" | cut -c1-300)"
  say "row_licenses_nav=$( [ "$(descs "$DIR/v_licenses_on.xml")" = "$(descs "$DIR/v_licenses_about_on.xml")" ] && echo NO_NAV || echo OPENED )"
else
  say "row_licenses=NOT_FOUND"
fi

say "== 12) تفاعل الأسطح (مش فتح بس) =="

# --- السبحة: العدّاد بيزيد بالدوس
visit_row tasbih2 "السبحة" || true
dump t_tasbih_a
say "descs_tasbih=$(descs "$DIR/t_tasbih_a.xml")"
CNT="$(python3 "$DIR/ui.py" tap "$DIR/t_tasbih_a.xml" "من" 2>/dev/null)"
[ "$CNT" = "NONE" ] && CNT=""
for k in 1 2 3; do
  if [ -n "$CNT" ]; then adb shell input tap $CNT >/dev/null 2>&1; else adb shell input tap 540 600 >/dev/null 2>&1; fi
  sleep 1
done
sleep 1
dump t_tasbih_b
say "descs_tasbih_after=$(descs "$DIR/t_tasbih_b.xml")"
shot t_tasbih_after
if [ "$(descs "$DIR/t_tasbih_a.xml")" != "$(descs "$DIR/t_tasbih_b.xml")" ]; then
  say "RESULT_TASBIH=COUNTER_CHANGED"
else
  say "RESULT_TASBIH=COUNTER_STUCK"
fi

# --- الأسماء: دوس على اسم يفتح تفاصيل
visit_row asma2 "أسماء الله الحسنى" || true
dump t_asma_a
say "descs_asma=$(descs "$DIR/t_asma_a.xml")"
if tap_text "$DIR/t_asma_a.xml" "الرحمن"; then sleep 3; dump t_asma_b; shot t_asma_detail
  say "descs_asma_after=$(descs "$DIR/t_asma_b.xml")"
  if [ "$(descs "$DIR/t_asma_a.xml")" != "$(descs "$DIR/t_asma_b.xml")" ]; then say "RESULT_ASMA=TAP_OPENED"; else say "RESULT_ASMA=NO_CHANGE"; fi
else say "RESULT_ASMA=NO_TARGET"; fi

# --- الأحاديث: نسخ
visit_row hadith2 "الأحاديث" || true
dump t_hadith_a
say "descs_hadith=$(descs "$DIR/t_hadith_a.xml")"
if tap_text "$DIR/t_hadith_a.xml" "نسخ"; then sleep 2; dump t_hadith_b; shot t_hadith_copy
  say "descs_hadith_after=$(descs "$DIR/t_hadith_b.xml")"
  say "RESULT_HADITH_COPY=TAPPED"
else say "RESULT_HADITH_COPY=NO_TARGET"; fi

# --- الإذاعة: تشغيل أول محطة
visit_row radio2 "إذاعات القرآن" || true
dump t_radio_a
say "descs_radio=$(descs "$DIR/t_radio_a.xml")"
if tap_text "$DIR/t_radio_a.xml" "تشغيل"; then
  sleep 6
  say "radio_state=$(ms)"
  shot t_radio_playing
  dump t_radio_b
  say "descs_radio_after=$(descs "$DIR/t_radio_b.xml")"
else say "radio_state=NO_TARGET"; fi

# --- الفيديو: تشغيل أول مقطع
visit_row videos2 "تلاوات مرئية" || true
dump t_videos_a
say "descs_videos=$(descs "$DIR/t_videos_a.xml")"
if tap_text "$DIR/t_videos_a.xml" "افتح التلاوة"; then
  sleep 6
  say "video_state=$(ms)"
  shot t_videos_playing
  dump t_videos_b
  say "descs_videos_after=$(descs "$DIR/t_videos_b.xml")"
else say "video_state=NO_TARGET"; fi

say "== 13) الثيم بإعادة تشغيل + تنزيل سورة =="
relaunch() {
  adb shell am force-stop com.tarteel.app >/dev/null 2>&1
  sleep 2
  # monkey بيفشل أحيانًا (بيطبع لا شيء ويرجع كود خطأ). am start أوضح وبيقول النتيجة.
  OUT="$(adb shell monkey -p com.tarteel.app -c android.intent.category.LAUNCHER 1 2>&1 | tr -d '\r' | tail -2)"
  say "relaunch_monkey=[$(printf '%s' "$OUT" | tr '\n' ' ' | cut -c1-120)]"
  sleep 2
  adb shell am start -W -n "$APP/com.tarteel.app.MainActivity" >/dev/null 2>&1
  sleep 7
  say "relaunch_done focus=[$(current_focus | cut -c1-90)]"
}

relaunch
shot theme_home_a
dump theme_home_a
say "descs_theme_home_a=$(descs "$DIR/theme_home_a.xml" | cut -c1-120)"

# (أ) اختيار «نيلي» ثم إعادة تشغيل: الثيم محفوظ؟
dump th_nav
tap_text "$DIR/th_nav.xml" "الإعدادات" || true
sleep 3
for i in 1 2 3 4; do adb shell input swipe 540 700 540 1700 250 >/dev/null 2>&1; done
sleep 1
dump th_set
say "descs_th_set=$(descs "$DIR/th_set.xml" | cut -c1-160)"
if tap_text "$DIR/th_set.xml" "نيلي"; then sleep 3; say "theme_tap=نيلي"; else say "theme_tap=NOT_FOUND"; fi
relaunch
shot theme_home_b
dump theme_home_b
say "descs_theme_home_b=$(descs "$DIR/theme_home_b.xml" | cut -c1-120)"
say "theme_md5_a=$(md5sum "$DIR/theme_home_a.png" | cut -d' ' -f1)"
say "theme_md5_b=$(md5sum "$DIR/theme_home_b.png" | cut -d' ' -f1)"
say "RESULT_THEME=$( [ "$(md5sum "$DIR/theme_home_a.png" | cut -d' ' -f1)" = "$(md5sum "$DIR/theme_home_b.png" | cut -d' ' -f1)" ] && echo SAME_PIXELS || echo CHANGED_PIXELS )"

# (ب) صفحة القراءة ثم التفسير: دوس سورة ⇒ المشغّل يفتح ⇒ رجوع ⇒ الصفحة
relaunch
dump tf_home
XY="$(python3 "$DIR/ui.py" tap "$DIR/tf_home.xml" "الفاتحة" all 2>/dev/null | sort -k2 -n | tail -1)"
if [ -n "$XY" ] && [ "$XY" != "NONE" ]; then adb shell input tap $XY >/dev/null 2>&1; sleep 8; fi
# الدوس على سورة بيفتح سطح القراءة (صفحات المصحف) — مفيش رجوع هنا
dump tf_page
say "descs_tf_page=$(descs "$DIR/tf_page.xml" | cut -c1-200)"
say "flutter_err=$(adb shell logcat -d 2>/dev/null | grep -iE 'flutter|Exception' | tail -3 | tr '\n' ' ' | cut -c1-300)"
# دوسة واحدة على آية = بطاقة خيارات الآية (تشغيل · تفسير · نسخ · مشاركة · حفظ)
adb shell input tap 540 1200 >/dev/null 2>&1
sleep 3
dump tf_sheet
say "descs_tf_sheet=$(descs "$DIR/tf_sheet.xml" | cut -c1-300)"
if ! tap_text "$DIR/tf_sheet.xml" "تفسير"; then
  adb shell input tap 540 900 >/dev/null 2>&1
  sleep 3
  dump tf_sheet
  say "descs_tf_sheet2=$(descs "$DIR/tf_sheet.xml" | cut -c1-300)"
fi
if tap_text "$DIR/tf_sheet.xml" "تفسير"; then
  sleep 9; shot tf_tafsir; dump tf_tafsir
  say "descs_tafsir=$(descs "$DIR/tf_tafsir.xml" | cut -c1-300)"
  if [ "$(descs "$DIR/tf_tafsir.xml")" = "$(descs "$DIR/tf_sheet.xml")" ]; then
    # المحاولة التانية: البطاقة لسه مفتوحة، دوس على «تفسير» تاني
    if tap_text "$DIR/tf_sheet.xml" "تفسير"; then sleep 10; shot tf_tafsir; dump tf_tafsir; fi
    say "descs_tafsir2=$(descs "$DIR/tf_tafsir.xml" | cut -c1-300)"
  fi
  if [ "$(descs "$DIR/tf_tafsir.xml")" = "$(descs "$DIR/tf_sheet.xml")" ]; then
    say "RESULT_TAFSIR=NO_SHEET"
  else
    say "RESULT_TAFSIR=OPENED"
  fi
else
  say "RESULT_TAFSIR=NO_TARGET"
fi

# (ج) آية آية + تمييز الكلمة: من الإعدادات
relaunch
dump vb_nav
tap_text "$DIR/vb_nav.xml" "الإعدادات" || true
sleep 3
for i in 1 2 3; do adb shell input swipe 540 1700 540 900 250 >/dev/null 2>&1; done
sleep 1
dump vb_set
say "descs_vb_set=$(descs "$DIR/vb_set.xml" | cut -c1-300)"
if tap_text "$DIR/vb_set.xml" "تشغيل آية آية"; then sleep 2; say "ayah_mode_tap=ok"; else say "ayah_mode_tap=NOT_FOUND"; fi
dump vb_set2
say "descs_vb_set2=$(descs "$DIR/vb_set2.xml" | cut -c1-300)"
if tap_text "$DIR/vb_set2.xml" "تمييز الكلمة"; then sleep 2; say "word_highlight_tap=ok"; else say "word_highlight_tap=NOT_FOUND"; fi
shot vb_settings

# تشغيل سورة ومشاهدة الصفحة أثناء التلاوة (تمييز الكلمة)
relaunch
dump vb_home
XY="$(python3 "$DIR/ui.py" tap "$DIR/vb_home.xml" "الفاتحة" all 2>/dev/null | sort -k2 -n | tail -1)"
if [ -n "$XY" ] && [ "$XY" != "NONE" ]; then adb shell input tap $XY >/dev/null 2>&1; sleep 8; fi
adb shell cmd media_session dispatch play >/dev/null 2>&1
sleep 6
shot vb_reading
dump vb_reading
say "descs_vb_reading=$(descs "$DIR/vb_reading.xml" | cut -c1-200)"
say "vb_state=$(ms)"

# (د) الإشعارات: هل فيه منبّهات/إشعارات مجدولة للتطبيق؟
say "alarms_tarteel=$(adb shell dumpsys alarm 2>/dev/null | grep -c 'com.tarteel.app')"
say "notif_tarteel=$(adb shell dumpsys notification --noredact 2>/dev/null | grep -c 'com.tarteel.app')"
say "appwidget=$(adb shell dumpsys appwidget 2>/dev/null | grep -c 'com.tarteel.app')"

say "== 14) الإشعارات: تذكير الورد اليومي (ساعة الجهاز متظبطة) =="
# منح إذن المنبّهات الدقيقة من adb: على الجهاز ده مرفوض، وساعتها النظام
# بيوسّع نافذة المنبّه ساعة كاملة، فمش هنقدر نثبت وصول الإشعار في دقيقة.
adb shell appops set com.tarteel.app SCHEDULE_EXACT_ALARM allow >/dev/null 2>&1
adb shell pm grant com.tarteel.app android.permission.SCHEDULE_EXACT_ALARM >/dev/null 2>&1
say "appops_exact=$(adb shell appops get com.tarteel.app SCHEDULE_EXACT_ALARM 2>/dev/null | tr -d '\r' | cut -c1-80)"
# إذن الإشعارات على أندرويد ١٣+ لازم يتعطى من adb قبل الاختبار
adb shell pm grant com.tarteel.app android.permission.POST_NOTIFICATIONS >/dev/null 2>&1
relaunch
goto_settings || true
for i in 1 2 3 4 5; do adb shell input swipe 540 700 540 1700 250 >/dev/null 2>&1; done
sleep 1
for i in 1 2 3 4 5 6; do
  dump nt_set
  if tap_text "$DIR/nt_set.xml" "تذكير الورد اليومي"; then
    sleep 3; say "reminder_toggle=ok"; break
  fi
  adb shell input swipe 540 1700 540 800 300 >/dev/null 2>&1
  sleep 1
done
[ -z "$reminder_done" ] && say "reminder_toggle=$( [ "$i" -ge 6 ] && echo NOT_FOUND || echo ok )"
dump nt_set2
say "descs_nt_set2=$(descs "$DIR/nt_set2.xml" | cut -c1-260)"
say "alarms_after_enable=$(adb shell dumpsys alarm 2>/dev/null | grep -c 'com.tarteel.app')"
say "notif_scheduled=$(adb shell dumpsys notification --noredact 2>/dev/null | grep -c 'com.tarteel.app')"

# ظبط ساعة الجهاز قبل أقرب منبّه للتطبيق بـ٦٠ ثانية بالظبط
adb root >/dev/null 2>&1
sleep 2
adb shell settings put global auto_time 0 >/dev/null 2>&1
adb shell dumpsys alarm 2>/dev/null | grep -A6 'com.tarteel.app' > "$DIR/alarm_tarteel.txt"
say "alarm_lines=$(wc -l < "$DIR/alarm_tarteel.txt")"
say "alarm_head=$(head -8 "$DIR/alarm_tarteel.txt" | tr '\n' ' ' | cut -c1-400)"
NEXT_MS="$(adb shell dumpsys alarm 2>/dev/null | grep -A2 'com.tarteel.app' | grep -o 'when=[0-9]*' | head -1 | cut -d= -f2)"
if [ -n "$NEXT_MS" ]; then
  TARGET=$(( NEXT_MS - 60000 ))
  SET_TS="$(date -u -d @$(( TARGET / 1000 )) +%m%d%H%M%Y.%S)"
  adb shell date "$SET_TS" >/dev/null 2>&1
  say "clock_set=$SET_TS"
else
  adb shell date $(date -u +%m%d)1959$(date -u +%Y).30 >/dev/null 2>&1
  say "clock_set=fallback_1959"
fi
sleep 2
say "device_time=$(adb shell date 2>/dev/null | tr -d '\r')"
sleep 90
say "reminder_posted=$(adb shell dumpsys notification --noredact 2>/dev/null | grep -c 'ورد القرآن')"
say "notif_after_fire=$(adb shell dumpsys notification --noredact 2>/dev/null | grep -c 'com.tarteel.app')"
say "notif_lines=$(adb shell dumpsys notification --noredact 2>/dev/null | grep -A3 'com.tarteel.app' | head -12 | tr '\n' ' ' | cut -c1-400)"
adb shell cmd statusbar expand-notifications >/dev/null 2>&1
sleep 2
shot nt_shade
adb shell cmd statusbar collapse >/dev/null 2>&1

# الودجت: هل ممكن نربطه على الهوم من adb؟
say "appwidget_cmd=$(adb shell cmd appwidget help 2>&1 | head -6 | tr '\n' ' ' | cut -c1-300)"
say "appwidget_bound=$(adb shell dumpsys appwidget 2>/dev/null | grep -c 'com.tarteel.app')"

say "== 15) الودجت: إضافة بضغطة من التطبيق =="
relaunch
visit_row widget2 "الودجت" || true
dump wg_dialog
say "descs_widget_dialog=$(descs "$DIR/v_widget2_on.xml" | cut -c1-220)"
if tap_text "$DIR/v_widget2_on.xml" "أضف الودجت للشاشة"; then
  sleep 5
  shot wg_pin
  dump wg_pin
  say "descs_pin=$(descs "$DIR/wg_pin.xml" | cut -c1-240)"
  for L in "إضافة" "أضف" "Add" "تثبيت" "Pin"; do
    if tap_text "$DIR/wg_pin.xml" "$L"; then say "pin_confirm=$L"; break; fi
  done
  sleep 7
  adb shell input keyevent KEYCODE_HOME >/dev/null 2>&1
  sleep 5
  shot wg_home
  say "widget_bound_after=$(adb shell dumpsys appwidget 2>/dev/null | grep -c 'com.tarteel.app')"
  say "RESULT_WIDGET_PIN=tried"
else
  say "RESULT_WIDGET_PIN=NO_BUTTON"
fi

say "== 16) جرد الأسطح: صورة لكل شاشة =="
dump2() {  # dump2 <اسم> — XML بيتأخر عن الشاشة، فبناخده مرتين
  dump "$1"
  sleep 2
  dump "$1"
}

shot_surface() {  # shot_surface <اسم>
  sleep 1
  shot "sr_$1"
  dump "sr_$1"
  say "sr_$1=$(descs "$DIR/sr_$1.xml" | cut -c1-120)"
}

wait_xml() {  # wait_xml <اسم> <نمط grep> <محاولات> — يستنى لحد ما الشاشة تتغيّر
  local n="$1" p="$2" t="${3:-15}" i=0
  while [ "$i" -lt "$t" ]; do
    dump "$n"
    if grep -q "$p" "$DIR/$n.xml" 2>/dev/null; then return 0; fi
    i=$((i+1)); sleep 2
  done
  return 1
}

# أماكن حبر النص على الشاشة من screencap خام (RGBA) — من غير أي مكتبة.
# الدوس الأعمى على إحداثيات مفترضة فشل ٤ رنات؛ الحبر هو الحقيقة.
verse_tap_targets() {
  adb shell screencap /sdcard/v.raw >/dev/null 2>&1
  adb pull /sdcard/v.raw "$DIR/v.raw" >/dev/null 2>&1
  python3 - "$DIR/v.raw" <<'PYD'
import struct, sys
try:
    raw = open(sys.argv[1], 'rb').read()
except OSError:
    sys.exit(0)
w, h, fmt = struct.unpack('<III', raw[:12])
off = 12
if len(raw) - off < w * h * 4:
    off = 16
data = raw[off:]
if len(data) < w * h * 4:
    sys.exit(0)
Y0, Y1 = 260, min(h, 2060)
rows = []
for y in range(Y0, Y1):
    base = y * w * 4
    c = 0
    for x in range(0, w, 4):
        i = base + x * 4
        if (data[i] + data[i+1] + data[i+2]) // 3 < 110:
            c += 1
    rows.append((y, c))
ink = [c > 10 for (y, c) in rows]
bands, i = [], 0
while i < len(ink):
    if ink[i]:
        s = i
        while i < len(ink) and ink[i]:
            i += 1
        bands.append((rows[s][0], rows[i-1][0]))
    else:
        i += 1
merged = []
for s, e in bands:
    if merged and s - merged[-1][1] <= 12:
        merged[-1] = (merged[-1][0], e)
    else:
        merged.append((s, e))
merged = [b for b in merged if b[1] - b[0] >= 14]
merged.sort(key=lambda b: b[1] - b[0], reverse=True)
for s, e in merged[:6]:
    yc = (s + e) // 2
    base = yc * w * 4
    xs = [x for x in range(0, w, 2)
          if (data[base + x*4] + data[base + x*4 + 1] + data[base + x*4 + 2]) // 3 < 110]
    if not xs:
        continue
    print(xs[len(xs) // 2], yc)
PYD
}

# open_verse_card <tag> — تدوس على حبر آية لحد ما بطاقة الخيارات تفتح
open_verse_card() {
  local tag="$1" targets x y
  targets="$(verse_tap_targets)"
  say "${tag}_targets=$(echo "$targets" | tr '\n' ';')"
  while read -r x y; do
    [ -z "$x" ] && continue
    adb shell input tap "$x" "$y" >/dev/null 2>&1
    sleep 2
    dump "$tag"
    if grep -q "تشغيل الآية" "$DIR/$tag.xml" 2>/dev/null; then
      say "${tag}_opened_at=$x,$y"
      return 0
    fi
  done <<< "$targets"
  return 1
}

goto_reading() {
  say "goto_reading=start"
  relaunch
  ensure_app || { say "goto_reading=fail_foreground"; return 1; }
  dump sr_home
  say "sr_home_descs=[$(descs "$DIR/sr_home.xml" | cut -c1-120)]"
  if tap_text "$DIR/sr_home.xml" "المصحف"; then sleep 3; say "tap_mushaf=ok"; else say "tap_mushaf=FAILED"; fi
  dump sr_list
  say "sr_list_descs=[$(descs "$DIR/sr_list.xml" | cut -c1-160)]"
  if tap_text "$DIR/sr_list.xml" "الفاتحة"; then say "tap_fatiha=ok"; else say "tap_fatiha=FAILED"; return 1; fi
  sleep 10
  ensure_app || { say "goto_reading=fail_foreground2"; return 1; }
  say "goto_reading=ok"
  return 0
}

# حماية من غلطة «دالة بتُستخدم قبل تعريفها»: في bash الدالة غير المعرّفة
# بترجع فاضي بدل ما تفشل، فـ`[…]` فاضي في اللوج بيتقري «مفيش داتا» وهو في
# الحقيقة «الدالة مش موجودة» — ضيّع رن كامل قبل كده. الفحص ده بيوقف السكربت
# قبل أول خطوة قياس، وبيطبع عدد الدوال اللي اتفحصت.
for fn in say sum shot dump dump2 tap_text descs surface goto_settings \
          visit_row relaunch shot_surface wait_xml verse_tap_targets \
          open_verse_card goto_reading current_focus ensure_app; do
  declare -F "$fn" >/dev/null || { say "MISSING_FUNC=$fn"; exit 1; }
done
say "funcs_checked=19"

relaunch
shot_surface home_mushaf

# سطح القراءة: تبويب المصحف ← صف السورة. الفتح بيعمل تحميل الصفحات في
# isolate، فبنسنى لحد ما العنوان يبقى «صفحة» بدل ما نصوّر القائمة.
dump sr_home
if tap_text "$DIR/sr_home.xml" "المصحف"; then sleep 3; fi
dump sr_list
shot_surface mushaf_list
if tap_text "$DIR/sr_list.xml" "الفاتحة"; then
  if wait_xml sr_reading "صفحة" 25; then
    say "reading_entry=OK"
    shot_surface reading
  else
    say "reading_entry=STUCK_ON_LIST"
  fi
else
  say "reading_entry=NO_SURAH"
fi

# بطاقة خيارات الآية ← مشاركة ← صورة. الصورة المولّدة بتتسحب من الكاش.
if open_verse_card sr_vo; then
  shot_surface verse_options
  if tap_text "$DIR/sr_vo.xml" "مشاركة"; then
    sleep 3
    dump2 sr_share_choice
    shot_surface share_choice
    if tap_text "$DIR/sr_share_choice.xml" "مشاركة كصورة"; then
      sleep 12
      shot_surface share_sheet
      adb root >/dev/null 2>&1
      sleep 3
      PNG="$(adb shell "ls -t /data/data/com.tarteel.app/cache/*/*.png 2>/dev/null" | tr -d '\r' | head -1)"
      say "share_png_path=$PNG"
      if [ -n "$PNG" ]; then
        adb pull "$PNG" "$DIR/share_image.png" >/dev/null 2>&1
        say "share_image_bytes=$(stat -c%s "$DIR/share_image.png" 2>/dev/null)"
      fi
      adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
      sleep 2
    fi
  fi
fi

# التفسير
goto_reading
if open_verse_card sr_vo2; then
  if tap_text "$DIR/sr_vo2.xml" "تفسير"; then
    sleep 8
    shot_surface tafsir
    adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
    sleep 1
  fi
fi
adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 1

# الترجمة
goto_reading
if open_verse_card sr_vo3; then
  if tap_text "$DIR/sr_vo3.xml" "الترجمة"; then
    sleep 6
    shot_surface translation
    adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
    sleep 1
  fi
fi
adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
sleep 1

# المشغّل داخل الصفحة: عدّاد «الآية ٥ من ٧» + زرار التكرار (عادي وبعد ضبط ٣)
goto_reading
# محاولة تانية: رن 08715ce خرج من غير بلوك القياس لأن الكارت مفتحش،
# فالقياس (gfx/anr/التكرار) ضاع. بنعيد المحاولة مرة بعد relaunch، وبنطبع
# **عدد المحاولات في كل رن** — معدل فشل فتح الكارت رقم بيثبت الـANR أكتر
# من أي stacktrace.
VC_ATTEMPTS=0
if open_verse_card sr_vo4; then VC_ATTEMPTS=1; fi
if [ "$VC_ATTEMPTS" = "0" ]; then
  say "verse_card_retry=1"
  relaunch
  goto_reading
  if open_verse_card sr_vo4; then VC_ATTEMPTS=2; fi
fi
say "verse_card_attempts=$VC_ATTEMPTS"
if [ "$VC_ATTEMPTS" != "0" ]; then
  if tap_text "$DIR/sr_vo4.xml" "تشغيل الآية"; then
    # الصوت بياخد وقت على المحاكي، والـXML بيتأخر عن الشاشة: بناخده مرتين
    # وبعدين ندوس من النسخة الطازة. الصورة هي الحكم، مش الـdescs.
    sleep 5
    # ٢١ ديسمبر ٢٠٢٦ — قياس التراكم: زمن الإطار بعد ٥ ثواني تلاوة...
    adb shell dumpsys gfxinfo com.tarteel.app reset >/dev/null 2>&1
    sleep 2
    adb shell dumpsys gfxinfo com.tarteel.app > "$DIR/gfx_at_5s.txt" 2>/dev/null
    say "gfx_5s=$(grep -m1 'Janky frames' "$DIR/gfx_at_5s.txt" | tr -d '\r')"
    sleep 3
    dump2 sr_play_verse
    shot_surface play_verse
    # دليل حركة علامة الكلمة: صورتين بينهم ٥ ثواني والصوت شغّال.
    shot play_word_a
    sleep 5
    shot play_word_b
    # أزرار الكارت بإحداثيات مقاسة من صورة الجهاز (١٠٨٠×٢٣٤٠):
    # التكرار 586 · السابقة 706 · التشغيل 822 · التالية 940، وy=1930.
    # (الصورة ٧١٩×١٥٩٨ والشاشة ١٠٨٠×٢٤٠٠، يعني المقياس ١.٥٠٢ في الاتجاهين —
    #  y=1882 اللي كان مكتوب قبل كده كان أعلى من الكارت بـ٤٨ بكسل.)
    # **دوسة «السابقة» من آخر آية خرّجت التطبيق للهوم في رن ١a91796**
    # (الصورة كانت شاشة الهوم)، فبقينا ما ندوسهاش: العدّاد بيتقاس زي ما هو،
    # والتكرار هو اللي بيتصوّر.
    dump2 sr_play_verse_5
    shot_surface play_verse_5
    # ٢١ ديسمبر ٢٠٢٦ — الـANR حصل بعد تلاوة تراكمت فيها مستمعات كل كلمة.
    # الدوسة بعد ~١٥ ثانية مش بتعيد إنتاج الحالة، فبنخلي التلاوة دقيقة كاملة
    # (٤٥ ثانية زيادة) قبل دوسة التكرار.
    say "playback_settle_start"
    sleep 18
    # مين اللي بياكل المعالج؟ الـANR بيقول ١٠٠٪ على البروسيس، بس مش أي thread.
    PID_APP="$(adb shell pidof com.tarteel.app 2>/dev/null | tr -d '\r' | awk '{print $1}')"
    say "pid_playback=$PID_APP"
    if [ -n "$PID_APP" ]; then
      adb shell top -H -b -n 1 -d 1 -p "$PID_APP" > "$DIR/top_threads_18s.txt" 2>/dev/null
      adb shell dumpsys meminfo "$PID_APP" > "$DIR/meminfo_18s.txt" 2>/dev/null
      say "top18=$(grep -E '^ *[0-9]+' "$DIR/top_threads_18s.txt" | head -8 | tr -s ' ' | tr '\n' '|')"
      say "mem18=$(grep -m1 -E 'TOTAL PSS|TOTAL:' "$DIR/meminfo_18s.txt" | tr -s ' ')"
    fi
    sleep 27
    say "playback_settle_done"
    # ...وبعد ٦٠ ثانية: لو الرقمين قريبين فالتراكم راح، ولو الستين أعلى
    # بشكل واضح فالإصلاح مش كفاية حتى لو مفيش ANR في الرن ده.
    adb shell dumpsys gfxinfo com.tarteel.app reset >/dev/null 2>&1
    sleep 2
    adb shell dumpsys gfxinfo com.tarteel.app > "$DIR/gfx_at_60s.txt" 2>/dev/null
    say "gfx_60s=$(grep -m1 'Janky frames' "$DIR/gfx_at_60s.txt" | tr -d '\r')"
    adb shell dumpsys gfxinfo com.tarteel.app reset >/dev/null 2>&1
    adb shell input tap 586 1930 >/dev/null 2>&1
    sleep 0.5
    shot repeat_tap_half
    # نفس القياس بعد الدوسة: لو الـthread اللي بياكل المعالج اتغير، ده دليل.
    PID_APP2="$(adb shell pidof com.tarteel.app 2>/dev/null | tr -d '\r' | awk '{print $1}')"
    if [ -n "$PID_APP2" ]; then
      adb shell top -H -b -n 1 -d 1 -p "$PID_APP2" > "$DIR/top_threads_after_tap.txt" 2>/dev/null
      say "top_tap=$(grep -E '^ *[0-9]+' "$DIR/top_threads_after_tap.txt" | head -8 | tr -s ' ' | tr '\n' '|')"
    fi
    # ٢١ ديسمبر ٢٠٢٦ — ANR: الدوسة على التكرار استنت ٥ ثواني على الـmain
    # thread (Input dispatching timed out). المطلوب دليلين: الـtraces من
    # /data/anr (أحدث ملف بس + وقت تعديله)، وزمن الإطار بعد الدوسة.
    adb shell dumpsys gfxinfo com.tarteel.app > "$DIR/gfx_after_repeat.txt" 2>/dev/null
    adb root >/dev/null 2>&1; sleep 2
    adb shell ls -l /data/anr/ > "$DIR/anr_list.txt" 2>/dev/null
    LATEST=$(adb shell 'ls -t /data/anr/ 2>/dev/null | head -1' 2>/dev/null | tr -d '\r')
    say "anr_latest=$LATEST"
    if [ -n "$LATEST" ]; then
      adb shell "ls -l /data/anr/$LATEST" > "$DIR/anr_mtime.txt" 2>/dev/null
      adb shell "cat /data/anr/$LATEST" > "$DIR/anr_traces.txt" 2>/dev/null
      say "anr_traces_bytes=$(wc -c < "$DIR/anr_traces.txt" 2>/dev/null)"
      say "anr_main=$(grep -A 25 '^"main"' "$DIR/anr_traces.txt" 2>/dev/null | head -30 | tr '\n' '|' | cut -c1-1200)"
    fi
    say "fg_after_tap=$(adb shell dumpsys activity activities 2>/dev/null | grep -m1 mResumedActivity | tr -d '\r')"
    if true; then
      sleep 3
      dump2 sr_repeat_sheet
      shot_surface repeat_sheet
      if tap_text "$DIR/sr_repeat_sheet.xml" "تكرار الآية ٣ مرات"; then
        sleep 4
        dump2 sr_repeat_set
        shot_surface repeat_set
        say "repeat_state=$(descs "$DIR/sr_repeat_set.xml" | grep -o 'تكرار الآية [^|]*' | head -2 | tr '\n' ' ')"
      fi
    fi
    adb logcat -d -t 3000 2>/dev/null > "$DIR/logcat_player_full.txt"
    say "logcat_player_lines=$(grep -c . "$DIR/logcat_player_full.txt")"
    say "logcat_fatal=$(grep -icE 'fatal signal|FATAL EXCEPTION|ANR in|tombstone' "$DIR/logcat_player_full.txt")"
    say "foreground_after=$(adb shell dumpsys activity activities 2>/dev/null | grep -m1 mResumedActivity | tr -d '\r')"
  fi
fi
sleep 1

# المشغّل الكامل
relaunch
dump sr_home2
if tap_text "$DIR/sr_home2.xml" "فتح المشغّل"; then
  sleep 5
  shot_surface player
  adb shell input keyevent KEYCODE_BACK >/dev/null 2>&1
fi
sleep 1

# التبويبات الخمسة
for pair in "favorites:مفضلة" "mushaf:المصحف" "times:المواقيت" "qibla:القبلة" "settings:الإعدادات"; do
  dump "sr_tab_${pair%%:*}"
  if tap_text "$DIR/sr_tab_${pair%%:*}.xml" "${pair##*:}"; then
    sleep 3
    shot_surface "tab_${pair%%:*}"
  fi
done

# شجرة الإعدادات: صور لكل قسم
goto_settings || true
shot_surface settings_top
for i in 1 2 3 4 5; do adb shell input swipe 540 1600 540 900 300 >/dev/null 2>&1; sleep 1; shot_surface "settings_$i"; done

say "== 17) تحديث اللقطات الذهبية (شريط الصفحة اتغيّر: «صفحة ١» بقى الزرار) =="
ABS="$(cd "$DIR" && pwd)"
if [ "${DO_GOLDENS:-1}" = "1" ]; then
  cd /tmp
  rm -rf appgold
  EH="$(git config --get http.https://github.com/.extraheader 2>/dev/null)"
  if git -c http.https://github.com/.extraheader="$EH" clone --depth 1 \
      --branch "${GOLDEN_REF:-tarteel/player-audit}" \
      https://github.com/ahmed-sanosy-dev/Quranify-App.git appgold >/dev/null 2>&1; then
    say "goldens_clone=ok ref=${GOLDEN_REF:-tarteel/player-audit}"
    if [ ! -x /tmp/flutter/bin/flutter ]; then
      git clone --depth 1 --branch stable https://github.com/flutter/flutter.git /tmp/flutter >/dev/null 2>&1
      say "flutter_clone=$?"
    fi
    export PATH="/tmp/flutter/bin:$PATH"
    ( cd appgold && flutter --version 2>&1 | head -1 && flutter pub get >/dev/null 2>&1 \
        && flutter test test/shots --update-goldens 2>&1 | tail -6 )
    # ٢١ ديسمبر ٢٠٢٦: غسيل تمييز الكلمة اتغيّر (طبقة واحدة ٠٫١٥)، فالجولدن
    # بتاع التمييز لازم يتولّد من نفس الكود الجديد.
    ( cd appgold && flutter test test/mushaf_word_highlight_golden_test.dart --update-goldens 2>&1 | tail -4 )
    mkdir -p "$ABS/goldens"
    cp appgold/test/shots/*.png "$ABS/goldens/" 2>/dev/null
    cp appgold/test/goldens/mushaf_word_highlight.png "$ABS/goldens/" 2>/dev/null
    say "goldens_copied=$(ls "$ABS/goldens" 2>/dev/null | wc -l)"
  else
    say "goldens_clone=FAILED"
  fi
  cd - >/dev/null 2>&1
fi

if [ -z "$ADV" ] || [ "$ADV" = "None" ] || [ "$ADV" -le 0 ] 2>/dev/null; then
  sum "RESULT=AUDIO_NOT_ADVANCING"
else
  sum "RESULT=AUDIO_ADVANCING advanced_ms=$ADV"
fi

# ============================================================================
# تجربة معزولة لدوسة التكرار — ٢٢ ديسمبر ٢٠٢٦
#
# الـANR بيحصل على دوسة زرار التكرار في كارت المشغّل (إحداثي 586,1930 على
# ١٠٨٠×٢٤٠٠ = 213,702 منطقي). عشان نعرف السبب من غير ضجيج بقية الفلو:
# تشغيل، سكون ١٠ ثواني، دوسة **واحدة** على التكرار، وبعدها نقرا:
#   * عدّاد إعادات بناء الصفحة (`mushaf_shell_builds=` من logcat، بيطلع في
#     بناء التشخيص بس)
#   * مين في المقدمة بعد الدوسة (خرج للهوم؟)
#   * هل ظهر ANR في نافذة التجربة
# الرقم ده هو الحكم: إعادات بناء لكل نبضة تقدّم = السبب في الكود مش في الجهاز.
# ============================================================================
# بوابة قبل أي دوسة: المقدمة لازم تكون ترتيل **و**شجرة الدلالات فيها لافتات.
# ٢٢ ديسمبر ٢٠٢٦ — رن «قبل» طلع بتطبيق جوجل في المقدمة وشجرة فاضية، فكل
# الدوسات راحت على تطبيق تاني والقياس اتخطى بصمت (الـANR نفسه ما اتقاسش).
# دوس على عنصر بلافتته، من **مركز** حدوده مش من إحداثي محفوظ.
# عيب ٢٣ ديسمبر: الدوس كان على (586,1930) — دي حافة زرار التكرار العلوية
# بالظبط ([531,1930][657,2056])، أي بكسل واحد لفوق بيبقى عنصر تاني.
tap_desc_center() {  # tap_desc_center <نمط> <tag>
  local pat="$1" tag="$2" xy
  dump "$tag"
  xy="$(python3 - "$DIR/$tag.xml" "$pat" <<'PYT'
import re, sys
t = open(sys.argv[1], encoding="utf-8", errors="replace").read()
pat = sys.argv[2]
for m in re.finditer(r'<node[^>]*>', t):
    tag = m.group(0)
    d = re.search(r'content-desc="([^"]*)"', tag)
    b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', tag)
    if d and pat in d.group(1) and b:
        x1, y1, x2, y2 = (int(v) for v in b.groups())
        print("%d %d %d %d %d" % ((x1 + x2) // 2, (y1 + y2) // 2, x1, y1, x2, y2))
        break
PYT
)"
  if [ -z "$xy" ]; then return 1; fi
  set -- $xy
  say "${tag}_bounds=[$3,$4][$5,$6] center=$1,$2"
  adb shell input tap "$1" "$2" >/dev/null 2>&1
  return 0
}

gate_app() {  # gate_app <tag>
  local tag="$1" i F
  for i in 1 2 3; do
    F="$(current_focus)"
    case "$F" in
      *com.tarteel.app*) : ;;
      *)
        say "gate_foreground_retry=$tag attempt=$i focus=$(echo "$F" | tr -s ' ' | cut -c1-80)"
        relaunch >/dev/null 2>&1
        sleep 4
        continue
        ;;
    esac
    dump "gate_$tag"
    if grep -q 'content-desc="[^"]' "$DIR/gate_$tag.xml" 2>/dev/null; then
      say "gate_ok=$tag attempt=$i"
      return 0
    fi
    say "gate_empty_semantics=$tag attempt=$i"
    relaunch >/dev/null 2>&1
    sleep 4
  done
  say "gate_failed=$tag"
  return 1
}

repeat_isolated() {
  adb logcat -c >/dev/null 2>&1
  adb shell am force-stop "$APP" >/dev/null 2>&1
  sleep 2
  adb shell am start -W -n "$APP/com.tarteel.app.MainActivity" > "$DIR/iso_start.txt" 2>&1
  sleep 8
  if ! gate_app iso; then say "iso_result=GATE_FAILED"; return 1; fi
  dump iso_home
  if ! tap_text "$DIR/iso_home.xml" "المصحف"; then
    say "iso_mushaf=NO_LABEL"
    return 1
  fi
  sleep 3
  dump iso_list
  tap_text "$DIR/iso_list.xml" "الفاتحة" || { say "iso_fatiha=NO_LABEL"; return 1; }
  sleep 8
  # نشغّل آية واحدة بس عشان التقدّم يتحرك والمشغّل يظهر.
  dump iso_reading
  open_verse_card iso_vo || { say "iso_card=FAIL"; return 1; }
  tap_text "$DIR/iso_vo.xml" "تشغيل" >/dev/null 2>&1 || true
  sleep 6
  dump iso_before
  # الدوسة الوحيدة: زرار التكرار في الكارت (٢١٣٫٧٠٢ منطقي × الكثافة).
  local DENS X Y
  DENS="$(adb shell wm density | tr -d '\r' | awk -F': ' '{print $2}' | tr -d ' ')"
  [ -z "$DENS" ] && DENS=420
  X="$(python3 -c "print(int(213*$DENS/160))")"
  Y="$(python3 -c "print(int(702*$DENS/160))")"
  say "iso_tap=$X,$Y density=$DENS"
  adb shell input tap "$X" "$Y" >/dev/null 2>&1
  sleep 2
  adb shell dumpsys window 2>/dev/null | grep -m1 -E 'mCurrentFocus|topResumedActivity' | tr -d '\r' > "$DIR/iso_focus_after.txt"
  say "iso_focus_after=$(cat "$DIR/iso_focus_after.txt" | tr -s ' ')"
  sleep 8
  adb shell dumpsys window 2>/dev/null | grep -m1 -E 'mCurrentFocus|topResumedActivity' | tr -d '\r' > "$DIR/iso_focus_10s.txt"
  say "iso_focus_10s=$(cat "$DIR/iso_focus_10s.txt" | tr -s ' ')"
  adb logcat -d > "$DIR/iso_logcat.txt" 2>/dev/null
  say "iso_anr=$(grep -c 'ANR in com.tarteel.app' "$DIR/iso_logcat.txt" 2>/dev/null)"
  say "iso_builds_max=$(grep -o 'mushaf_shell_builds=[0-9]*' "$DIR/iso_logcat.txt" 2>/dev/null | sed 's/.*=//' | sort -n | tail -1)"
  say "iso_builds_count=$(grep -c 'mushaf_shell_builds=' "$DIR/iso_logcat.txt" 2>/dev/null)"
  shot iso_after
  return 0
}
repeat_isolated || say "iso_result=FAILED"

# نفس النافذة بالظبط بس **من غير تشغيل صوت**: لو الإعادات نزلت لحد الصفر
# يبقى المصدر مدفوع بالصوت؛ لو فضلت زي ما هي يبقى تيكر عام مش تابع للصوت.
repeat_isolated_paused() {
  adb logcat -c >/dev/null 2>&1
  adb shell am force-stop "$APP" >/dev/null 2>&1
  sleep 2
  adb shell am start -W -n "$APP/com.tarteel.app.MainActivity" > "$DIR/isop_start.txt" 2>&1
  sleep 8
  if ! gate_app isop; then say "isop_result=GATE_FAILED"; return 1; fi
  dump isop_home
  if ! tap_text "$DIR/isop_home.xml" "المصحف"; then say "isop_mushaf=NO_LABEL"; return 1; fi
  sleep 3
  dump isop_list
  tap_text "$DIR/isop_list.xml" "الفاتحة" || { say "isop_fatiha=NO_LABEL"; return 1; }
  sleep 8
  # مفيش دوسة تشغيل — الصوت واقف.
  say "isop_audio=paused"
  sleep 6
  local DENS X Y
  DENS="$(adb shell wm density | tr -d '\r' | awk -F': ' '{print $2}' | tr -d ' ')"
  [ -z "$DENS" ] && DENS=420
  X="$(python3 -c "print(int(213*$DENS/160))")"
  Y="$(python3 -c "print(int(702*$DENS/160))")"
  say "isop_tap=$X,$Y"
  adb shell input tap "$X" "$Y" >/dev/null 2>&1
  sleep 2
  adb shell dumpsys window 2>/dev/null | grep -m1 -E 'mCurrentFocus|topResumedActivity' | tr -d '\r' > "$DIR/isop_focus_after.txt"
  say "isop_focus_after=$(cat "$DIR/isop_focus_after.txt" | tr -s ' ')"
  sleep 8
  adb logcat -d > "$DIR/isop_logcat.txt" 2>/dev/null
  say "isop_anr=$(grep -c 'ANR in com.tarteel.app' "$DIR/isop_logcat.txt" 2>/dev/null)"
  say "isop_builds_max=$(grep -o 'mushaf_shell_builds=[0-9]*' "$DIR/isop_logcat.txt" 2>/dev/null | sed 's/.*=//' | sort -n | tail -1)"
  say "isop_didupdate_max=$(grep -o 'page_didupdate=[0-9]*' "$DIR/isop_logcat.txt" 2>/dev/null | sed 's/.*=//' | sort -n | tail -1)"
  say "isop_ticks=$(grep -c 'pos_tick=' "$DIR/isop_logcat.txt" 2>/dev/null)"
  shot isop_after
  return 0
}
repeat_isolated_paused || say "isop_result=FAILED"


# ٢٣ ديسمبر — سيناريو أحمد بالظبط في جلسة نظيفة: افتح → الفاتحة → شغّل →
# استنى دقيقة كاملة → دوس «تكرار». من غير أي شغل تاني قبلها (لا جولة ولا
# إعدادات)، عشان نعرف الـANR جاي من التشغيل الطويل ولا من الجلسة النضيفة.
repeat_fresh() {
  adb logcat -c >/dev/null 2>&1
  # نفس مسار الجولة الكاملة للوصول لسطح القراءة (relaunch + تبويب المصحف +
  # صف السورة + انتظار «صفحة») — مش دوس أعمى على إحداثيات.
  goto_reading || { say "rf_result=GOTO_FAILED"; return 1; }
  if open_verse_card rf_vo; then
    tap_text "$DIR/rf_vo.xml" "تشغيل الآية" || say "rf_play=NO_LABEL"
  else
    say "rf_card=FAIL"
    return 1
  fi
  sleep 8
  dump rf_playing
  local PID; PID="$(adb shell pidof "$APP" 2>/dev/null | tr -d '\r' | awk '{print $1}')"
  say "rf_pid=$PID"
  if [ -n "$PID" ]; then
    adb shell dumpsys meminfo "$PID" > "$DIR/rf_mem_10s.txt" 2>/dev/null
    say "rf_mem_10s=$(grep -m1 'TOTAL PSS' "$DIR/rf_mem_10s.txt" | tr -s ' ')"
    adb shell top -H -b -n 1 -d 1 -p "$PID" > "$DIR/rf_top_10s.txt" 2>/dev/null
    say "rf_top_10s=$(grep -E '^ *[0-9]+' "$DIR/rf_top_10s.txt" | head -3 | tr -s ' ' | tr '\n' '|')"
  fi
  sleep 50
  if [ -n "$PID" ]; then
    adb shell dumpsys meminfo "$PID" > "$DIR/rf_mem_60s.txt" 2>/dev/null
    say "rf_mem_60s=$(grep -m1 'TOTAL PSS' "$DIR/rf_mem_60s.txt" | tr -s ' ')"
    say "rf_unknown_60s=$(grep -m1 'Unknown' "$DIR/rf_mem_60s.txt" | tr -s ' ')"
    adb shell top -H -b -n 1 -d 1 -p "$PID" > "$DIR/rf_top_60s.txt" 2>/dev/null
    say "rf_top_60s=$(grep -E '^ *[0-9]+' "$DIR/rf_top_60s.txt" | head -3 | tr -s ' ' | tr '\n' '|')"
  fi
  say "rf_before_tap_focus=$(current_focus | cut -c1-90)"
  if tap_desc_center "تكرار الآية" rf_before; then
    say "rf_tap=ok"
  else
    say "rf_tap=NO_REPEAT_NODE"
  fi
  sleep 3
  shot rf_after_repeat
  dump rf_after_repeat_xml
  say "rf_descs_after=$(descs "$DIR/rf_after_repeat_xml.xml" 2>/dev/null | cut -c1-200)"
  say "rf_focus_after=$(current_focus | cut -c1-90)"
  sleep 4
  say "rf_focus_7s=$(current_focus | cut -c1-90)"
  say "rf_pid_after=$(adb shell pidof "$APP" 2>/dev/null | tr -d '\r')"
  adb logcat -d > "$DIR/rf_logcat.txt" 2>/dev/null
  say "rf_anr=$(grep -c 'ANR in com.tarteel.app' "$DIR/rf_logcat.txt" 2>/dev/null)"
  say "rf_force_finish=$(grep -c 'Force finishing activity com.tarteel.app' "$DIR/rf_logcat.txt" 2>/dev/null)"
  say "rf_anr_reason=$(grep -m1 'Reason:' "$DIR/rf_logcat.txt" 2>/dev/null | cut -c1-200)"
  shot rf_final
  return 0
}
repeat_fresh || say "rf_result=FAILED"





# ============================================================================
# بوابة الأدلة — ٢١ ديسمبر ٢٠٢٦
#
# «الرن أخضر» مش معناه «السكربت خرج بصفر»؛ معناه «القياس حصل». رن 08715ce
# طلع success والـartifact كان فاضي من gfx/anr لأن الكارت مفتحش، والقياس كله
# اتخطى بهدوء. من هنا ورايح: الملفات اللي عليها القياس لو ناقصة، الـjob
# بيفشل. الـexit code بتاع السكربت مش دليل على إنه عمل حاجة.
# ============================================================================
MISSING=""
for f in gfx_at_5s.txt gfx_at_60s.txt logcat_player_full.txt; do
  if [ ! -s "$DIR/$f" ]; then MISSING="$MISSING $f"; fi
done
say "evidence_files=$(ls "$DIR" | wc -l) missing=[${MISSING}]"
if [ -n "$MISSING" ]; then
  sum "RESULT=EVIDENCE_MISSING$MISSING"
  say "EVIDENCE_MISSING=$MISSING"
  exit 1
fi
sum "RESULT=EVIDENCE_COMPLETE"
exit 0
