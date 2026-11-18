#!/bin/sh
# No screen builds a MOON amount by hand (brief 61 item 171): every amount goes through AmountRules.amount, which
# carries the coin's form and the words. This fails on a string literal in a screen's code (every Luau file under
# studio/ but the tests, ServerScriptService and the server scripts) that writes MOON beside a format's number (%d, %s
# or %g, before or after it) or a lone " MOON" or "MOON " for joining to a number. The word forms the amount builders
# read are the only ones allowed, each on its own line in ALLOWED (file and the line's code, comments dropped), and a
# string.format of one of them must sit inside AmountRules.amount's call on the same line. Run from
# the repo root:
#     sh studio/player/tests/amount_scan.sh
# It prints one line per finding and PASS or FAIL; it writes no files. It scans the tree once, not once per rule, and
# skips the generated number tables (SeoulPlan*, PreparedNumerics), which hold no screen text.
set -u
ALLOWED='studio/services/ReplicatedStorage/DalbitShared/KitMoonPanel.luau:PriceFormat = "MOON %s",
studio/services/ReplicatedStorage/DalbitShared/KitMoonPanel.luau:V.AmountAfterFormat = "%s MOON"
studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:PointsToast = "+%d MOON %s",
studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:DebitToast = "-%d MOON %s",
studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau:Moon = "+%d MOON",
studio/services/ReplicatedStorage/DalbitMix/MixNames.luau:MoonPay = "+%d MOON",'
PATTERN='"[^"]*(%[dsg] MOON|MOON %[dsg])[^"]*"|(^|[^\\])" MOON"|(^|[^\\])"MOON "'
# a format of one of those word forms is read only inside AmountRules.amount's call, on the same line
WORDS='string\.format\([^)]*(\.PriceFormat|\.AmountAfterFormat|\.MoonPay|words\.Moon|\.PointsToast|\.DebitToast)\b'
AMOUNT='AmountRules\.amount\('
found=0
# one pass over the tree serves both scans (a line holding either form); each is then picked out of the lines it found
found_lines=$(grep -rnE --include='*.luau' --exclude='*.server.luau' --exclude-dir=tests --exclude-dir=ServerScriptService \
  --exclude='SeoulPlan*.luau' --exclude-dir=PreparedNumerics -e "$PATTERN" -e "$WORDS" studio)
hits=$(printf '%s\n' "$found_lines" | grep -E "$PATTERN")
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
reads=$(printf '%s\n' "$found_lines" | grep -E "$WORDS")
for hit in $reads; do
  code=${hit#*:}
  code=${code#*:}
  code=${code%%--*}
  if printf '%s\n' "$code" | grep -qE "$WORDS" && ! printf '%s\n' "$code" | grep -qE "$AMOUNT"; then
    echo "MOON words formatted outside AmountRules.amount: ${hit%%:*}: $(printf '%s' "$code" | sed 's/^[[:space:]]*//')"
    found=$((found + 1))
  fi
done
IFS=$old_ifs
if [ "$found" -gt 0 ]; then
  echo "FAIL  amount_scan: $found hand-built MOON amount(s); use AmountRules.amount"
  exit 1
fi
echo "PASS  amount_scan: no screen builds a MOON amount by hand"
