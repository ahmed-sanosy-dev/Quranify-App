#!/usr/bin/env bash
# audio1 = تشخيص سؤال واحد: الصوت مش بيتقدّم على الإيميوليتور (بيئة) ولا في التطبيق (كود)؟
#  مفيش قياس واجهات هنا. البوابة على نسخة test28 بس عشان نضمن إننا على نفس البيلد.
set +e
APP=com.tarteel.app
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
APK="${APK_PATH:-apk/app-x86_64-release.apk}"
HARNESS_SHA="$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
VLABEL="audio1"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
adb_() { timeout 30 adb "$@"; }
shot() { timeout 40 adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png md5=$(md5sum "$DIR/$1.png" 2>/dev/null | cut -c1-8)"; }
tapxy() { set -- $1; adb_ shell input tap "$1" "$2" >/dev/null 2>&1; }
restore() { adb_ shell settings put global hide_error_dialogs 0 >/dev/null 2>&1; say "  hide_error_dialogs_restored=$(adb_ shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"; }

say "== ${VLABEL}: تشخيص تقدّم الصوت على الإيميوليتور =="
say "  harness_sha=${HARNESS_SHA:-UNKNOWN}"
say "  apk_file_sha256=$(sha256sum "$APK" 2>/dev/null | cut -d' ' -f1)"
say "  apk_file_bytes=$(stat -c%s "$APK" 2>/dev/null)"

say "== 1) البيئة =="
say "  sdk=$(adb_ shell getprop ro.build.version.sdk 2>/dev/null | tr -d '\r') abi=$(adb_ shell getprop ro.product.cpu.abi 2>/dev/null | tr -d '\r') model=$(adb_ shell getprop ro.product.model 2>/dev/null | tr -d '\r')"
say "  airplane_mode=$(adb_ shell settings get global airplane_mode_on 2>/dev/null | tr -d '\r')"
adb_ shell dumpsys connectivity > "$DIR/connectivity.txt" 2>/dev/null
say "  connectivity_head=$(tr -d '\r' < "$DIR/connectivity.txt" | grep -m2 -E 'Active default network|NetworkAgentInfo' | tr '\n' ';' | cut -c1-220)"
P1="$(timeout 20 adb shell ping -c 2 -W 3 8.8.8.8 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-160)"
say "  ping_8_8_8_8=${P1:-EMPTY}"
for H in verses.quran.com api.quran.com quran.com mp3quran.net everyayah.com download.quranicaudio.com; do
  R="$(timeout 20 adb shell ping -c 2 -W 3 $H 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-160)"
  say "  ping_${H}=${R:-EMPTY}"
done
say "  http_toybox_wget=$(timeout 30 adb shell 'toybox wget -O /dev/null -T 15 https://api.quran.com/api/v4/chapters 2>&1; echo exit=$?' 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-220)"
say "  http_curl=$(timeout 30 adb shell 'curl -sS -o /dev/null -w "%{http_code} %{size_download}" -m 15 https://api.quran.com/api/v4/chapters 2>&1; echo exit=$?' 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-220)"
adb_ shell dumpsys audio > "$DIR/audio.txt" 2>/dev/null
say "  audio_devices=$(tr -d '\r' < "$DIR/audio.txt" | grep -m6 -iE 'Devices:|device:|routing' | tr '\n' ';' | cut -c1-320)"
say "  audio_head=$(tr -d '\r' < "$DIR/audio.txt" | head -12 | tr '\n' ';' | cut -c1-320)"
adb_ shell dumpsys media.audio_flinger > "$DIR/audioflinger.txt" 2>/dev/null
say "  flinger_head=$(tr -d '\r' < "$DIR/audioflinger.txt" | head -20 | tr '\n' ';' | cut -c1-400)"
say "  pkgs_music_chrome=$(adb_ shell pm list packages 2>/dev/null | tr -d '\r' | grep -icE 'music|chrome|youtube')"
say "  pkg_chrome=$(adb_ shell pm list packages 2>/dev/null | tr -d '\r' | grep -m1 -c 'com.android.chrome')"

say "== 2) تشغيل آية في التطبيق ومراقبة ٤٠ ثانية =="
timeout 240 adb install -r "$APK" > "$DIR/install.txt" 2>&1
say "  install=$(tr -d '\r' < "$DIR/install.txt" | tr '\n' ' ' | cut -c1-120)"
adb_ shell pm clear $APP > "$DIR/pmclear.txt" 2>&1
VC="$(adb_ shell dumpsys package $APP 2>/dev/null | grep -m1 versionCode | tr -d '\r ' | sed 's/.*versionCode=//;s/[^0-9].*//')"
say "  installed_versionCode=${VC:-NONE} expected=${EXPECT_VC:-ANY}"
if [ -n "${EXPECT_VC:-}" ] && [ "${EXPECT_VC}" != "0" ] && [ "${VC:-0}" != "${EXPECT_VC}" ]; then
  say "  RESULT=BLOCKED wrong_version installed=${VC:-NONE} expected=${EXPECT_VC}"; restore; exit 0
fi
adb_ shell am start -W -n "$APP/com.tarteel.app.MainActivity" > "$DIR/amstart.txt" 2>&1
say "  amstart=$(tr -d '\r' < "$DIR/amstart.txt" | tr '\n' ' ' | cut -c1-120)"
sleep 8
adb_ shell input keyevent KEYCODE_BACK >/dev/null 2>&1; sleep 3
adb_ shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
adb_ shell cat /sdcard/w.xml > "$DIR/a0.xml" 2>/dev/null
say "  a0_bytes=$(stat -c%s "$DIR/a0.xml" 2>/dev/null)"
MVX="$(python3 - "$DIR/a0.xml" <<'PY'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
best=None
for tag in re.findall(r'<node\b[^>]*>',t):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"',tag))
    lab=((a.get('text') or '')+' '+(a.get('content-desc') or '')).strip()
    m=re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]',a.get('bounds') or '')
    if not m: continue
    b=[int(x) for x in m.groups()]
    if b[1]>=2100 and lab=='المصحف':
        print('%d %d'%((b[0]+b[2])//2,(b[1]+b[3])//2)); sys.exit(0)
print('NONE')
PY
)"
say "  mushaf_tab_xy=${MVX}"
tapxy "$MVX"; sleep 6
adb_ shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
adb_ shell cat /sdcard/w.xml > "$DIR/a1.xml" 2>/dev/null
SR="$(python3 - "$DIR/a1.xml" <<'PY'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
for tag in re.findall(r'<node\b[^>]*>',t):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"',tag))
    lab=((a.get('text') or '')+' '+(a.get('content-desc') or '')).strip()
    m=re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]',a.get('bounds') or '')
    if not m: continue
    b=[int(x) for x in m.groups()]
    if 'البقرة' in lab:
        print('%d %d'%((b[0]+b[2])//2,(b[1]+b[3])//2)); sys.exit(0)
print('NONE')
PY
)"
say "  surah_xy=${SR}"
tapxy "$SR"; sleep 10
shot before_play
adb_ shell dumpsys media_session > "$DIR/ms_before.txt" 2>/dev/null
say "  ms_before=$(python3 - "$DIR/ms_before.txt" <<'PY'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
i=t.find('media-session com.tarteel.app')
if i<0: print('tarteel=NO'); sys.exit(0)
b=t[i:i+2500]
m=re.search(r'state=PlaybackState \{state=([A-Z]+)\(\d+\), position=(-?\d+), buffered position=(-?\d+)',b)
md=re.search(r'metadata: size=\d+, description=([^,]+),',b)
print('state=%s pos=%s buf=%s meta=%s'%(m.group(1) if m else 'NONE',m.group(2) if m else 'NONE',m.group(3) if m else 'NONE',(md.group(1).strip() if md else 'NONE')))
PY
)"
tapxy "924 671"; sleep 4
adb_ shell uiautomator dump /sdcard/w.xml >/dev/null 2>&1
adb_ shell cat /sdcard/w.xml > "$DIR/a2.xml" 2>/dev/null
CARD="$(python3 - "$DIR/a2.xml" <<'PY'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
for tag in re.findall(r'<node\b[^>]*>',t):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"',tag))
    lab=((a.get('text') or '')+' '+(a.get('content-desc') or ''))
    m=re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]',a.get('bounds') or '')
    if not m: continue
    b=[int(x) for x in m.groups()]
    if 'تشغيل الآية' in lab:
        print('%d %d'%((b[0]+b[2])//2,(b[1]+b[3])//2)); sys.exit(0)
print('926 1227')
PY
)"
say "  card_play_xy=${CARD}"
adb_ shell logcat -c >/dev/null 2>&1
tapxy "$CARD"
for k in 1 2 3 4 5 6 7 8; do
  sleep 5
  adb_ shell dumpsys media_session > "$DIR/ms_t$k.txt" 2>/dev/null
  L="$(python3 - "$DIR/ms_t$k.txt" <<'PY'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
i=t.find('media-session com.tarteel.app')
if i<0: print('tarteel=NO'); sys.exit(0)
b=t[i:i+2500]
m=re.search(r'state=PlaybackState \{state=([A-Z]+)\(\d+\), position=(-?\d+), buffered position=(-?\d+)',b)
e=re.search(r'error=([^,}]+)',b)
md=re.search(r'metadata: size=\d+, description=([^,]+),',b)
print('state=%s pos=%s buf=%s meta=%s err=%s'%(m.group(1) if m else 'NONE',m.group(2) if m else 'NONE',m.group(3) if m else 'NONE',(md.group(1).strip() if md else 'NONE'),(e.group(1).strip() if e else 'none')))
PY
)"
  say "  ms_t$((k*5))s=${L}"
