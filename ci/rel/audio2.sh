#!/usr/bin/env bash
# audio2 = نفس تشخيص audio1 بس بعد ما نستنى الشبكة تبقى جاهزة (audio1 قاس والشبكة لسه مقفولة:
#  Active default network: none · ping 8.8.8.8 unreachable · كل الدومينات unknown host).
#  الهدف: لو الشبكة اشتغلت، هل pos بيتحرك؟ لو اتحرك → القيد بيئة. لو وقف برضه → التطبيق.
set +e
APP=com.tarteel.app
DIR="${EVIDENCE:-artifacts}/shots"
mkdir -p "$DIR"
APK="${APK_PATH:-apk/app-x86_64-release.apk}"
HARNESS_SHA="$(git rev-parse HEAD 2>/dev/null | tr -d '\r\n')"
VLABEL="audio2"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }
adb_() { timeout 30 adb "$@"; }
shot() { timeout 40 adb exec-out screencap -p > "$DIR/$1.png" 2>/dev/null; say "  shot=$1.png md5=$(md5sum "$DIR/$1.png" 2>/dev/null | cut -c1-8)"; }
tapxy() { set -- $1; adb_ shell input tap "$1" "$2" >/dev/null 2>&1; }
restore() { adb_ shell settings put global hide_error_dialogs 0 >/dev/null 2>&1; say "  hide_error_dialogs_restored=$(adb_ shell settings get global hide_error_dialogs 2>/dev/null | tr -d '\r')"; }
netup() { timeout 20 adb shell ping -c 1 -W 2 8.8.8.8 2>/dev/null | tr -d '\r' | grep -q '1 packets received\|1 received'; }

say "== ${VLABEL}: تشخيص الصوت بعد انتظار الشبكة =="
say "  harness_sha=${HARNESS_SHA:-UNKNOWN}"
say "  apk_file_sha256=$(sha256sum "$APK" 2>/dev/null | cut -d' ' -f1)"
say "  apk_file_bytes=$(stat -c%s "$APK" 2>/dev/null)"
say "  sdk=$(adb_ shell getprop ro.build.version.sdk 2>/dev/null | tr -d '\r') abi=$(adb_ shell getprop ro.product.cpu.abi 2>/dev/null | tr -d '\r')"

say "== 1) استنى الشبكة (لحد ١٨٠ ثانية) =="
say "  net_initial=$(adb_ shell dumpsys connectivity 2>/dev/null | tr -d '\r' | grep -m1 'Active default network' | cut -c1-120)"
say "  ip_addr_initial=$(adb_ shell ip -o addr 2>/dev/null | tr -d '\r' | grep -v ' lo ' | head -4 | tr '\n' ';' | cut -c1-300)"
say "  ip_route_initial=$(adb_ shell ip route 2>/dev/null | tr -d '\r' | head -4 | tr '\n' ';' | cut -c1-240)"
OK=NO
for k in $(seq 1 12); do
  if netup; then OK=YES; say "  net_wait_$k=UP"; break; fi
  say "  net_wait_$k=down ($(adb_ shell dumpsys connectivity 2>/dev/null | tr -d '\r' | grep -m1 'Active default network' | cut -c24-80))"
  if [ "$k" = "4" ]; then
    say "  net_action=svc_wifi_enable+svc_data_enable"
    adb_ shell svc wifi enable >/dev/null 2>&1
    adb_ shell svc data enable >/dev/null 2>&1
    adb_ shell settings put global airplane_mode_on 0 >/dev/null 2>&1
  fi
  sleep 15
done
say "  net_ready=${OK}"
say "  net_final=$(adb_ shell dumpsys connectivity 2>/dev/null | tr -d '\r' | grep -m1 'Active default network' | cut -c1-120)"
say "  ip_addr_final=$(adb_ shell ip -o addr 2>/dev/null | tr -d '\r' | grep -v ' lo ' | head -4 | tr '\n' ';' | cut -c1-300)"
say "  ip_route_final=$(adb_ shell ip route 2>/dev/null | tr -d '\r' | head -4 | tr '\n' ';' | cut -c1-240)"
say "  wifi_state=$(adb_ shell dumpsys wifi 2>/dev/null | tr -d '\r' | grep -m1 -E 'Wi-Fi is|mWifiInfo' | cut -c1-160)"
for H in 8.8.8.8 api.quran.com verses.quran.com mp3quran.net; do
  R="$(timeout 20 adb shell ping -c 2 -W 3 $H 2>&1 | tr -d '\r' | tr '\n' ' ' | cut -c1-140)"
  say "  ping_${H}=${R:-EMPTY}"
done

say "== 2) نفس فحص الصوت =="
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
MVX="$(python3 - "$DIR/a0.xml" <<'PY'
import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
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
adb_ shell logcat -c >/dev/null 2>&1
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
tapxy "$CARD"
for k in $(seq 1 12); do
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
say "  logcat_net_errors=$(tr -d '\r' < "$DIR/logcat.txt" | grep -icE 'unable to resolve host|unknownhost|connectexception|sockettimeout|network is unreachable|failed to connect')"
say "  logcat_net_sample=$(tr -d '\r' < "$DIR/logcat.txt" | grep -iE 'unable to resolve host|unknownhost|connectexception|sockettimeout|network is unreachable|failed to connect' | head -6 | tr '\n' '|' | cut -c1-500)"
say "  logcat_mp3=$(tr -d '\r' < "$DIR/logcat.txt" | grep -c 'mp3.decoder')"
say "  logcat_audio_err=$(tr -d '\r' < "$DIR/logcat.txt" | grep -iE 'AudioTrack.*error|audiotrack.*fail|write failed|underrun' | head -6 | tr '\n' '|' | cut -c1-400)"

restore
say "== نهاية ${VLABEL} =="
