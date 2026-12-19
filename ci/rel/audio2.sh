#!/usr/bin/env bash
# ============================================================================
# قياس المشغّل على محاكي حقيقي — ١٩ ديسمبر ٢٠٢٦
#
# السبب: كل قياس صوت قبل كده كان على ستريم ميت (المحاكي بلا شبكة)، فمفيش
# رقم واحد بيقول إن الصوت بيتقدّم فعلًا. النسخة اللي بتتركّب هنا بتبني صوت
# مدمج في التطبيق (فرع tarteel/player-audit-harness)، فالصوت بيشتغل بدون
# شبكة، والقياس بيبقى على موضع حقيقي بيتحرك.
#
# المخرجات: artifacts/audio/ فيه الصور وsay.log وreport.json
# ============================================================================
set +e
APP=com.tarteel.app
DIR="${EVIDENCE:-artifacts}/audio"
mkdir -p "$DIR"
SUM="$DIR/summary.txt"; : > "$SUM"
JSON="$DIR/report.json"
say() { echo "$*" | tee -a "$DIR/say.log" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }
sum() { echo "$*" | tee -a "$SUM" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; }

APK_URL="${AUDIT_APK_URL:-https://github.com/ahmed-sanosy-dev/Quranify-App/releases/download/player-audit-1/app-x86_64-release.apk}"
APK="$DIR/audit.apk"

say "== 1) تنزيل الـAPK =="
curl -sSL -o "$APK" "$APK_URL"
BYTES="$(stat -c%s "$APK" 2>/dev/null || echo 0)"
SHA="$(sha256sum "$APK" | cut -d' ' -f1)"
say "apk_url=$APK_URL"
say "apk_bytes=$BYTES"
say "apk_sha256=$SHA"
if [ "$BYTES" -lt 1000000 ]; then
  sum "RESULT=APK_DOWNLOAD_FAILED bytes=$BYTES"
  echo '{"result":"APK_DOWNLOAD_FAILED"}' > "$JSON"
  exit 0
fi

say "== 2) التثبيت =="
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb install -r -g "$APK" > "$DIR/install.txt" 2>&1
say "install=$(tr '\n' ' ' < "$DIR/install.txt" | cut -c1-120)"
VC="$(adb shell dumpsys package $APP | grep -m1 versionCode | tr -d '\r' | sed 's/^ *//')"
say "installed_$VC"
sum "installed=$VC"

start_app() {
  adb shell am start -W -n "$APP/com.tarteel.app.MainActivity" > "$DIR/start.txt" 2>&1
  sleep 4
  adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r'
}
FOCUS="$(start_app)"
say "focus=$FOCUS"

shot() { adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; }
dump() { adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml "$DIR/$1.xml" >/dev/null 2>&1; }

shot 00_home
dump 00_home

# مساعد الشجرة: يلاقي عقدة بالنص ويدوس مركزها.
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
                        clickable=a.get("clickable") == "true"))
    return out
