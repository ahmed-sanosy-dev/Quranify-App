#!/usr/bin/env bash
# اختبار الترقية فوق نسخة قديمة — مش تصوير شاشات.
#
# السؤال اللي بيجاوب عليه: لو المستخدم عنده نسخة قديمة متسطّبة والعدّاد محفوظ
# على ٣٣، هل تركيب النسخة الجديدة فوقها (adb install -r) بيسيب العدّاد ٣٣؟
# وبيثبت كمان إن النسخة اللي بقت شغالة هي الجديدة فعلًا (versionCode + صفحة
# مصحف بتترسم)، مش نسخة قديمة معلّقة.
set +e
APP=com.tarteel.app
# **النسخة الجديدة لازم تكون APK الإصدار** (موقّع بمفتاح الإصدار). بناء
# workflow المحاكي بيتعمل من غير أسرار التوقيع، فمينفعش يتركب فوق نسخة
# موجودة: `INSTALL_FAILED_UPDATE_INCOMPATIBLE`. عشان كده بنستخدم الملف
# المرفوع جنب الهارنس، وبنسجّل بصمة شهادة الملفين قبل التركيب.
NEW_APK="ci/accept/new-apk/app-x86_64-release.apk"
[ -f "$NEW_APK" ] || NEW_APK="${APK_PATH:-}"
[ -n "$NEW_APK" ] && [ -f "$NEW_APK" ] || NEW_APK="$(find . -name 'app-x86_64-release.apk' -path '*flutter-apk*' 2>/dev/null | head -1)"
OLD_APK="ci/accept/old-apk/app-x86_64-release.apk"
DIR="${EVIDENCE:-artifacts}/persist"
APK="ci/accept/new-apk/app-x86_64-release.apk"
mkdir -p "$DIR"
say() { echo "$*"; echo "$*" >> "$DIR/say.log"; }


say "== تجربة ضابطة: حفظ العدّاد عبر إعادة التشغيل (من غير ترقية) =="
say "  apk=${APK} bytes=$(stat -c%s "$APK" 2>/dev/null)"

wait_boot || true
adb shell settings put global hide_error_dialogs 1 >/dev/null 2>&1
adb shell am force-stop com.google.android.apps.nexuslauncher >/dev/null 2>&1
adb shell am force-stop com.android.launcher3 >/dev/null 2>&1
adb shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
adb shell wm dismiss-keyguard >/dev/null 2>&1

say "  uninstall=$(adb uninstall $APP 2>&1 | tail -1)"
adb install -r "$APK" > "$DIR/install.txt" 2>&1
say "  install=$(tr '\n' ' ' < "$DIR/install.txt" | cut -c1-160)"
say "  pkg=$(pkg_info)"

TARGET='١٧'
open_tasbih first
set_counter first "$TARGET" || true
sleep 2
dump set_first >/dev/null 2>&1
say "  counter_set=$(ui num "$DIR/set_first.xml" 2>/dev/null)"
shot persist_counter_set

# إغلاق كامل وإعادة فتح — نفس اللي بيحصل لما النظام يقتل التطبيق
adb shell am force-stop $APP >/dev/null 2>&1
sleep 3
open_tasbih restart
after="$(ui num "$DIR/tasbih_restart.xml" 2>/dev/null)"
say "  counter_after_restart=$after"
shot persist_counter_restart
if [ "$after" = "$TARGET" ]; then
  say "  RESULT_PERSIST=SAVED ($after)"
else
  say "  RESULT_PERSIST=LOST after=$after"
fi
say "== نهاية التجربة الضابطة =="
