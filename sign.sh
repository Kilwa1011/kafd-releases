#!/bin/bash
# يتأكد من الإصدار ثم يوقّعه: release.txt يصبح update.txt. المفتاح في SIGNING_KEY.
set -euo pipefail
fail() { echo "لم يُنشر شيء: $1"; exit 1; }
[ "$(head -n 1 release.txt)" = "kafd-release 1" ] || fail "release.txt ليس ملف إصدار"
version="$(sed -n 's/^version //p' release.txt)"
[[ "$version" =~ ^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}$ ]] || fail "رقم الإصدار غير صحيح"
old="$(sed -n 's/^version //p' update.txt 2>/dev/null || true)"
if [ -n "$old" ]; then
  [ "$old" != "$version" ] && [ "$(printf '%s\n%s\n' "$old" "$version" | sort -V | tail -n 1)" = "$version" ] || fail "الإصدار ${version} ليس أحدث من ${old}"
fi
count=0
while read -r system name sha size iv; do
  [[ "$name" =~ ^KAFD-[A-Za-z0-9._-]+$ && "$iv" =~ ^[0-9a-f]{32}$ ]] || fail "سطر ${system} غير صحيح"
  [ -f "$name" ] && [ "$(stat -c %s "$name")" = "$size" ] && [ "$(sha256sum "$name" | cut -d' ' -f1)" = "$sha" ] || fail "الملف ${name} لا يطابق release.txt"
  count=$((count + 1))
done < <(grep -E '^(mac|windows) ' release.txt)
[ "$count" -gt 0 ] || fail "لا توجد ملفات"
[ -n "${SIGNING_KEY:-}" ] || fail "مفتاح التوقيع SIGNING_KEY غير موجود في بيئة publish"
signature="$(openssl dgst -sha256 -sign <(printf '%s\n' "$SIGNING_KEY") release.txt | openssl base64 -A)"
openssl dgst -sha256 -verify update.pub -signature <(printf %s "$signature" | openssl base64 -d -A) release.txt > /dev/null || fail "المفتاح لا يطابق المفتاح الموجود في كافد"
{ echo "$signature"; cat release.txt; } > update.txt
echo "وُقّع الإصدار ${version}"
