#!/bin/bash
# مثل sign.sh للبرنامج الخفيف: trial-release.txt يصبح trial-update.txt. المفتاح في SIGNING_KEY.
set -euo pipefail
fail() { echo "لم يُنشر شيء: $1"; exit 1; }
[ "$(head -n 1 trial-release.txt)" = "kafd-trial-release 1" ] || fail "trial-release.txt ليس ملف إصدار"
version="$(sed -n 's/^version //p' trial-release.txt)"
[[ "$version" =~ ^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}$ ]] || fail "رقم الإصدار غير صحيح"
old="$(sed -n 's/^version //p' trial-update.txt 2>/dev/null || true)"
if [ -n "$old" ]; then
  [ "$old" != "$version" ] && [ "$(printf '%s\n%s\n' "$old" "$version" | sort -V | tail -n 1)" = "$version" ] || fail "الإصدار ${version} ليس أحدث من ${old}"
fi
read -r _ name sha size < <(grep -E '^file ' trial-release.txt) || fail "لا يوجد ملف"
[[ "$name" =~ ^KAFD-Trial-[0-9.]+\.exe$ ]] || fail "اسم الملف غير صحيح"
[ -f "$name" ] && [ "$(stat -c %s "$name")" = "$size" ] && [ "$(sha256sum "$name" | cut -d' ' -f1)" = "$sha" ] || fail "الملف ${name} لا يطابق trial-release.txt"
[ -n "${SIGNING_KEY:-}" ] || fail "مفتاح التوقيع SIGNING_KEY غير موجود في بيئة publish"
signature="$(openssl dgst -sha256 -sign <(printf '%s\n' "$SIGNING_KEY") trial-release.txt | openssl base64 -A)"
openssl dgst -sha256 -verify update.pub -signature <(printf %s "$signature" | openssl base64 -d -A) trial-release.txt > /dev/null || fail "المفتاح لا يطابق المفتاح الموجود في كافد"
{ echo "$signature"; cat trial-release.txt; } > trial-update.txt
echo "وُقّع الإصدار ${version}"
