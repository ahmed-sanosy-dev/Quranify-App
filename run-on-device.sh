#!/usr/bin/env bash
# سكربت التنفيذ على المحاكي. بياخد SURFACE من البيئة ويشغّل كل .maestro/<surface>/*.yaml.
# كل سيناريو بيبدأ من حالة معروفة: وضع طيران مقفول، pm clear، إذن إشعارات ممنوح،
# وتاريخ الجهاز مرجَّع على وقت الـrunner. الفشل ما بيوقفش الباقي.
set +e
SURFACE="${1:-${SURFACE:?لازم SURFACE}}"
EVIDENCE="${EVIDENCE:-artifacts}"
APK_PATH="${APK_PATH:?لازم APK_PATH}"
OUT="$EVIDENCE/$SURFACE"
mkdir -p "$OUT/screens" "$OUT/dumps" "$OUT/logs" "$OUT/videos"
RESULT="$OUT/results.jsonl"
: > "$RESULT"
FAILED=0
TOTAL=0
APP=com.tarteel.app
say() { echo "$*"; }

adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done'
say "sdk=$(adb shell getprop ro.build.version.sdk | tr -d '\r') abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') kvm=$(ls -l /dev/kvm 2>&1)"
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 2; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log")"
# --- التثبيت أولًا (قبل adb root: adb root بيعيد تشغيل adbd وبيقطع التثبيت) ---
APK_FILE="$APK_PATH"
[ -f "$APK_FILE" ] || APK_FILE="$(ls apk/*x86_64*.apk apk/*.apk 2>/dev/null | head -1)"
say "  apk_file=$APK_FILE apk_size=$(stat -c%s "$APK_FILE" 2>/dev/null)"
say "  apk_files=$(ls -l apk/*.apk 2>/dev/null | tr '\n' ' ')"
say "  device_abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') device_abilist=$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
INSTALLED=no
for attempt in 1 2 3; do
  adb wait-for-device
  if adb install -r -g -d "$APK_FILE" > "$OUT/logs/install.log" 2>&1; then INSTALLED=yes; break; fi
  say "  install_attempt_${attempt}=FAILED"
  tail -20 "$OUT/logs/install.log" | sed 's/^/    /'
  sleep 5
done
if [ "$INSTALLED" != "yes" ]; then
  say "install FAILED — مش هكمّل للسيناريوهات"
  say "  adb_devices=$(adb devices -l 2>&1 | tr '\n' ' ')"
  say "  install_log_tail=$(tail -40 "$OUT/logs/install.log" 2>/dev/null | tr '\n' ' ' | cut -c1-1500)"
  say "  apk_unzip=$(unzip -l "$APK_FILE" 2>/dev/null | head -20 | tr '\n' ' ' | cut -c1-800)"
  exit 1
fi
say "  install=OK"
say "  packages=$(adb shell pm list packages 2>/dev/null | grep tarteel | tr -d '\r' | tr '\n' ' ')"
say "  pkg_meta=$(adb shell dumpsys package $APP 2>/dev/null | grep -i -E 'primaryCpuAbi|versionName' | tr -d '\r' | tr '\n' ' ')"
MAIN_ACT="$(adb shell cmd package resolve-activity --brief $APP 2>/dev/null | tail -1 | tr -d '\r')"
say "  main_activity=$MAIN_ACT"
adb shell am start -n "$MAIN_ACT" > /dev/null 2>&1
sleep 6
LAUNCH_FOCUS="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "  launch_focus=$LAUNCH_FOCUS"
say "  launch_pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
if ! echo "$LAUNCH_FOCUS" | grep -q "$APP"; then
  say "launch FAILED — التطبيق مش في المقدمة"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -20 | tr '\n' ' ' | cut -c1-1500)"
  say "  logcat=$(adb logcat -d 2>/dev/null | grep -iE 'tarteel|SIGILL|FATAL|died' | tail -15 | tr '\n' ' ' | cut -c1-1500)"
  exit 1
fi
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 3; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log" 2>/dev/null)"

reset_state() {
  adb shell cmd connectivity airplane-mode disable > /dev/null 2>&1
  adb shell settings put global airplane_mode_on 0 > /dev/null 2>&1
  adb shell pm grant $APP android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
  adb shell "date -u $(date -u +%m%d%H%M%Y.%S)" > /dev/null 2>&1
  adb shell settings put global window_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global transition_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global animator_duration_scale 0 > /dev/null 2>&1
  adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1
  adb shell wm dismiss-keyguard > /dev/null 2>&1
}

# تخطّي الجولة التعريفية بشكل حتمي: shared_preferences بتقرا الملف ده قبل أول إطار.
app_state() {
  say "  pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
  say "  focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -6 | tr '\n' ' ' | cut -c1-400)"
}

dump_ui() { adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1; adb shell "cat /sdcard/ui.xml" 2>/dev/null; }

# تجهيز التطبيق قبل السيناريو: تخطّي الجولة التعريفية بشكل حتمي.
# المحاولة الأولى: كتابة isFirstTime=false في shared_prefs (محتاجة root).
# المحاولة الثانية: ضغط ٤ مرات على منطقة نص الجولة نفسها لو ظاهرة في الشجرة.
prepare_app() {
  local root="no"
  adb shell "id" 2>/dev/null | grep -q "uid=0" && root="yes"
  say "  shell_uid=$(adb shell id 2>/dev/null | tr -d '\r')"
  # ١) فتحة واحدة بس عشان التطبيق ينشئ مجلد بياناته، وبعدين force-stop.
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 12
  adb shell am force-stop $APP > /dev/null 2>&1
  sleep 2

  if [ "$root" = "yes" ]; then
    local uid gid
    uid=$(adb shell "stat -c %u $APP" 2>/dev/null | tr -d '\r'); [ -z "$uid" ] && uid=0
    gid=$(adb shell "stat -c %g $APP" 2>/dev/null | tr -d '\r'); [ -z "$gid" ] && gid=0
    adb shell "mkdir -p $APP/shared_prefs" > /dev/null 2>&1
    # ٢) الكتابة والتطبيق متوقف.
    printf '%s\n' "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" \
      "<map>" '    <boolean name="flutter.isFirstTime" value="false" />' "</map>" \
      | adb shell "cat > $APP/shared_prefs/FlutterSharedPreferences.xml" 2>&1 | head -3
    adb shell "chown $uid:$gid $APP/shared_prefs $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "chmod 771 $APP/shared_prefs; chmod 660 $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "restorecon -R $APP/shared_prefs" > /dev/null 2>&1
    # ٣) التحقق: المحتوى + الملكية والسياق.
    say "  pref_content=$(adb shell "cat $APP/shared_prefs/FlutterSharedPreferences.xml" 2>&1 | tr -d '\r' | tr '\n' ' ')"
    say "  pref_lsZ=$(adb shell "ls -lZ $APP/shared_prefs/FlutterSharedPreferences.xml" 2>&1 | tr -d '\r')"
    if adb shell "cat $APP/shared_prefs/FlutterSharedPreferences.xml" 2>/dev/null | grep -q 'flutter.isFirstTime" value="false"'; then
      say "  tour_pref=seeded (uid=$uid)"
      return 0
    fi
    say "  tour_pref=FAILED (root=$root)"
  else
    say "  tour_pref=skipped (root=$root)"
  fi
  say "  tour_handled_by_flow (السيناريو بيلغيها بلمسات إحداثيات)"
  adb shell am force-stop $APP > /dev/null 2>&1
  sleep 2
}

# فيديو للسطح كله، مقطّع 170 ثانية للملف لأن screenrecord بحد أقصى 3 دقايق.
touch /tmp/keep_recording
( i=0; while [ -f /tmp/keep_recording ]; do i=$((i+1)); adb shell screenrecord --time-limit 170 --bit-rate 2000000 "/sdcard/rec_${SURFACE}_$i.mp4" > "$OUT/logs/screenrecord_$i.log" 2>&1; done ) &
REC_PID=$!

