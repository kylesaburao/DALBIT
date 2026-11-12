#!/bin/sh
# No screen builds a MOON amount by hand (brief 61 item 171): every amount goes through MoonAmountRules.amount, which
# carries the coin's form and the words. This fails on a string literal in a screen's code (every Luau file under
# studio/ but the tests, ServerScriptService and the server scripts) that writes MOON beside a format's number (%d, %s
# or %g, before or after it) or a lone " MOON" or "MOON " for joining to a number. The word forms the amount builders
# read are the only ones allowed, each on its own line in ALLOWED (file and the line's code, comments dropped), and a
# string.format of one of them must sit inside MoonAmountRules.amount's call on the same line. Run from
# the repo root:
#     sh studio/player/tests/moon_amount_scan.sh
# It prints one line per finding and PASS or FAIL; it writes no files.
set -u
ALLOWED='studio/build/Kit.luau:PriceFormat = "MOON %s",
studio/build/Kit.luau:V.AmountAfterFormat = "%s MOON"
studio/build/Kit.luau:PointsToast = "+%d MOON %s",
studio/build/Kit.luau:DebitToast = "-%d MOON %s",
studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau:Moon = "+%d MOON",
studio/services/ReplicatedStorage/DalbitMix/MixNames.luau:MoonPay = "+%d MOON",'
PATTERN='"[^"]*(%[dsg] MOON|MOON %[dsg])[^"]*"|(^|[^\\])" MOON"|(^|[^\\])"MOON "'
# a format of one of those word forms is read only inside MoonAmountRules.amount's call, on the same line
WORDS='string\.format\([^)]*(\.PriceFormat|\.AmountAfterFormat|\.MoonPay|words\.Moon|\.PointsToast|\.DebitToast)\b'
AMOUNT='MoonAmountRules\.amount\('
found=0
hits=$(grep -rnE --include='*.luau' "$PATTERN" studio | grep -v '/tests/' | grep -v 'ServerScriptService/' |
  grep -v '\.server\.luau:')
old_ifs=$IFS
IFS='
'
for hit in $hits; do
  file=${hit%%:*}
  rest=${hit#*:}
  code=${rest#*:}
  code=${code%%--*}
  if ! printf '%s\n' "$code" | grep -qE "$PATTERN"; then
    continue
  fi
  trimmed=$(printf '%s' "$code" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
  if printf '%s\n' "$ALLOWED" | grep -qxF "$file:$trimmed"; then
    continue
  fi
  echo "hand-built MOON amount: $file:${rest%%:*}: $trimmed"
  found=$((found + 1))
done
reads=$(grep -rnE --include='*.luau' "$WORDS" studio | grep -v '/tests/' | grep -v 'ServerScriptService/' |
  grep -v '\.server\.luau:')
for hit in $reads; do
  code=${hit#*:}
  code=${code#*:}
  code=${code%%--*}
  if printf '%s\n' "$code" | grep -qE "$WORDS" && ! printf '%s\n' "$code" | grep -qE "$AMOUNT"; then
    echo "MOON words formatted outside MoonAmountRules.amount: ${hit%%:*}: $(printf '%s' "$code" | sed 's/^[[:space:]]*//')"
    found=$((found + 1))
  fi
done
IFS=$old_ifs
if [ "$found" -gt 0 ]; then
  echo "FAIL  moon_amount_scan: $found hand-built MOON amount(s); use MoonAmountRules.amount"
  exit 1
fi
echo "PASS  moon_amount_scan: no screen builds a MOON amount by hand"
