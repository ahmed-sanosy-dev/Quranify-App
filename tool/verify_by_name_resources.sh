#!/usr/bin/env bash
# بوابة الموارد اللي بتتحل بالاسم وقت التشغيل.
#
# السبب: الشايكر (R8) بيشيل أي drawable/raw مش متشار إليه statically، والكود
# بيرجعله بالاسم وقت التشغيل (getResourceId). لو اتشال، الـid بيرجع 0 والعيب
# بيبان في الـrelease بس — مش في الديبج ومش في التحليل الساكن.
#
# السكربت بيستخرج الأسماء من الكود بنفسه (مفيش قايمة يدوية تتصان)، ويقارنها
# بالـresources.arsc اللي جوه الـAPK. أي اسم مش موجود = فشل.
#
# الاستخدام: bash tool/verify_by_name_resources.sh <path-to.apk>
set -uo pipefail

APK="${1:-}"
if [ -z "$APK" ] || [ ! -f "$APK" ]; then
  echo "usage: bash tool/verify_by_name_resources.sh <path-to.apk>" >&2
  exit 2
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 2

APP_RES="android/app/src/main/res"
[ -d "$APP_RES" ] || { echo "FAIL: $APP_RES not found (run from the repo root)" >&2; exit 2; }

PKG_CFG=".dart_tool/package_config.json"
if [ ! -f "$PKG_CFG" ]; then
  echo "FAIL: $PKG_CFG missing — run 'flutter pub get' before this gate." >&2
  exit 2
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# 1) كل أسماء الموارد من الـarsc بتاع الـAPK — دي الحقيقة اللي بنقارن بيها.
unzip -p "$APK" resources.arsc 2>/dev/null | strings > "$TMP/arsc.txt" || {
  echo "FAIL: could not read resources.arsc from $APK" >&2
  exit 2
}

# 2) مجلدات res اللي بتتدمج في التطبيق + جذور الحزم المترجَمة معه.
#    (audio_service مثلًا بتحمل drawable/audio_service_stop جوه الحزمة.)
TMP="$TMP" python3 - "$PKG_CFG" <<'PY2'
import json, os, sys, urllib.parse
tmp = os.environ["TMP"]
cfg = json.load(open(sys.argv[1]))
res_dirs, roots = [], []
for p in cfg.get("packages", []):
    root = p.get("rootUri") or ""
    if root.startswith("file://"):
        path = urllib.parse.unquote(root[7:])
    else:
        path = os.path.join(os.path.dirname(os.path.abspath(sys.argv[1])), root)
    path = os.path.normpath(path)
    if not os.path.isdir(path):
        continue
    if os.path.isdir(os.path.join(path, "lib")):
        roots.append(path)
    res = os.path.join(path, "android", "src", "main", "res")
    if os.path.isdir(res):
        res_dirs.append(res)
open(os.path.join(tmp, "res_dirs.txt"), "w").write("\n".join(res_dirs) + "\n")
open(os.path.join(tmp, "pkg_roots.txt"), "w").write("\n".join(roots) + "\n")
PY2

# 3) أسماء الموارد اللي موجودة فعلًا في أي res هيتدمج (بغض النظر عن مصدرها).
: > "$TMP/res_names.txt"
find "$APP_RES" -type f -printf '%f\n' >> "$TMP/res_names.txt"
while IFS= read -r dir; do
  [ -d "$dir" ] && find "$dir" -type f -printf '%f\n' >> "$TMP/res_names.txt"
done < "$TMP/res_dirs.txt"
sed -E 's/\.(png|webp|jpg|jpeg|xml|ogg|wav|mp3|ttf|otf)$//; s/\.9$//' \
  "$TMP/res_names.txt" | sort -u > "$TMP/res_clean.txt"

# 4) الأسماء اللي الكود بيطلبها بالاسم، من مصدرين (مفيش قايمة يدوية):
#    (أ) أي نص بالشكل type/name — زي 'drawable/audio_service_stop'.
#    (ب) أي اسم مورد حقيقي بيظهر كنص في lib/ — لأن في موارد بتتطلب بالاسم
#        المجرّد زي 'adhan_makkah' من غير 'raw/'.
: > "$TMP/wanted.txt"

{
  grep -rhoE "\b(drawable|raw|mipmap|font|color)/[a-z0-9_]+" lib --include='*.dart'
  while IFS= read -r pkg_root; do
    [ -d "$pkg_root/lib" ] || continue
    grep -rhoE "\b(drawable|raw|mipmap|font|color)/[a-z0-9_]+" "$pkg_root/lib" \
      --include='*.dart' 2>/dev/null
  done < "$TMP/pkg_roots.txt"
} | sed -E 's#^[a-z]+/##' | sort -u >> "$TMP/wanted.txt"

while IFS= read -r name; do
  [ -n "$name" ] || continue
  if grep -rqE "[\"']${name}[\"']" lib --include='*.dart'; then
    echo "$name" >> "$TMP/wanted.txt"
  fi
done < "$TMP/res_clean.txt"

# الفلتر الحاسم: الاسم لازم يكون ملف مورد حقيقي في res هيتدمج. غير كده هو نص
# عادي في كود حزمة (زي 'font/ttf') ومش مورد أصلًا.
sort -u "$TMP/wanted.txt" | grep -Fxf "$TMP/res_clean.txt" > "$TMP/by_name.txt" || true

if [ ! -s "$TMP/by_name.txt" ]; then
  echo "FAIL: no by-name resources found — the extractor is broken, not the APK" >&2
  exit 2
fi

# 5) المقارنة.
missing=0
kept=0
while IFS= read -r name; do
  [ -n "$name" ] || continue
  if grep -qwF "$name" "$TMP/arsc.txt"; then
    kept=$((kept + 1))
  else
    echo "MISSING from resources.arsc: $name"
    missing=$((missing + 1))
  fi
done < "$TMP/by_name.txt"

total=$(wc -l < "$TMP/by_name.txt" | tr -d ' ')
echo "by-name resources: $total · kept: $kept · missing: $missing"

if [ "$missing" -gt 0 ]; then
  echo "FAIL: $missing resource(s) resolved by name at runtime are not in the release APK."
  echo "      Add them to android/app/src/main/res/raw/keep.xml and rebuild."
  exit 1
fi

echo "OK: every resource resolved by name at runtime survives the release build."