shopt -s nullglob
files=(.maestro/"$SURFACE"/*.yaml)
say "scenarios_found=${#files[@]} في .maestro/$SURFACE"
say "== تجهيز التطبيق مرة واحدة قبل أول سيناريو =="
adb shell pm clear $APP > /dev/null 2>&1
prepare_app
adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
sleep 10
FIRST_DUMP=$(dump_ui)
if echo "$FIRST_DUMP" | grep -q "الإنصات"; then
  say "  home_tab_visible=yes (الجولة مش حاجبة)"
else
  say "  home_tab_visible=no — هنعيد محاولة إزالة الجولة"
  prepare_app
fi
adb shell am force-stop $APP > /dev/null 2>&1
sleep 2

idx=0
for f in "${files[@]}"; do
  idx=$((idx+1))
  name=$(basename "$f" .yaml)
  TOTAL=$((TOTAL+1))
  reset_state
  adb shell am force-stop $APP > /dev/null 2>&1
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 8
  app_state
  HFILE="$OUT/dumps/$(printf '%03d' "$idx")_$name.hierarchy.txt"
  maestro hierarchy > "$HFILE" 2>&1
  say "  --- أول 40 سطر من شجرة Maestro (اللي هيضغط عليها) ---"
  head -40 "$HFILE" | sed 's/^/    /'
  adb exec-out screencap -p > "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null
  say "  pre_screen=$(stat -c%s "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null) بايت"
  start=$(date +%s)
  timeout 900 maestro test "$f" > "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>&1
  rc=$?
  dur=$(( $(date +%s) - start ))
  shot="$OUT/screens/$(printf '%03d' "$idx")_$name.png"
  adb exec-out screencap -p > "$shot" 2>/dev/null
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" > /dev/null 2>&1
  adb shell dumpsys notification --noredact > "$OUT/dumps/$(printf '%03d' "$idx")_$name.notification.txt" 2>&1
  adb shell dumpsys meminfo $APP > "$OUT/dumps/$(printf '%03d' "$idx")_$name.meminfo.txt" 2>&1
  if [ "$rc" -eq 0 ]; then st=pass; else st=fail; FAILED=$((FAILED+1)); fi
  err=$(tail -n 4 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | tr '\n' ' ' | cut -c1-500)
  python3 -c '
import json,sys
idx,name,f,st,dur,shot,err=sys.argv[1:8]
print(json.dumps({"index":int(idx),"scenario":name,"file":f,"status":st,"duration_s":int(dur),"screenshot":shot,"error":err},ensure_ascii=False))
' "$idx" "$name" "$f" "$st" "$dur" "$shot" "$err" >> "$RESULT"
  say "  [$st] $name (${dur}s)"
  if [ "$st" = "fail" ]; then
    say "  --- آخر 30 سطر من لوج Maestro لـ$name ---"
    tail -n 30 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | sed 's/^/    /'
    say "  --- آخر سطر من شجرة الإتاحة ---"
    grep -o 'content-desc="[^"]*"' "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" 2>/dev/null | head -15 | tr '\n' ' '
    say ""
  fi
done

rm -f /tmp/keep_recording
sleep 2
kill "$REC_PID" > /dev/null 2>&1
for v in $(adb shell 'ls /sdcard/rec_*' 2>/dev/null | tr -d '\r'); do
  adb pull "$v" "$OUT/videos/$(basename "$v")" > /dev/null 2>&1
done
adb shell dumpsys notification --noredact > "$OUT/dumps/final.notification.txt" 2>&1
adb shell dumpsys meminfo $APP > "$OUT/dumps/final.meminfo.txt" 2>&1
adb shell dumpsys alarm > "$OUT/dumps/final.alarm.txt" 2>&1
adb exec-out screencap -p > "$OUT/screens/final.png" 2>/dev/null

python3 -c '
import json,sys,os
surface=sys.argv[1]; total=int(sys.argv[2]); failed=int(sys.argv[3]); path=sys.argv[4]; out=sys.argv[5]
rows=[json.loads(l) for l in open(path) if l.strip()]
rep={"surface":surface,"total":total,"failed":failed,"passed":total-failed,
     "generated_at":__import__("datetime").datetime.utcnow().isoformat()+"Z",
     "scenarios":rows}
json.dump(rep,open(out,"w"),ensure_ascii=False,indent=2)
print(json.dumps({k:rep[k] for k in ("surface","total","failed","passed")},ensure_ascii=False))
' "$SURFACE" "$TOTAL" "$FAILED" "$RESULT" "$OUT/report.json"

say "== النتيجة: $SURFACE — $TOTAL سيناريو، $FAILED فشل =="
[ "$FAILED" -eq 0 ] || exit 1
exit 0

#!/usr/bin/env bash
# سكربت التنفيذ على المحاكي. بياخد SURFACE من البيئة ويشغّل كل .maestro/<surface>/*.yaml.
# كل سيناريو بيبدأ من حالة معروفة: وضع طيران مقفول، pm clear، إذن إشعارات ممنوح،
# وتاريخ الجهاز مرجَّع على وقت الـrunner. الفشل ما بيوقفش الباقي.
set +e
SURFACE="${SURFACE:?لازم SURFACE}"
EVIDENCE="${EVIDENCE:-artifacts}"
APK_PATH="${APK_PATH:?لازم APK_PATH}"
OUT="$EVIDENCE/$SURFACE"
mkdir -p "$OUT/screens" "$OUT/dumps" "$OUT/logs" "$OUT/videos"
RESULT="$OUT/results.jsonl"
: > "$RESULT"
FAILED=0
TOTAL=0
APP=com.tarteel.app
say() { echo "$*"; }

adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done'
say "sdk=$(adb shell getprop ro.build.version.sdk | tr -d '\r') abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') kvm=$(ls -l /dev/kvm 2>&1)"
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 2; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log")"
# --- التثبيت أولًا (قبل adb root: adb root بيعيد تشغيل adbd وبيقطع التثبيت) ---
APK_FILE="$APK_PATH"
[ -f "$APK_FILE" ] || APK_FILE="$(ls apk/*x86_64*.apk apk/*.apk 2>/dev/null | head -1)"
say "  apk_file=$APK_FILE apk_size=$(stat -c%s "$APK_FILE" 2>/dev/null)"
say "  apk_files=$(ls -l apk/*.apk 2>/dev/null | tr '\n' ' ')"
say "  device_abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') device_abilist=$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
INSTALLED=no
for attempt in 1 2 3; do
  adb wait-for-device
  if adb install -r -g -d "$APK_FILE" > "$OUT/logs/install.log" 2>&1; then INSTALLED=yes; break; fi
  say "  install_attempt_${attempt}=FAILED"
  tail -20 "$OUT/logs/install.log" | sed 's/^/    /'
  sleep 5
done
if [ "$INSTALLED" != "yes" ]; then
  say "install FAILED — مش هكمّل للسيناريوهات"
  say "  adb_devices=$(adb devices -l 2>&1 | tr '\n' ' ')"
  say "  install_log_tail=$(tail -40 "$OUT/logs/install.log" 2>/dev/null | tr '\n' ' ' | cut -c1-1500)"
  say "  apk_unzip=$(unzip -l "$APK_FILE" 2>/dev/null | head -20 | tr '\n' ' ' | cut -c1-800)"
  exit 1
fi
say "  install=OK"
say "  packages=$(adb shell pm list packages 2>/dev/null | grep tarteel | tr -d '\r' | tr '\n' ' ')"
say "  pkg_meta=$(adb shell dumpsys package $APP 2>/dev/null | grep -i -E 'primaryCpuAbi|versionName' | tr -d '\r' | tr '\n' ' ')"
MAIN_ACT="$(adb shell cmd package resolve-activity --brief $APP 2>/dev/null | tail -1 | tr -d '\r')"
say "  main_activity=$MAIN_ACT"
adb shell am start -n "$MAIN_ACT" > /dev/null 2>&1
sleep 6
LAUNCH_FOCUS="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "  launch_focus=$LAUNCH_FOCUS"
say "  launch_pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
if ! echo "$LAUNCH_FOCUS" | grep -q "$APP"; then
  say "launch FAILED — التطبيق مش في المقدمة"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -20 | tr '\n' ' ' | cut -c1-1500)"
  say "  logcat=$(adb logcat -d 2>/dev/null | grep -iE 'tarteel|SIGILL|FATAL|died' | tail -15 | tr '\n' ' ' | cut -c1-1500)"
  exit 1
fi
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 3; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log" 2>/dev/null)"

reset_state() {
  adb shell cmd connectivity airplane-mode disable > /dev/null 2>&1
  adb shell settings put global airplane_mode_on 0 > /dev/null 2>&1
  adb shell pm grant $APP android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
  adb shell "date -u $(date -u +%m%d%H%M%Y.%S)" > /dev/null 2>&1
  adb shell settings put global window_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global transition_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global animator_duration_scale 0 > /dev/null 2>&1
  adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1
  adb shell wm dismiss-keyguard > /dev/null 2>&1
}

# تخطّي الجولة التعريفية بشكل حتمي: shared_preferences بتقرا الملف ده قبل أول إطار.
app_state() {
  say "  pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
  say "  focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -6 | tr '\n' ' ' | cut -c1-400)"
}

dump_ui() { adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1; adb shell "cat /sdcard/ui.xml" 2>/dev/null; }

# تجهيز التطبيق قبل السيناريو: تخطّي الجولة التعريفية بشكل حتمي.
# المحاولة الأولى: كتابة isFirstTime=false في shared_prefs (محتاجة root).
# المحاولة الثانية: ضغط ٤ مرات على منطقة نص الجولة نفسها لو ظاهرة في الشجرة.
prepare_app() {
  local root="no"
  adb shell "id" 2>/dev/null | grep -q "uid=0" && root="yes"
  say "  shell_uid=$(adb shell id 2>/dev/null | tr -d '\r')"
  # ١) فتحة واحدة بس عشان التطبيق ينشئ مجلد بياناته، وبعدين force-stop.
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 12
  adb shell am force-stop $APP > /dev/null 2>&1
  sleep 2

  if [ "$root" = "yes" ]; then
    local uid gid
    uid=$(adb shell "stat -c %u $APP" 2>/dev/null | tr -d '\r'); [ -z "$uid" ] && uid=0
    gid=$(adb shell "stat -c %g $APP" 2>/dev/null | tr -d '\r'); [ -z "$gid" ] && gid=0
    adb shell "mkdir -p $APP/shared_prefs" > /dev/null 2>&1
    # ٢) الكتابة والتطبيق متوقف.
    printf '%s\n' "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" \
      "<map>" '    <boolean name="flutter.isFirstTime" value="false" />' "</map>" \
      | adb shell "cat > $APP/shared_prefs/FlutterSharedPreferences.xml" 2>&1 | head -3
    adb shell "chown $uid:$gid $APP/shared_prefs $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "chmod 771 $APP/shared_prefs; chmod 660 $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "restorecon -R $APP/shared_prefs" > /dev/null 2>&1
    # ٣) التحقق: المحتوى + الملكية والسياق.
    say "  pref_content=$(adb shell "cat $APP/shared_prefs/FlutterSharedPreferences.xml" 2>&1 | tr -d '\r' | tr '\n' ' ')"
    say "  pref_lsZ=$(adb shell "ls -lZ $APP/shared_prefs/FlutterSharedPreferences.xml" 2>&1 | tr -d '\r')"
    if adb shell "cat $APP/shared_prefs/FlutterSharedPreferences.xml" 2>/dev/null | grep -q 'flutter.isFirstTime" value="false"'; then
      say "  tour_pref=seeded (uid=$uid)"
      return 0
    fi
    say "  tour_pref=FAILED (root=$root)"
  else
    say "  tour_pref=skipped (root=$root)"
  fi
  say "  tour_handled_by_flow (السيناريو بيلغيها بلمسات إحداثيات)"
  adb shell am force-stop $APP > /dev/null 2>&1
  sleep 2
}

# فيديو للسطح كله، مقطّع 170 ثانية للملف لأن screenrecord بحد أقصى 3 دقايق.
touch /tmp/keep_recording
( i=0; while [ -f /tmp/keep_recording ]; do i=$((i+1)); adb shell screenrecord --time-limit 170 --bit-rate 2000000 "/sdcard/rec_${SURFACE}_$i.mp4" > "$OUT/logs/screenrecord_$i.log" 2>&1; done ) &
REC_PID=$!

shopt -s nullglob
files=(.maestro/"$SURFACE"/*.yaml)
say "scenarios_found=${#files[@]} في .maestro/$SURFACE"
say "== تجهيز التطبيق مرة واحدة قبل أول سيناريو =="
adb shell pm clear $APP > /dev/null 2>&1
prepare_app
adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
sleep 10
FIRST_DUMP=$(dump_ui)
if echo "$FIRST_DUMP" | grep -q "الإنصات"; then
  say "  home_tab_visible=yes (الجولة مش حاجبة)"
else
  say "  home_tab_visible=no — هنعيد محاولة إزالة الجولة"
  prepare_app
fi
adb shell am force-stop $APP > /dev/null 2>&1
sleep 2

idx=0
for f in "${files[@]}"; do
  idx=$((idx+1))
  name=$(basename "$f" .yaml)
  TOTAL=$((TOTAL+1))
  reset_state
  adb shell am force-stop $APP > /dev/null 2>&1
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 8
  app_state
  HFILE="$OUT/dumps/$(printf '%03d' "$idx")_$name.hierarchy.txt"
  maestro hierarchy > "$HFILE" 2>&1
  say "  --- أول 40 سطر من شجرة Maestro (اللي هيضغط عليها) ---"
  head -40 "$HFILE" | sed 's/^/    /'
  adb exec-out screencap -p > "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null
  say "  pre_screen=$(stat -c%s "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null) بايت"
  start=$(date +%s)
  timeout 900 maestro test "$f" > "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>&1
  rc=$?
  dur=$(( $(date +%s) - start ))
  shot="$OUT/screens/$(printf '%03d' "$idx")_$name.png"
  adb exec-out screencap -p > "$shot" 2>/dev/null
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" > /dev/null 2>&1
  adb shell dumpsys notification --noredact > "$OUT/dumps/$(printf '%03d' "$idx")_$name.notification.txt" 2>&1
  adb shell dumpsys meminfo $APP > "$OUT/dumps/$(printf '%03d' "$idx")_$name.meminfo.txt" 2>&1
  if [ "$rc" -eq 0 ]; then st=pass; else st=fail; FAILED=$((FAILED+1)); fi
  err=$(tail -n 4 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | tr '\n' ' ' | cut -c1-500)
  python3 -c '
import json,sys
idx,name,f,st,dur,shot,err=sys.argv[1:8]
print(json.dumps({"index":int(idx),"scenario":name,"file":f,"status":st,"duration_s":int(dur),"screenshot":shot,"error":err},ensure_ascii=False))
' "$idx" "$name" "$f" "$st" "$dur" "$shot" "$err" >> "$RESULT"
  say "  [$st] $name (${dur}s)"
  if [ "$st" = "fail" ]; then
    say "  --- آخر 30 سطر من لوج Maestro لـ$name ---"
    tail -n 30 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | sed 's/^/    /'
    say "  --- آخر سطر من شجرة الإتاحة ---"
    grep -o 'content-desc="[^"]*"' "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" 2>/dev/null | head -15 | tr '\n' ' '
    say ""
  fi
done

rm -f /tmp/keep_recording
sleep 2
kill "$REC_PID" > /dev/null 2>&1
for v in $(adb shell 'ls /sdcard/rec_*' 2>/dev/null | tr -d '\r'); do
  adb pull "$v" "$OUT/videos/$(basename "$v")" > /dev/null 2>&1
done
adb shell dumpsys notification --noredact > "$OUT/dumps/final.notification.txt" 2>&1
adb shell dumpsys meminfo $APP > "$OUT/dumps/final.meminfo.txt" 2>&1
adb shell dumpsys alarm > "$OUT/dumps/final.alarm.txt" 2>&1
adb exec-out screencap -p > "$OUT/screens/final.png" 2>/dev/null

python3 -c '
import json,sys,os
surface=sys.argv[1]; total=int(sys.argv[2]); failed=int(sys.argv[3]); path=sys.argv[4]; out=sys.argv[5]
rows=[json.loads(l) for l in open(path) if l.strip()]
rep={"surface":surface,"total":total,"failed":failed,"passed":total-failed,
     "generated_at":__import__("datetime").datetime.utcnow().isoformat()+"Z",
     "scenarios":rows}
json.dump(rep,open(out,"w"),ensure_ascii=False,indent=2)
print(json.dumps({k:rep[k] for k in ("surface","total","failed","passed")},ensure_ascii=False))
' "$SURFACE" "$TOTAL" "$FAILED" "$RESULT" "$OUT/report.json"

say "== النتيجة: $SURFACE — $TOTAL سيناريو، $FAILED فشل =="
[ "$FAILED" -eq 0 ] || exit 1
exit 0

#!/usr/bin/env bash
# سكربت التنفيذ على المحاكي. بياخد SURFACE من البيئة ويشغّل كل .maestro/<surface>/*.yaml.
# كل سيناريو بيبدأ من حالة معروفة: وضع طيران مقفول، pm clear، إذن إشعارات ممنوح،
# وتاريخ الجهاز مرجَّع على وقت الـrunner. الفشل ما بيوقفش الباقي.
set +e
SURFACE="${SURFACE:?لازم SURFACE}"
EVIDENCE="${EVIDENCE:-artifacts}"
APK_PATH="${APK_PATH:?لازم APK_PATH}"
OUT="$EVIDENCE/$SURFACE"
mkdir -p "$OUT/screens" "$OUT/dumps" "$OUT/logs" "$OUT/videos"
RESULT="$OUT/results.jsonl"
: > "$RESULT"
FAILED=0
TOTAL=0
APP=com.tarteel.app
say() { echo "$*"; }

adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done'
say "sdk=$(adb shell getprop ro.build.version.sdk | tr -d '\r') abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') kvm=$(ls -l /dev/kvm 2>&1)"
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 2; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log")"
# --- التثبيت أولًا (قبل adb root: adb root بيعيد تشغيل adbd وبيقطع التثبيت) ---
APK_FILE="$APK_PATH"
[ -f "$APK_FILE" ] || APK_FILE="$(ls apk/*x86_64*.apk apk/*.apk 2>/dev/null | head -1)"
say "  apk_file=$APK_FILE apk_size=$(stat -c%s "$APK_FILE" 2>/dev/null)"
say "  apk_files=$(ls -l apk/*.apk 2>/dev/null | tr '\n' ' ')"
say "  device_abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') device_abilist=$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
INSTALLED=no
for attempt in 1 2 3; do
  adb wait-for-device
  if adb install -r -g -d "$APK_FILE" > "$OUT/logs/install.log" 2>&1; then INSTALLED=yes; break; fi
  say "  install_attempt_${attempt}=FAILED"
  tail -20 "$OUT/logs/install.log" | sed 's/^/    /'
  sleep 5
done
if [ "$INSTALLED" != "yes" ]; then
  say "install FAILED — مش هكمّل للسيناريوهات"
  say "  adb_devices=$(adb devices -l 2>&1 | tr '\n' ' ')"
  say "  install_log_tail=$(tail -40 "$OUT/logs/install.log" 2>/dev/null | tr '\n' ' ' | cut -c1-1500)"
  say "  apk_unzip=$(unzip -l "$APK_FILE" 2>/dev/null | head -20 | tr '\n' ' ' | cut -c1-800)"
  exit 1
fi
say "  install=OK"
say "  packages=$(adb shell pm list packages 2>/dev/null | grep tarteel | tr -d '\r' | tr '\n' ' ')"
say "  pkg_meta=$(adb shell dumpsys package $APP 2>/dev/null | grep -i -E 'primaryCpuAbi|versionName' | tr -d '\r' | tr '\n' ' ')"
MAIN_ACT="$(adb shell cmd package resolve-activity --brief $APP 2>/dev/null | tail -1 | tr -d '\r')"
say "  main_activity=$MAIN_ACT"
adb shell am start -n "$MAIN_ACT" > /dev/null 2>&1
sleep 6
LAUNCH_FOCUS="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "  launch_focus=$LAUNCH_FOCUS"
say "  launch_pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
if ! echo "$LAUNCH_FOCUS" | grep -q "$APP"; then
  say "launch FAILED — التطبيق مش في المقدمة"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -20 | tr '\n' ' ' | cut -c1-1500)"
  say "  logcat=$(adb logcat -d 2>/dev/null | grep -iE 'tarteel|SIGILL|FATAL|died' | tail -15 | tr '\n' ' ' | cut -c1-1500)"
  exit 1
fi
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 3; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log" 2>/dev/null)"

reset_state() {
  adb shell cmd connectivity airplane-mode disable > /dev/null 2>&1
  adb shell settings put global airplane_mode_on 0 > /dev/null 2>&1
  adb shell pm grant $APP android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
  adb shell "date -u $(date -u +%m%d%H%M%Y.%S)" > /dev/null 2>&1
  adb shell settings put global window_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global transition_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global animator_duration_scale 0 > /dev/null 2>&1
  adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1
  adb shell wm dismiss-keyguard > /dev/null 2>&1
}

# تخطّي الجولة التعريفية بشكل حتمي: shared_preferences بتقرا الملف ده قبل أول إطار.
app_state() {
  say "  pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
  say "  focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -6 | tr '\n' ' ' | cut -c1-400)"
}

dump_ui() { adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1; adb shell "cat /sdcard/ui.xml" 2>/dev/null; }

# تجهيز التطبيق قبل السيناريو: تخطّي الجولة التعريفية بشكل حتمي.
# المحاولة الأولى: كتابة isFirstTime=false في shared_prefs (محتاجة root).
# المحاولة الثانية: ضغط ٤ مرات على منطقة نص الجولة نفسها لو ظاهرة في الشجرة.
prepare_app() {
  local root="no"
  adb shell "id" 2>/dev/null | grep -q "uid=0" && root="yes"
  say "  shell_uid=$(adb shell id 2>/dev/null | tr -d '\r')"
  # ١) فتحة واحدة بس عشان التطبيق ينشئ مجلد بياناته، وبعدين force-stop.
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 12
  adb shell am force-stop $APP > /dev/null 2>&1
  sleep 2

  if [ "$root" = "yes" ]; then
    local uid gid
    uid=$(adb shell "stat -c %u $APP" 2>/dev/null | tr -d '\r'); [ -z "$uid" ] && uid=0
    gid=$(adb shell "stat -c %g $APP" 2>/dev/null | tr -d '\r'); [ -z "$gid" ] && gid=0
    adb shell "mkdir -p $APP/shared_prefs" > /dev/null 2>&1
    # ٢) الكتابة والتطبيق متوقف.
    printf '%s\n' "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" \
      "<map>" '    <boolean name="flutter.isFirstTime" value="false" />' "</map>" \
      | adb shell "cat > $APP/shared_prefs/FlutterSharedPreferences.xml" 2>&1 | head -3
    adb shell "chown $uid:$gid $APP/shared_prefs $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "chmod 771 $APP/shared_prefs; chmod 660 $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "restorecon -R $APP/shared_prefs" > /dev/null 2>&1
    # ٣) التحقق: المحتوى + الملكية والسياق.
    say "  pref_content=$(adb shell "cat $APP/shared_prefs/FlutterSharedPreferences.xml" 2>&1 | tr -d '\r' | tr '\n' ' ')"
    say "  pref_lsZ=$(adb shell "ls -lZ $APP/shared_prefs/FlutterSharedPreferences.xml" 2>&1 | tr -d '\r')"
    if adb shell "cat $APP/shared_prefs/FlutterSharedPreferences.xml" 2>/dev/null | grep -q 'flutter.isFirstTime" value="false"'; then
      say "  tour_pref=seeded (uid=$uid)"
      return 0
    fi
    say "  tour_pref=FAILED (root=$root)"
  else
    say "  tour_pref=skipped (root=$root)"
  fi
  say "  tour_handled_by_flow (السيناريو بيلغيها بلمسات إحداثيات)"
  adb shell am force-stop $APP > /dev/null 2>&1
  sleep 2
}

# فيديو للسطح كله، مقطّع 170 ثانية للملف لأن screenrecord بحد أقصى 3 دقايق.
touch /tmp/keep_recording
( i=0; while [ -f /tmp/keep_recording ]; do i=$((i+1)); adb shell screenrecord --time-limit 170 --bit-rate 2000000 "/sdcard/rec_${SURFACE}_$i.mp4" > "$OUT/logs/screenrecord_$i.log" 2>&1; done ) &
REC_PID=$!

shopt -s nullglob
files=(.maestro/"$SURFACE"/*.yaml)
say "scenarios_found=${#files[@]} في .maestro/$SURFACE"
say "== تجهيز التطبيق مرة واحدة قبل أول سيناريو =="
adb shell pm clear $APP > /dev/null 2>&1
prepare_app
adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
sleep 10
FIRST_DUMP=$(dump_ui)
if echo "$FIRST_DUMP" | grep -q "الإنصات"; then
  say "  home_tab_visible=yes (الجولة مش حاجبة)"
else
  say "  home_tab_visible=no — هنعيد محاولة إزالة الجولة"
  prepare_app
fi
adb shell am force-stop $APP > /dev/null 2>&1
sleep 2

idx=0
for f in "${files[@]}"; do
  idx=$((idx+1))
  name=$(basename "$f" .yaml)
  TOTAL=$((TOTAL+1))
  reset_state
  adb shell am force-stop $APP > /dev/null 2>&1
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 8
  app_state
  HFILE="$OUT/dumps/$(printf '%03d' "$idx")_$name.hierarchy.txt"
  maestro hierarchy > "$HFILE" 2>&1
  say "  --- أول 40 سطر من شجرة Maestro (اللي هيضغط عليها) ---"
  head -40 "$HFILE" | sed 's/^/    /'
  adb exec-out screencap -p > "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null
  say "  pre_screen=$(stat -c%s "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null) بايت"
  start=$(date +%s)
  timeout 900 maestro test "$f" > "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>&1
  rc=$?
  dur=$(( $(date +%s) - start ))
  shot="$OUT/screens/$(printf '%03d' "$idx")_$name.png"
  adb exec-out screencap -p > "$shot" 2>/dev/null
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" > /dev/null 2>&1
  adb shell dumpsys notification --noredact > "$OUT/dumps/$(printf '%03d' "$idx")_$name.notification.txt" 2>&1
  adb shell dumpsys meminfo $APP > "$OUT/dumps/$(printf '%03d' "$idx")_$name.meminfo.txt" 2>&1
  if [ "$rc" -eq 0 ]; then st=pass; else st=fail; FAILED=$((FAILED+1)); fi
  err=$(tail -n 4 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | tr '\n' ' ' | cut -c1-500)
  python3 -c '
import json,sys
idx,name,f,st,dur,shot,err=sys.argv[1:8]
print(json.dumps({"index":int(idx),"scenario":name,"file":f,"status":st,"duration_s":int(dur),"screenshot":shot,"error":err},ensure_ascii=False))
' "$idx" "$name" "$f" "$st" "$dur" "$shot" "$err" >> "$RESULT"
  say "  [$st] $name (${dur}s)"
  if [ "$st" = "fail" ]; then
    say "  --- آخر 30 سطر من لوج Maestro لـ$name ---"
    tail -n 30 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | sed 's/^/    /'
    say "  --- آخر سطر من شجرة الإتاحة ---"
    grep -o 'content-desc="[^"]*"' "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" 2>/dev/null | head -15 | tr '\n' ' '
    say ""
  fi
done

rm -f /tmp/keep_recording
sleep 2
kill "$REC_PID" > /dev/null 2>&1
for v in $(adb shell 'ls /sdcard/rec_*' 2>/dev/null | tr -d '\r'); do
  adb pull "$v" "$OUT/videos/$(basename "$v")" > /dev/null 2>&1
done
adb shell dumpsys notification --noredact > "$OUT/dumps/final.notification.txt" 2>&1
adb shell dumpsys meminfo $APP > "$OUT/dumps/final.meminfo.txt" 2>&1
adb shell dumpsys alarm > "$OUT/dumps/final.alarm.txt" 2>&1
adb exec-out screencap -p > "$OUT/screens/final.png" 2>/dev/null

python3 -c '
import json,sys,os
surface=sys.argv[1]; total=int(sys.argv[2]); failed=int(sys.argv[3]); path=sys.argv[4]; out=sys.argv[5]
rows=[json.loads(l) for l in open(path) if l.strip()]
rep={"surface":surface,"total":total,"failed":failed,"passed":total-failed,
     "generated_at":__import__("datetime").datetime.utcnow().isoformat()+"Z",
     "scenarios":rows}
json.dump(rep,open(out,"w"),ensure_ascii=False,indent=2)
print(json.dumps({k:rep[k] for k in ("surface","total","failed","passed")},ensure_ascii=False))
' "$SURFACE" "$TOTAL" "$FAILED" "$RESULT" "$OUT/report.json"

say "== النتيجة: $SURFACE — $TOTAL سيناريو، $FAILED فشل =="
[ "$FAILED" -eq 0 ] || exit 1
exit 0

#!/usr/bin/env bash
# سكربت التنفيذ على المحاكي. بياخد SURFACE من البيئة ويشغّل كل .maestro/<surface>/*.yaml.
# كل سيناريو بيبدأ من حالة معروفة: وضع طيران مقفول، pm clear، إذن إشعارات ممنوح،
# وتاريخ الجهاز مرجَّع على وقت الـrunner. الفشل ما بيوقفش الباقي.
set +e
SURFACE="${SURFACE:?لازم SURFACE}"
EVIDENCE="${EVIDENCE:-artifacts}"
APK_PATH="${APK_PATH:?لازم APK_PATH}"
OUT="$EVIDENCE/$SURFACE"
mkdir -p "$OUT/screens" "$OUT/dumps" "$OUT/logs" "$OUT/videos"
RESULT="$OUT/results.jsonl"
: > "$RESULT"
FAILED=0
TOTAL=0
APP=com.tarteel.app
say() { echo "$*"; }

adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done'
say "sdk=$(adb shell getprop ro.build.version.sdk | tr -d '\r') abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') kvm=$(ls -l /dev/kvm 2>&1)"
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 2; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log")"
# --- التثبيت أولًا (قبل adb root: adb root بيعيد تشغيل adbd وبيقطع التثبيت) ---
APK_FILE="$APK_PATH"
[ -f "$APK_FILE" ] || APK_FILE="$(ls apk/*x86_64*.apk apk/*.apk 2>/dev/null | head -1)"
say "  apk_file=$APK_FILE apk_size=$(stat -c%s "$APK_FILE" 2>/dev/null)"
say "  apk_files=$(ls -l apk/*.apk 2>/dev/null | tr '\n' ' ')"
say "  device_abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') device_abilist=$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
INSTALLED=no
for attempt in 1 2 3; do
  adb wait-for-device
  if adb install -r -g -d "$APK_FILE" > "$OUT/logs/install.log" 2>&1; then INSTALLED=yes; break; fi
  say "  install_attempt_${attempt}=FAILED"
  tail -20 "$OUT/logs/install.log" | sed 's/^/    /'
  sleep 5
done
if [ "$INSTALLED" != "yes" ]; then
  say "install FAILED — مش هكمّل للسيناريوهات"
  say "  adb_devices=$(adb devices -l 2>&1 | tr '\n' ' ')"
  say "  install_log_tail=$(tail -40 "$OUT/logs/install.log" 2>/dev/null | tr '\n' ' ' | cut -c1-1500)"
  say "  apk_unzip=$(unzip -l "$APK_FILE" 2>/dev/null | head -20 | tr '\n' ' ' | cut -c1-800)"
  exit 1
fi
say "  install=OK"
say "  packages=$(adb shell pm list packages 2>/dev/null | grep tarteel | tr -d '\r' | tr '\n' ' ')"
say "  pkg_meta=$(adb shell dumpsys package $APP 2>/dev/null | grep -i -E 'primaryCpuAbi|versionName' | tr -d '\r' | tr '\n' ' ')"
MAIN_ACT="$(adb shell cmd package resolve-activity --brief $APP 2>/dev/null | tail -1 | tr -d '\r')"
say "  main_activity=$MAIN_ACT"
adb shell am start -n "$MAIN_ACT" > /dev/null 2>&1
sleep 6
LAUNCH_FOCUS="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "  launch_focus=$LAUNCH_FOCUS"
say "  launch_pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
if ! echo "$LAUNCH_FOCUS" | grep -q "$APP"; then
  say "launch FAILED — التطبيق مش في المقدمة"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -20 | tr '\n' ' ' | cut -c1-1500)"
  say "  logcat=$(adb logcat -d 2>/dev/null | grep -iE 'tarteel|SIGILL|FATAL|died' | tail -15 | tr '\n' ' ' | cut -c1-1500)"
  exit 1
fi
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 3; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log" 2>/dev/null)"

reset_state() {
  adb shell cmd connectivity airplane-mode disable > /dev/null 2>&1
  adb shell settings put global airplane_mode_on 0 > /dev/null 2>&1
  adb shell pm grant $APP android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
  adb shell "date -u $(date -u +%m%d%H%M%Y.%S)" > /dev/null 2>&1
  adb shell settings put global window_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global transition_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global animator_duration_scale 0 > /dev/null 2>&1
  adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1
  adb shell wm dismiss-keyguard > /dev/null 2>&1
}

# تخطّي الجولة التعريفية بشكل حتمي: shared_preferences بتقرا الملف ده قبل أول إطار.
app_state() {
  say "  pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
  say "  focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -6 | tr '\n' ' ' | cut -c1-400)"
}

dump_ui() { adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1; adb shell "cat /sdcard/ui.xml" 2>/dev/null; }

# تجهيز التطبيق قبل السيناريو: تخطّي الجولة التعريفية بشكل حتمي.
# المحاولة الأولى: كتابة isFirstTime=false في shared_prefs (محتاجة root).
# المحاولة الثانية: ضغط ٤ مرات على منطقة نص الجولة نفسها لو ظاهرة في الشجرة.
prepare_app() {
  local root="no"
  adb shell "id" 2>/dev/null | grep -q "uid=0" && root="yes"
  say "  shell_uid=$(adb shell id 2>/dev/null | tr -d '\r')"
  # ١) فتحة واحدة بس عشان التطبيق ينشئ مجلد بياناته، وبعدين force-stop.
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 12
  adb shell am force-stop $APP > /dev/null 2>&1
  sleep 2

  if [ "$root" = "yes" ]; then
    local uid gid
    uid=$(adb shell "stat -c %u $APP" 2>/dev/null | tr -d '\r'); [ -z "$uid" ] && uid=0
    gid=$(adb shell "stat -c %g $APP" 2>/dev/null | tr -d '\r'); [ -z "$gid" ] && gid=0
    adb shell "mkdir -p $APP/shared_prefs" > /dev/null 2>&1
    # ٢) الكتابة والتطبيق متوقف.
    printf '%s\n' "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" \
      "<map>" '    <boolean name="flutter.isFirstTime" value="false" />' "</map>" \
      | adb shell "cat > $APP/shared_prefs/FlutterSharedPreferences.xml" 2>&1 | head -3
    adb shell "chown $uid:$gid $APP/shared_prefs $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "chmod 771 $APP/shared_prefs; chmod 660 $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "restorecon -R $APP/shared_prefs" > /dev/null 2>&1
    # ٣) التحقق: المحتوى + الملكية والسياق.
    say "  pref_content=$(adb shell "cat $APP/shared_prefs/FlutterSharedPreferences.xml" 2>&1 | tr -d '\r' | tr '\n' ' ')"
    say "  pref_lsZ=$(adb shell "ls -lZ $APP/shared_prefs/FlutterSharedPreferences.xml" 2>&1 | tr -d '\r')"
    if adb shell "cat $APP/shared_prefs/FlutterSharedPreferences.xml" 2>/dev/null | grep -q 'flutter.isFirstTime" value="false"'; then
      say "  tour_pref=seeded (uid=$uid)"
      return 0
    fi
    say "  tour_pref=FAILED (root=$root)"
  else
    say "  tour_pref=skipped (root=$root)"
  fi
  say "  tour_handled_by_flow (السيناريو بيلغيها بلمسات إحداثيات)"
  adb shell am force-stop $APP > /dev/null 2>&1
  sleep 2
}

# فيديو للسطح كله، مقطّع 170 ثانية للملف لأن screenrecord بحد أقصى 3 دقايق.
touch /tmp/keep_recording
( i=0; while [ -f /tmp/keep_recording ]; do i=$((i+1)); adb shell screenrecord --time-limit 170 --bit-rate 2000000 "/sdcard/rec_${SURFACE}_$i.mp4" > "$OUT/logs/screenrecord_$i.log" 2>&1; done ) &
REC_PID=$!

shopt -s nullglob
files=(.maestro/"$SURFACE"/*.yaml)
say "scenarios_found=${#files[@]} في .maestro/$SURFACE"
say "== تجهيز التطبيق مرة واحدة قبل أول سيناريو =="
adb shell pm clear $APP > /dev/null 2>&1
prepare_app
adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
sleep 10
FIRST_DUMP=$(dump_ui)
if echo "$FIRST_DUMP" | grep -q "الإنصات"; then
  say "  home_tab_visible=yes (الجولة مش حاجبة)"
else
  say "  home_tab_visible=no — هنعيد محاولة إزالة الجولة"
  prepare_app
fi
adb shell am force-stop $APP > /dev/null 2>&1
sleep 2

idx=0
for f in "${files[@]}"; do
  idx=$((idx+1))
  name=$(basename "$f" .yaml)
  TOTAL=$((TOTAL+1))
  reset_state
  adb shell am force-stop $APP > /dev/null 2>&1
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 8
  app_state
  HFILE="$OUT/dumps/$(printf '%03d' "$idx")_$name.hierarchy.txt"
  maestro hierarchy > "$HFILE" 2>&1
  say "  --- أول 40 سطر من شجرة Maestro (اللي هيضغط عليها) ---"
  head -40 "$HFILE" | sed 's/^/    /'
  adb exec-out screencap -p > "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null
  say "  pre_screen=$(stat -c%s "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null) بايت"
  start=$(date +%s)
  timeout 900 maestro test "$f" > "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>&1
  rc=$?
  dur=$(( $(date +%s) - start ))
  shot="$OUT/screens/$(printf '%03d' "$idx")_$name.png"
  adb exec-out screencap -p > "$shot" 2>/dev/null
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" > /dev/null 2>&1
  adb shell dumpsys notification --noredact > "$OUT/dumps/$(printf '%03d' "$idx")_$name.notification.txt" 2>&1
  adb shell dumpsys meminfo $APP > "$OUT/dumps/$(printf '%03d' "$idx")_$name.meminfo.txt" 2>&1
  if [ "$rc" -eq 0 ]; then st=pass; else st=fail; FAILED=$((FAILED+1)); fi
  err=$(tail -n 4 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | tr '\n' ' ' | cut -c1-500)
  python3 -c '
import json,sys
idx,name,f,st,dur,shot,err=sys.argv[1:8]
print(json.dumps({"index":int(idx),"scenario":name,"file":f,"status":st,"duration_s":int(dur),"screenshot":shot,"error":err},ensure_ascii=False))
' "$idx" "$name" "$f" "$st" "$dur" "$shot" "$err" >> "$RESULT"
  say "  [$st] $name (${dur}s)"
  if [ "$st" = "fail" ]; then
    say "  --- آخر 30 سطر من لوج Maestro لـ$name ---"
    tail -n 30 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | sed 's/^/    /'
    say "  --- آخر سطر من شجرة الإتاحة ---"
    grep -o 'content-desc="[^"]*"' "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" 2>/dev/null | head -15 | tr '\n' ' '
    say ""
  fi
done

rm -f /tmp/keep_recording
sleep 2
kill "$REC_PID" > /dev/null 2>&1
for v in $(adb shell 'ls /sdcard/rec_*' 2>/dev/null | tr -d '\r'); do
  adb pull "$v" "$OUT/videos/$(basename "$v")" > /dev/null 2>&1
done
adb shell dumpsys notification --noredact > "$OUT/dumps/final.notification.txt" 2>&1
adb shell dumpsys meminfo $APP > "$OUT/dumps/final.meminfo.txt" 2>&1
adb shell dumpsys alarm > "$OUT/dumps/final.alarm.txt" 2>&1
adb exec-out screencap -p > "$OUT/screens/final.png" 2>/dev/null

python3 -c '
import json,sys,os
surface=sys.argv[1]; total=int(sys.argv[2]); failed=int(sys.argv[3]); path=sys.argv[4]; out=sys.argv[5]
rows=[json.loads(l) for l in open(path) if l.strip()]
rep={"surface":surface,"total":total,"failed":failed,"passed":total-failed,
     "generated_at":__import__("datetime").datetime.utcnow().isoformat()+"Z",
     "scenarios":rows}
json.dump(rep,open(out,"w"),ensure_ascii=False,indent=2)
print(json.dumps({k:rep[k] for k in ("surface","total","failed","passed")},ensure_ascii=False))
' "$SURFACE" "$TOTAL" "$FAILED" "$RESULT" "$OUT/report.json"

say "== النتيجة: $SURFACE — $TOTAL سيناريو، $FAILED فشل =="
[ "$FAILED" -eq 0 ] || exit 1
exit 0

#!/usr/bin/env bash
# سكربت التنفيذ على المحاكي. بياخد SURFACE من البيئة ويشغّل كل .maestro/<surface>/*.yaml.
# كل سيناريو بيبدأ من حالة معروفة: وضع طيران مقفول، pm clear، إذن إشعارات ممنوح،
# وتاريخ الجهاز مرجَّع على وقت الـrunner. الفشل ما بيوقفش الباقي.
set +e
SURFACE="${SURFACE:?لازم SURFACE}"
EVIDENCE="${EVIDENCE:-artifacts}"
APK_PATH="${APK_PATH:?لازم APK_PATH}"
OUT="$EVIDENCE/$SURFACE"
mkdir -p "$OUT/screens" "$OUT/dumps" "$OUT/logs" "$OUT/videos"
RESULT="$OUT/results.jsonl"
: > "$RESULT"
FAILED=0
TOTAL=0
APP=com.tarteel.app
say() { echo "$*"; }

adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done'
say "sdk=$(adb shell getprop ro.build.version.sdk | tr -d '\r') abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') kvm=$(ls -l /dev/kvm 2>&1)"
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 2; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log")"
# --- التثبيت أولًا (قبل adb root: adb root بيعيد تشغيل adbd وبيقطع التثبيت) ---
APK_FILE="$APK_PATH"
[ -f "$APK_FILE" ] || APK_FILE="$(ls apk/*x86_64*.apk apk/*.apk 2>/dev/null | head -1)"
say "  apk_file=$APK_FILE apk_size=$(stat -c%s "$APK_FILE" 2>/dev/null)"
say "  apk_files=$(ls -l apk/*.apk 2>/dev/null | tr '\n' ' ')"
say "  device_abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') device_abilist=$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
INSTALLED=no
for attempt in 1 2 3; do
  adb wait-for-device
  if adb install -r -g -d "$APK_FILE" > "$OUT/logs/install.log" 2>&1; then INSTALLED=yes; break; fi
  say "  install_attempt_${attempt}=FAILED"
  tail -20 "$OUT/logs/install.log" | sed 's/^/    /'
  sleep 5
done
if [ "$INSTALLED" != "yes" ]; then
  say "install FAILED — مش هكمّل للسيناريوهات"
  say "  adb_devices=$(adb devices -l 2>&1 | tr '\n' ' ')"
  say "  install_log_tail=$(tail -40 "$OUT/logs/install.log" 2>/dev/null | tr '\n' ' ' | cut -c1-1500)"
  say "  apk_unzip=$(unzip -l "$APK_FILE" 2>/dev/null | head -20 | tr '\n' ' ' | cut -c1-800)"
  exit 1
fi
say "  install=OK"
say "  packages=$(adb shell pm list packages 2>/dev/null | grep tarteel | tr -d '\r' | tr '\n' ' ')"
say "  pkg_meta=$(adb shell dumpsys package $APP 2>/dev/null | grep -i -E 'primaryCpuAbi|versionName' | tr -d '\r' | tr '\n' ' ')"
MAIN_ACT="$(adb shell cmd package resolve-activity --brief $APP 2>/dev/null | tail -1 | tr -d '\r')"
say "  main_activity=$MAIN_ACT"
adb shell am start -n "$MAIN_ACT" > /dev/null 2>&1
sleep 6
LAUNCH_FOCUS="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "  launch_focus=$LAUNCH_FOCUS"
say "  launch_pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
if ! echo "$LAUNCH_FOCUS" | grep -q "$APP"; then
  say "launch FAILED — التطبيق مش في المقدمة"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -20 | tr '\n' ' ' | cut -c1-1500)"
  say "  logcat=$(adb logcat -d 2>/dev/null | grep -iE 'tarteel|SIGILL|FATAL|died' | tail -15 | tr '\n' ' ' | cut -c1-1500)"
  exit 1
fi
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 3; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log" 2>/dev/null)"

reset_state() {
  adb shell cmd connectivity airplane-mode disable > /dev/null 2>&1
  adb shell settings put global airplane_mode_on 0 > /dev/null 2>&1
  adb shell pm grant $APP android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
  adb shell "date -u $(date -u +%m%d%H%M%Y.%S)" > /dev/null 2>&1
  adb shell settings put global window_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global transition_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global animator_duration_scale 0 > /dev/null 2>&1
  adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1
  adb shell wm dismiss-keyguard > /dev/null 2>&1
}

# تخطّي الجولة التعريفية بشكل حتمي: shared_preferences بتقرا الملف ده قبل أول إطار.
app_state() {
  say "  pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
  say "  focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -6 | tr '\n' ' ' | cut -c1-400)"
}

dump_ui() { adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1; adb shell "cat /sdcard/ui.xml" 2>/dev/null; }

# تجهيز التطبيق قبل السيناريو: تخطّي الجولة التعريفية بشكل حتمي.
# المحاولة الأولى: كتابة isFirstTime=false في shared_prefs (محتاجة root).
# المحاولة الثانية: ضغط ٤ مرات على منطقة نص الجولة نفسها لو ظاهرة في الشجرة.
prepare_app() {
  local root="no"
  adb shell "id" 2>/dev/null | grep -q "uid=0" && root="yes"
  say "  shell_uid=$(adb shell id 2>/dev/null | tr -d '\r')"
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 12

  if [ "$root" = "yes" ]; then
    local uid gid
    uid=$(adb shell "stat -c %u $APP" 2>/dev/null | tr -d '\r'); [ -z "$uid" ] && uid=0
    gid=$(adb shell "stat -c %g $APP" 2>/dev/null | tr -d '\r'); [ -z "$gid" ] && gid=0
    adb shell "mkdir -p $APP/shared_prefs" > /dev/null 2>&1
    printf '%s\n' "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" \
      "<map>" '    <boolean name=\"flutter.isFirstTime\" value=\"false\" />' "</map>" \
      | adb shell "cat > $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "chown $uid:$gid $APP/shared_prefs $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "chmod 771 $APP/shared_prefs; chmod 660 $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "restorecon -R $APP/shared_prefs" > /dev/null 2>&1
    if adb shell "cat $APP/shared_prefs/FlutterSharedPreferences.xml" 2>/dev/null | grep -q isFirstTime; then
      say "  tour_pref=seeded (uid=$uid)"
      adb shell am force-stop $APP > /dev/null 2>&1
      sleep 2
      return 0
    fi
    say "  tour_pref=FAILED (root=$root)"
  else
    say "  tour_pref=skipped (root=$root)"
  fi

  say "  tour_handled_by_flow (السيناريو بيلغيها بلمسات إحداثيات)"
  adb shell am force-stop $APP > /dev/null 2>&1
  sleep 2
}

# فيديو للسطح كله، مقطّع 170 ثانية للملف لأن screenrecord بحد أقصى 3 دقايق.
touch /tmp/keep_recording
( i=0; while [ -f /tmp/keep_recording ]; do i=$((i+1)); adb shell screenrecord --time-limit 170 --bit-rate 2000000 "/sdcard/rec_${SURFACE}_$i.mp4" > "$OUT/logs/screenrecord_$i.log" 2>&1; done ) &
REC_PID=$!

shopt -s nullglob
files=(.maestro/"$SURFACE"/*.yaml)
say "scenarios_found=${#files[@]} في .maestro/$SURFACE"
say "== تجهيز التطبيق مرة واحدة قبل أول سيناريو =="
adb shell pm clear $APP > /dev/null 2>&1
prepare_app
adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
sleep 10
FIRST_DUMP=$(dump_ui)
if echo "$FIRST_DUMP" | grep -q "الإنصات"; then
  say "  home_tab_visible=yes (الجولة مش حاجبة)"
else
  say "  home_tab_visible=no — هنعيد محاولة إزالة الجولة"
  prepare_app
fi
adb shell am force-stop $APP > /dev/null 2>&1
sleep 2

idx=0
for f in "${files[@]}"; do
  idx=$((idx+1))
  name=$(basename "$f" .yaml)
  TOTAL=$((TOTAL+1))
  reset_state
  adb shell am force-stop $APP > /dev/null 2>&1
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 8
  app_state
  HFILE="$OUT/dumps/$(printf '%03d' "$idx")_$name.hierarchy.txt"
  maestro hierarchy > "$HFILE" 2>&1
  say "  --- أول 40 سطر من شجرة Maestro (اللي هيضغط عليها) ---"
  head -40 "$HFILE" | sed 's/^/    /'
  adb exec-out screencap -p > "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null
  say "  pre_screen=$(stat -c%s "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null) بايت"
  start=$(date +%s)
  timeout 900 maestro test "$f" > "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>&1
  rc=$?
  dur=$(( $(date +%s) - start ))
  shot="$OUT/screens/$(printf '%03d' "$idx")_$name.png"
  adb exec-out screencap -p > "$shot" 2>/dev/null
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" > /dev/null 2>&1
  adb shell dumpsys notification --noredact > "$OUT/dumps/$(printf '%03d' "$idx")_$name.notification.txt" 2>&1
  adb shell dumpsys meminfo $APP > "$OUT/dumps/$(printf '%03d' "$idx")_$name.meminfo.txt" 2>&1
  if [ "$rc" -eq 0 ]; then st=pass; else st=fail; FAILED=$((FAILED+1)); fi
  err=$(tail -n 4 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | tr '\n' ' ' | cut -c1-500)
  python3 -c '
import json,sys
idx,name,f,st,dur,shot,err=sys.argv[1:8]
print(json.dumps({"index":int(idx),"scenario":name,"file":f,"status":st,"duration_s":int(dur),"screenshot":shot,"error":err},ensure_ascii=False))
' "$idx" "$name" "$f" "$st" "$dur" "$shot" "$err" >> "$RESULT"
  say "  [$st] $name (${dur}s)"
  if [ "$st" = "fail" ]; then
    say "  --- آخر 30 سطر من لوج Maestro لـ$name ---"
    tail -n 30 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | sed 's/^/    /'
    say "  --- آخر سطر من شجرة الإتاحة ---"
    grep -o 'content-desc="[^"]*"' "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" 2>/dev/null | head -15 | tr '\n' ' '
    say ""
  fi
done

rm -f /tmp/keep_recording
sleep 2
kill "$REC_PID" > /dev/null 2>&1
for v in $(adb shell 'ls /sdcard/rec_*' 2>/dev/null | tr -d '\r'); do
  adb pull "$v" "$OUT/videos/$(basename "$v")" > /dev/null 2>&1
done
adb shell dumpsys notification --noredact > "$OUT/dumps/final.notification.txt" 2>&1
adb shell dumpsys meminfo $APP > "$OUT/dumps/final.meminfo.txt" 2>&1
adb shell dumpsys alarm > "$OUT/dumps/final.alarm.txt" 2>&1
adb exec-out screencap -p > "$OUT/screens/final.png" 2>/dev/null

python3 -c '
import json,sys,os
surface=sys.argv[1]; total=int(sys.argv[2]); failed=int(sys.argv[3]); path=sys.argv[4]; out=sys.argv[5]
rows=[json.loads(l) for l in open(path) if l.strip()]
rep={"surface":surface,"total":total,"failed":failed,"passed":total-failed,
     "generated_at":__import__("datetime").datetime.utcnow().isoformat()+"Z",
     "scenarios":rows}
json.dump(rep,open(out,"w"),ensure_ascii=False,indent=2)
print(json.dumps({k:rep[k] for k in ("surface","total","failed","passed")},ensure_ascii=False))
' "$SURFACE" "$TOTAL" "$FAILED" "$RESULT" "$OUT/report.json"

say "== النتيجة: $SURFACE — $TOTAL سيناريو، $FAILED فشل =="
[ "$FAILED" -eq 0 ] || exit 1
exit 0

#!/usr/bin/env bash
# سكربت التنفيذ على المحاكي. بياخد SURFACE من البيئة ويشغّل كل .maestro/<surface>/*.yaml.
# كل سيناريو بيبدأ من حالة معروفة: وضع طيران مقفول، pm clear، إذن إشعارات ممنوح،
# وتاريخ الجهاز مرجَّع على وقت الـrunner. الفشل ما بيوقفش الباقي.
set +e
SURFACE="${SURFACE:?لازم SURFACE}"
EVIDENCE="${EVIDENCE:-artifacts}"
APK_PATH="${APK_PATH:?لازم APK_PATH}"
OUT="$EVIDENCE/$SURFACE"
mkdir -p "$OUT/screens" "$OUT/dumps" "$OUT/logs" "$OUT/videos"
RESULT="$OUT/results.jsonl"
: > "$RESULT"
FAILED=0
TOTAL=0
APP=com.tarteel.app
say() { echo "$*"; }

adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done'
say "sdk=$(adb shell getprop ro.build.version.sdk | tr -d '\r') abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') kvm=$(ls -l /dev/kvm 2>&1)"
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 2; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log")"
# --- التثبيت أولًا (قبل adb root: adb root بيعيد تشغيل adbd وبيقطع التثبيت) ---
APK_FILE="$APK_PATH"
[ -f "$APK_FILE" ] || APK_FILE="$(ls apk/*x86_64*.apk apk/*.apk 2>/dev/null | head -1)"
say "  apk_file=$APK_FILE apk_size=$(stat -c%s "$APK_FILE" 2>/dev/null)"
say "  apk_files=$(ls -l apk/*.apk 2>/dev/null | tr '\n' ' ')"
say "  device_abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') device_abilist=$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
INSTALLED=no
for attempt in 1 2 3; do
  adb wait-for-device
  if adb install -r -g -d "$APK_FILE" > "$OUT/logs/install.log" 2>&1; then INSTALLED=yes; break; fi
  say "  install_attempt_${attempt}=FAILED"
  tail -20 "$OUT/logs/install.log" | sed 's/^/    /'
  sleep 5
done
if [ "$INSTALLED" != "yes" ]; then
  say "install FAILED — مش هكمّل للسيناريوهات"
  say "  adb_devices=$(adb devices -l 2>&1 | tr '\n' ' ')"
  say "  install_log_tail=$(tail -40 "$OUT/logs/install.log" 2>/dev/null | tr '\n' ' ' | cut -c1-1500)"
  say "  apk_unzip=$(unzip -l "$APK_FILE" 2>/dev/null | head -20 | tr '\n' ' ' | cut -c1-800)"
  exit 1
fi
say "  install=OK"
say "  packages=$(adb shell pm list packages 2>/dev/null | grep tarteel | tr -d '\r' | tr '\n' ' ')"
say "  pkg_meta=$(adb shell dumpsys package $APP 2>/dev/null | grep -i -E 'primaryCpuAbi|versionName' | tr -d '\r' | tr '\n' ' ')"
MAIN_ACT="$(adb shell cmd package resolve-activity --brief $APP 2>/dev/null | tail -1 | tr -d '\r')"
say "  main_activity=$MAIN_ACT"
adb shell am start -n "$MAIN_ACT" > /dev/null 2>&1
sleep 6
LAUNCH_FOCUS="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "  launch_focus=$LAUNCH_FOCUS"
say "  launch_pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
if ! echo "$LAUNCH_FOCUS" | grep -q "$APP"; then
  say "launch FAILED — التطبيق مش في المقدمة"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -20 | tr '\n' ' ' | cut -c1-1500)"
  say "  logcat=$(adb logcat -d 2>/dev/null | grep -iE 'tarteel|SIGILL|FATAL|died' | tail -15 | tr '\n' ' ' | cut -c1-1500)"
  exit 1
fi
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 3; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log" 2>/dev/null)"

reset_state() {
  adb shell cmd connectivity airplane-mode disable > /dev/null 2>&1
  adb shell settings put global airplane_mode_on 0 > /dev/null 2>&1
  adb shell pm grant $APP android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
  adb shell "date -u $(date -u +%m%d%H%M%Y.%S)" > /dev/null 2>&1
  adb shell settings put global window_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global transition_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global animator_duration_scale 0 > /dev/null 2>&1
  adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1
  adb shell wm dismiss-keyguard > /dev/null 2>&1
}

# تخطّي الجولة التعريفية بشكل حتمي: shared_preferences بتقرا الملف ده قبل أول إطار.
app_state() {
  say "  pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
  say "  focus=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -6 | tr '\n' ' ' | cut -c1-400)"
}

dump_ui() { adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1; adb shell "cat /sdcard/ui.xml" 2>/dev/null; }

# تجهيز التطبيق قبل السيناريو: تخطّي الجولة التعريفية بشكل حتمي.
# المحاولة الأولى: كتابة isFirstTime=false في shared_prefs (محتاجة root).
# المحاولة الثانية: ضغط ٤ مرات على منطقة نص الجولة نفسها لو ظاهرة في الشجرة.
prepare_app() {
  local root="no"
  adb shell "id" 2>/dev/null | grep -q "uid=0" && root="yes"
  say "  shell_uid=$(adb shell id 2>/dev/null | tr -d '\r')"
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 12

  if [ "$root" = "yes" ]; then
    local uid gid
    uid=$(adb shell "stat -c %u $APP" 2>/dev/null | tr -d '\r'); [ -z "$uid" ] && uid=0
    gid=$(adb shell "stat -c %g $APP" 2>/dev/null | tr -d '\r'); [ -z "$gid" ] && gid=0
    adb shell "mkdir -p $APP/shared_prefs" > /dev/null 2>&1
    printf '%s\n' "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" \
      "<map>" '    <boolean name=\"flutter.isFirstTime\" value=\"false\" />' "</map>" \
      | adb shell "cat > $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "chown $uid:$gid $APP/shared_prefs $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "chmod 771 $APP/shared_prefs; chmod 660 $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "restorecon -R $APP/shared_prefs" > /dev/null 2>&1
    if adb shell "cat $APP/shared_prefs/FlutterSharedPreferences.xml" 2>/dev/null | grep -q isFirstTime; then
      say "  tour_pref=seeded (uid=$uid)"
      adb shell am force-stop $APP > /dev/null 2>&1
      sleep 2
      return 0
    fi
    say "  tour_pref=FAILED (root=$root)"
  else
    say "  tour_pref=skipped (root=$root)"
  fi

  # بديل: الجولة بتتقدم بأي لمسة على الغلاف. بنلمس منطقة نصها (تحت) ٤ مرات.
  local before after
  before=$(dump_ui | grep -c "اضغط للاستماع" || true)
  if [ "${before:-0}" -gt 0 ]; then
    for i in 1 2 3 4; do
      adb shell input tap 540 1180 > /dev/null 2>&1
      sleep 2
    done
    after=$(dump_ui | grep -c "اضغط للاستماع" || true)
    say "  tour_dismissed_by_tap=yes (before=$before after=${after:-0})"
  else
    say "  tour_not_in_tree (before=0)"
  fi
  adb shell am force-stop $APP > /dev/null 2>&1
  sleep 2
}

# فيديو للسطح كله، مقطّع 170 ثانية للملف لأن screenrecord بحد أقصى 3 دقايق.
touch /tmp/keep_recording
( i=0; while [ -f /tmp/keep_recording ]; do i=$((i+1)); adb shell screenrecord --time-limit 170 --bit-rate 2000000 "/sdcard/rec_${SURFACE}_$i.mp4" > "$OUT/logs/screenrecord_$i.log" 2>&1; done ) &
REC_PID=$!

shopt -s nullglob
files=(.maestro/"$SURFACE"/*.yaml)
say "scenarios_found=${#files[@]} في .maestro/$SURFACE"
say "== تجهيز التطبيق مرة واحدة قبل أول سيناريو =="
adb shell pm clear $APP > /dev/null 2>&1
prepare_app
adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
sleep 10
FIRST_DUMP=$(dump_ui)
if echo "$FIRST_DUMP" | grep -q "الإنصات"; then
  say "  home_tab_visible=yes (الجولة مش حاجبة)"
else
  say "  home_tab_visible=no — هنعيد محاولة إزالة الجولة"
  prepare_app
fi
adb shell am force-stop $APP > /dev/null 2>&1
sleep 2

idx=0
for f in "${files[@]}"; do
  idx=$((idx+1))
  name=$(basename "$f" .yaml)
  TOTAL=$((TOTAL+1))
  reset_state
  adb shell am force-stop $APP > /dev/null 2>&1
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 8
  app_state
  adb exec-out screencap -p > "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null
  say "  pre_screen=$(stat -c%s "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null) بايت"
  start=$(date +%s)
  timeout 900 maestro test "$f" > "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>&1
  rc=$?
  dur=$(( $(date +%s) - start ))
  shot="$OUT/screens/$(printf '%03d' "$idx")_$name.png"
  adb exec-out screencap -p > "$shot" 2>/dev/null
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" > /dev/null 2>&1
  adb shell dumpsys notification --noredact > "$OUT/dumps/$(printf '%03d' "$idx")_$name.notification.txt" 2>&1
  adb shell dumpsys meminfo $APP > "$OUT/dumps/$(printf '%03d' "$idx")_$name.meminfo.txt" 2>&1
  if [ "$rc" -eq 0 ]; then st=pass; else st=fail; FAILED=$((FAILED+1)); fi
  err=$(tail -n 4 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | tr '\n' ' ' | cut -c1-500)
  python3 -c '
import json,sys
idx,name,f,st,dur,shot,err=sys.argv[1:8]
print(json.dumps({"index":int(idx),"scenario":name,"file":f,"status":st,"duration_s":int(dur),"screenshot":shot,"error":err},ensure_ascii=False))
' "$idx" "$name" "$f" "$st" "$dur" "$shot" "$err" >> "$RESULT"
  say "  [$st] $name (${dur}s)"
  if [ "$st" = "fail" ]; then
    say "  --- آخر 30 سطر من لوج Maestro لـ$name ---"
    tail -n 30 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | sed 's/^/    /'
    say "  --- آخر سطر من شجرة الإتاحة ---"
    grep -o 'content-desc="[^"]*"' "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" 2>/dev/null | head -15 | tr '\n' ' '
    say ""
  fi
done

rm -f /tmp/keep_recording
sleep 2
kill "$REC_PID" > /dev/null 2>&1
for v in $(adb shell 'ls /sdcard/rec_*' 2>/dev/null | tr -d '\r'); do
  adb pull "$v" "$OUT/videos/$(basename "$v")" > /dev/null 2>&1
done
adb shell dumpsys notification --noredact > "$OUT/dumps/final.notification.txt" 2>&1
adb shell dumpsys meminfo $APP > "$OUT/dumps/final.meminfo.txt" 2>&1
adb shell dumpsys alarm > "$OUT/dumps/final.alarm.txt" 2>&1
adb exec-out screencap -p > "$OUT/screens/final.png" 2>/dev/null

python3 -c '
import json,sys,os
surface=sys.argv[1]; total=int(sys.argv[2]); failed=int(sys.argv[3]); path=sys.argv[4]; out=sys.argv[5]
rows=[json.loads(l) for l in open(path) if l.strip()]
rep={"surface":surface,"total":total,"failed":failed,"passed":total-failed,
     "generated_at":__import__("datetime").datetime.utcnow().isoformat()+"Z",
     "scenarios":rows}
json.dump(rep,open(out,"w"),ensure_ascii=False,indent=2)
print(json.dumps({k:rep[k] for k in ("surface","total","failed","passed")},ensure_ascii=False))
' "$SURFACE" "$TOTAL" "$FAILED" "$RESULT" "$OUT/report.json"

say "== النتيجة: $SURFACE — $TOTAL سيناريو، $FAILED فشل =="
[ "$FAILED" -eq 0 ] || exit 1
exit 0

#!/usr/bin/env bash
# سكربت التنفيذ على المحاكي. بياخد SURFACE من البيئة ويشغّل كل .maestro/<surface>/*.yaml.
# كل سيناريو بيبدأ من حالة معروفة: وضع طيران مقفول، pm clear، إذن إشعارات ممنوح،
# وتاريخ الجهاز مرجَّع على وقت الـrunner. الفشل ما بيوقفش الباقي.
set +e
SURFACE="${SURFACE:?لازم SURFACE}"
EVIDENCE="${EVIDENCE:-artifacts}"
APK_PATH="${APK_PATH:?لازم APK_PATH}"
OUT="$EVIDENCE/$SURFACE"
mkdir -p "$OUT/screens" "$OUT/dumps" "$OUT/logs" "$OUT/videos"
RESULT="$OUT/results.jsonl"
: > "$RESULT"
FAILED=0
TOTAL=0
APP=com.tarteel.app
say() { echo "$*"; }

adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done'
say "sdk=$(adb shell getprop ro.build.version.sdk | tr -d '\r') abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') kvm=$(ls -l /dev/kvm 2>&1)"
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 2; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log")"
# --- التثبيت أولًا (قبل adb root: adb root بيعيد تشغيل adbd وبيقطع التثبيت) ---
APK_FILE="$APK_PATH"
[ -f "$APK_FILE" ] || APK_FILE="$(ls apk/*x86_64*.apk apk/*.apk 2>/dev/null | head -1)"
say "  apk_file=$APK_FILE apk_size=$(stat -c%s "$APK_FILE" 2>/dev/null)"
say "  apk_files=$(ls -l apk/*.apk 2>/dev/null | tr '\n' ' ')"
say "  device_abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') device_abilist=$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
INSTALLED=no
for attempt in 1 2 3; do
  adb wait-for-device
  if adb install -r -g -d "$APK_FILE" > "$OUT/logs/install.log" 2>&1; then INSTALLED=yes; break; fi
  say "  install_attempt_${attempt}=FAILED"
  tail -20 "$OUT/logs/install.log" | sed 's/^/    /'
  sleep 5
done
if [ "$INSTALLED" != "yes" ]; then
  say "install FAILED — مش هكمّل للسيناريوهات"
  say "  adb_devices=$(adb devices -l 2>&1 | tr '\n' ' ')"
  say "  install_log_tail=$(tail -40 "$OUT/logs/install.log" 2>/dev/null | tr '\n' ' ' | cut -c1-1500)"
  say "  apk_unzip=$(unzip -l "$APK_FILE" 2>/dev/null | head -20 | tr '\n' ' ' | cut -c1-800)"
  exit 1
fi
say "  install=OK"
say "  packages=$(adb shell pm list packages 2>/dev/null | grep tarteel | tr -d '\r' | tr '\n' ' ')"
say "  pkg_meta=$(adb shell dumpsys package $APP 2>/dev/null | grep -i -E 'primaryCpuAbi|versionName' | tr -d '\r' | tr '\n' ' ')"
MAIN_ACT="$(adb shell cmd package resolve-activity --brief $APP 2>/dev/null | tail -1 | tr -d '\r')"
say "  main_activity=$MAIN_ACT"
adb shell am start -n "$MAIN_ACT" > /dev/null 2>&1
sleep 6
LAUNCH_FOCUS="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "  launch_focus=$LAUNCH_FOCUS"
say "  launch_pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
if ! echo "$LAUNCH_FOCUS" | grep -q "$APP"; then
  say "launch FAILED — التطبيق مش في المقدمة"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -20 | tr '\n' ' ' | cut -c1-1500)"
  say "  logcat=$(adb logcat -d 2>/dev/null | grep -iE 'tarteel|SIGILL|FATAL|died' | tail -15 | tr '\n' ' ' | cut -c1-1500)"
  exit 1
fi
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 3; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log" 2>/dev/null)"

reset_state() {
  adb shell cmd connectivity airplane-mode disable > /dev/null 2>&1
  adb shell settings put global airplane_mode_on 0 > /dev/null 2>&1
  adb shell pm clear $APP > /dev/null 2>&1
  adb shell pm grant $APP android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
  adb shell "date -u $(date -u +%m%d%H%M%Y.%S)" > /dev/null 2>&1
  adb shell settings put global window_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global transition_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global animator_duration_scale 0 > /dev/null 2>&1
  adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1
  adb shell wm dismiss-keyguard > /dev/null 2>&1
}

# تخطّي الجولة التعريفية بشكل حتمي: shared_preferences بتقرا الملف ده قبل أول إطار.
dump_ui() { adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1; adb shell "cat /sdcard/ui.xml" 2>/dev/null; }

# تجهيز التطبيق قبل السيناريو: تخطّي الجولة التعريفية بشكل حتمي.
# المحاولة الأولى: كتابة isFirstTime=false في shared_prefs (محتاجة root).
# المحاولة الثانية: ضغط ٤ مرات على منطقة نص الجولة نفسها لو ظاهرة في الشجرة.
prepare_app() {
  local root="no"
  adb shell "id" 2>/dev/null | grep -q "uid=0" && root="yes"
  say "  shell_uid=$(adb shell id 2>/dev/null | tr -d '\r')"
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 12

  if [ "$root" = "yes" ]; then
    local uid gid
    uid=$(adb shell "stat -c %u $APP" 2>/dev/null | tr -d '\r'); [ -z "$uid" ] && uid=0
    gid=$(adb shell "stat -c %g $APP" 2>/dev/null | tr -d '\r'); [ -z "$gid" ] && gid=0
    adb shell "mkdir -p $APP/shared_prefs" > /dev/null 2>&1
    printf '%s\n' "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" \
      "<map>" '    <boolean name=\"flutter.isFirstTime\" value=\"false\" />' "</map>" \
      | adb shell "cat > $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "chown $uid:$gid $APP/shared_prefs $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "chmod 771 $APP/shared_prefs; chmod 660 $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
    adb shell "restorecon -R $APP/shared_prefs" > /dev/null 2>&1
    if adb shell "cat $APP/shared_prefs/FlutterSharedPreferences.xml" 2>/dev/null | grep -q isFirstTime; then
      say "  tour_pref=seeded (uid=$uid)"
      adb shell am force-stop $APP > /dev/null 2>&1
      sleep 2
      return 0
    fi
    say "  tour_pref=FAILED (root=$root)"
  else
    say "  tour_pref=skipped (root=$root)"
  fi

  # بديل: الجولة بتتقدم بأي لمسة على الغلاف. بنلمس منطقة نصها (تحت) ٤ مرات.
  local before after
  before=$(dump_ui | grep -c "اضغط للاستماع" || true)
  if [ "${before:-0}" -gt 0 ]; then
    for i in 1 2 3 4; do
      adb shell input tap 540 1180 > /dev/null 2>&1
      sleep 2
    done
    after=$(dump_ui | grep -c "اضغط للاستماع" || true)
    say "  tour_dismissed_by_tap=yes (before=$before after=${after:-0})"
  else
    say "  tour_not_in_tree (before=0)"
  fi
  adb shell am force-stop $APP > /dev/null 2>&1
  sleep 2
}

# فيديو للسطح كله، مقطّع 170 ثانية للملف لأن screenrecord بحد أقصى 3 دقايق.
touch /tmp/keep_recording
( i=0; while [ -f /tmp/keep_recording ]; do i=$((i+1)); adb shell screenrecord --time-limit 170 --bit-rate 2000000 "/sdcard/rec_${SURFACE}_$i.mp4" > "$OUT/logs/screenrecord_$i.log" 2>&1; done ) &
REC_PID=$!

shopt -s nullglob
files=(.maestro/"$SURFACE"/*.yaml)
say "scenarios_found=${#files[@]} في .maestro/$SURFACE"
idx=0
for f in "${files[@]}"; do
  idx=$((idx+1))
  name=$(basename "$f" .yaml)
  TOTAL=$((TOTAL+1))
  reset_state
  prepare_app
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 8
  adb exec-out screencap -p > "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null
  say "  pre_screen=$(stat -c%s "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null) بايت"
  start=$(date +%s)
  timeout 900 maestro test "$f" > "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>&1
  rc=$?
  dur=$(( $(date +%s) - start ))
  shot="$OUT/screens/$(printf '%03d' "$idx")_$name.png"
  adb exec-out screencap -p > "$shot" 2>/dev/null
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" > /dev/null 2>&1
  adb shell dumpsys notification --noredact > "$OUT/dumps/$(printf '%03d' "$idx")_$name.notification.txt" 2>&1
  adb shell dumpsys meminfo $APP > "$OUT/dumps/$(printf '%03d' "$idx")_$name.meminfo.txt" 2>&1
  if [ "$rc" -eq 0 ]; then st=pass; else st=fail; FAILED=$((FAILED+1)); fi
  err=$(tail -n 4 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | tr '\n' ' ' | cut -c1-500)
  python3 -c '
import json,sys
idx,name,f,st,dur,shot,err=sys.argv[1:8]
print(json.dumps({"index":int(idx),"scenario":name,"file":f,"status":st,"duration_s":int(dur),"screenshot":shot,"error":err},ensure_ascii=False))
' "$idx" "$name" "$f" "$st" "$dur" "$shot" "$err" >> "$RESULT"
  say "  [$st] $name (${dur}s)"
  if [ "$st" = "fail" ]; then
    say "  --- آخر 30 سطر من لوج Maestro لـ$name ---"
    tail -n 30 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | sed 's/^/    /'
    say "  --- آخر سطر من شجرة الإتاحة ---"
    grep -o 'content-desc="[^"]*"' "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" 2>/dev/null | head -15 | tr '\n' ' '
    say ""
  fi
done

rm -f /tmp/keep_recording
sleep 2
kill "$REC_PID" > /dev/null 2>&1
for v in $(adb shell 'ls /sdcard/rec_*' 2>/dev/null | tr -d '\r'); do
  adb pull "$v" "$OUT/videos/$(basename "$v")" > /dev/null 2>&1
done
adb shell dumpsys notification --noredact > "$OUT/dumps/final.notification.txt" 2>&1
adb shell dumpsys meminfo $APP > "$OUT/dumps/final.meminfo.txt" 2>&1
adb shell dumpsys alarm > "$OUT/dumps/final.alarm.txt" 2>&1
adb exec-out screencap -p > "$OUT/screens/final.png" 2>/dev/null

python3 -c '
import json,sys,os
surface=sys.argv[1]; total=int(sys.argv[2]); failed=int(sys.argv[3]); path=sys.argv[4]; out=sys.argv[5]
rows=[json.loads(l) for l in open(path) if l.strip()]
rep={"surface":surface,"total":total,"failed":failed,"passed":total-failed,
     "generated_at":__import__("datetime").datetime.utcnow().isoformat()+"Z",
     "scenarios":rows}
json.dump(rep,open(out,"w"),ensure_ascii=False,indent=2)
print(json.dumps({k:rep[k] for k in ("surface","total","failed","passed")},ensure_ascii=False))
' "$SURFACE" "$TOTAL" "$FAILED" "$RESULT" "$OUT/report.json"

say "== النتيجة: $SURFACE — $TOTAL سيناريو، $FAILED فشل =="
[ "$FAILED" -eq 0 ] || exit 1
exit 0

#!/usr/bin/env bash
# سكربت التنفيذ على المحاكي. بياخد SURFACE من البيئة ويشغّل كل .maestro/<surface>/*.yaml.
# كل سيناريو بيبدأ من حالة معروفة: وضع طيران مقفول، pm clear، إذن إشعارات ممنوح،
# وتاريخ الجهاز مرجَّع على وقت الـrunner. الفشل ما بيوقفش الباقي.
set +e
SURFACE="${SURFACE:?لازم SURFACE}"
EVIDENCE="${EVIDENCE:-artifacts}"
APK_PATH="${APK_PATH:?لازم APK_PATH}"
OUT="$EVIDENCE/$SURFACE"
mkdir -p "$OUT/screens" "$OUT/dumps" "$OUT/logs" "$OUT/videos"
RESULT="$OUT/results.jsonl"
: > "$RESULT"
FAILED=0
TOTAL=0
APP=com.tarteel.app
say() { echo "$*"; }

adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done'
say "sdk=$(adb shell getprop ro.build.version.sdk | tr -d '\r') abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') kvm=$(ls -l /dev/kvm 2>&1)"
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 2; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log")"
# --- التثبيت أولًا (قبل adb root: adb root بيعيد تشغيل adbd وبيقطع التثبيت) ---
APK_FILE="$APK_PATH"
[ -f "$APK_FILE" ] || APK_FILE="$(ls apk/*x86_64*.apk apk/*.apk 2>/dev/null | head -1)"
say "  apk_file=$APK_FILE apk_size=$(stat -c%s "$APK_FILE" 2>/dev/null)"
say "  apk_files=$(ls -l apk/*.apk 2>/dev/null | tr '\n' ' ')"
say "  device_abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') device_abilist=$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
INSTALLED=no
for attempt in 1 2 3; do
  adb wait-for-device
  if adb install -r -g -d "$APK_FILE" > "$OUT/logs/install.log" 2>&1; then INSTALLED=yes; break; fi
  say "  install_attempt_${attempt}=FAILED"
  tail -20 "$OUT/logs/install.log" | sed 's/^/    /'
  sleep 5
done
if [ "$INSTALLED" != "yes" ]; then
  say "install FAILED — مش هكمّل للسيناريوهات"
  say "  adb_devices=$(adb devices -l 2>&1 | tr '\n' ' ')"
  say "  install_log_tail=$(tail -40 "$OUT/logs/install.log" 2>/dev/null | tr '\n' ' ' | cut -c1-1500)"
  say "  apk_unzip=$(unzip -l "$APK_FILE" 2>/dev/null | head -20 | tr '\n' ' ' | cut -c1-800)"
  exit 1
fi
say "  install=OK"
say "  packages=$(adb shell pm list packages 2>/dev/null | grep tarteel | tr -d '\r' | tr '\n' ' ')"
say "  pkg_meta=$(adb shell dumpsys package $APP 2>/dev/null | grep -i -E 'primaryCpuAbi|versionName' | tr -d '\r' | tr '\n' ' ')"
MAIN_ACT="$(adb shell cmd package resolve-activity --brief $APP 2>/dev/null | tail -1 | tr -d '\r')"
say "  main_activity=$MAIN_ACT"
adb shell am start -n "$MAIN_ACT" > /dev/null 2>&1
sleep 6
LAUNCH_FOCUS="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "  launch_focus=$LAUNCH_FOCUS"
say "  launch_pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
if ! echo "$LAUNCH_FOCUS" | grep -q "$APP"; then
  say "launch FAILED — التطبيق مش في المقدمة"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -20 | tr '\n' ' ' | cut -c1-1500)"
  say "  logcat=$(adb logcat -d 2>/dev/null | grep -iE 'tarteel|SIGILL|FATAL|died' | tail -15 | tr '\n' ' ' | cut -c1-1500)"
  exit 1
fi
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 3; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log" 2>/dev/null)"

reset_state() {
  adb shell cmd connectivity airplane-mode disable > /dev/null 2>&1
  adb shell settings put global airplane_mode_on 0 > /dev/null 2>&1
  adb shell pm clear $APP > /dev/null 2>&1
  adb shell pm grant $APP android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
  adb shell "date -u $(date -u +%m%d%H%M%Y.%S)" > /dev/null 2>&1
  adb shell settings put global window_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global transition_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global animator_duration_scale 0 > /dev/null 2>&1
  adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1
  adb shell wm dismiss-keyguard > /dev/null 2>&1
}

# تخطّي الجولة التعريفية بشكل حتمي: shared_preferences بتقرا الملف ده قبل أول إطار.
seed_tour_pref() {
  # التطبيق لازم ينشئ مجلد بياناته الأول (pm clear بيمسحه)، وبعدها نكتب
  # isFirstTime=false بملكية التطبيق نفسه قبل أي تشغيل للسيناريو.
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 12
  adb shell am force-stop $APP > /dev/null 2>&1
  local uid gid
  uid=$(adb shell "stat -c %u $APP" 2>/dev/null | tr -d '\r')
  gid=$(adb shell "stat -c %g $APP" 2>/dev/null | tr -d '\r')
  [ -z "$uid" ] && uid=0
  [ -z "$gid" ] && gid=0
  adb shell "mkdir -p $APP/shared_prefs" > /dev/null 2>&1
  printf '%s\n' "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" \
    "<map>" '    <boolean name="flutter.isFirstTime" value="false" />' "</map>" \
    | adb shell "cat > $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
  adb shell "chown $uid:$gid $APP/shared_prefs $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
  adb shell "chmod 771 $APP/shared_prefs; chmod 660 $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
  adb shell "restorecon -R $APP/shared_prefs" > /dev/null 2>&1
  if adb shell "cat $APP/shared_prefs/FlutterSharedPreferences.xml" 2>/dev/null | grep -q isFirstTime; then
    say "  tour_pref=seeded (uid=$uid)"
  else
    say "  tour_pref=FAILED"
  fi
}

# فيديو للسطح كله، مقطّع 170 ثانية للملف لأن screenrecord بحد أقصى 3 دقايق.
touch /tmp/keep_recording
( i=0; while [ -f /tmp/keep_recording ]; do i=$((i+1)); adb shell screenrecord --time-limit 170 --bit-rate 2000000 "/sdcard/rec_${SURFACE}_$i.mp4" > "$OUT/logs/screenrecord_$i.log" 2>&1; done ) &
REC_PID=$!

shopt -s nullglob
files=(.maestro/"$SURFACE"/*.yaml)
say "scenarios_found=${#files[@]} في .maestro/$SURFACE"
idx=0
for f in "${files[@]}"; do
  idx=$((idx+1))
  name=$(basename "$f" .yaml)
  TOTAL=$((TOTAL+1))
  reset_state
  seed_tour_pref
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 8
  adb exec-out screencap -p > "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null
  say "  pre_screen=$(stat -c%s "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null) بايت"
  start=$(date +%s)
  timeout 900 maestro test "$f" > "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>&1
  rc=$?
  dur=$(( $(date +%s) - start ))
  shot="$OUT/screens/$(printf '%03d' "$idx")_$name.png"
  adb exec-out screencap -p > "$shot" 2>/dev/null
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" > /dev/null 2>&1
  adb shell dumpsys notification --noredact > "$OUT/dumps/$(printf '%03d' "$idx")_$name.notification.txt" 2>&1
  adb shell dumpsys meminfo $APP > "$OUT/dumps/$(printf '%03d' "$idx")_$name.meminfo.txt" 2>&1
  if [ "$rc" -eq 0 ]; then st=pass; else st=fail; FAILED=$((FAILED+1)); fi
  err=$(tail -n 4 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | tr '\n' ' ' | cut -c1-500)
  python3 -c '
import json,sys
idx,name,f,st,dur,shot,err=sys.argv[1:8]
print(json.dumps({"index":int(idx),"scenario":name,"file":f,"status":st,"duration_s":int(dur),"screenshot":shot,"error":err},ensure_ascii=False))
' "$idx" "$name" "$f" "$st" "$dur" "$shot" "$err" >> "$RESULT"
  say "  [$st] $name (${dur}s)"
  if [ "$st" = "fail" ]; then
    say "  --- آخر 30 سطر من لوج Maestro لـ$name ---"
    tail -n 30 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | sed 's/^/    /'
    say "  --- آخر سطر من شجرة الإتاحة ---"
    grep -o 'text="[^"]*"' "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" 2>/dev/null | head -12 | tr '\n' ' '
    say ""
  fi
done

rm -f /tmp/keep_recording
sleep 2
kill "$REC_PID" > /dev/null 2>&1
for v in $(adb shell 'ls /sdcard/rec_*' 2>/dev/null | tr -d '\r'); do
  adb pull "$v" "$OUT/videos/$(basename "$v")" > /dev/null 2>&1
done
adb shell dumpsys notification --noredact > "$OUT/dumps/final.notification.txt" 2>&1
adb shell dumpsys meminfo $APP > "$OUT/dumps/final.meminfo.txt" 2>&1
adb shell dumpsys alarm > "$OUT/dumps/final.alarm.txt" 2>&1
adb exec-out screencap -p > "$OUT/screens/final.png" 2>/dev/null

python3 -c '
import json,sys,os
surface=sys.argv[1]; total=int(sys.argv[2]); failed=int(sys.argv[3]); path=sys.argv[4]; out=sys.argv[5]
rows=[json.loads(l) for l in open(path) if l.strip()]
rep={"surface":surface,"total":total,"failed":failed,"passed":total-failed,
     "generated_at":__import__("datetime").datetime.utcnow().isoformat()+"Z",
     "scenarios":rows}
json.dump(rep,open(out,"w"),ensure_ascii=False,indent=2)
print(json.dumps({k:rep[k] for k in ("surface","total","failed","passed")},ensure_ascii=False))
' "$SURFACE" "$TOTAL" "$FAILED" "$RESULT" "$OUT/report.json"

say "== النتيجة: $SURFACE — $TOTAL سيناريو، $FAILED فشل =="
[ "$FAILED" -eq 0 ] || exit 1
exit 0

#!/usr/bin/env bash
# سكربت التنفيذ على المحاكي. بياخد SURFACE من البيئة ويشغّل كل .maestro/<surface>/*.yaml.
# كل سيناريو بيبدأ من حالة معروفة: وضع طيران مقفول، pm clear، إذن إشعارات ممنوح،
# وتاريخ الجهاز مرجَّع على وقت الـrunner. الفشل ما بيوقفش الباقي.
set +e
SURFACE="${SURFACE:?لازم SURFACE}"
EVIDENCE="${EVIDENCE:-artifacts}"
APK_PATH="${APK_PATH:?لازم APK_PATH}"
OUT="$EVIDENCE/$SURFACE"
mkdir -p "$OUT/screens" "$OUT/dumps" "$OUT/logs" "$OUT/videos"
RESULT="$OUT/results.jsonl"
: > "$RESULT"
FAILED=0
TOTAL=0
APP=com.tarteel.app
say() { echo "$*"; }

adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done'
say "sdk=$(adb shell getprop ro.build.version.sdk | tr -d '\r') abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') kvm=$(ls -l /dev/kvm 2>&1)"
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 2; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log")"
# --- التثبيت أولًا (قبل adb root: adb root بيعيد تشغيل adbd وبيقطع التثبيت) ---
APK_FILE="$APK_PATH"
[ -f "$APK_FILE" ] || APK_FILE="$(ls apk/*x86_64*.apk apk/*.apk 2>/dev/null | head -1)"
say "  apk_file=$APK_FILE apk_size=$(stat -c%s "$APK_FILE" 2>/dev/null)"
say "  apk_files=$(ls -l apk/*.apk 2>/dev/null | tr '\n' ' ')"
say "  device_abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') device_abilist=$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
INSTALLED=no
for attempt in 1 2 3; do
  adb wait-for-device
  if adb install -r -g -d "$APK_FILE" > "$OUT/logs/install.log" 2>&1; then INSTALLED=yes; break; fi
  say "  install_attempt_${attempt}=FAILED"
  tail -20 "$OUT/logs/install.log" | sed 's/^/    /'
  sleep 5
done
if [ "$INSTALLED" != "yes" ]; then
  say "install FAILED — مش هكمّل للسيناريوهات"
  say "  adb_devices=$(adb devices -l 2>&1 | tr '\n' ' ')"
  say "  install_log_tail=$(tail -40 "$OUT/logs/install.log" 2>/dev/null | tr '\n' ' ' | cut -c1-1500)"
  say "  apk_unzip=$(unzip -l "$APK_FILE" 2>/dev/null | head -20 | tr '\n' ' ' | cut -c1-800)"
  exit 1
fi
say "  install=OK"
say "  packages=$(adb shell pm list packages 2>/dev/null | grep tarteel | tr -d '\r' | tr '\n' ' ')"
say "  pkg_meta=$(adb shell dumpsys package $APP 2>/dev/null | grep -i -E 'primaryCpuAbi|versionName' | tr -d '\r' | tr '\n' ' ')"
MAIN_ACT="$(adb shell cmd package resolve-activity --brief $APP 2>/dev/null | tail -1 | tr -d '\r')"
say "  main_activity=$MAIN_ACT"
adb shell am start -n "$MAIN_ACT" > /dev/null 2>&1
sleep 6
LAUNCH_FOCUS="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "  launch_focus=$LAUNCH_FOCUS"
say "  launch_pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
if ! echo "$LAUNCH_FOCUS" | grep -q "$APP"; then
  say "launch FAILED — التطبيق مش في المقدمة"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -20 | tr '\n' ' ' | cut -c1-1500)"
  say "  logcat=$(adb logcat -d 2>/dev/null | grep -iE 'tarteel|SIGILL|FATAL|died' | tail -15 | tr '\n' ' ' | cut -c1-1500)"
  exit 1
fi
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 3; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log" 2>/dev/null)"

reset_state() {
  adb shell cmd connectivity airplane-mode disable > /dev/null 2>&1
  adb shell settings put global airplane_mode_on 0 > /dev/null 2>&1
  adb shell pm clear $APP > /dev/null 2>&1
  adb shell pm grant $APP android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
  adb shell "date -u $(date -u +%m%d%H%M%Y.%S)" > /dev/null 2>&1
  adb shell settings put global window_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global transition_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global animator_duration_scale 0 > /dev/null 2>&1
  adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1
  adb shell wm dismiss-keyguard > /dev/null 2>&1
}

# تخطّي الجولة التعريفية بشكل حتمي: shared_preferences بتقرا الملف ده قبل أول إطار.
seed_tour_pref() {
  local uid
  uid=$(adb shell "stat -c %u $APP" 2>/dev/null | tr -d '\r')
  adb shell "mkdir -p $APP/shared_prefs" > /dev/null 2>&1
  printf '%s\n' "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" \
    "<map>" '    <boolean name="flutter.isFirstTime" value="false" />' "</map>" \
    | adb shell "cat > $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
  if [ -n "$uid" ]; then
    adb shell "chown $uid:$uid $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
  fi
  adb shell "chmod 660 $APP/shared_prefs/FlutterSharedPreferences.xml" > /dev/null 2>&1
  adb shell "restorecon -R $APP/shared_prefs" > /dev/null 2>&1
  adb shell "cat $APP/shared_prefs/FlutterSharedPreferences.xml" 2>/dev/null | grep -q isFirstTime \
    && say "  tour_pref=seeded" || say "  tour_pref=FAILED"
}

# فيديو للسطح كله، مقطّع 170 ثانية للملف لأن screenrecord بحد أقصى 3 دقايق.
touch /tmp/keep_recording
( i=0; while [ -f /tmp/keep_recording ]; do i=$((i+1)); adb shell screenrecord --time-limit 170 --bit-rate 2000000 "/sdcard/rec_${SURFACE}_$i.mp4" > "$OUT/logs/screenrecord_$i.log" 2>&1; done ) &
REC_PID=$!

shopt -s nullglob
files=(.maestro/"$SURFACE"/*.yaml)
say "scenarios_found=${#files[@]} في .maestro/$SURFACE"
idx=0
for f in "${files[@]}"; do
  idx=$((idx+1))
  name=$(basename "$f" .yaml)
  TOTAL=$((TOTAL+1))
  reset_state
  seed_tour_pref
  adb shell monkey -p $APP -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
  sleep 8
  adb exec-out screencap -p > "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null
  say "  pre_screen=$(stat -c%s "$OUT/screens/$(printf '%03d' "$idx")_$name.before.png" 2>/dev/null) بايت"
  start=$(date +%s)
  timeout 900 maestro test "$f" > "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>&1
  rc=$?
  dur=$(( $(date +%s) - start ))
  shot="$OUT/screens/$(printf '%03d' "$idx")_$name.png"
  adb exec-out screencap -p > "$shot" 2>/dev/null
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" > /dev/null 2>&1
  adb shell dumpsys notification --noredact > "$OUT/dumps/$(printf '%03d' "$idx")_$name.notification.txt" 2>&1
  adb shell dumpsys meminfo $APP > "$OUT/dumps/$(printf '%03d' "$idx")_$name.meminfo.txt" 2>&1
  if [ "$rc" -eq 0 ]; then st=pass; else st=fail; FAILED=$((FAILED+1)); fi
  err=$(tail -n 4 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | tr '\n' ' ' | cut -c1-500)
  python3 -c '
import json,sys
idx,name,f,st,dur,shot,err=sys.argv[1:8]
print(json.dumps({"index":int(idx),"scenario":name,"file":f,"status":st,"duration_s":int(dur),"screenshot":shot,"error":err},ensure_ascii=False))
' "$idx" "$name" "$f" "$st" "$dur" "$shot" "$err" >> "$RESULT"
  say "  [$st] $name (${dur}s)"
  if [ "$st" = "fail" ]; then
    say "  --- آخر 30 سطر من لوج Maestro لـ$name ---"
    tail -n 30 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | sed 's/^/    /'
    say "  --- آخر سطر من شجرة الإتاحة ---"
    grep -o 'text="[^"]*"' "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" 2>/dev/null | head -12 | tr '\n' ' '
    say ""
  fi
done

rm -f /tmp/keep_recording
sleep 2
kill "$REC_PID" > /dev/null 2>&1
for v in $(adb shell 'ls /sdcard/rec_*' 2>/dev/null | tr -d '\r'); do
  adb pull "$v" "$OUT/videos/$(basename "$v")" > /dev/null 2>&1
done
adb shell dumpsys notification --noredact > "$OUT/dumps/final.notification.txt" 2>&1
adb shell dumpsys meminfo $APP > "$OUT/dumps/final.meminfo.txt" 2>&1
adb shell dumpsys alarm > "$OUT/dumps/final.alarm.txt" 2>&1
adb exec-out screencap -p > "$OUT/screens/final.png" 2>/dev/null

python3 -c '
import json,sys,os
surface=sys.argv[1]; total=int(sys.argv[2]); failed=int(sys.argv[3]); path=sys.argv[4]; out=sys.argv[5]
rows=[json.loads(l) for l in open(path) if l.strip()]
rep={"surface":surface,"total":total,"failed":failed,"passed":total-failed,
     "generated_at":__import__("datetime").datetime.utcnow().isoformat()+"Z",
     "scenarios":rows}
json.dump(rep,open(out,"w"),ensure_ascii=False,indent=2)
print(json.dumps({k:rep[k] for k in ("surface","total","failed","passed")},ensure_ascii=False))
' "$SURFACE" "$TOTAL" "$FAILED" "$RESULT" "$OUT/report.json"

say "== النتيجة: $SURFACE — $TOTAL سيناريو، $FAILED فشل =="
[ "$FAILED" -eq 0 ] || exit 1
exit 0

#!/usr/bin/env bash
# سكربت التنفيذ على المحاكي. بياخد SURFACE من البيئة ويشغّل كل .maestro/<surface>/*.yaml.
# كل سيناريو بيبدأ من حالة معروفة: وضع طيران مقفول، pm clear، إذن إشعارات ممنوح،
# وتاريخ الجهاز مرجَّع على وقت الـrunner. الفشل ما بيوقفش الباقي.
set +e
SURFACE="${SURFACE:?لازم SURFACE}"
EVIDENCE="${EVIDENCE:-artifacts}"
APK_PATH="${APK_PATH:?لازم APK_PATH}"
OUT="$EVIDENCE/$SURFACE"
mkdir -p "$OUT/screens" "$OUT/dumps" "$OUT/logs" "$OUT/videos"
RESULT="$OUT/results.jsonl"
: > "$RESULT"
FAILED=0
TOTAL=0
APP=com.tarteel.app
say() { echo "$*"; }

adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done'
say "sdk=$(adb shell getprop ro.build.version.sdk | tr -d '\r') abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') kvm=$(ls -l /dev/kvm 2>&1)"
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 2; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log")"
# --- التثبيت أولًا (قبل adb root: adb root بيعيد تشغيل adbd وبيقطع التثبيت) ---
APK_FILE="$APK_PATH"
[ -f "$APK_FILE" ] || APK_FILE="$(ls apk/*x86_64*.apk apk/*.apk 2>/dev/null | head -1)"
say "  apk_file=$APK_FILE apk_size=$(stat -c%s "$APK_FILE" 2>/dev/null)"
say "  apk_files=$(ls -l apk/*.apk 2>/dev/null | tr '\n' ' ')"
say "  device_abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') device_abilist=$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
INSTALLED=no
for attempt in 1 2 3; do
  adb wait-for-device
  if adb install -r -g -d "$APK_FILE" > "$OUT/logs/install.log" 2>&1; then INSTALLED=yes; break; fi
  say "  install_attempt_${attempt}=FAILED"
  tail -20 "$OUT/logs/install.log" | sed 's/^/    /'
  sleep 5
done
if [ "$INSTALLED" != "yes" ]; then
  say "install FAILED — مش هكمّل للسيناريوهات"
  say "  adb_devices=$(adb devices -l 2>&1 | tr '\n' ' ')"
  say "  install_log_tail=$(tail -40 "$OUT/logs/install.log" 2>/dev/null | tr '\n' ' ' | cut -c1-1500)"
  say "  apk_unzip=$(unzip -l "$APK_FILE" 2>/dev/null | head -20 | tr '\n' ' ' | cut -c1-800)"
  exit 1
fi
say "  install=OK"
say "  packages=$(adb shell pm list packages 2>/dev/null | grep tarteel | tr -d '\r' | tr '\n' ' ')"
say "  pkg_meta=$(adb shell dumpsys package $APP 2>/dev/null | grep -i -E 'primaryCpuAbi|versionName' | tr -d '\r' | tr '\n' ' ')"
MAIN_ACT="$(adb shell cmd package resolve-activity --brief $APP 2>/dev/null | tail -1 | tr -d '\r')"
say "  main_activity=$MAIN_ACT"
adb shell am start -n "$MAIN_ACT" > /dev/null 2>&1
sleep 6
LAUNCH_FOCUS="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "  launch_focus=$LAUNCH_FOCUS"
say "  launch_pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
if ! echo "$LAUNCH_FOCUS" | grep -q "$APP"; then
  say "launch FAILED — التطبيق مش في المقدمة"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -20 | tr '\n' ' ' | cut -c1-1500)"
  say "  logcat=$(adb logcat -d 2>/dev/null | grep -iE 'tarteel|SIGILL|FATAL|died' | tail -15 | tr '\n' ' ' | cut -c1-1500)"
  exit 1
fi
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 3; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log" 2>/dev/null)"

reset_state() {
  adb shell cmd connectivity airplane-mode disable > /dev/null 2>&1
  adb shell settings put global airplane_mode_on 0 > /dev/null 2>&1
  adb shell pm clear $APP > /dev/null 2>&1
  adb shell pm grant $APP android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
  adb shell "date -u $(date -u +%m%d%H%M%Y.%S)" > /dev/null 2>&1
  adb shell settings put global window_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global transition_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global animator_duration_scale 0 > /dev/null 2>&1
  adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1
  adb shell wm dismiss-keyguard > /dev/null 2>&1
}

# فيديو للسطح كله، مقطّع 170 ثانية للملف لأن screenrecord بحد أقصى 3 دقايق.
touch /tmp/keep_recording
( i=0; while [ -f /tmp/keep_recording ]; do i=$((i+1)); adb shell screenrecord --time-limit 170 --bit-rate 2000000 "/sdcard/rec_${SURFACE}_$i.mp4" > "$OUT/logs/screenrecord_$i.log" 2>&1; done ) &
REC_PID=$!

shopt -s nullglob
files=(.maestro/"$SURFACE"/*.yaml)
say "scenarios_found=${#files[@]} في .maestro/$SURFACE"
idx=0
for f in "${files[@]}"; do
  idx=$((idx+1))
  name=$(basename "$f" .yaml)
  TOTAL=$((TOTAL+1))
  reset_state
  start=$(date +%s)
  timeout 900 maestro test "$f" > "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>&1
  rc=$?
  dur=$(( $(date +%s) - start ))
  shot="$OUT/screens/$(printf '%03d' "$idx")_$name.png"
  adb exec-out screencap -p > "$shot" 2>/dev/null
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" > /dev/null 2>&1
  adb shell dumpsys notification --noredact > "$OUT/dumps/$(printf '%03d' "$idx")_$name.notification.txt" 2>&1
  adb shell dumpsys meminfo $APP > "$OUT/dumps/$(printf '%03d' "$idx")_$name.meminfo.txt" 2>&1
  if [ "$rc" -eq 0 ]; then st=pass; else st=fail; FAILED=$((FAILED+1)); fi
  err=$(tail -n 4 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | tr '\n' ' ' | cut -c1-500)
  python3 -c '
import json,sys
idx,name,f,st,dur,shot,err=sys.argv[1:8]
print(json.dumps({"index":int(idx),"scenario":name,"file":f,"status":st,"duration_s":int(dur),"screenshot":shot,"error":err},ensure_ascii=False))
' "$idx" "$name" "$f" "$st" "$dur" "$shot" "$err" >> "$RESULT"
  say "  [$st] $name (${dur}s)"
  if [ "$st" = "fail" ]; then
    say "  --- آخر 30 سطر من لوج Maestro لـ$name ---"
    tail -n 30 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | sed 's/^/    /'
    say "  --- آخر سطر من شجرة الإتاحة ---"
    grep -o 'text="[^"]*"' "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" 2>/dev/null | head -12 | tr '\n' ' '
    say ""
  fi
done

rm -f /tmp/keep_recording
sleep 2
kill "$REC_PID" > /dev/null 2>&1
for v in $(adb shell 'ls /sdcard/rec_*' 2>/dev/null | tr -d '\r'); do
  adb pull "$v" "$OUT/videos/$(basename "$v")" > /dev/null 2>&1
done
adb shell dumpsys notification --noredact > "$OUT/dumps/final.notification.txt" 2>&1
adb shell dumpsys meminfo $APP > "$OUT/dumps/final.meminfo.txt" 2>&1
adb shell dumpsys alarm > "$OUT/dumps/final.alarm.txt" 2>&1
adb exec-out screencap -p > "$OUT/screens/final.png" 2>/dev/null

python3 -c '
import json,sys,os
surface=sys.argv[1]; total=int(sys.argv[2]); failed=int(sys.argv[3]); path=sys.argv[4]; out=sys.argv[5]
rows=[json.loads(l) for l in open(path) if l.strip()]
rep={"surface":surface,"total":total,"failed":failed,"passed":total-failed,
     "generated_at":__import__("datetime").datetime.utcnow().isoformat()+"Z",
     "scenarios":rows}
json.dump(rep,open(out,"w"),ensure_ascii=False,indent=2)
print(json.dumps({k:rep[k] for k in ("surface","total","failed","passed")},ensure_ascii=False))
' "$SURFACE" "$TOTAL" "$FAILED" "$RESULT" "$OUT/report.json"

say "== النتيجة: $SURFACE — $TOTAL سيناريو، $FAILED فشل =="
[ "$FAILED" -eq 0 ] || exit 1
exit 0

#!/usr/bin/env bash
# سكربت التنفيذ على المحاكي. بياخد SURFACE من البيئة ويشغّل كل .maestro/<surface>/*.yaml.
# كل سيناريو بيبدأ من حالة معروفة: وضع طيران مقفول، pm clear، إذن إشعارات ممنوح،
# وتاريخ الجهاز مرجَّع على وقت الـrunner. الفشل ما بيوقفش الباقي.
set +e
SURFACE="${SURFACE:?لازم SURFACE}"
EVIDENCE="${EVIDENCE:-artifacts}"
APK_PATH="${APK_PATH:?لازم APK_PATH}"
OUT="$EVIDENCE/$SURFACE"
mkdir -p "$OUT/screens" "$OUT/dumps" "$OUT/logs" "$OUT/videos"
RESULT="$OUT/results.jsonl"
: > "$RESULT"
FAILED=0
TOTAL=0
APP=com.tarteel.app
say() { echo "$*"; }

adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done'
say "sdk=$(adb shell getprop ro.build.version.sdk | tr -d '\r') abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') kvm=$(ls -l /dev/kvm 2>&1)"
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 2; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log")"
# --- التثبيت أولًا (قبل adb root: adb root بيعيد تشغيل adbd وبيقطع التثبيت) ---
APK_FILE="$APK_PATH"
[ -f "$APK_FILE" ] || APK_FILE="$(ls apk/*x86_64*.apk apk/*.apk 2>/dev/null | head -1)"
say "  apk_file=$APK_FILE apk_size=$(stat -c%s "$APK_FILE" 2>/dev/null)"
say "  apk_files=$(ls -l apk/*.apk 2>/dev/null | tr '\n' ' ')"
say "  device_abi=$(adb shell getprop ro.product.cpu.abi | tr -d '\r') device_abilist=$(adb shell getprop ro.product.cpu.abilist | tr -d '\r')"
INSTALLED=no
for attempt in 1 2 3; do
  adb wait-for-device
  if adb install -r -g -d "$APK_FILE" > "$OUT/logs/install.log" 2>&1; then INSTALLED=yes; break; fi
  say "  install_attempt_${attempt}=FAILED"
  tail -20 "$OUT/logs/install.log" | sed 's/^/    /'
  sleep 5
done
if [ "$INSTALLED" != "yes" ]; then
  say "install FAILED — مش هكمّل للسيناريوهات"
  say "  adb_devices=$(adb devices -l 2>&1 | tr '\n' ' ')"
  say "  install_log_tail=$(tail -40 "$OUT/logs/install.log" 2>/dev/null | tr '\n' ' ' | cut -c1-1500)"
  say "  apk_unzip=$(unzip -l "$APK_FILE" 2>/dev/null | head -20 | tr '\n' ' ' | cut -c1-800)"
  exit 1
fi
say "  install=OK"
say "  packages=$(adb shell pm list packages 2>/dev/null | grep tarteel | tr -d '\r' | tr '\n' ' ')"
say "  pkg_meta=$(adb shell dumpsys package $APP 2>/dev/null | grep -i -E 'primaryCpuAbi|versionName' | tr -d '\r' | tr '\n' ' ')"
MAIN_ACT="$(adb shell cmd package resolve-activity --brief $APP 2>/dev/null | tail -1 | tr -d '\r')"
say "  main_activity=$MAIN_ACT"
adb shell am start -n "$MAIN_ACT" > /dev/null 2>&1
sleep 6
LAUNCH_FOCUS="$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')"
say "  launch_focus=$LAUNCH_FOCUS"
say "  launch_pid=$(adb shell pidof $APP 2>/dev/null | tr -d '\r')"
if ! echo "$LAUNCH_FOCUS" | grep -q "$APP"; then
  say "launch FAILED — التطبيق مش في المقدمة"
  say "  crash=$(adb logcat -d -b crash 2>/dev/null | tail -20 | tr '\n' ' ' | cut -c1-1500)"
  say "  logcat=$(adb logcat -d 2>/dev/null | grep -iE 'tarteel|SIGILL|FATAL|died' | tail -15 | tr '\n' ' ' | cut -c1-1500)"
  exit 1
fi
adb root > "$OUT/logs/adb_root.log" 2>&1; sleep 3; adb wait-for-device
say "adb_root=$(tr -d '\r' < "$OUT/logs/adb_root.log" 2>/dev/null)"

reset_state() {
  adb shell cmd connectivity airplane-mode disable > /dev/null 2>&1
  adb shell settings put global airplane_mode_on 0 > /dev/null 2>&1
  adb shell pm clear $APP > /dev/null 2>&1
  adb shell pm grant $APP android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
  adb shell "date -u $(date -u +%m%d%H%M%Y.%S)" > /dev/null 2>&1
  adb shell settings put global window_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global transition_animation_scale 0 > /dev/null 2>&1
  adb shell settings put global animator_duration_scale 0 > /dev/null 2>&1
  adb shell input keyevent KEYCODE_WAKEUP > /dev/null 2>&1
  adb shell wm dismiss-keyguard > /dev/null 2>&1
}

# فيديو للسطح كله، مقطّع 170 ثانية للملف لأن screenrecord بحد أقصى 3 دقايق.
touch /tmp/keep_recording
( i=0; while [ -f /tmp/keep_recording ]; do i=$((i+1)); adb shell screenrecord --time-limit 170 --bit-rate 2000000 "/sdcard/rec_${SURFACE}_$i.mp4" > "$OUT/logs/screenrecord_$i.log" 2>&1; done ) &
REC_PID=$!

shopt -s nullglob
files=(.maestro/"$SURFACE"/*.yaml)
say "scenarios_found=${#files[@]} في .maestro/$SURFACE"
idx=0
for f in "${files[@]}"; do
  idx=$((idx+1))
  name=$(basename "$f" .yaml)
  TOTAL=$((TOTAL+1))
  reset_state
  start=$(date +%s)
  timeout 900 maestro test "$f" > "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>&1
  rc=$?
  dur=$(( $(date +%s) - start ))
  shot="$OUT/screens/$(printf '%03d' "$idx")_$name.png"
  adb exec-out screencap -p > "$shot" 2>/dev/null
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
  adb pull /sdcard/ui.xml "$OUT/dumps/$(printf '%03d' "$idx")_$name.xml" > /dev/null 2>&1
  adb shell dumpsys notification --noredact > "$OUT/dumps/$(printf '%03d' "$idx")_$name.notification.txt" 2>&1
  adb shell dumpsys meminfo $APP > "$OUT/dumps/$(printf '%03d' "$idx")_$name.meminfo.txt" 2>&1
  if [ "$rc" -eq 0 ]; then st=pass; else st=fail; FAILED=$((FAILED+1)); fi
  err=$(tail -n 4 "$OUT/logs/$(printf '%03d' "$idx")_$name.log" 2>/dev/null | tr '\n' ' ' | cut -c1-500)
  python3 -c '
import json,sys
idx,name,f,st,dur,shot,err=sys.argv[1:8]
print(json.dumps({"index":int(idx),"scenario":name,"file":f,"status":st,"duration_s":int(dur),"screenshot":shot,"error":err},ensure_ascii=False))
' "$idx" "$name" "$f" "$st" "$dur" "$shot" "$err" >> "$RESULT"
  say "  [$st] $name (${dur}s)"
done

rm -f /tmp/keep_recording
sleep 2
kill "$REC_PID" > /dev/null 2>&1
for v in $(adb shell 'ls /sdcard/rec_*' 2>/dev/null | tr -d '\r'); do
  adb pull "$v" "$OUT/videos/$(basename "$v")" > /dev/null 2>&1
done
adb shell dumpsys notification --noredact > "$OUT/dumps/final.notification.txt" 2>&1
adb shell dumpsys meminfo $APP > "$OUT/dumps/final.meminfo.txt" 2>&1
adb shell dumpsys alarm > "$OUT/dumps/final.alarm.txt" 2>&1
adb exec-out screencap -p > "$OUT/screens/final.png" 2>/dev/null

python3 -c '
import json,sys,os
surface=sys.argv[1]; total=int(sys.argv[2]); failed=int(sys.argv[3]); path=sys.argv[4]; out=sys.argv[5]
rows=[json.loads(l) for l in open(path) if l.strip()]
rep={"surface":surface,"total":total,"failed":failed,"passed":total-failed,
     "generated_at":__import__("datetime").datetime.utcnow().isoformat()+"Z",
     "scenarios":rows}
json.dump(rep,open(out,"w"),ensure_ascii=False,indent=2)
print(json.dumps({k:rep[k] for k in ("surface","total","failed","passed")},ensure_ascii=False))
' "$SURFACE" "$TOTAL" "$FAILED" "$RESULT" "$OUT/report.json"

say "== النتيجة: $SURFACE — $TOTAL سيناريو، $FAILED فشل =="
[ "$FAILED" -eq 0 ] || exit 1
exit 0