path = sys.argv[2]
ns = [n for n in nodes(path) if n["box"]]
needle = sys.argv[3] if len(sys.argv) > 3 else ""
hits = [n for n in ns if needle and (needle in n["text"] or needle in n["desc"])]
if hits:
    b = hits[0]["box"]; print("%d %d" % ((b[0]+b[2])//2, (b[1]+b[3])//2)); sys.exit(0)
clicks = [n for n in ns if n["clickable"]]
if clicks:
    b = clicks[0]["box"]; print("%d %d" % ((b[0]+b[2])//2, (b[1]+b[3])//2)); sys.exit(0)
print("NONE")
PYEOF

tap_text() {  # tap_text <xml> <needle>
  local xy; xy="$(python3 "$DIR/ui.py" tap "$1" "$2" 2>/dev/null)"
  [ "$xy" = "NONE" ] || [ -z "$xy" ] && return 1
  adb shell input tap $xy >/dev/null 2>&1
  return 0
}

say "== 3) تخطي الحلقة التعريفية لو ظهرت =="
for n in "فهمت" "تخطي" "تخطى" "Skip"; do
  if tap_text "$DIR/00_home.xml" "$n"; then say "onboarding_skip=$n"; sleep 2; break; fi
done

say "== 4) فتح المشغّل =="
# الرئيسية بتفتح على «المفضلة» أو «المصحف» حسب آخر لمسة؛ بنضمن إننا في
# المصحف (قائمة كل السور) قبل ما نختار سورة.
tap_text "$DIR/00_home.xml" "المصحف" || true
sleep 2
dump 01_list
if tap_text "$DIR/01_list.xml" "الفاتحة"; then
  say "surah_tap=الفاتحة"
else
  say "surah_tap=NONE"
  dump 01b_list
  if tap_text "$DIR/01b_list.xml" "الفاتحة"; then say "surah_tap=الفاتحة_retry"; fi
fi
sleep 5
shot 02_player
dump 02_player
FOCUS2="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "focus_after_tap=$FOCUS2"

PLAY_TAPPED=0
for n in "تشغيل" "استئناف" "Play"; do
  if tap_text "$DIR/02_player.xml" "$n"; then say "play_tap=$n"; PLAY_TAPPED=1; break; fi
done
if [ "$PLAY_TAPPED" = "0" ]; then say "play_tap=NONE"; fi
sleep 4
shot 03_player_full
dump 03_player_full
adb shell dumpsys media_session 2>/dev/null | tr -d '\r' | grep -oE "state=PlaybackState \{[^}]*\}" | head -1 > "$DIR/state_after_play.txt"
say "state_after_play=$(cat "$DIR/state_after_play.txt")"

say "== 5) قياس الموضع (٣ نبضات) =="
media_state() {
  adb shell dumpsys media_session 2>/dev/null | tr -d '\r' \
    | grep -E "state=PlaybackState|metadata: size" | head -3
}
pos_of() {
  adb shell dumpsys media_session 2>/dev/null | tr -d '\r' \
    | grep -oE "state=PlaybackState \{[^}]*\}" | head -1
}
P0="$(pos_of)"; sleep 5; P1="$(pos_of)"; sleep 5; P2="$(pos_of)"
say "pos_t0=$P0"
say "pos_t5=$P1"
say "pos_t10=$P2"
media_state >> "$DIR/media_session.txt"
adb shell dumpsys media_session > "$DIR/media_session_full.txt" 2>&1
adb shell dumpsys audio > "$DIR/dumpsys_audio.txt" 2>&1

python3 - "$P0" "$P1" "$P2" > "$DIR/position.json" <<'PYEOF'
import re, sys, json
def ms(s):
    m = re.search(r"position=(\d+)", s or "")
    return int(m.group(1)) if m else -1
def st(s):
    m = re.search(r"state=(\d+)", s or "")
    return int(m.group(1)) if m else -1
p = [ms(x) for x in sys.argv[1:4]]
print(json.dumps({"positions_ms": p, "states": [st(x) for x in sys.argv[1:4]],
                  "advanced_ms": (p[-1]-p[0]) if min(p) >= 0 else None}))
PYEOF
ADV="$(python3 -c "import json;print(json.load(open('$DIR/position.json'))['advanced_ms'])")"
say "position_advanced_ms=$ADV"
sum "position_advanced_ms=$ADV"

shot 04_playing

adb logcat -d -v time > "$DIR/logcat.txt" 2>&1
say "logcat_lines=$(wc -l < "$DIR/logcat.txt")"
grep -iE "just_audio|ExoPlaybackException|AudioSource|asset|CONNECTING|tarteel.audio" "$DIR/logcat.txt" | head -15 >> "$DIR/say.log"
say "== 6) أزرار الإشعار =="
adb shell dumpsys notification --noredact > "$DIR/notification.txt" 2>&1
NACT="$(grep -c "actions=" "$DIR/notification.txt")"
say "notification_action_lines=$NACT"
grep -E "android.title=|actions=" "$DIR/notification.txt" | head -6 | tee -a "$DIR/say.log" >/dev/null

BEFORE="$(pos_of)"
adb shell cmd media_session dispatch pause > "$DIR/dispatch_pause.txt" 2>&1
sleep 2
PAUSED="$(pos_of)"
adb shell cmd media_session dispatch play > "$DIR/dispatch_play.txt" 2>&1
sleep 2
RESUMED="$(pos_of)"
say "dispatch_pause_before=$BEFORE"
say "dispatch_pause_after=$PAUSED"
say "dispatch_play_after=$RESUMED"
shot 05_after_dispatch

adb shell cmd media_session dispatch next > "$DIR/dispatch_next.txt" 2>&1
sleep 3
AFTER_NEXT="$(adb shell dumpsys media_session 2>/dev/null | tr -d '\r' | grep -m1 "metadata:" | cut -c1-120)"
say "after_next_metadata=$AFTER_NEXT"

say "== 7) الأداء (إطارات) =="
adb shell dumpsys gfxinfo "$APP" reset >/dev/null 2>&1
for i in 1 2 3 4 5; do adb shell input swipe 900 1200 200 1200 140 >/dev/null 2>&1; sleep 1; done
adb shell dumpsys gfxinfo "$APP" > "$DIR/gfxinfo.txt" 2>&1
grep -E "Total frames|Janky frames|50th percentile|90th percentile|99th percentile" "$DIR/gfxinfo.txt" | head -6 | tee -a "$DIR/say.log" >/dev/null

python3 - "$DIR" <<'PYEOF'
import json, os, re, sys
d = sys.argv[1]
pos = json.load(open(os.path.join(d, "position.json"))) if os.path.exists(os.path.join(d, "position.json")) else {}
say = open(os.path.join(d, "say.log"), encoding="utf-8", errors="replace").read() if os.path.exists(os.path.join(d, "say.log")) else ""
def grab(key):
    m = re.search(rf"^{key}=(.*)$", say, re.M)
    return m.group(1).strip() if m else None
rep = {
  "apk_bytes": grab("apk_bytes"),
  "apk_sha256": grab("apk_sha256"),
  "installed": grab("installed"),
  "focus": grab("focus"),
  "focus_after_tap": grab("focus_after_tap"),
  "surah_tap": grab("surah_tap"),
  "play_tap": grab("play_tap"),
  "positions_ms": pos.get("positions_ms"),
  "position_advanced_ms": pos.get("advanced_ms"),
  "states": pos.get("states"),
  "dispatch_pause_before": grab("dispatch_pause_before"),
  "dispatch_pause_after": grab("dispatch_pause_after"),
  "dispatch_play_after": grab("dispatch_play_after"),
}
json.dump(rep, open(os.path.join(d, "report.json"), "w"), ensure_ascii=False, indent=1)
print(json.dumps(rep, ensure_ascii=False))
PYEOF

if [ -z "$ADV" ] || [ "$ADV" = "None" ] || [ "$ADV" -le 0 ] 2>/dev/null; then
  sum "RESULT=AUDIO_NOT_ADVANCING"
else
  sum "RESULT=AUDIO_ADVANCING advanced_ms=$ADV"
fi
exit 0
