#!/bin/sh
# Roundtrip check of the E3 patch and E9 restore transformations over the repo's client scripts (read-only on the repo).
cd "$(dirname "$0")/.." || exit 1
python3 - <<'PY'
import os
root = '/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox/studio'
files = []
for dp, dn, fn in os.walk(root):
    if '/tests' in dp:
        continue
    for f in fn:
        if f.endswith('.client.luau'):
            files.append(os.path.join(dp, f))
out = ['local FILES, ARGS = {}, {}']
for i, f in enumerate(files):
    out.append('FILES[%d] = [==[%s]==]; table.insert(ARGS, %d)' % (i, open(f, encoding='utf8').read(), i))
open('tests/_patch_run.luau', 'w', encoding='utf8').write('\n'.join(out) + '\n' + open('tests/patch_roundtrip.luau').read())
PY
luau tests/_patch_run.luau
