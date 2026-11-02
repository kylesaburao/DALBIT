#!/usr/bin/env python3
"""Verify delivered content hashes without modifying the artifact."""
from pathlib import Path
import hashlib
import sys
ROOT = Path(__file__).resolve().parents[1]
manifest = ROOT / 'SHA256SUMS.txt'
if not manifest.exists():
    raise SystemExit('No SHA256SUMS.txt found')
failures = []
count = 0
for line in manifest.read_text().splitlines():
    if not line:
        continue
    expected, name = line.split('  ', 1)
    target = (ROOT / name).resolve()
    if not target.is_relative_to(ROOT.resolve()):
        failures.append(f'Path escapes artifact: {name}')
        continue
    if not target.is_file():
        failures.append(f'Missing: {name}')
    elif hashlib.sha256(target.read_bytes()).hexdigest() != expected:
        failures.append(f'Changed: {name}')
    count += 1
print(f'Checked {count} files; {len(failures)} failure(s).')
for failure in failures:
    print(failure)
sys.exit(bool(failures))