done
shot after_play
adb_ shell logcat -d -v time > "$DIR/logcat.txt" 2>/dev/null
say "  logcat_lines=$(wc -l < "$DIR/logcat.txt" 2>/dev/null)"
say "  logcat_urls=$(tr -d '\r' < "$DIR/logcat.txt" | grep -oE 'https?://[^ "]{6,90}' | sort -u | head -6 | tr '\n' ';' | cut -c1-400)"
for PAT in exoplayer media3 mediacodec decoder httperror network AudioTrack audiotrack Player; do
  N="$(tr -d '\r' < "$DIR/logcat.txt" | grep -ic "$PAT")"
  say "  logcat_hits_${PAT}=${N}"
done
say "  logcat_errors=$(tr -d '\r' < "$DIR/logcat.txt" | grep -iE 'exoplayer|media3|mediacodec|audio|decoder|error|exception|http' | head -14 | tr '\n' '|' | cut -c1-900)"

say "== 3) نفس الرابط من المتصفح (اختبار بيئة) =="
AURL="$(tr -d '\r' < "$DIR/logcat.txt" | grep -oE 'https?://[^ "]{6,120}\.(mp3|m4a|ogg|opus)[^ "]*' | head -1)"
say "  audio_url=${AURL:-NONE}"
if [ -n "$AURL" ]; then
  say "  http_audio=$(timeout 40 adb shell "toybox wget -O /dev/null -T 20 '$AURL' 2>&1; echo exit=\$?" 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-220)"
  if [ "$(adb_ shell pm list packages 2>/dev/null | tr -d '\r' | grep -c 'com.android.chrome')" != "0" ]; then
    adb_ shell am start -a android.intent.action.VIEW -d "$AURL" >/dev/null 2>&1; sleep 20
    adb_ shell dumpsys media_session > "$DIR/ms_chrome.txt" 2>/dev/null
    say "  chrome_session=$(tr -d '\r' < "$DIR/ms_chrome.txt" | grep -m4 -E 'media-session|PlaybackState' | tr '\n' ';' | cut -c1-300)"
  else
    say "  chrome_session=NO_CHROME (مش مقاس)"
  fi
else
  say "  audio_url=NONE (مفيش رابط صوت في اللوج → اختبار المتصفح مش مقاس)"
fi

restore
say "== نهاية ${VLABEL} =="
