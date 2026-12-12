#!/usr/bin/env bash
# يتأكد إن أصوات الإشعارات (res/raw) فعلًا جوه الـAPK.
#
# ليه: الموارد دي بتتقرأ بالاسم كنص (RawResourceAndroidNotificationSound)،
# فالـrelease build بيشيلها وهي ساكتة تمامًا — كل الاختبارات بتعدي والصوت
# مش موجود على الجهاز. APK test9 كان فاضي من res/raw بالكامل.
#
# الاستخدام: tool/verify_apk_raw.sh path/to/app-arm64-v8a-release.apk
# يخرج بكود 0 لو كل حاجة موجودة، وغير صفر لو ناقص أي حاجة.
set -euo pipefail

APK="${1:-}"
if [ -z "$APK" ] || [ ! -f "$APK" ]; then
  echo "usage: $0 <apk>" >&2
  exit 2
fi

# الأسماء الأصلية للموارد (من PrayerSound) — لازم تتطابق مع res/raw وkeep.xml.
NAMES=(adhan_makkah adhan_madinah adhan_classic adhan_fajr tone_soft tone_chime tone_alert)
# أقل حجم معقول للأصوات السبعة (٥٫٩٨ ميجا مقاسة على test10).
MIN_BYTES=5980000

fail=0

# ١) جدول الموارد: المسارات بتتقصر في الـrelease، فالأسماء الأصلية بتظهر هنا.
arsc=$(unzip -p "$APK" resources.arsc | strings)
for name in "${NAMES[@]}"; do
  if ! grep -qw "$name" <<<"$arsc"; then
    echo "MISSING from resources.arsc: $name"
    fail=1
  fi
done

# ٢) الملفات نفسها: أي مورد صوتي في res/ (باسم مقصّر زي res/2W.ogg).
entries=$(unzip -l "$APK" | awk '$4 ~ /^res\/[^/]+\.(ogg|wav|mp3|m4a)$/ {print $1"\t"$4}')
count=$(grep -c . <<<"$entries" || true)
total=$(awk -F'\t' '{s+=$1} END {print s+0}' <<<"$entries")

echo "audio resources in res/: $count"
[ "$count" -gt 0 ] && echo "$entries"
echo "total audio bytes: $total"

if [ "$count" -lt "${#NAMES[@]}" ]; then
  echo "FAIL: expected at least ${#NAMES[@]} audio resources, found $count (sounds stripped from the APK)"
  fail=1
fi
if [ "$total" -lt "$MIN_BYTES" ]; then
  echo "FAIL: total audio bytes $total < $MIN_BYTES (sounds likely stripped)"
  fail=1
fi

if [ "$fail" -eq 0 ]; then
  echo "OK: all ${#NAMES[@]} notification sounds are inside the APK"
fi
exit "$fail"
